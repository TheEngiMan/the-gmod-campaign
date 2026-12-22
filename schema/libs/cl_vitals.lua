Schema.campaignHealthColor = Color(113, 67, 71)

local vitalColors = {
	health = Schema.campaignHealthColor,
	armor = Color(119, 123, 137),
	armorDurability = Color(142, 133, 113),
	hunger = Color(129, 115, 91),
	thirst = Color(96, 110, 123)
}
local track = Color(59, 56, 59, 210)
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
	return vitalColors[identifier] ~= nil
end

hook.Add("HUDPaint", "ixCampaignVitalStrip", function()
	local client = LocalPlayer()
	local character = IsValid(client) and client:GetCharacter()
	if (not character or not client:Alive() or not ix.campaignMenu or IsValid(ix.gui.menu)
		or (IsValid(ix.gui.characterMenu) and ix.gui.characterMenu:IsVisible() and not ix.gui.characterMenu:IsClosing())
		or hook.Run("ShouldHideBars")) then return end
	local rows = {}
	for _, row in ipairs(Schema:GetCampaignVitals(client, character)) do
		if (row[1] ~= "health" and row[1] ~= "armor" and row[1] ~= "armorDurability") then
			rows[#rows + 1] = row
		end
	end

	local size = ix.campaignMenu.ReferenceSize
	local hudInset = BlackMesaSuitsHUD and BlackMesaSuitsHUD.GetVitalsBottomInset() or 0
	Schema:DrawCampaignMeters(rows, size(8), ScrH() - size(8) - size(13) * #rows - hudInset, ScrW() - size(16))
end)
