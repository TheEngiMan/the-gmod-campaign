local bulletTypes = bit.bor(DMG_BULLET, DMG_BUCKSHOT, DMG_SNIPER)
local healthLossPercent = 3
local tickIntervals = {3, 2, 1}
local ticksPerStage = 3
local decalStartOffset = Vector(0, 0, 8)
local decalEndOffset = Vector(0, 0, 128)

local function BleedingTimer(client)
	return "ixCampaignBleeding" .. client:EntIndex()
end

function PLUGIN:ClearBleeding(client)
	client.ixCampaignBleedingHit = nil
	if (not client.ixCampaignBleeding) then return end
	client.ixCampaignBleeding = nil
	timer.Remove(BleedingTimer(client))
	client:SetLocalVar("bleeding", nil)
	client:SetLocalVar("bleedingInterval", nil)
	hook.Run("OnPlayerStoppedBleeding", client)
end

function PLUGIN:StartBleeding(client, attacker, inflictor)
	local character = client:GetCharacter()
	if (not character or self:IsDowned(client) or IsValid(client.ixScanner)) then return end

	local bleeding = client.ixCampaignBleeding
	if (bleeding and bleeding.character == character) then
		bleeding.attacker, bleeding.inflictor = attacker, inflictor
		return
	end

	bleeding = {character = character, attacker = attacker, inflictor = inflictor, remainder = 0}
	client.ixCampaignBleeding = bleeding
	client:SetLocalVar("bleeding", true)
	local name = BleedingTimer(client)
	local ticks = 0
	local interval = tickIntervals[1]
	client:SetLocalVar("bleedingInterval", interval)
	timer.Create(name, interval, 0, function()
		if (not IsValid(client) or client.ixCampaignBleeding ~= bleeding) then
			timer.Remove(name)
			return
		end
		if (client:GetCharacter() ~= character or not client:Alive()) then
			self:ClearBleeding(client)
			return
		end
		if (self:IsDowned(client) or IsValid(client.ixScanner)) then return end

		local position = client:GetPos()
		util.Decal("Impact.Flesh", position + decalStartOffset, position - decalEndOffset, client)

		-- Carry forward hundredths of an HP for max health values that give fractional damage.
		local pending = client:GetMaxHealth() * healthLossPercent + bleeding.remainder
		local amount = math.floor(pending / 100)
		bleeding.remainder = pending % 100
		ticks = ticks + 1
		if (amount > 0) then
			local health = client:Health() - amount
			if (health <= 0) then
				self:QueueDowned(client, bleeding.attacker, bleeding.inflictor)
				return
			end
			client:SetHealth(health)
		end

		local stage = math.min(math.floor(ticks / ticksPerStage) + 1, #tickIntervals)
		local nextInterval = tickIntervals[stage]
		if (nextInterval ~= interval) then
			interval = nextInterval
			timer.Adjust(name, interval, 0)
			client:SetLocalVar("bleedingInterval", interval)
		end
	end)
	hook.Run("OnPlayerStartedBleeding", client, bleeding)
end

function PLUGIN:BlackMesaArmorScaledDamage(client, scale)
	local hit = client.ixCampaignBleedingHit
	if (hit) then hit.armorScale = hit.armorScale * math.Clamp(scale, 0, 1) end
end

function PLUGIN:PostEntityTakeDamage(client, damage, tookDamage)
	if (not client:IsPlayer()) then return end
	local hit = client.ixCampaignBleedingHit
	client.ixCampaignBleedingHit = nil
	if (not ix.config.Get("bleedingEnabled", true) or not hit or not tookDamage
		or not client:Alive() or self:IsDowned(client)
		or IsValid(client.ixScanner) or client:Health() >= hit.health) then return end
	if (bit.band(damage:GetDamageType(), bulletTypes) == 0) then return end

	local attacker = damage:GetAttacker()
	if (not IsValid(attacker) or not (attacker:IsPlayer() or attacker:IsNPC() or attacker:IsNextBot())) then return end
	local chance = ix.config.Get("bleedingChance", 30) * hit.armorScale / 100
	if (math.random() >= chance) then return end

	self:StartBleeding(client, attacker, damage:GetInflictor())
end
