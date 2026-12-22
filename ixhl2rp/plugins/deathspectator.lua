local PLUGIN = PLUGIN

PLUGIN.name = "Death Spectator"
PLUGIN.description = "Lets dead players free-fly until they choose to respawn."

local soundFolder = "sound/helix/death/"
local boomSound = soundFolder .. "boom.mp3"
local sequenceMessage = "ixDeathSpectatorSequence"
local respawnMessage = "ixDeathSpectatorRespawn"
local blackoutDuration = 3
local fadeDuration = 5

ix.lang.AddTable("english", {deathSpectatorRespawn = "Hold Enter to respawn"})

local function IsDeathSpectating(client)
	return not client:Alive() and client:GetLocalVar("deathSpectating", false)
end

local blockedButtons = bit.bor(IN_USE, IN_ATTACK, IN_ATTACK2, IN_RELOAD)

local function TryRespawn(client, id)
	local state = client.ixDeathSpectator
	if (not state or (id and id ~= state.id) or CurTime() < state.controlAt or
		IsDeathSpectating(client) ~= state.id or not client:GetCharacter()) then return end
	client:Spawn()
end

ix.command.Add("Respawn", {
	description = "Return to play after spectating your death.",
	OnRun = function(_, client)
		if (SERVER and IsValid(client)) then TryRespawn(client) end
	end
})

