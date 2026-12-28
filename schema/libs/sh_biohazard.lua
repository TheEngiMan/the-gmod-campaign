local fullProtectionLabel = "Full Biohazard Protection"
local lightProtectionLabel = "Light Biohazard Protection"

Schema.biohazardStatusIcon = "player_factions/legacy/crew_gasmask.png"

function Schema:GetBiohazardProtectionLabel(resistance)
	if (resistance >= 1) then return fullProtectionLabel end
	if (resistance > 0) then return lightProtectionLabel end
end

function Schema:GetBiohazardDurability(item)
	return math.Clamp(item:GetData("biohazardDurability", item.maxBiohazardDurability), 0, item.maxBiohazardDurability)
end

function Schema:GetBiohazardProtection(client, character)
	local suit = client:GetNW2Entity("BMBS_GUARD_VEST")
	if (IsValid(suit) and (suit.SuitType == "III" or suit.SuitType == "IV")
		and not suit:GetNWBool("ixHEVBrokenMarkIII")) then return 1 end

	local inventory = character and character:GetInventory()
	if (not inventory) then return 0 end

	local resistance, worn = 0
	for _, item in pairs(inventory:GetItems(true)) do
		if (not item.hevClass and (item.biohazardProtection or 0) > resistance
			and item:GetData("equip", false)
			and (not item.maxBiohazardDurability or self:GetBiohazardDurability(item) > 0)) then
			resistance, worn = item.biohazardProtection, item
		end
	end

	return resistance, worn
end

if (CLIENT) then
	function Schema:HasGasMaskOverlay(character)
		local inventory = character:GetInventory()
		local equipped = inventory and inventory.slots[0]
		for _, item in pairs(equipped or {}) do
			if (item.maxBiohazardDurability and item:GetData("equip", false)) then return true end
		end
		return false
	end
else
	local biohazardTypes = bit.bor(DMG_POISON, DMG_ACID, DMG_NERVEGAS)
	local otherDamageTypes = bit.bnot(bit.bor(biohazardTypes, DMG_PREVENT_PHYSICS_FORCE, DMG_NEVERGIB, DMG_ALWAYSGIB))

	function Schema:ApplyBiohazardProtection(client, damage)
		local damageType = damage:GetDamageType()
		local amount = damage:GetDamage()
		if (amount <= 0 or bit.band(damageType, biohazardTypes) == 0
			or bit.band(damageType, otherDamageTypes) ~= 0) then return end

		local resistance, item = self:GetBiohazardProtection(client, client:GetCharacter())
		if (resistance <= 0) then return end

		local blocked = amount * resistance
		if (item and item.maxBiohazardDurability) then
			local durability = self:GetBiohazardDurability(item)
			blocked = math.min(blocked, durability)
			local remaining = durability - blocked
			item:SetData("biohazardDurability", remaining)
			if (remaining == 0) then client:Notify("Your " .. item:GetName() .. " is broken.") end
		end

		damage:SetDamage(amount - blocked)
		if (blocked == amount) then return true end
	end
end
