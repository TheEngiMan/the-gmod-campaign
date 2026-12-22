local PLUGIN = PLUGIN
local stateMessage = "ixGlobalMusicState"
local libraryMessage = "ixGlobalMusicLibrary"
local controlMessage = "ixGlobalMusicControl"
local endTimer = "ixGlobalMusicEnd"
local extensions = {mp3 = true, ogg = true, wav = true}
local modes = PLUGIN.musicModes

util.AddNetworkString(stateMessage)
util.AddNetworkString(libraryMessage)
util.AddNetworkString(controlMessage)

PLUGIN.musicState = PLUGIN.musicState or {id = 0, mode = modes.single}

local function SendState(client)
	local state = PLUGIN.musicState

	net.Start(stateMessage)
		net.WriteUInt(state.id, 32)
		net.WriteUInt(PLUGIN:GetMusicMode(state), 2)
		net.WriteBool(state.track ~= nil)
		if (state.track) then
			net.WriteString(state.track)
			net.WriteDouble(state.duration)
			net.WriteDouble(state.position)
			net.WriteDouble(state.started)
			net.WriteBool(state.paused)
		end
	if (IsValid(client)) then
		net.Send(client)
	else
		net.Broadcast()
	end
end

local function StopMusic()
	local state = PLUGIN.musicState
	PLUGIN.musicState = {id = (state.id + 1) % 4294967296, mode = PLUGIN:GetMusicMode(state)}
	timer.Remove(endTimer)
	SendState()
end

local FinishTrack

local function UpdateEndTimer(state)
	if (PLUGIN:GetMusicMode(state) == modes.loopTrack or state.paused) then
		timer.Remove(endTimer)
		return
	end

	timer.Create(endTimer, math.max(state.duration - PLUGIN:GetMusicPosition(state), 0.01), 1, function()
		if (PLUGIN.musicState == state) then FinishTrack(state) end
	end)
end

local function StartTrack(state, track, duration, playlist, index)
	state = {
		id = (state.id + 1) % 4294967296,
		track = track,
		duration = duration,
		position = 0,
		started = CurTime(),
		paused = false,
		mode = PLUGIN:GetMusicMode(state),
		playlist = playlist,
		playlistIndex = index
	}
	PLUGIN.musicState = state
	UpdateEndTimer(state)
	SendState()
end

FinishTrack = function(state)
	local playlist = state.playlist
	local mode = PLUGIN:GetMusicMode(state)
	if (playlist and PLUGIN:IsMusicFolderMode(mode)) then
		local count = #playlist
		local remaining = mode == modes.loopFolder and count or count - state.playlistIndex
		for offset = 1, remaining do
			local index = (state.playlistIndex + offset - 1) % count + 1
			local entry = playlist[index]
			if (file.Exists(PLUGIN.musicRoot .. entry.track, "GAME")) then
				StartTrack(state, entry.track, entry.duration, playlist, index)
				return
			end
		end
	end
	StopMusic()
end

local function TrackComesBefore(a, b)
	local lowerA, lowerB = string.lower(a), string.lower(b)
	return lowerA == lowerB and a < b or lowerA < lowerB
end

