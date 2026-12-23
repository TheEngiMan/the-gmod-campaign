local PLUGIN = PLUGIN
local reviveRange = 100
local reviveHoldTime = 10
local reviveHealthFraction = 0.1
local reviveProtectionTime = 2
local blessingDuration = 4
local channelSound = "helix/death/rebirth_channel.wav"
local rebirthSound = "helix/death/rebirth_revive.wav"

resource.AddSingleFile("materials/icons/symbol_rejuv.png")
resource.AddSingleFile("sound/" .. channelSound)
resource.AddSingleFile("sound/" .. rebirthSound)

util.AddNetworkString("ixReviveGiveUp")

local function BleedoutTimer(client)
	return "ixCampaignBleedout" .. client:EntIndex()
end

local function StartBleedoutTimer(plugin, client, state, duration)
	timer.Create(BleedoutTimer(client), duration, 1, function()
		if (IsValid(client) and client.ixCampaignDowned == state and not state.bleedoutPausedAt) then
			plugin:BleedOut(client)
		end
	end)
end

local function TraceReviveBody(client)
	local start = client:GetShootPos()
	return util.TraceLine({
		start = start,
		endpos = start + client:GetAimVector() * reviveRange,
		filter = client
	}).Entity
end

local function ClearNPCTargets(client)
	for _, npc in ents.Iterator() do
		if (not IsValid(npc) or not npc:IsNPC()) then continue end

		local wasEnemy = npc:GetEnemy() == client
		local wasTarget = npc:GetTarget() == client
		npc:ClearEnemyMemory(client)
		if (wasEnemy) then npc:SetEnemy(NULL) end
		if (wasTarget) then npc:ClearGoal() end
		if (wasEnemy or wasTarget) then npc:ClearSchedule() end
	end
end

function PLUGIN:IsDowned(client)
	return IsValid(client) and client.ixCampaignDowned ~= nil
end

local function HasReviveProtection(client)
	return IsValid(client) and (client.ixReviveProtectedUntil or 0) > CurTime()
end

function PLUGIN:GetBleedoutTimeLeft(state)
	if (not state.deadline) then return 0 end
	return state.deadline - (state.bleedoutPausedAt or CurTime())
end

function PLUGIN:GetReviveAttempt(state)
	return state.blessingUntil or state.medicalTreatment or state.hevSelfRevivePending or (state.revivers and next(state.revivers))
end

function PLUGIN:UpdateBleedoutPause(client, state)
	if (not IsValid(client) or client.ixCampaignDowned ~= state or not state.deadline) then return end

	local now = CurTime()
	if (self:GetReviveAttempt(state)) then
		if (state.bleedoutPausedAt or now >= state.deadline) then return end
		state.bleedoutPausedAt = now
		timer.Remove(BleedoutTimer(client))
		client:SetLocalVar("downedPausedAt", now)
		if (IsValid(state.body)) then state.body:SetNetVar("ixBeingRevived", true) end
	elseif (state.bleedoutPausedAt) then
		local remaining = self:GetBleedoutTimeLeft(state)
		state.deadline = now + remaining
		state.bleedoutPausedAt = nil
		client:SetLocalVar("downedUntil", state.deadline)
		client:SetLocalVar("downedPausedAt", nil)
		if (IsValid(state.body)) then state.body:SetNetVar("ixBeingRevived", nil) end
		StartBleedoutTimer(self, client, state, remaining)
		hook.Run("OnPlayerBleedoutResumed", client, state)
	end
end

function PLUGIN:StopReviveAction(client)
	local action = client.ixCampaignReviveAction
	if (not action) then return end
	client.ixCampaignReviveAction = nil
	if (IsValid(client)) then client:SetAction() end
	if (action.state) then
		action.state.revivers[client] = nil
		self:UpdateBleedoutPause(action.target, action.state)
	end
end

local function StopBlessing(client, state)
	if (not state.blessingUntil) then return end
	state.blessingUntil = nil
	client:SetLocalVar("reviveBlessingUntil", nil)
	if (IsValid(state.body)) then state.body:StopSound(channelSound) end
