
Schema.name = "The Campaign"
Schema.author = ""
Schema.description = "Supreme Operation"
Schema.hideCharacterMenuLogo = true
Schema.useNativeCrosshair = true
Schema.legacyItemIDs = {conscript_patch = false, conscript_patch_alt = false}

local chatIconFolder = "willardnetworks/chat/"
Schema.chatboxIcons = {
	ic = "message_icon",
	w = "whisper_icon",
	y = "yell_icon",
	looc = "ooc_icon",
	pm = "pm_icon",
	dispatch = "dispatch_icon",
	broadcast = "broadcast_icon",
	radio = "radio_icon",
	radio_eavesdrop = "radio_icon",
	radio_eavesdrop_yell = "radio_icon",
	request = "cp_radio_icon",
	request_eavesdrop = "cp_radio_icon",
	connect = "connected_icon",
	disconnect = "disconnected_icon",
	notice = "message_icon"
}
for class, name in pairs(Schema.chatboxIcons) do
	Schema.chatboxIcons[class] = chatIconFolder .. name .. ".png"
end

if (SERVER) then
	local chatIcons = {}
	for _, path in pairs(Schema.chatboxIcons) do
		chatIcons[path] = true
	end
	for _, name in ipairs({"star", "admin_chat_icon", "moderator", "donator", "ooc_icon", "cmb_shared_icon", "ca_radio_icon"}) do
		chatIcons[chatIconFolder .. name .. ".png"] = true
	end
	for path in pairs(chatIcons) do
		resource.AddSingleFile("materials/" .. path)
	end
	for _, name in ipairs({"hp", "armor", "stamina", "temperatureempty", "temperaturehalf", "temperaturefull", "cold"}) do
		resource.AddSingleFile("materials/willardnetworks/hud/" .. name .. ".png")
	end
	resource.AddSingleFile("materials/overlays/blood_vignette.png")
	resource.AddSingleFile("materials/willardnetworks/nlrbleedout/bleedout-icon.png")
	for _, name in ipairs({"health", "armor", "hunger", "thirst", "speakericon"}) do
		resource.AddFile("materials/mrp/hud/" .. name .. ".png")
	end
	resource.AddFile("materials/helix/hl2rp/world_globe.png")
	resource.AddFile("materials/icons/buffs/bleeding.png")
	resource.AddSingleFile("materials/icons/buffs/energized.png")
	resource.AddSingleFile("materials/icons/buffs/wounded.png")
	resource.AddSingleFile("materials/icons/buffs/spores.png")
	resource.AddSingleFile("materials/icons/player_factions/legacy/crew_gasmask.png")
	for _, fileName in ipairs({"slit_vignette.png", "hard_vignette.png", "vignette.png"}) do
		resource.AddSingleFile("materials/mats_jack_gmod_sprites/" .. fileName)
	end
	resource.AddSingleFile("materials/mats_aboot_gmod_sprites/weldingmask_vignette.png")
	resource.AddFile("materials/icons/buffs/wounded.png")
	resource.AddFile("materials/icons/inventory/cmb_poly.png")
	resource.AddFile("materials/icons/icon_inventory64.png")
	resource.AddFile("materials/overlays/zombie_vignette.png")
	resource.AddSingleFile("materials/effects/action_ring.png")
	for _, cue in ipairs({"draw", "on", "off"}) do
		resource.AddSingleFile("sound/bmbs/masks/" .. cue .. ".wav")
	end
	resource.AddFile("sound/helix/hl2rp/hover.mp3")
	resource.AddFile("sound/helix/hl2rp/click.wav")
	resource.AddFile("sound/helix/hl2rp/mod_hover.mp3")
	resource.AddFile("sound/helix/hl2rp/map_clicks/10684726-2.wav")
	resource.AddFile("sound/helix/hl2rp/map_clicks/95547666-2.wav")
	resource.AddFile("sound/helix/hl2rp/map_clicks/102229593-2.wav")
	resource.AddFile("sound/helix/hl2rp/map_clicks/130617529-2.wav")
	resource.AddFile("sound/helix/hl2rp/map_clicks/526292342-2.wav")
	resource.AddFile("sound/helix/hl2rp/map_clicks/732590407-2.wav")
	resource.AddFile("sound/helix/hl2rp/map_clicks/741489025-2.wav")
	resource.AddFile("sound/helix/hl2rp/map_clicks/964736366-2.wav")
	resource.AddFile("sound/helix/hl2rp/map_clicks/991547926-2.wav")
	resource.AddFile("sound/helix/hl2rp/map_clicks/1003669843-2.wav")
end

-- Include netstream
ix.util.Include("libs/thirdparty/sh_netstream2.lua")

ix.util.Include("sh_configs.lua")
ix.util.Include("sh_commands.lua")
ix.util.Include("libs/sh_equipment.lua")
ix.util.Include("libs/sh_biohazard.lua")
ix.util.Include("libs/cl_maskequipframes.lua")
ix.util.Include("libs/cl_maskunequipframes.lua")
ix.util.Include("libs/sv_equipmentqueue.lua")
ix.util.Include("libs/sv_modeloutfits.lua")
ix.util.Include("libs/sv_medical.lua")
ix.util.Include("libs/cl_vitals.lua")
ix.util.Include("libs/cl_campaignaction.lua")
ix.util.Include("libs/sh_itemstacks.lua")
ix.util.Include("libs/sh_inventoryshortcuts.lua")
ix.util.Include("libs/sv_inventoryshortcuts.lua")
ix.util.Include("libs/cl_inventoryshortcuts.lua")

