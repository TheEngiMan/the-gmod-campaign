local PLUGIN = PLUGIN

PLUGIN.name = "Character Creation Cutscene"
PLUGIN.description = "Plays an intro for the creator before a new character's first spawn."
PLUGIN.introLoadTimeout = 12
PLUGIN.introVideoPath = "data_static/ixhl2rp/character_intro.webm"

ix.util.Include("sv_cutscenes.lua")
ix.util.Include("cl_cutscenes.lua")

ix.lang.AddTable("english", {
	characterIntroInProgress = "The new character is waiting for its intro to finish.",
	characterIntroSkip = "Hold enter to skip"
})

ix.config.Add("characterIntroEnabled", false, "Play a video before newly created characters spawn.", function(_, enabled)
	if (SERVER and not enabled) then
		PLUGIN:FinishPendingIntros()
	end
end, {category = "characters"})

ix.config.Add("characterIntroURL", "bundled", 'Use "bundled" for the included cutscene, or enter a direct HTTP(S) video URL.', nil, {
	category = "characters"
})

ix.config.Add("characterIntroMaxSeconds", 300, "Maximum video playback time before the character spawns.", nil, {
	category = "characters",
	data = {min = 1, max = 1800}
})