local function BuildPlaylist(track, duration, durations)
	local playlist, index = {}, nil
	local folder = PLUGIN:GetMusicFolder(track)
	for _, path in ipairs(PLUGIN.musicTracks or {}) do
		if (path ~= track and durations[path] and PLUGIN:GetMusicFolder(path) == folder) then
			if (not index and TrackComesBefore(track, path)) then
				index = #playlist + 1
				playlist[index] = {track = track, duration = duration}
			end
			playlist[#playlist + 1] = {track = path, duration = durations[path]}
		end
	end
	if (not index) then
		index = #playlist + 1
		playlist[index] = {track = track, duration = duration}
	end
	return playlist, index
end

local function FindTracks(folder, tracks, paths)
	local files, folders = file.Find(PLUGIN.musicRoot .. folder .. "*", "GAME")

	for _, name in ipairs(files or {}) do
		local path = folder .. name
		local extension = string.lower(string.GetExtensionFromFilename(name) or "")

		if (extensions[extension] and not paths[path]) then
			paths[path] = true
			tracks[#tracks + 1] = path
		end
	end

	for _, name in ipairs(folders or {}) do
		FindTracks(folder .. name .. "/", tracks, paths)
	end
end

function PLUGIN:OpenMusicPlayer(client)
	if (ix.plugin.unloaded[self.uniqueID] or not IsValid(client)) then return end
	if ((client.ixGlobalMusicLibraryAt or 0) > RealTime()) then return end
	client.ixGlobalMusicLibraryAt = RealTime() + 1

	local tracks, paths = {}, {}
	FindTracks("", tracks, paths)
	table.sort(tracks, TrackComesBefore)
	self.musicPaths = paths
	self.musicTracks = tracks

	SendState(client)
	for first = 1, math.max(1, #tracks), 80 do
		local last = math.min(first + 79, #tracks)
		net.Start(libraryMessage)
			net.WriteBool(first == 1)
			net.WriteBool(last == #tracks)
			net.WriteUInt(last - first + 1, 7)
			for i = first, last do
				net.WriteString(tracks[i])
			end
		net.Send(client)
	end
end

net.Receive(stateMessage, function(_, client)
	if (ix.plugin.unloaded[PLUGIN.uniqueID] or (client.ixGlobalMusicSyncAt or 0) > RealTime()) then return end
	client.ixGlobalMusicSyncAt = RealTime() + 1
	SendState(client)
end)

net.Receive(controlMessage, function(_, client)
	if (ix.plugin.unloaded[PLUGIN.uniqueID]) then return end
	if (not ix.command.list.globalmusic:OnCheckAccess(client)) then return end

	local action = net.ReadUInt(3)
	local expectedID = net.ReadUInt(32)
	local actions = PLUGIN.actions
	local state = PLUGIN.musicState
	if (action ~= actions.durations) then
		if ((client.ixGlobalMusicControlAt or 0) > RealTime()) then return end
		client.ixGlobalMusicControlAt = RealTime() + 0.15
	end
	if (expectedID ~= state.id) then
		if (action == actions.durations) then return end
		SendState(client)
		if (action == actions.play) then
			client:Notify("The global track changed. Select Play or Skip again.")
		end
		return
	end

	if (action == actions.durations) then
		local first = net.ReadBool()
		local batch = client.ixGlobalMusicDurations
		if (first) then
			batch = {id = expectedID, entries = {}}
			client.ixGlobalMusicDurations = batch
		end
		if (not batch or batch.id ~= expectedID) then return end

		for i = 1, net.ReadUInt(7) do
			local track = net.ReadString()
			local duration = net.ReadDouble()
			if (PLUGIN.musicPaths and PLUGIN.musicPaths[track] and duration > 0 and duration < math.huge) then
				batch.entries[track] = duration
			end
		end
		return
	end

	local batch = client.ixGlobalMusicDurations
	client.ixGlobalMusicDurations = nil
	local durations = batch and batch.id == expectedID and batch.entries
	local mode = PLUGIN:GetMusicMode(state)
	if (action == actions.play) then
		local track = net.ReadString()
		local duration = net.ReadDouble()
		if (not PLUGIN.musicPaths or not PLUGIN.musicPaths[track] or not file.Exists(PLUGIN.musicRoot .. track, "GAME")) then
			client:Notify("That track is unavailable. Reopen /GlobalMusic to refresh the library.")
			return
		end
		if (not (duration > 0 and duration < math.huge)) then return end

		local playlist, index
		if (PLUGIN:IsMusicFolderMode(mode)) then
			if (not durations) then
				client:Notify("Folder playback was enabled. Select Play or Skip again.")
				SendState(client)
				return
			end
			playlist, index = BuildPlaylist(track, duration, durations)
		end
		StartTrack(state, track, duration, playlist, index)
		return
	elseif (action == actions.stop and state.track) then
		StopMusic()
		return
	elseif (action == actions.skip and state.track and PLUGIN:IsMusicFolderMode(mode)) then
		FinishTrack(state)
		return
	elseif (action == actions.mode) then
		local nextMode = net.ReadUInt(2)
		if (mode == nextMode) then return end
		if (state.track) then
			if (PLUGIN:IsMusicFolderMode(nextMode) and not state.playlist and not durations) then
				client:Notify("The playback mode changed. Choose the folder mode again.")
				SendState(client)
				return
			end
			if (mode == modes.loopTrack or nextMode == modes.loopTrack) then
				state.position = PLUGIN:GetMusicPosition(state)
				state.started = CurTime()
			end
			if (PLUGIN:IsMusicFolderMode(nextMode)) then
				if (not state.playlist) then
					state.playlist, state.playlistIndex = BuildPlaylist(state.track, state.duration, durations)
				end
			else
				state.playlist = nil
				state.playlistIndex = nil
			end
		end
		state.mode = nextMode
	elseif (action == actions.pause and state.track) then
		state.position = PLUGIN:GetMusicPosition(state)
		state.started = CurTime()
		state.paused = not state.paused
	elseif (action == actions.seek and state.track) then
		local position = net.ReadDouble()
		if (not (position >= 0 and position < math.huge)) then return end
		if (position >= state.duration and mode ~= modes.loopTrack) then
			FinishTrack(state)
			return
		end

		state.position = math.min(position, state.duration)
		state.started = CurTime()
	else
		return
	end

	if (state.track) then
		UpdateEndTimer(state)
	end
	SendState()
end)

function PLUGIN:OnUnload()
	StopMusic()
end
