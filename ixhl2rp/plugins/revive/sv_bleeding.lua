local bleedingChance = 30
local environmentDamageMask = bit.bor(DMG_CRUSH, DMG_VEHICLE, DMG_FALL, DMG_DROWN)
local healthLossPercent = {3, 5, 7}
local ticksPerStage = 3
local decalStartOffset = Vector(0, 0, 8)
local decalEndOffset = Vector(0, 0, 128)

local function BleedingTimer(client)
	return "ixCampaignBleeding" .. client:EntIndex()
end

function PLUGIN:ClearBleeding(client)
	client.ixCampaignHealthBeforeDamage = nil
	if (not client.ixCampaignBleeding) then return end
	client.ixCampaignBleeding = nil
	timer.Remove(BleedingTimer(client))
	client:SetLocalVar("bleeding", nil)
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
	timer.Create(name, 2, 0, function()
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
		local stage = math.min(math.floor(ticks / ticksPerStage) + 1, #healthLossPercent)
		local pending = client:GetMaxHealth() * healthLossPercent[stage] + bleeding.remainder
		local amount = math.floor(pending / 100)
		bleeding.remainder = pending % 100
		ticks = ticks + 1
		if (amount <= 0) then return end

		local health = client:Health() - amount
		if (health <= 0) then
			self:QueueDowned(client, bleeding.attacker, bleeding.inflictor)
		else
			client:SetHealth(health)
		end
	end)
	hook.Run("OnPlayerStartedBleeding", client, bleeding)
end

function PLUGIN:PostEntityTakeDamage(client, damage, tookDamage)
	if (not client:IsPlayer()) then return end
	local healthBefore = client.ixCampaignHealthBeforeDamage
	client.ixCampaignHealthBeforeDamage = nil
	if (not healthBefore or not tookDamage or not client:Alive() or self:IsDowned(client)
		or IsValid(client.ixScanner) or client:Health() >= healthBefore) then return end
	if (bit.band(damage:GetDamageType(), environmentDamageMask) ~= 0) then return end

	-- Map hazards and attacks can share flags such as DMG_BLAST and DMG_SHOCK.
	local attacker = damage:GetAttacker()
	if (not IsValid(attacker) or not (attacker:IsPlayer() or attacker:IsNPC() or attacker:IsNextBot())) then return end
	if (math.random(100) > bleedingChance) then return end

	self:StartBleeding(client, attacker, damage:GetInflictor())
end