if (SERVER) then
	util.AddNetworkString(sequenceMessage)
	util.AddNetworkString(respawnMessage)
	resource.AddSingleFile(boomSound)

	local deathSounds = {}
	local deathSound
	for _, name in ipairs(file.Find(soundFolder .. "*", "GAME") or {}) do
		local lower = name:lower()
		if (lower:match("^death.*%.wav$")) then
			local path = soundFolder .. name
			deathSounds[#deathSounds + 1] = path
			if (lower == "death.wav") then deathSound = path end
			resource.AddSingleFile(path)
		end
	end

	local nextID = 0
	local function BeginSequence(client)
		nextID = nextID + 1
		local state = {id = nextID, controlAt = CurTime() + blackoutDuration}
		client.ixDeathSpectator = state
		local track = deathSound or (#deathSounds > 0 and deathSounds[math.random(#deathSounds)]) or ""
		net.Start(sequenceMessage)
			net.WriteUInt(state.id, 32)
			net.WriteString(track)
		net.Send(client)
		return state
	end

	local function EndSequence(client)
		if (not client.ixDeathSpectator) then return end
		client.ixDeathSpectator = nil
		if (client:GetLocalVar("deathSpectating", false)) then
			client:UnSpectate()
			client:SetLocalVar("deathSpectating", nil)
		end
		net.Start(sequenceMessage)
			net.WriteUInt(0, 32)
		net.Send(client)
	end

	net.Receive(respawnMessage, function(_, client)
		TryRespawn(client, net.ReadUInt(32))
	end)

	function PLUGIN:StartCommand(client, command)
		local state = client.ixDeathSpectator
		if (not state) then return end
		if (CurTime() < state.controlAt) then
			command:ClearButtons()
			command:ClearMovement()
			if (state.angles) then command:SetViewAngles(state.angles) end
		elseif (IsDeathSpectating(client)) then
			command:RemoveKey(blockedButtons)
		end
		command:SetImpulse(0)
	end

	local cameraMins = Vector(-8, -8, -8)
	local cameraMaxs = Vector(8, 8, 8)
	local headHeight = Vector(0, 0, 64)

	local function TraceCameraPosition(start, offset, filter)
		if (not util.IsInWorld(start)) then return end

		local trace = util.TraceHull({
			start = start,
			endpos = start + offset,
			mins = cameraMins,
			maxs = cameraMaxs,
			mask = MASK_SOLID,
			filter = filter
		})

		if (trace.StartSolid) then return end
		return util.IsInWorld(trace.HitPos) and trace.HitPos or start
	end

	local function GetSpectatorView(client, corpse, deathPosition, deathEye, yaw)
		local target = IsValid(corpse) and corpse:WorldSpaceCenter() or deathPosition + Vector(0, 0, 24)
		local offset = Vector(0, 0, 88) - Angle(0, yaw, 0):Forward() * 32
		local filter = {client, corpse}
		local origin = TraceCameraPosition(target + Vector(0, 0, 8), offset, filter)
			or TraceCameraPosition(deathEye, offset, filter)

		if (origin) then
			return origin, (target - origin):Angle()
		end

		local fallbackAngles = Angle(35, yaw, 0)
		local spawnEye = client.ixDeathSpectatorSpawnEye
		if (spawnEye) then
			origin = TraceCameraPosition(spawnEye, vector_origin, filter)
			if (origin) then return origin, fallbackAngles end
		end

		for _, spawn in ipairs(ents.FindByClass("info_player_*")) do
			origin = TraceCameraPosition(spawn:GetPos() + headHeight, vector_origin, filter)
			if (origin) then return origin, fallbackAngles end
		end
	end

	function PLUGIN:ShouldShowDeathScreen(client)
		if (client:GetCharacter()) then return false end
	end

	function PLUGIN:OnPlayerCorpseCreated(client, corpse)
		client.ixDeathSpectatorCorpse = corpse
	end

	function PLUGIN:DoPlayerDeath(client)
		if (client:GetCharacter()) then BeginSequence(client) end
	end

	function PLUGIN:PostPlayerDeath(client)
		local corpse = client.ixDeathSpectatorCorpse
		client.ixDeathSpectatorCorpse = nil

		local character = client:GetCharacter()
		if (not character) then return end
		corpse = IsValid(corpse) and corpse or client:GetRagdollEntity()

		local deathPosition, deathEye, yaw = client:GetPos(), client:EyePos(), client:EyeAngles().y
		local state = client.ixDeathSpectator
		-- A silent death can be part of removing the player's active character.
		timer.Simple(0, function()
			if (not IsValid(client) or client.ixDeathSpectator ~= state) then return end
			if (client:Alive() or client:GetCharacter() ~= character) then
				EndSequence(client)
				return
			end

			state = state or BeginSequence(client)
			local origin, angles = GetSpectatorView(client, corpse, deathPosition, deathEye, yaw)
			client:Spectate(OBS_MODE_ROAMING)
			client:SpectateEntity(NULL)
			client:SetViewEntity(NULL)
			if (origin) then
				client:SetCurrentViewOffset(vector_origin)
				client:SetPos(origin)
				client:SetEyeAngles(angles)
			end
			state.angles = angles or client:EyeAngles()
			client:SetLocalVelocity(vector_origin)
			client:SetDSP(1)
			client:SetAction(false)
			client:SetLocalVar("deathSpectating", state.id)
		end)
	end

	function PLUGIN:PlayerSilentDeath(client)
		if (not client:GetCharacter()) then return end

		client:SetNetVar("deathStartTime", CurTime())
	end

	function PLUGIN:PlayerDeathThink(client)
		if (client:GetCharacter()) then return false end
	end

	function PLUGIN:PlayerSpawn(client)
		client.ixDeathSpectatorSpawnEye = client:GetPos() + headHeight
		EndSequence(client)
	end

	local function BlockInteraction(_, client)
		if (IsDeathSpectating(client)) then return false end
	end

	PLUGIN.PlayerUse = BlockInteraction
	PLUGIN.CanPlayerInteractEntity = BlockInteraction
	PLUGIN.CanPlayerInteractItem = BlockInteraction
	PLUGIN.CanPlayerUseBusiness = BlockInteraction
else
	local respawnHold = 2
	local sequence
	local deathColor = {
		["$pp_colour_addr"] = 0,
		["$pp_colour_addg"] = 0,
		["$pp_colour_addb"] = 0,
		["$pp_colour_brightness"] = 0,
		["$pp_colour_contrast"] = 1,
		["$pp_colour_colour"] = 0,
		["$pp_colour_mulr"] = 0,
		["$pp_colour_mulg"] = 0,
		["$pp_colour_mulb"] = 0
	}

	function PLUGIN:MuteDeathBackgroundChannel(channel)
		local channels = sequence and sequence.mutedChannels
		if (not channels or not IsValid(channel)) then return end
		local volume = channel:GetVolume()
		if (volume == 0) then return end
		channels[channel] = volume
		channel:SetVolume(0)
	end

	local function RestoreBackgroundAudio(current)
		if (not current.mutedChannels) then return end
		RunConsoleCommand("soundfade", "0", "0", "0", "0")
		for channel, volume in pairs(current.mutedChannels) do
			if (IsValid(channel)) then channel:SetVolume(volume) end
		end
		current.mutedChannels = nil
	end

	local function EndSequence()
		if (not sequence) then return end
		RestoreBackgroundAudio(sequence)
		if (IsValid(sequence.boom)) then sequence.boom:Stop() end
		if (IsValid(sequence.deathSound)) then sequence.deathSound:Stop() end
		sequence = nil
	end

	local function LoadSequenceSound(current, path, key)
		sound.PlayFile(path, "noplay", function(channel, _, failure)
			if (not IsValid(channel)) then
				if (sequence == current) then
					MsgN("[Death Spectator] Could not load ", path, " (", failure or "unknown error", ").")
				end
				return
			end

			if (sequence ~= current or (key == "boom" and current.revealAt)) then
				channel:Stop()
				return
			end

			current[key] = channel
			if (key == "boom") then current.boomVolume = channel:GetVolume() end
			if (key == "boom" or current.revealAt) then
				channel:Play()
			end
		end)
	end

	net.Receive(sequenceMessage, function()
		if (ix.plugin.unloaded[PLUGIN.uniqueID]) then return end
		local id = net.ReadUInt(32)
		EndSequence()
		if (id == 0) then return end

		local deathSound = net.ReadString()
		local client = LocalPlayer()
		if (not IsValid(client)) then return end

		local current = {id = id, startedAt = RealTime(), mutedChannels = {}}
		sequence = current
		-- The Source mixer and BASS streams have separate volume controls.
		RunConsoleCommand("soundfade", "100", "10", "0", "0")
		if (client.AmbientMusicStop) then client:AmbientMusicStop(true) end
		for _, channel in pairs(client.radioStations or {}) do
			PLUGIN:MuteDeathBackgroundChannel(channel)
		end
		local globalMusic = ix.plugin.Get("globalmusic")
		if (globalMusic) then PLUGIN:MuteDeathBackgroundChannel(globalMusic.musicChannel) end

		LoadSequenceSound(current, boomSound, "boom")
		if (deathSound ~= "") then LoadSequenceSound(current, deathSound, "deathSound") end
	end)

	function PLUGIN:Think()
		local current = sequence
		if (not current) then return end
		local client = LocalPlayer()
		local now = RealTime()
		if (not IsValid(client) or not client:GetCharacter()) then
			EndSequence()
			return
		end
		if (IsDeathSpectating(client) ~= current.id) then
			-- The sequence can arrive before the replicated observer state.
			if (current.revealAt or now - current.startedAt >= 5) then EndSequence() end
			return
		end
		if (not current.revealAt) then
			if (now - current.startedAt < blackoutDuration) then return end
			current.revealAt = now
			if (IsValid(current.deathSound)) then current.deathSound:Play() end
			RunConsoleCommand("soundfade", "100", "0", "0", tostring(fadeDuration))
		end
		local fade = math.Clamp((now - current.revealAt) / fadeDuration, 0, 1)
		if (IsValid(current.boom)) then
			if (fade == 1) then
				current.boom:Stop()
				current.boom = nil
			else
				current.boom:SetVolume(current.boomVolume * (1 - fade))
			end
		end
		if (fade == 1) then RestoreBackgroundAudio(current) end
		if (not current.respawnSent and ix.util.UpdateEnterHold(current, now, respawnHold, IsValid(vgui.GetKeyboardFocus()))) then
			current.respawnSent = true
			net.Start(respawnMessage)
				net.WriteUInt(current.id, 32)
			net.SendToServer()
		end
	end

	function PLUGIN:PostDrawCampaignScreenEffects()
		if (ix.plugin.unloaded[self.uniqueID]) then return end
		local client = LocalPlayer()
		if (IsValid(client) and IsDeathSpectating(client)) then DrawColorModify(deathColor) end
	end

	function PLUGIN:DrawOverlay()
		if (not sequence) then return end
		local now = RealTime()
		local reveal = sequence.revealAt and math.Clamp((now - sequence.revealAt) / fadeDuration, 0, 1) or 0
		if (reveal < 1) then
			surface.SetDrawColor(0, 0, 0, 255 * (1 - reveal))
			surface.DrawRect(0, 0, ScrW(), ScrH())
		end
		if (not sequence.revealAt or gui.IsGameUIVisible() or gui.IsConsoleVisible()) then return end

		local size = math.max(42, ScreenScale(23))
		local x, y = ScrW() / 2, ScrH() * 0.81
		local progress = sequence.holdStarted and (now - sequence.holdStarted) / respawnHold
		ix.util.DrawActionRing(x - size / 2, y, size, progress)
		ix.util.DrawDeathPrompt(L("deathSpectatorRespawn"), x, y + size + 8)
	end

	function PLUGIN:CanPlayAmbientMusic(client)
		if (sequence or IsDeathSpectating(client)) then return false end
	end

	function PLUGIN:StartCommand(client, command)
		if (sequence and not sequence.revealAt) then
			command:ClearButtons()
			command:ClearMovement()
		elseif (IsDeathSpectating(client)) then
			command:RemoveKey(blockedButtons)
		else
			return
		end
		command:SetImpulse(0)
	end

	function PLUGIN:CalcView(client, _, angles, fov, znear, zfar)
		if (not IsDeathSpectating(client)) then return end

		-- Helix normally follows the ragdoll's eyes while dead.
		return {
			origin = client:EyePos(),
			angles = angles,
			fov = fov,
			znear = znear,
			zfar = zfar,
			drawviewer = false
		}
	end

	function PLUGIN:OnUnload()
		EndSequence()
	end
end
