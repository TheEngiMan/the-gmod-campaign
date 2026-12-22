local PLUGIN = PLUGIN
local stateMessage = "ixGlobalMusicState"
local libraryMessage = "ixGlobalMusicLibrary"
local controlMessage = "ixGlobalMusicControl"
local modes = PLUGIN.musicModes

PLUGIN.musicState = PLUGIN.musicState or {id = 0, mode = modes.single}
PLUGIN.musicDurations = PLUGIN.musicDurations or {}

local function SetAmbientBlocked(blocked)
	if (PLUGIN.ambientBlocked == blocked) then return end
	PLUGIN.ambientBlocked = blocked

	local client = LocalPlayer()
	if (blocked and IsValid(client) and client.AmbientMusicStop) then
		client:AmbientMusicStop(true)
	end
end

local function StopChannel()
	if (IsValid(PLUGIN.musicChannel)) then
		PLUGIN.musicChannel:Stop()
	end
	PLUGIN.musicChannel = nil
end

local function ApplyPlayback(channel, state, opening)
	local position = math.min(PLUGIN:GetMusicPosition(state), channel:GetLength())
	channel:EnableLooping(PLUGIN:GetMusicMode(state) == modes.loopTrack)
	if (state.paused) then
		channel:Pause()
	end
	if (not opening or position > 0) then
		channel:SetTime(position)
	end
	if (not state.paused) then
		channel:Play()
	end
end

local function LoadChannel(state)
	local request = {}
	PLUGIN.channelRequest = request
	SetAmbientBlocked(true)

	sound.PlayFile(PLUGIN.musicRoot .. state.track, "noplay noblock", function(channel, _, errorName)
		local current = PLUGIN.musicState
		if (PLUGIN.channelRequest ~= request) then
			if (IsValid(channel)) then channel:Stop() end
			return
		end

		PLUGIN.channelRequest = nil
		if (not IsValid(channel)) then
			PLUGIN.musicError = "This client couldn't load the track."
			SetAmbientBlocked(false)
			MsgN("[Global Music] ", current.track, " could not be loaded (", errorName or "unknown error", ").")
			return
		end

		if (PLUGIN:GetMusicMode(current) ~= modes.loopTrack and not current.paused and PLUGIN:GetMusicPosition(current) >= current.duration) then
			channel:Stop()
			SetAmbientBlocked(false)
			return
		end

		PLUGIN.musicChannel = channel
		hook.Run("MuteDeathBackgroundChannel", channel)
		ApplyPlayback(channel, current, true)
	end)
end

function PLUGIN:CanPlayAmbientMusic()
	if (self.ambientBlocked) then return false end
end

function PLUGIN:InitPostEntity()
	net.Start(stateMessage)
	net.SendToServer()
end

net.Receive(stateMessage, function()
	if (ix.plugin.unloaded[PLUGIN.uniqueID]) then return end

	local state = {id = net.ReadUInt(32), mode = net.ReadUInt(2)}
	if (net.ReadBool()) then
		state.track = net.ReadString()
		state.duration = net.ReadDouble()
		state.position = net.ReadDouble()
		state.started = net.ReadDouble()
		state.paused = net.ReadBool()
	end

	local previous = PLUGIN.musicState
	PLUGIN.musicState = state
	if (state.id ~= previous.id or state.track ~= previous.track) then
		PLUGIN.playRequest = nil
		PLUGIN.channelRequest = nil
		PLUGIN.musicError = nil
		StopChannel()
		if (state.track) then
			LoadChannel(state)
		else
			SetAmbientBlocked(false)
		end
	elseif (IsValid(PLUGIN.musicChannel) and
		(state.position ~= previous.position or state.started ~= previous.started or
		state.paused ~= previous.paused or
		(PLUGIN:GetMusicMode(state) == modes.loopTrack) ~= (PLUGIN:GetMusicMode(previous) == modes.loopTrack))) then
		ApplyPlayback(PLUGIN.musicChannel, state)
	end
end)

