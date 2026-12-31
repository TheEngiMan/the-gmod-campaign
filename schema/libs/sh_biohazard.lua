local fullProtectionLabel = "Biohazard Protection"
local lightProtectionLabel = "Light biohazard protection"
local fullProtectionIcon = "player_factions/legacy/crew_gasmask.png"
local lightProtectionIcon = "buffs/spores.png"

local gasMaskCapacity = 25
local lightFilterCapacity = gasMaskCapacity * 0.1
local lightFilterDelay = 60
local lightFilterRefillTime = 30

function Schema:GetGasMaskMaxFilterCharge(item)
	return item.gasMaskFilterCapacity or gasMaskCapacity
end

local function GetLightFilterCharge(item, now)
	local filter = item:GetData("lightFilter")
	if (not filter) then return lightFilterCapacity end

	local regenerated = math.Clamp((now - filter.lastExposure - lightFilterDelay) / lightFilterRefillTime, 0, 1)
	return filter.charge + (lightFilterCapacity - filter.charge) * regenerated
end

function Schema:GetBiohazardProtectionLabel(resistance)
	if (resistance >= 1) then return fullProtectionLabel, fullProtectionIcon end
	if (resistance > 0) then return lightProtectionLabel, lightProtectionIcon end
end

function Schema:GetGasMaskFilterCharge(item)
	local fraction = item:GetData("filterChargeFraction")
	if (fraction == nil) then
		local oldCharge = item:GetData("filterCharge")
		if (oldCharge ~= nil) then
			fraction = oldCharge / gasMaskCapacity
		elseif (item.legacyGasMaskDuration) then
			fraction = item:GetData("gasMaskTimeLeft", item.legacyGasMaskDuration) / item.legacyGasMaskDuration
		elseif (item.legacyBiohazardDurability) then
			fraction = item:GetData("biohazardDurability", item.legacyBiohazardDurability) / item.legacyBiohazardDurability
		end
	end
	return math.Clamp(fraction or 1, 0, 1) * self:GetGasMaskMaxFilterCharge(item)
end

function Schema:GetGasMaskBallisticHealth(item)
	return item:GetData("ballisticHealth", item.maxBallisticHealth)
end

function Schema:IsGasMaskBroken(item)
	return item.maxBallisticHealth and self:GetGasMaskBallisticHealth(item) <= 0
end

local function GetPoweredHEV(client)
	local suit = client:GetNW2Entity("BMBS_GUARD_VEST")
	if (client:Armor() > 0 and IsValid(suit) and (suit.SuitType == "III" or suit.SuitType == "IV")
		and not suit:GetNWBool("ixHEVBrokenMarkIII")) then return suit end
end

function Schema:GetBiohazardProtection(client, character)
	if (GetPoweredHEV(client)) then return 1 end

	local inventory = character and character:GetInventory()
	if (not inventory) then return 0 end
	local resistance, worn = 0
	for _, item in pairs(inventory:GetItems(true)) do
		if (not item.hevClass and (item.biohazardProtection or 0) > resistance
			and item:GetData("equip", false)
			and (not item.gasMaskFilter or (not self:IsGasMaskBroken(item) and self:GetGasMaskFilterCharge(item) > 0))) then
			resistance, worn = item.biohazardProtection, item
		end
	end

	return resistance, worn
end

if (SERVER) then
	function Schema:GetWornBallisticGasMask(client)
		local character = client:GetCharacter()
		local inventory = character and character:GetInventory()
		for _, item in pairs(inventory and inventory.slots[0] or {}) do
			if (item.gasMaskFilter and item.maxBallisticHealth and item:GetData("equip", false)
				and not self:IsGasMaskBroken(item)) then return item end
		end
	end

	function Schema:DamageGasMask(client, item, amount)
		local remaining = math.max(0, self:GetGasMaskBallisticHealth(item) - amount)
		item:SetData("ballisticHealth", remaining)
		if (remaining == 0) then client:Notify("Your " .. item:GetName() .. " is broken.") end
	end

	timer.Remove("ixGasMaskWear")

	local hazardTypes = bit.bor(DMG_POISON, DMG_ACID, DMG_NERVEGAS, DMG_RADIATION)
	local otherDamageTypes = bit.bnot(bit.bor(hazardTypes, DMG_PREVENT_PHYSICS_FORCE, DMG_NEVERGIB, DMG_ALWAYSGIB))
	local maskResistance = {
		[DMG_NERVEGAS] = 1,
		[DMG_RADIATION] = 0.75
	}

	local function SpendFilterCharge(charge, amount, protection)
		-- Each covered slot spends charge before contributing protection.
		local perSlot = protection / 2
		local blocked = 0
		for _ = 1, 2 do
			charge = math.max(0, charge - perSlot * amount * 0.01)
			if (charge <= 0) then break end
			blocked = blocked + perSlot
		end
		return charge, blocked
	end

	function Schema:ApplyBiohazardProtection(client, damage)
		local damageType = damage:GetDamageType()
		local amount = damage:GetDamage()
		if (amount <= 0 or bit.band(damageType, hazardTypes) == 0 or bit.band(damageType, otherDamageTypes) ~= 0
			or not client:Alive() or client:HasGodMode() or client.ixCampaignDowned
			or (client.ixReviveProtectedUntil or 0) > CurTime()) then return end

		local suit = GetPoweredHEV(client)
		if (suit) then
			local now = CurTime()
			if ((suit.ixNextHazardDrain or 0) <= now) then
				suit.ixNextHazardDrain = now + 1
				client:SetArmor(math.max(0, client:Armor() - 3))
			end
			damage:ScaleDamage(0)
			return
		end

		local resistance, item = self:GetBiohazardProtection(client, client:GetCharacter())
		if (not item) then return end
		local protection = maskResistance[bit.band(damageType, hazardTypes)]
		if (not item.gasMaskFilter) then
			local now = os.time()
			local charge = GetLightFilterCharge(item, now)
			local remaining, blocked = charge, 0
			if (protection and charge > 0) then
				remaining, blocked = SpendFilterCharge(charge, amount, protection * resistance)
				damage:ScaleDamage(1 - blocked)
			end
			local previous = item:GetData("lightFilter")
			if (remaining < lightFilterCapacity and (not previous or previous.charge ~= remaining or previous.lastExposure ~= now)) then
				item:SetData("lightFilter", {charge = remaining, lastExposure = now}, false)
			end
			return
		end

		if (not protection) then return end
		local charge, blocked = SpendFilterCharge(self:GetGasMaskFilterCharge(item), amount, protection)
		item:SetData("filterChargeFraction", charge / self:GetGasMaskMaxFilterCharge(item))
		if (charge == 0) then client:Notify("Your " .. item:GetName() .. " filter is depleted.") end
		damage:ScaleDamage(1 - blocked)
	end
end