end

function PLUGIN:StartDivineRevive(target)
	local state = IsValid(target) and target.ixCampaignDowned
	if (not ix.config.Get("reviveEnabled", true) or not state or not target:Alive()
		or not IsValid(state.body) or target:GetCharacter() ~= state.character or self:GetBleedoutTimeLeft(state) <= 0) then
		return "That player is not downed."
	end
	if (self:GetReviveAttempt(state)) then return "That player is already being revived." end

	state.blessingUntil = CurTime() + blessingDuration
	self:UpdateBleedoutPause(target, state)
	target:SetLocalVar("reviveBlessingUntil", state.blessingUntil)
	state.body:EmitSound(channelSound)

	timer.Simple(blessingDuration, function()
		if (not IsValid(target) or target.ixCampaignDowned ~= state or not state.blessingUntil) then return end
		if (self:Revive(target)) then
			target:EmitSound(rebirthSound)
		else
			StopBlessing(target, state)
			self:UpdateBleedoutPause(target, state)
		end
	end)

	return "Reviving " .. target:Name() .. "..."
end

function PLUGIN:ClearDowned(client)
	local state = client.ixCampaignDowned
	if (not state) then return end

	client.ixCampaignDowned = nil
	timer.Remove(BleedoutTimer(client))
	StopBlessing(client, state)
	client:SetLocalVar("downedUntil", 0)
	client:SetLocalVar("downedPausedAt", nil)
	for helper in pairs(state.revivers or {}) do
		self:StopReviveAction(helper)
	end
	if (state.addedNoTarget) then
		client:SetNoTarget(false)
	end
	if (state.hevMedicalSuit) then
		client:SetLocalVar("hevMedicalStatus", nil)
	end
	if (IsValid(state.body)) then
		state.body:SetNetVar("ixDownedBody", false)
		state.body:SetNetVar("ixBeingRevived", nil)
		if (state.addedBodyNoTarget) then state.body:RemoveFlags(FL_NOTARGET) end
	end
end

local function RestoreRevivedWeapon(client, state)
	if (not IsValid(client) or client.ixReviveWeaponState ~= state) then return end
	client.ixReviveWeaponState = nil
	if (not client:Alive() or client:GetCharacter() ~= state.character or client.ixCampaignDowned
		or IsValid(client.ixRagdoll)) then return end

	local weapon = state.weaponClass and client:GetWeapon(state.weaponClass)
	if (not IsValid(weapon)) then weapon = client:GetWeapon("ix_hands") end
	if (not IsValid(weapon)) then weapon = client:GetWeapon("ix_vorthands") end
	if (not IsValid(weapon)) then weapon = client:GetWeapons()[1] end
	if (IsValid(weapon) and not weapon.IsSuit) then
		-- A restored SWEP needs a normal deploy after the first-person camera is released.
		client:SetActiveWeapon(NULL)
		client:SelectWeapon(weapon:GetClass())
		client:DrawViewModel(true)
	end
end

function PLUGIN:Revive(client, healthFraction)
	local state = IsValid(client) and client.ixCampaignDowned
	if (not state or self:GetBleedoutTimeLeft(state) <= 0 or not client:Alive()
		or client:GetCharacter() ~= state.character) then
		return false
	end

	local wasDivine = state.blessingUntil ~= nil
	client.ixReviveProtectedUntil = CurTime() + reviveProtectionTime
	self:ClearDowned(client)
	client:SetHealth(math.max(1, math.ceil(client:GetMaxHealth() * (healthFraction or reviveHealthFraction))))
	client:SetRagdolled(false)
	local weapon = client:GetActiveWeapon()
	if (not state.weaponClass and IsValid(weapon) and not weapon.IsSuit) then
		state.weaponClass = weapon:GetClass()
	end
	client:SetActiveWeapon(NULL)
	client.ixReviveWeaponState = state
	local function RestoreWeapon() RestoreRevivedWeapon(client, state) end
	if (wasDivine or not hook.Run("PlayReviveGetUp", client, state, RestoreWeapon)) then
		RestoreWeapon()
	end
	self:ClearBleeding(client)
	hook.Run("OnPlayerRevived", client, state, wasDivine)
	return true
