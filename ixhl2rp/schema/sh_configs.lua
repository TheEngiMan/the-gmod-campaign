
ix.config.SetDefault("scoreboardRecognition", true)
ix.config.SetDefault("music", "music/hl2_song19.mp3")
ix.config.SetDefault("maxAttributes", 60)
Schema.itemPickupTime = 0

local speechColors = {
	chatColor = {old = Color(255, 255, 150), new = Color(230, 230, 225)},
	chatListenColor = {old = Color(175, 255, 150), new = Color(236, 244, 237)}
}

for key, colors in pairs(speechColors) do
	ix.config.SetDefault(key, colors.new)
end

local function UpdateLegacySpeechColors()
	for key, colors in pairs(speechColors) do
		local color = ix.config.Get(key)
		local old = colors.old

		if (color and color.r == old.r and color.g == old.g and color.b == old.b and color.a == old.a) then
			ix.config.ForceSet(key, colors.new)
		end
	end
end

hook.Add("InitializedConfig", "ixCampaignChatColors", UpdateLegacySpeechColors)
UpdateLegacySpeechColors()

ix.config.Add("rationInterval", 300, "How long a person needs to wait in seconds to get their next ration", nil, {
	data = {min = 0, max = 86400},
	category = "characters"
})
