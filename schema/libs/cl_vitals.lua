Schema.campaignHealthColor = Color(113, 67, 71)

local vitalColors = {
	health = Schema.campaignHealthColor,
	armor = Color(119, 123, 137),
	armorDurability = Color(142, 133, 113),
	hunger = Color(129, 115, 91),
	thirst = Color(96, 110, 123)
}
local track = Color(59, 56, 59, 210)
local healthIcon = Material("willardnetworks/hud/hp.png", "smooth")
local armorIcon = Material("willardnetworks/hud/armor.png", "smooth")
local staminaIcon = Material("willardnetworks/hud/stamina.png", "smooth")
local warmthIcons = {
	Material("willardnetworks/hud/temperatureempty.png", "smooth"),
	Material("willardnetworks/hud/temperaturehalf.png", "smooth"),
	Material("willardnetworks/hud/temperaturefull.png", "smooth")
}
local bleedingIcon = Material("willardnetworks/nlrbleedout/bleedout-icon.png", "smooth")
local lastBleedingInterval, bleedingPulseStart
local staminaCharacter, lastStamina, staminaVisibleUntil
local cachedCharacter, cachedVitals
local refreshAt = 0
local displayed = {}

local function ReadNeed(client, character, key, getter)
	local bar = ix.bar.Get(key)
	if (bar) then
		local fraction = bar.GetValue()
		if (isnumber(fraction)) then return math.Round(fraction * 100) end
	end
	return (isfunction(character[getter]) and tonumber((character[getter](character))))
		or (isfunction(client[getter]) and tonumber((client[getter](client))))
		or tonumber((client:GetLocalVar(key))) or tonumber((character:GetData(key)))
end

