Schema.hideSingleChatTab = true
Schema.chatboxBackgroundColor = Color(27, 29, 31, 205)
Schema.chatboxAlignBottom = true
Schema.chatboxFont = "ixCampaignChat"
Schema.chatFontItalics = {
	ixCampaignChat = "ixCampaignChatItalics",
	ixCampaignChatItalics = "ixCampaignChatItalics",
	ixCampaignChatRadio = "ixCampaignChatRadioItalics"
}

function Schema:GetPlayerIcon(client)
	local folder = "willardnetworks/chat/"
	if (client:IsSuperAdmin()) then return folder .. "admin_chat_icon.png" end
	if (client:IsAdmin()) then return folder .. "star.png" end
	if (client:IsUserGroup("moderator") or client:IsUserGroup("operator")) then return folder .. "moderator.png" end
	if (client:IsUserGroup("vip") or client:IsUserGroup("donator") or client:IsUserGroup("donor")) then
		return folder .. "donator.png"
	end
	return folder .. "ooc_icon.png"
end

local speakerColors = {
	Color(139, 184, 198),
	Color(139, 191, 174),
	Color(157, 176, 204),
	Color(176, 191, 153),
	Color(190, 165, 198),
	Color(201, 174, 157)
}

local radioColors = {
	Color(110, 196, 219),
	Color(104, 221, 199),
	Color(139, 180, 222),
	Color(190, 209, 159),
	Color(147, 211, 177),
	Color(126, 190, 198)
}

local anonymousColor = Color(169, 177, 180)
local actionColor = Color(232, 226, 209)
-- Mark the name's position without assuming the word order of the translation.
local namePlaceholder = "\1"

local function GetSpeakerColor(name, palette)
	return palette[tonumber(util.CRC(name)) % #palette + 1]
end

function Schema:GetRadioChatColor(name, offset)
	local base = ix.config.Get("chatRadioColor", radioColors[2])
	local accent = name and GetSpeakerColor(name, radioColors) or base

	offset = offset or 0

	return Color(
		math.Clamp(Lerp(0.8, base.r, accent.r) + offset, 0, 255),
		math.Clamp(Lerp(0.8, base.g, accent.g) + offset, 0, 255),
		math.Clamp(Lerp(0.8, base.b, accent.b) + offset, 0, 255)
	)
end

local function AddSpeech(class, speaker, text, anonymous, info)
	local name = anonymous and L"someone" or hook.Run("GetCharacterName", speaker, class.uniqueID) or
		(IsValid(speaker) and speaker:Name() or "Console")
	local nameColor = anonymous and anonymousColor or GetSpeakerColor(name, speakerColors)
	local bodyColor = class:GetColor(speaker, text, info)
	local line = L2(class.uniqueID .. "Format", namePlaceholder, text) or string.format(class.format, namePlaceholder, text)
	local namePosition = line:find(namePlaceholder, 1, true)

	if (namePosition) then
		chat.AddText(bodyColor, line:sub(1, namePosition - 1), nameColor, name, bodyColor, line:sub(namePosition + 1))
	else
		chat.AddText(bodyColor, line)
	end
end

hook.Add("LoadFonts", "ixCampaignChatFonts", function()
	local scale = 1.3 * math.max(ScrH() / 1080, 0.8) * ix.option.Get("chatFontScale", 1)
	local font = {
		font = "Roboto",
		size = math.max(math.Round(19 * scale), 1),
		extended = true,
		weight = 400,
		antialias = true
	}

	surface.CreateFont("ixCampaignChat", font)
	font.italic = true
	surface.CreateFont("ixCampaignChatItalics", font)

	font.size = math.max(math.Round(22 * scale), 1)
	font.weight = 500
	font.italic = false
	surface.CreateFont("ixCampaignChatRadio", font)
	font.italic = true
	surface.CreateFont("ixCampaignChatRadioItalics", font)
end)

local function ApplyChatStyles()
	for _, chatType in ipairs({"ic", "w", "y"}) do
		local class = ix.chat.classes[chatType]

		if (class) then
			class.font = Schema.chatboxFont
			class.OnChatAdd = AddSpeech
		end
	end

	local action = ix.chat.classes.me

	if (action) then
		action.font = "ixCampaignChatItalics"
		action.GetColor = function()
			return actionColor
		end
	end
end

hook.Add("InitializedChatClasses", "ixCampaignChatSpeech", ApplyChatStyles)
ApplyChatStyles()
