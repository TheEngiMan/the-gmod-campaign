function Schema:ShowEntityMenu(entity)
	if (entity:GetClass() == "ix_item" and not LocalPlayer():KeyDown(IN_WALK)) then
		return false
	end
end

function Schema:IsCameraViewActive()
	local client = LocalPlayer()
	if (not IsValid(client)) then return false end

	local weapon = client:GetActiveWeapon()
	if (IsValid(weapon) and weapon:GetClass() == "gmod_camera") then return true end

	local view = client:GetViewEntity()
	return IsValid(view) and view:GetClass() == "gmod_cameraprop"
end

function Schema:ShouldHideBars()
	if (self:IsCameraViewActive()) then return true end
end

function Schema:CanDrawCrosshair()
	local client = LocalPlayer()
	local characterMenu = ix.gui.characterMenu
	return IsValid(client) and client:GetCharacter() and client:Alive()
		and not IsValid(Entity(client:GetLocalVar("ragdoll", 0)))
		and not (IsValid(g_ContextMenu) and g_ContextMenu:IsVisible())
		and not (IsValid(characterMenu) and not characterMenu:IsClosing())
		and not self:IsCameraViewActive()
		and hook.Run("ShouldDrawCrosshair", client, client:GetActiveWeapon()) ~= false
end

function Schema:HUDShouldDraw(element)
	if (element == "CHudCrosshair") then
		if (not self:CanDrawCrosshair()) then return false end
		return
	end

	-- Keep the HUD panel available for Helix's weapon selector and chat.
	if (element ~= "CHudGMod" and element ~= "CHudWeaponSelection" and element ~= "CHudChat"
		and self:IsCameraViewActive()) then
		return false
	end
end

local bloodVignette = Material("overlays/blood_vignette.png", "smooth")
local coldVignette = Material("willardnetworks/hud/cold.png", "smooth")
local bloodVignetteAlpha = 0
local coldVignetteAlpha = 0
local bloodVignetteStartHealth = 0.5
local bloodVignettePeakHealth = 0.2
local bloodVignetteMaxAlpha = 255
local bleedingMinIntensity = 0.35

function Schema:HUDPaintBackground()
	self:DrawEquipmentOverlay()
	local client = LocalPlayer()
	local downed = IsValid(client) and client:GetLocalVar("downedUntil", 0) > 0
	if (not downed and self:IsCameraViewActive()) then return true end
	local character = IsValid(client) and client:GetCharacter()
	if (not character or (not downed and not client:Alive())) then
		bloodVignetteAlpha = 0
		coldVignetteAlpha = 0
		return
	end

	local healthFraction = client:Health() / math.max(client:GetMaxHealth(), 1)
	local healthRange = bloodVignetteStartHealth - bloodVignettePeakHealth
	local intensity = downed and 1 or math.Clamp((bloodVignetteStartHealth - healthFraction) / healthRange, 0, 1)
	if (not downed and not client:GetHEVSuitMark() and client:GetLocalVar("bleeding", false)) then
		intensity = math.max(intensity, bleedingMinIntensity)
	end
	local warmth = not downed and self:GetCampaignWarmth(character) or 1
	local coldIntensity = math.Clamp(1 - warmth * 2, 0, 1)
	local frameTime = RealFrameTime()
	bloodVignetteAlpha = math.Approach(bloodVignetteAlpha, intensity * bloodVignetteMaxAlpha, frameTime * 200)
	coldVignetteAlpha = math.Approach(coldVignetteAlpha, coldIntensity * 255, frameTime * 140)
	if (not downed and bloodVignetteAlpha < 1 and coldVignetteAlpha < 1) then return end

	-- Draw the injury effect over Helix's dark vignette, before the HUD foreground.
	hook.ixCall("HUDPaintBackground", gmod.GetGamemode())

	local width, height = ScrW(), ScrH()
	if (downed) then
		surface.SetDrawColor(0, 0, 0, 224)
		surface.DrawRect(0, 0, width, height)
	elseif (coldVignetteAlpha >= 1 and not coldVignette:IsError()) then
		surface.SetMaterial(coldVignette)
		surface.SetDrawColor(255, 255, 255, math.Round(coldVignetteAlpha))
		surface.DrawTexturedRect(0, 0, width, height)
	end

	if (bloodVignetteAlpha >= 1 and not bloodVignette:IsError()) then
		local tint = downed and 150 or 255
		surface.SetMaterial(bloodVignette)
		surface.SetDrawColor(tint, tint, tint, math.Round(bloodVignetteAlpha))
		surface.DrawTexturedRect(0, 0, width, height)
	end

	return true