net.Receive(libraryMessage, function()
	if (ix.plugin.unloaded[PLUGIN.uniqueID]) then return end

	local first = net.ReadBool()
	local last = net.ReadBool()
	local count = net.ReadUInt(7)
	if (first) then
		PLUGIN.musicLibrary = {}
		PLUGIN.musicDurations = {}
		PLUGIN.playRequest = nil
	end
	local library = PLUGIN.musicLibrary
	for i = 1, count do
		library[#library + 1] = net.ReadString()
	end
	if (last) then PLUGIN:ShowMusicPlayer() end
end)

local function StartControl(action, id)
	net.Start(controlMessage)
		net.WriteUInt(action, 3)
		net.WriteUInt(id, 32)
end

function PLUGIN:SendMusicControl(action, value)
	if (action == self.actions.stop or action == self.actions.skip) then
		self.playRequest = nil
	end
	StartControl(action, self.musicState.id)
	if (action == self.actions.seek) then
		net.WriteDouble(value)
	elseif (action == self.actions.mode) then
		net.WriteUInt(value, 2)
	end
	net.SendToServer()
end

local function ReadDuration(track, callback)
	local durations = PLUGIN.musicDurations
	if (durations[track]) then
		callback(durations[track])
		return
	end

	-- BASS can read exact durations on the admin's client, including OGG tracks.
	sound.PlayFile(PLUGIN.musicRoot .. track, "noplay", function(channel, _, errorName)
		local duration
		if (IsValid(channel)) then
			duration = channel:GetLength()
			channel:Stop()
		end
		if (duration and duration > 0 and duration < math.huge) then durations[track] = duration end
		callback(durations[track], errorName)
	end)
end

local function SendFolderDurations(id, entries)
	for first = 1, math.max(1, #entries), 80 do
		local last = math.min(first + 79, #entries)
		StartControl(PLUGIN.actions.durations, id)
			net.WriteBool(first == 1)
			net.WriteUInt(last - first + 1, 7)
			for i = first, last do
				net.WriteString(entries[i].track)
				net.WriteDouble(entries[i].duration)
			end
		net.SendToServer()
	end
end

local function PrepareFolder(request, callback)
	local folder = PLUGIN:GetMusicFolder(request.track)
	local tracks = PLUGIN.musicLibrary
	local entries, index = {}, 1
	request.checkingFolder = true

	local function CheckTracks()
		if (PLUGIN.playRequest ~= request) then return end
		while (index <= #tracks) do
			local track = tracks[index]
			index = index + 1
			if (track ~= request.track and PLUGIN:GetMusicFolder(track) == folder) then
				local duration = PLUGIN.musicDurations[track]
				if (duration) then
					entries[#entries + 1] = {track = track, duration = duration}
				else
					ReadDuration(track, function(result)
						if (result) then entries[#entries + 1] = {track = track, duration = result} end
						timer.Simple(0, CheckTracks)
					end)
					return
				end
			end
		end
		SendFolderDurations(request.id, entries)
		callback()
	end

	CheckTracks()
end

function PLUGIN:RequestMusicMode(mode)
	local state = self.musicState
	local previous = self:GetMusicMode(state)
	self.playRequest = nil
	if (mode == previous) then return end
	if (state.track and self:IsMusicFolderMode(mode) and not self:IsMusicFolderMode(previous)) then
		local request = {track = state.track, id = state.id, mode = mode}
		self.playRequest = request
		PrepareFolder(request, function()
			self.playRequest = nil
			self:SendMusicControl(self.actions.mode, mode)
		end)
	else
		self:SendMusicControl(self.actions.mode, mode)
	end
end

function PLUGIN:RequestMusicTrack(track)
	local request = {track = track, id = self.musicState.id}
	self.playRequest = request

	ReadDuration(track, function(duration, errorName)
		if (self.playRequest ~= request) then return end

		if (not duration) then
			self.playRequest = nil
			LocalPlayer():Notify("Couldn't open " .. track .. " (" .. (errorName or "unknown duration") .. ").")
			return
		end

		local function PlayTrack()
			self.playRequest = nil
			StartControl(self.actions.play, request.id)
				net.WriteString(track)
				net.WriteDouble(duration)
			net.SendToServer()
		end

		if (self:IsMusicFolderMode(self:GetMusicMode(self.musicState))) then
			PrepareFolder(request, PlayTrack)
		else
			PlayTrack()
		end
	end)
end

function PLUGIN:OnUnload()
	self.playRequest = nil
	self.channelRequest = nil
	StopChannel()
	SetAmbientBlocked(false)
	self.musicState = {id = 0, mode = modes.single}
	if (IsValid(self.musicFrame)) then self.musicFrame:Remove() end
end