end

function PLUGIN:BleedOut(client)
	local state = IsValid(client) and client.ixCampaignDowned
	if (not state) then return end

	self:ClearDowned(client)
	if (not client:Alive()) then return end

	-- Use the regular death pipeline so the body becomes a corpse and the killing hit keeps its attribution.
	client.ixCampaignBleedingOut = true
	client:SetHealth(1)
	local damage = DamageInfo()
	local attacker = IsValid(state.attacker) and state.attacker or game.GetWorld()
	damage:SetAttacker(attacker)
	damage:SetInflictor(IsValid(state.inflictor) and state.inflictor or attacker)
	damage:SetDamage(2 + client:Armor() * 2)
	client:TakeDamageInfo(damage)
	if (client:Alive()) then client:Kill() end
	client.ixCampaignBleedingOut = nil
end

net.Receive("ixReviveGiveUp", function(length, client)
	if (length ~= 65 or not ix.config.Get("reviveEnabled", true)) then return end
	local state = client.ixCampaignDowned
	local deadline = net.ReadDouble()
	local now = CurTime()
	if (not state or state.deadline ~= deadline or PLUGIN:GetBleedoutTimeLeft(state) <= 0 or not client:Alive()
		or client:GetCharacter() ~= state.character) then return end

	if (not net.ReadBool()) then
		state.giveUpStarted = now
		return
	end
	if (not state.giveUpStarted) then return end

	-- Wait out any difference in transit time between the start and completion messages.
	local delay = state.giveUpStarted + PLUGIN.giveUpHoldTime - now
	state.giveUpStarted = nil
	if (delay <= 0) then
		PLUGIN:BleedOut(client)
	else
		timer.Simple(delay, function()
			if (IsValid(client) and client.ixCampaignDowned == state and client:GetCharacter() == state.character) then
				PLUGIN:BleedOut(client)
			end
		end)
	end
end)

function PLUGIN:CreateDownedBody(client, state)
	client:SetRagdolled(true, nil, math.huge)
	local body = client.ixRagdoll
	if (not IsValid(body)) then return end

	state.body = body
	state.addedBodyNoTarget = not body:IsFlagSet(FL_NOTARGET)
	if (state.addedBodyNoTarget) then body:AddFlags(FL_NOTARGET) end
	body:SetNetVar("ixDownedBody", true)
	if (state.bleedoutPausedAt) then body:SetNetVar("ixBeingRevived", true) end
	body:CallOnRemove("ixCampaignDowned", function()
		timer.Simple(0, function()
			if (IsValid(client) and client:Alive() and client.ixCampaignDowned == state) then
				self:CreateDownedBody(client, state)
			end
		end)
	end)
end

function PLUGIN:BeginDowned(client, state)
	if (not IsValid(client) or client.ixCampaignDowned ~= state) then return end
	if (not client:Alive() or client:GetCharacter() ~= state.character) then
		self:ClearDowned(client)
		return
	end

	state.addedNoTarget = not client:IsFlagSet(FL_NOTARGET)
	if (state.addedNoTarget) then client:SetNoTarget(true) end
	ClearNPCTargets(client)

	self:StopReviveAction(client)
	client:SetAction(false)
	local playerID = client:SteamID()
	timer.Remove("ixToggleRaise" .. playerID)
	timer.Remove("ixCharacterInteraction" .. playerID)
	if (client.ixOpenStorage) then
		ix.storage.RemoveReceiver(client, client.ixOpenStorage)
	end

	if (client:InVehicle()) then client:ExitVehicle() end
	client:Extinguish()
	hook.Run("PrePlayerDowned", client, state)
	local weapon = client:GetActiveWeapon()
	if (not IsValid(weapon)) then
		local animation = client:GetNW2Entity("bm_fp_animation")
		weapon = IsValid(animation) and animation.MyWeapon
	end
	if (IsValid(weapon) and not weapon.IsSuit) then
		state.weaponClass = weapon:GetClass()
	elseif (client.ixReviveWeaponState) then
		state.weaponClass = client.ixReviveWeaponState.weaponClass
	end
	client.ixReviveWeaponState = nil
	self:CreateDownedBody(client, state)
	client:SetHealth(0)

	local duration = math.max(1, ix.config.Get("reviveTime", 180))
	state.deadline = CurTime() + duration
	client:SetLocalVar("downedUntil", state.deadline)
	StartBleedoutTimer(self, client, state, duration)
	hook.Run("OnPlayerDowned", client, state)