ix.util.Include("cl_schema.lua")
ix.util.Include("cl_hooks.lua")
ix.util.Include("sh_hooks.lua")
ix.util.Include("sh_voices.lua")
ix.util.Include("sv_schema.lua")
ix.util.Include("sv_hooks.lua")

ix.util.Include("meta/sh_player.lua")
ix.util.Include("meta/sv_player.lua")
ix.util.Include("meta/sh_character.lua")

ix.flag.Add("v", "Access to light blackmarket goods.")
ix.flag.Add("V", "Access to heavy blackmarket goods.")

ix.anim.SetModelClass("models/eliteghostcp.mdl", "metrocop")
ix.anim.SetModelClass("models/eliteshockcp.mdl", "metrocop")
ix.anim.SetModelClass("models/leet_police2.mdl", "metrocop")
ix.anim.SetModelClass("models/sect_police2.mdl", "metrocop")
ix.anim.SetModelClass("models/policetrench.mdl", "metrocop")

function Schema:ZeroNumber(number, length)
	local amount = math.max(0, length - string.len(number))
	return string.rep("0", amount)..tostring(number)
end

function Schema:IsCombineRank(text, rank)
	return string.find(text, "[%D+]"..rank.."[%D+]")
end

do
	local CLASS = {}
	CLASS.color = Color(234, 112, 103)
	CLASS.font = "ixCampaignChatRadio"
	CLASS.format = "Dispatch broadcasts \"%s\""

	function CLASS:CanSay(speaker, text)
		if (!speaker:IsDispatch()) then
			speaker:NotifyLocalized("notAllowed")

			return false
		end
	end

	function CLASS:OnChatAdd(speaker, text)
		chat.AddText(self.color, string.format(self.format, text))
	end

	ix.chat.Register("dispatch", CLASS)
end

local function AddRadioLine(class, speaker, text, anonymous)
	local name = anonymous and L"someone" or hook.Run("GetCharacterName", speaker, class.uniqueID) or speaker:Name()

	text = speaker:IsCombine() and string.format("<:: %s ::>", text) or text
	chat.AddText(Schema:GetRadioChatColor(!anonymous and name or nil, class.colorOffset),
		string.format(class.format, name, text))
end

do
	local CLASS = {}
	CLASS.font = "ixCampaignChatRadio"
	CLASS.format = "%s radios in \"%s\""
	CLASS.OnChatAdd = AddRadioLine

	function CLASS:CanHear(speaker, listener)
		local character = listener:GetCharacter()
		local inventory = character:GetInventory()
		local bHasRadio = false

		for k, v in pairs(inventory:GetItemsByUniqueID("handheld_radio", true)) do
			if (v:GetData("enabled", false) and speaker:GetCharacter():GetData("frequency") == character:GetData("frequency")) then
				bHasRadio = true
				break
			end
		end

		return bHasRadio
	end

	ix.chat.Register("radio", CLASS)
end

do
	local CLASS = {}
	CLASS.font = "ixCampaignChatRadio"
	CLASS.format = "%s radios in \"%s\""
	CLASS.colorOffset = -22
	CLASS.OnChatAdd = AddRadioLine

	function CLASS:CanHear(speaker, listener)
		if (ix.chat.classes.radio:CanHear(speaker, listener)) then
			return false
		end

		local chatRange = ix.config.Get("chatRange", 280)

		return (speaker:GetPos() - listener:GetPos()):LengthSqr() <= (chatRange * chatRange)
	end

	ix.chat.Register("radio_eavesdrop", CLASS)
end

do
	local CLASS = {}
	CLASS.color = Color(175, 125, 100)
	CLASS.format = "%s requests \"%s\""

	function CLASS:CanHear(speaker, listener)
		return listener:IsCombine() or speaker:Team() == FACTION_ADMIN
	end

	function CLASS:OnChatAdd(speaker, text)
		chat.AddText(self.color, string.format(self.format, speaker:Name(), text))
	end

	ix.chat.Register("request", CLASS)
end

do
	local CLASS = {}
	CLASS.color = Color(175, 125, 100)
	CLASS.format = "%s requests \"%s\""

	function CLASS:CanHear(speaker, listener)
		if (ix.chat.classes.request:CanHear(speaker, listener)) then
			return false
		end

		local chatRange = ix.config.Get("chatRange", 280)

		return (speaker:Team() == FACTION_CITIZEN and listener:Team() == FACTION_CITIZEN)
		and (speaker:GetPos() - listener:GetPos()):LengthSqr() <= (chatRange * chatRange)
	end

	function CLASS:OnChatAdd(speaker, text)
		chat.AddText(self.color, string.format(self.format, speaker:Name(), text))
	end

	ix.chat.Register("request_eavesdrop", CLASS)
end

do
	local CLASS = {}
	CLASS.color = Color(203, 169, 222)
	CLASS.font = "ixCampaignChatRadio"
	CLASS.format = "%s broadcasts \"%s\""

	function CLASS:CanSay(speaker, text)
		if (speaker:Team() != FACTION_ADMIN) then
			speaker:NotifyLocalized("notAllowed")

			return false
		end
	end

	function CLASS:OnChatAdd(speaker, text)
		chat.AddText(self.color, string.format(self.format, speaker:Name(), text))
	end

	ix.chat.Register("broadcast", CLASS)
end
