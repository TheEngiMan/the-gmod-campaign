local PLUGIN = PLUGIN

PLUGIN.name = "Global Music Player"
PLUGIN.description = "Lets staff play synchronized music for everyone on the server."
PLUGIN.musicRoot = "sound/music/"
PLUGIN.actions = {play = 0, pause = 1, seek = 2, mode = 3, stop = 4, durations = 5, skip = 6}
PLUGIN.musicModes = {single = 0, loopTrack = 1, folder = 2, loopFolder = 3}

function PLUGIN:GetMusicMode(state)
	return state.mode or (state.loop and self.musicModes.loopTrack or self.musicModes.single)
end

function PLUGIN:IsMusicFolderMode(mode)
	return mode == self.musicModes.folder or mode == self.musicModes.loopFolder
end

function PLUGIN:GetMusicFolder(track)
	return track:match("^(.*/)") or ""
end

function PLUGIN:GetMusicPosition(state)
	local position = state.position
	if (not state.paused) then
		position = position + math.max(CurTime() - state.started, 0)
	end

	return self:GetMusicMode(state) == self.musicModes.loopTrack and position % state.duration or math.min(position, state.duration)
end

ix.command.Add("GlobalMusic", {
	description = "Open the global music player.",
	adminOnly = true,
	OnRun = function(self, client)
		if (SERVER) then
			return PLUGIN:OpenMusicPlayer(client)
		end
	end
})

ix.util.Include("sv_music.lua")
ix.util.Include("cl_music.lua")
ix.util.Include("cl_menu.lua")