end

function Schema:PostDrawHUD()
	if (self:IsCameraViewActive()) then return true end
end

function Schema:ShouldPopulateEntityInfo()
	if (self:IsCameraViewActive()) then return false end
end

function Schema:PopulateCharacterInfo(client, character, tooltip)
	if (client:IsRestricted()) then
		local panel = tooltip:AddRowAfter("name", "ziptie")
		panel:SetBackgroundColor(derma.GetColor("Warning", tooltip))
		panel:SetText(L("tiedUp"))
		panel:SizeToContents()
	elseif (client:GetNetVar("tying")) then
		local panel = tooltip:AddRowAfter("name", "ziptie")
		panel:SetBackgroundColor(derma.GetColor("Warning", tooltip))
		panel:SetText(L("beingTied"))
		panel:SizeToContents()
	elseif (client:GetNetVar("untying")) then
		local panel = tooltip:AddRowAfter("name", "ziptie")
		panel:SetBackgroundColor(derma.GetColor("Warning", tooltip))
		panel:SetText(L("beingUntied"))
		panel:SizeToContents()
	end
end

local COMMAND_PREFIX = "/"

function Schema:ChatTextChanged(text)
	if (LocalPlayer():IsCombine()) then
		local key = nil

		if (text == COMMAND_PREFIX .. "radio ") then
			key = "r"
     	elseif (text == COMMAND_PREFIX .. "r ") then
			key = "r"
		elseif (text == COMMAND_PREFIX .. "w ") then
			key = "w"
		elseif (text == COMMAND_PREFIX .. "y ") then
			key = "y"
		elseif (text:sub(1, 1):match("%w")) then
			key = "t"
		end

		if (key) then
			netstream.Start("PlayerChatTextChanged", key)
		end
	end
end

function Schema:FinishChat()
	netstream.Start("PlayerFinishChat")
end

function Schema:CanPlayerJoinClass(client, class, info)
	return false
end
if CLIENT then -- Can't be too sure.
	lateJoinSync = false
end
function Schema:CharacterLoaded(character)
	if (character:IsCombine()) then
		vgui.Create("ixCombineDisplay")
	elseif (IsValid(ix.gui.combine)) then
		ix.gui.combine:Remove()
	end
	if not character then return end
	if character:GetPlayer() ~= LocalPlayer() then return end
	if CLIENT then
		if lateJoinSync == false then
			print("--==[ Requesting late join data ]==--")
			net.Start("ixRequestAllCharacterData")
			net.SendToServer()
			lateJoinSync = true	
		end
	end
end

function Schema:PlayerFootstep(client, position, foot, soundName, volume)
	return true
end

local COLOR_BLACK_WHITE = {
	["$pp_colour_addr"] = 0,
	["$pp_colour_addg"] = 0,
	["$pp_colour_addb"] = 0,
	["$pp_colour_brightness"] = 0,
	["$pp_colour_contrast"] = 1.5,
	["$pp_colour_colour"] = 0,
	["$pp_colour_mulr"] = 0,
	["$pp_colour_mulg"] = 0,
	["$pp_colour_mulb"] = 0
}

local metropoliceOverlay = ix.util.GetMaterial("effects/cmb_overlay")
local soldierOverlay = ix.util.GetMaterial("effects/soldier_overlay")
local eliteOverlay = ix.util.GetMaterial("effects/elite_overlay")
local scannerFirstPerson = false

local function GetFirstPersonCharacter(client)
	local character = IsValid(client) and client:GetCharacter()
	if (character and client:Alive() and client:GetViewEntity() == client
		and not ix.option.Get("thirdpersonEnabled", false) and not Schema:IsCameraViewActive()) then return character end