end

function PLUGIN:QueueDowned(client, attacker, inflictor)
	local state = {character = client:GetCharacter(), attacker = attacker, inflictor = inflictor}
	client.ixCampaignDowned = state
	self:ClearBleeding(client)
	timer.Simple(0, function() self:BeginDowned(client, state) end)
end

function PLUGIN:HandlePlayerArmorReduction(client, damage)
	if (HasReviveProtection(client)) then
		damage:SetDamage(0)
		return true
	end

	local health = client:Health()
	local character = client:GetCharacter()
	if (not ix.config.Get("reviveEnabled", true) or not character or not client:Alive()
		or client.ixCampaignBleedingOut or client.ixCampaignDowned
		or IsValid(client.ixScanner) or damage:GetDamage() <= 0) then return end

	local accumulated = client:GetInternalVariable("m_flDamageAccumulator") or 0
	if (damage:GetDamage() + accumulated < health) then return end

	-- Run the inherited armor rules once before a potentially lethal hit is allowed to down the player.
	GAMEMODE:HandlePlayerArmorReduction(client, damage)
	if (damage:GetDamage() + accumulated >= health) then
		self:QueueDowned(client, damage:GetAttacker(), damage:GetInflictor())
		-- Keep the engine's life state intact, then enter the zero-HP downed state outside the damage callback.
		damage:SetDamage(math.max(0, health - 1))
	end
	return true
end

function PLUGIN:EntityTakeDamage(entity)
	if (self:IsDowned(entity) or self:IsDowned(entity.ixPlayer)
		or HasReviveProtection(entity) or HasReviveProtection(entity.ixPlayer)) then
		return true
	end
	if (entity:IsPlayer() and ix.config.Get("reviveEnabled", true)) then
		entity.ixCampaignHealthBeforeDamage = entity:Health()
	end
end

function PLUGIN:PlayerDeath(client)
	client.ixReviveWeaponState = nil
	self:StopReviveAction(client)
	self:ClearDowned(client)
	self:ClearBleeding(client)
end

function PLUGIN:PlayerSpawn(client)
	client.ixReviveProtectedUntil = nil
	client.ixReviveWeaponState = nil
	self:StopReviveAction(client)
	self:ClearDowned(client)
	self:ClearBleeding(client)
end

function PLUGIN:PlayerDisconnected(client)
	self:StopReviveAction(client)
	self:ClearBleeding(client)
	self:BleedOut(client)
end

local function CanReviveOther(client)
	return IsValid(client) and client:Alive() and client:GetCharacter() and not client.ixCampaignDowned and not client:IsRestricted()
		and not IsValid(client.ixRagdoll) and not IsValid(client.ixScanner) and not client:InVehicle()
end

function PLUGIN:GetReviveTarget(client, body)
	if (not CanReviveOther(client) or not IsValid(body)) then return end
	local target = body.ixPlayer
	local state = IsValid(target) and target.ixCampaignDowned
	if (state and state.body == body and target:Alive() and target:GetCharacter() == state.character
		and self:GetBleedoutTimeLeft(state) > 0) then
		return target, state
	end
end