function Schema:GetCampaignVitals(client, character)
	local now = RealTime()
	if (cachedCharacter == character and now < refreshAt) then return cachedVitals end
	if (cachedCharacter != character) then displayed = {} end
	cachedCharacter, refreshAt = character, now + 0.1

	local health, maxHealth = client:Health(), math.max(client:GetMaxHealth(), 1)
	cachedVitals = {
		{"health", "Health", health / maxHealth, vitalColors.health}
	}
	local inventory = character:GetInventory()
	if (inventory) then
		local vest, hasArmor
		for _, item in pairs(inventory:GetItems(true)) do
			if (item:GetData("equip", false)) then
				if (item.armorClass and item.maxArmor) then
					vest = item
				elseif (item.hevClass or (item.maxArmor or 0) > 0) then
					hasArmor = true
				end
			end
		end
		if (vest) then
			cachedVitals[#cachedVitals + 1] = {"armor", "Armor", vest:GetArmorCharge() / vest.maxArmor, vitalColors.armor}
			cachedVitals[#cachedVitals + 1] = {"armorDurability", "Vest Durability",
				vest:GetArmorDurability() / vest:GetMaxArmorDurability(), vitalColors.armorDurability}
		elseif (hasArmor) then
			local armorFraction = client:Armor() / math.max(client:GetMaxArmor(), 1)
			cachedVitals[#cachedVitals + 1] = {"armor", "Armor", armorFraction, vitalColors.armor}
		end
	end

	local hunger = ReadNeed(client, character, "hunger", "GetHunger")
	if (hunger != nil) then
		cachedVitals[#cachedVitals + 1] = {"hunger", "Hunger", hunger / 100, vitalColors.hunger, hunger .. "%"}
	end
	local thirst = ReadNeed(client, character, "thirst", "GetThirst")
	if (thirst != nil) then
		cachedVitals[#cachedVitals + 1] = {"thirst", "Thirst", thirst / 100, vitalColors.thirst, thirst .. "%"}
	end
	return cachedVitals
end

function Schema:DrawCampaignMeters(rows, x, y, availableWidth, layout)
	local palette = ix.campaignMenu
	local size = palette.ReferenceSize
	local width = math.min(availableWidth, size(187))
	local blend = math.min(1, RealFrameTime() * 12)
	if (width < 1) then return y end

	local font, barOffset, barHeight, rowHeight
	if (layout) then
		font, barOffset, barHeight, rowHeight = layout.font, layout.barOffset, layout.barHeight, layout.rowHeight
	else
		font, barOffset, barHeight, rowHeight = "ixCampaignMeterText", size(8), size(2), size(13)
	end

	for _, row in ipairs(rows) do
		local key, label, fraction, fill, value = unpack(row)
		fraction = math.Clamp(fraction, 0, 1)
		local progress = Lerp(blend, displayed[key] or fraction, fraction)
		displayed[key] = progress
		draw.SimpleText(label, font, x, y, palette.text)
		if (value) then
			draw.SimpleText(value, font, x + width, y, palette.muted, TEXT_ALIGN_RIGHT)
		end
		surface.SetDrawColor(track)
		surface.DrawRect(x, y + barOffset, width, barHeight)
		surface.SetDrawColor(fill)
		surface.DrawRect(x, y + barOffset, math.Round(width * progress), barHeight)
		y = y + rowHeight
	end
	return y
end

function Schema:ShouldReplaceVitalBar(identifier)
	return vitalColors[identifier] ~= nil or identifier == "stm" or identifier == "warmth"
end

function Schema:GetCampaignWarmth(character)
	if (ix.config.Get("warmthEnabled", false) and character.GetWarmth) then
		return math.Clamp(character:GetWarmth() / 100, 0, 1)
	end
end

local function DrawHUDMeter(icon, fraction, x, y, scale)
	local iconSize = math.Round(16 * scale)
	local barX = x + math.Round(24 * scale)
	local barY = y + math.Round(5 * scale)
	local width = math.Round(110 * scale)
	local height = math.max(1, math.Round(7 * scale))

	if (not icon:IsError()) then
		surface.SetMaterial(icon)
		surface.SetDrawColor(255, 255, 255, 255)
		surface.DrawTexturedRect(x, y, iconSize, iconSize)
	end
	surface.SetDrawColor(17, 12, 10, 145)
	surface.DrawRect(barX, barY, width, height)
	surface.SetDrawColor(255, 206, 62, 255)
	surface.DrawRect(barX, barY, math.Round(width * math.Clamp(fraction, 0, 1)), height)
	return y + math.Round(24 * scale)
end

hook.Add("HUDPaint", "ixCampaignVitalStrip", function()
	local client = LocalPlayer()
	local character = IsValid(client) and client:GetCharacter()
	local interval = character and client:GetLocalVar("bleeding", false) and client:GetLocalVar("bleedingInterval", 3)
	if (interval ~= lastBleedingInterval) then
		lastBleedingInterval, bleedingPulseStart = interval, CurTime()
	end
	if (not character or not client:Alive() or not ix.campaignMenu or IsValid(ix.gui.menu)
		or (IsValid(ix.gui.characterMenu) and ix.gui.characterMenu:IsVisible() and not ix.gui.characterMenu:IsClosing())
		or hook.Run("ShouldHideBars")) then return end

	local healthFraction, armorFraction
	local rows = {}
	for _, row in ipairs(Schema:GetCampaignVitals(client, character)) do
		if (row[1] == "health") then
			healthFraction = row[3]
		elseif (row[1] == "armor") then
			armorFraction = row[3]
		elseif (row[1] ~= "armorDurability") then
			rows[#rows + 1] = row
		end
	end

	local size = ix.campaignMenu.ReferenceSize
	local hudInset = BlackMesaSuitsHUD and BlackMesaSuitsHUD.GetVitalsBottomInset() or 0
	Schema:DrawCampaignMeters(rows, size(8), ScrH() - size(8) - size(13) * #rows - hudInset, ScrW() - size(16))

	if (client:GetHEVSuitMark()) then return end

	local scale = ScrH() / 1080
	local x, y = math.Round(29 * scale), math.Round(28 * scale)
	y = DrawHUDMeter(healthIcon, healthFraction, x, y, scale)
	if (armorFraction == nil and client:Armor() > 0) then
		armorFraction = client:Armor() / math.max(client:GetMaxArmor(), 1)
	end
	if (armorFraction ~= nil) then
		y = DrawHUDMeter(armorIcon, armorFraction, x, y, scale)
	end
	local stamina = ix.bar.Get("stm")
	if (stamina) then
		local fraction = stamina.GetValue()
		local now = CurTime()
		if (staminaCharacter ~= character) then
			staminaCharacter = character
			lastStamina, staminaVisibleUntil = 1, 0
		end
		if (fraction ~= lastStamina) then
			lastStamina, staminaVisibleUntil = fraction, now + 5
		end
		if (now < staminaVisibleUntil) then
			y = DrawHUDMeter(staminaIcon, fraction, x, y, scale)
		end
	end
	local warmth = Schema:GetCampaignWarmth(character)
	if (warmth) then
		local icon = warmth > 0.75 and warmthIcons[3] or warmth > 0.25 and warmthIcons[2] or warmthIcons[1]
		DrawHUDMeter(icon, warmth, x, y, scale)
	end
	if (interval and not bleedingIcon:IsError()) then
		local phase = (CurTime() - bleedingPulseStart) / interval * math.pi * 2
		local alpha = math.Round(255 * math.max(0, math.cos(phase)) ^ 4)
		local width, height = math.Round(24 * scale), math.Round(35 * scale)
		surface.SetMaterial(bleedingIcon)
		surface.SetDrawColor(255, 48, 48, alpha)
		surface.DrawTexturedRect(math.Round((ScrW() - width) * 0.5), math.Round(ScrH() * 0.75 - height * 0.5), width, height)
	end
end)