end

local function GetEquipmentOverlay(client, character)
	local outfitOverlay = client:GetLocalVar("outfitMaskOverlay", false)
	if (outfitOverlay) then return outfitOverlay end
	local weapon = client:GetActiveWeapon()
	local removingMask = IsValid(weapon) and weapon:GetClass() == "ix_mask_equip"
		and weapon:GetNWBool("ixMaskUnequipping", false) and weapon:GetNWFloat("ixMaskEquipStart", 0) > 0
	local inventory = character:GetInventory()
	for _, item in pairs(inventory and inventory.slots[0] or {}) do
		if (item:GetData("equip", false)) then
			if (item.visorOverlay) then
				local helmet = client:GetNW2Entity("BMBS_GUARD_HELMET")
				if (IsValid(helmet) and helmet:GetClass() == item.armorClass
					and helmet:GetNWInt("BMBS_ArmorStage", 0) > 0 and not helmet:IsWornArmorHidden()
					and not helmet:GetNW2Bool("BMBS_VisorRaised", true)) then return item.visorOverlay end
			end
			if (not removingMask) then
				if (item.faceOverlay) then return item.faceOverlay end
				if (item.gasMaskFilter) then return "mats_jack_gmod_sprites/vignette.png" end
			end
		end
	end
end

function Schema:DrawEquipmentOverlay()
	local client = LocalPlayer()
	local character = GetFirstPersonCharacter(client)
	local path = character and GetEquipmentOverlay(client, character)
	if (not isstring(path)) then return end
	local overlay = ix.util.GetMaterial(path)
	if (overlay:IsError()) then return end

	surface.SetMaterial(overlay)
	surface.SetDrawColor(255, 255, 255, 255)
	surface.DrawTexturedRect(0, 0, ScrW(), ScrH())
end

function Schema:RenderScreenspaceEffects()
	local client = LocalPlayer()
	local character = GetFirstPersonCharacter(client)
	-- DrawColorModify leaves omitted material parameters at their previous values.
	local colorModify = {
		["$pp_colour_addr"] = 0,
		["$pp_colour_addg"] = 0,
		["$pp_colour_addb"] = 0,
		["$pp_colour_colour"] = 0.6
	}

	if (system.IsWindows()) then
		colorModify["$pp_colour_brightness"] = -0.02
		colorModify["$pp_colour_contrast"] = 1.2
	else
		colorModify["$pp_colour_brightness"] = 0
		colorModify["$pp_colour_contrast"] = 1
	end

	if (scannerFirstPerson) then
		COLOR_BLACK_WHITE["$pp_colour_brightness"] = 0.05 + math.sin(RealTime() * 10) * 0.01
		colorModify = COLOR_BLACK_WHITE
	elseif (character) then
		local tint = client:GetLocalVar("outfitVisionTint")
		if (tint) then
			colorModify["$pp_colour_addr"] = tint.x
			colorModify["$pp_colour_addg"] = tint.y
			colorModify["$pp_colour_addb"] = tint.z
		end
	end

	DrawColorModify(colorModify)

	local maskOverlay = character and GetEquipmentOverlay(client, character)
	if (character and not isstring(maskOverlay) and (maskOverlay or client:IsCombine())) then
		local overlay = metropoliceOverlay

		if (not maskOverlay and client:Team() == FACTION_OTA) then
			overlay = character:GetClass() == CLASS_EOW and eliteOverlay or soldierOverlay
		end

		if (overlay:IsError()) then
			overlay = metropoliceOverlay
		end

		if (not overlay:IsError()) then
			render.UpdateScreenEffectTexture()
			render.SetMaterial(overlay)
			render.DrawScreenQuad(true)
		end
	end

	hook.Run("PostDrawCampaignScreenEffects")
end

function Schema:PreDrawOpaqueRenderables()
	local viewEntity = LocalPlayer():GetViewEntity()

	if (IsValid(viewEntity) and viewEntity:GetClass():find("scanner")) then
		self.LastViewEntity = viewEntity
		self.LastViewEntity:SetNoDraw(true)

		scannerFirstPerson = true
		return
	end

	if (self.LastViewEntity != viewEntity) then
		if (IsValid(self.LastViewEntity)) then
			self.LastViewEntity:SetNoDraw(false)
		end

		self.LastViewEntity = nil
		scannerFirstPerson = false
	end