function PLUGIN:PlayerUse(client, entity)
	if (self:IsDowned(client)) then return false end
	if (self:IsDowned(entity.ixPlayer)) then return false end
end

function PLUGIN:StartCommand(client, command)
	if (self:IsDowned(client)) then
		self:StopReviveAction(client)
		command:ClearButtons()
		command:ClearMovement()
		command:SetImpulse(0)
		return
	end

	if (not command:KeyDown(IN_USE) or not CanReviveOther(client)) then
		self:StopReviveAction(client)
		return
	end
	local weapon = client:GetActiveWeapon()
	if (IsValid(weapon) and weapon.MedicalTreatment) then
		self:StopReviveAction(client)
		return
	end

	local action = client.ixCampaignReviveAction
	if (action and not action.state) then
		self:StopReviveAction(client)
		action = nil
	end
	local body = action and action.state.body or TraceReviveBody(client)
	local victim, state = self:GetReviveTarget(client, body)
	if (not state or (action and action.state ~= state)) then
		self:StopReviveAction(client)
		return
	end

	command:RemoveKey(IN_USE)
	local reach = client:GetShootPos()
	local attempt = self:GetReviveAttempt(state)
	if ((attempt and attempt ~= client) or reach:DistToSqr(body:NearestPoint(reach)) > reviveRange ^ 2) then
		self:StopReviveAction(client)
		return
	end

	local now = CurTime()
	if (not action) then
		client.ixCampaignReviveAction = {target = victim, state = state, finish = now + reviveHoldTime}
		state.revivers = state.revivers or {}
		state.revivers[client] = true
		self:UpdateBleedoutPause(victim, state)
		client:SetAction("Reviving...", reviveHoldTime)
	elseif (now >= action.finish) then
		self:Revive(victim)
	end
end

function PLUGIN:CanPlayerRunCommand(client, command)
	-- Helix checks admin access and resolves the target after this hook.
	if (self:IsDowned(client) and command.uniqueID ~= "revive") then return false end
end

local function BlockWhileDowned(self, client)
	if (self:IsDowned(client)) then return false end
end

PLUGIN.AllowPlayerPickup = BlockWhileDowned
PLUGIN.CanPlayerContinueStaredAction = BlockWhileDowned
PLUGIN.CanPlayerEnterVehicle = BlockWhileDowned
PLUGIN.CanPlayerInteractEntity = BlockWhileDowned
PLUGIN.CanPlayerInteractItem = BlockWhileDowned
PLUGIN.CanPlayerSuicide = BlockWhileDowned
PLUGIN.CanPlayerUseBusiness = BlockWhileDowned
PLUGIN.CanPlayerUseCharacter = BlockWhileDowned
PLUGIN.CanProperty = BlockWhileDowned
PLUGIN.PhysgunPickup = BlockWhileDowned
PLUGIN.PlayerCanPickupItem = BlockWhileDowned
PLUGIN.PlayerCanPickupWeapon = BlockWhileDowned
PLUGIN.PlayerGiveSWEP = BlockWhileDowned
PLUGIN.PlayerNoClip = BlockWhileDowned
PLUGIN.PlayerShouldTaunt = BlockWhileDowned
PLUGIN.PlayerSpawnEffect = BlockWhileDowned
PLUGIN.PlayerSpawnNPC = BlockWhileDowned
PLUGIN.PlayerSpawnObject = BlockWhileDowned
PLUGIN.PlayerSpawnProp = BlockWhileDowned
PLUGIN.PlayerSpawnRagdoll = BlockWhileDowned
PLUGIN.PlayerSpawnSENT = BlockWhileDowned
PLUGIN.PlayerSpawnSWEP = BlockWhileDowned
PLUGIN.PlayerSpawnVehicle = BlockWhileDowned
PLUGIN.PlayerSpray = BlockWhileDowned
PLUGIN.PlayerSwitchFlashlight = BlockWhileDowned
PLUGIN.ShouldPlayerDrowned = BlockWhileDowned