end

function Schema:ShouldDrawCrosshair()
	if (scannerFirstPerson) then
		return false
	end
end

function Schema:AdjustMouseSensitivity()
	if (scannerFirstPerson) then
		return 0.3
	end
end

-- creates labels in the status screen
function Schema:CreateCharacterInfo(panel)
	if LocalPlayer():IsCitizen() then
		panel.cid = panel:Add("ixListRow")
		panel.cid:SetList(panel.list)
		panel.cid:Dock(TOP)
		panel.cid:DockMargin(0, 0, 0, 8)
	end
end

-- populates labels in the status screen
function Schema:UpdateCharacterInfo(panel)
	if LocalPlayer():IsCitizen() then
		panel.cid:SetLabelText(L("citizenid"))
		panel.cid:SetText(string.format("##%s", LocalPlayer():GetCharacter():GetData("cid") or "UNKNOWN"))
		panel.cid:SizeToContents()
	end
end

function Schema:PopulateHelpMenu(tabs)
	tabs["voices"] = function(container)
		local classes = {}

		for k, v in pairs(Schema.voices.classes) do
			if (v.condition(LocalPlayer())) then
				classes[#classes + 1] = k
			end
		end

		if (#classes < 1) then
			local info = container:Add("DLabel")
			info:SetFont("ixSmallFont")
			info:SetText("You do not have access to any voice lines!")
			info:SetContentAlignment(5)
			info:SetTextColor(color_white)
			info:SetExpensiveShadow(1, color_black)
			info:Dock(TOP)
			info:DockMargin(0, 0, 0, 8)
			info:SizeToContents()
			info:SetTall(info:GetTall() + 16)

			info.Paint = function(_, width, height)
				surface.SetDrawColor(ColorAlpha(derma.GetColor("Error", info), 160))
				surface.DrawRect(0, 0, width, height)
			end

			return
		end

		table.sort(classes, function(a, b)
			return a < b
		end)

		for _, class in ipairs(classes) do
			local category = container:Add("Panel")
			category:Dock(TOP)
			category:DockMargin(0, 0, 0, 8)
			category:DockPadding(8, 8, 8, 8)
			category.Paint = function(_, width, height)
				surface.SetDrawColor(Color(0, 0, 0, 66))
				surface.DrawRect(0, 0, width, height)
			end

			local categoryLabel = category:Add("DLabel")
			categoryLabel:SetFont("ixMediumLightFont")
			categoryLabel:SetText(class:upper())
			categoryLabel:Dock(FILL)
			categoryLabel:SetTextColor(color_white)
			categoryLabel:SetExpensiveShadow(1, color_black)
			categoryLabel:SizeToContents()
			category:SizeToChildren(true, true)

			for command, info in SortedPairs(self.voices.stored[class]) do
				local title = container:Add("DLabel")
				title:SetFont("ixMediumLightFont")
				title:SetText(command:upper())
				title:Dock(TOP)
				title:SetTextColor(color_white)
				title:SetExpensiveShadow(1, color_black)
				title:SizeToContents()

				local description = container:Add("DLabel")
				description:SetFont("ixSmallFont")
				description:SetText(info.text)
				description:Dock(TOP)
				description:SetTextColor(color_white)
				description:SetExpensiveShadow(1, color_black)
				description:SetWrap(true)
				description:SetAutoStretchVertical(true)
				description:SizeToContents()
				description:DockMargin(0, 0, 0, 8)
			end
		end
	end
end

netstream.Hook("CombineDisplayMessage", function(text, color, arguments)
	if (IsValid(ix.gui.combine)) then
		ix.gui.combine:AddLine(text, color, nil, unpack(arguments))
	end
end)

netstream.Hook("PlaySound", function(sound)
	surface.PlaySound(sound)
end)

netstream.Hook("Frequency", function(oldFrequency)
	Derma_StringRequest("Frequency", "What would you like to set the frequency to?", oldFrequency, function(text)
		ix.command.Send("SetFreq", text)
	end)
end)

netstream.Hook("ViewData", function(target, cid, data)
	Schema:AddCombineDisplayMessage("@cViewData")
	vgui.Create("ixViewData"):Populate(target, cid, data)
end)

netstream.Hook("ViewObjectives", function(data)
	Schema:AddCombineDisplayMessage("@cViewObjectives")
	vgui.Create("ixViewObjectives"):Populate(data)
end)
if CLIENT then
	surface.CreateFont("HUDCombine", {
		font = "Audiowide",
		size = 20 * (ScrW()/2048),
		antialias = true,
		weight = 500,
	})

	surface.CreateFont("PhraseFont", {
		font = "Audiowide",
		size = 40 * (ScrW()/2048),
		antialias = true,
		weight = 500,
	})


	surface.CreateFont("HUDCombineSmall", {
		font = "Audiowide",
		size = 17 * (ScrW()/2048),
		antialias = true,
		weight = 500,
	})

	surface.CreateFont("HUDCombineMin", {
		font = "Audiowide",
		size = 15* (ScrW()/2048),
		antialias = true,
		weight = 500,
	})


	surface.CreateFont("MiscFont", {
		font = "Audiowide",
		size = 13 * (ScrW()/2048),
		antialias = true,
		weight = 500,
	})

	surface.CreateFont("HealthFont", {
		font = "Audiowide",
		size = 35* (ScrW()/2048),
		antialias = true,
		weight = 500,
	})

	surface.CreateFont("ArmorFont", {
		font = "Audiowide",
		size = 30 * (ScrW()/2048),
		antialias = true,
		weight = 500,
	})

	surface.CreateFont("CMD17", {
		font = "Combine 17",
		size = 17* (ScrW()/2048),
		antialias = true,
		weight = 300,
	})

	surface.CreateFont("CombineFontMin", {
		font = "Universal Union",
		size = 15 * (ScrW()/2048),
		antialias = true,
		weight = 100,
	})

	surface.CreateFont("CombineFontSmall", {
		font = "Universal Union",
		size = 15* (ScrW()/2048),
		antialias = true,
		weight = 500,
	})

	surface.CreateFont("CombineFontMed", {
		font = "Universal Union",
		size = 20 * (ScrW()/2048),
		antialias = true,
		weight = 500,
	})



	surface.CreateFont( "UpperMinitorBig", {
		font = "Audiowide", --  Use the font-name which is shown to you by your operating system Font Viewer, not the file name
		extended = false,
		size = 15 * (ScrW()/2048),
		weight = 100,
		blursize = 0,
		scanlines = 2,
		antialias = true,
		underline = false,
		italic = false,
		strikeout = false,
		symbol = false,
		rotary = false,
		shadow = false,
		additive = false,
		outline = false,
	} )

	surface.CreateFont( "StartUp", {
		font = "Audiowide", --  Use the font-name which is shown to you by your operating system Font Viewer, not the file name
		extended = false,
		size = 20 * (ScrW()/2048),
		weight = 200,
		blursize = 0,
		scanlines = 2,
		antialias = true,
		underline = false,
		italic = false,
		strikeout = false,
		symbol = false,
		rotary = false,
		shadow = false,
		additive = true,
		outline = false,
	} )

	surface.CreateFont( "StartUpSmall", {
		font = "Audiowide", --  Use the font-name which is shown to you by your operating system Font Viewer, not the file name
		extended = false,
		size = 10 * (ScrW()/2048),
		weight = 200,
		blursize = 0,
		scanlines = 2,
		antialias = true,
		additive = true,
	} )

	surface.CreateFont( "GrubRefText", {
		font = "Audiowide", --  Use the font-name which is shown to you by your operating system Font Viewer, not the file name
		extended = false,
		size = 35 * (ScrW()/2048),
		weight = 500,
		blursize = 0,
		scanlines = 0,
		antialias = true,
		underline = true,
		italic = false,
		strikeout = false,
		symbol = false,
		rotary = false,
		shadow = false,
		additive = false,
		outline = false,
	} )
end
