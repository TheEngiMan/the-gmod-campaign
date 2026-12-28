-- Helix loads schema plugins after its own plugins, so this replaces its wepselect hooks.
PLUGIN.name = "Weapon Select"
PLUGIN.author = "Chessnut, The Campaign"
PLUGIN.description = "A weapon selector for The Campaign."

if (SERVER) then return end

local defaultSlotCount = 6
local maxSlotCount = 10
local displayTime = 5
local slotFont = "ixCampaignWeaponSlot"
local nameFont = "ixCampaignWeaponName"
local ammoFont = "ixCampaignWeaponAmmo"

local ink = Color(230, 230, 230, 235)
local mutedInk = Color(165, 165, 165, 135)
local selectedInk = Color(245, 245, 245)
local idleTile = Color(45, 45, 45, 125)
local emptyTile = Color(45, 45, 45, 25)
local idleCard = Color(45, 45, 45, 55)
local selectedTile = Color(75, 75, 75, 235)

local function CanBrowse(client)
	return IsValid(client) and client:Alive() and client:GetCharacter() and not client:InVehicle()
		and client:GetLocalVar("downedUntil", 0) <= 0 and client:GetLocalVar("ragdoll", 0) == 0
		and not vgui.CursorVisible() and not (ix.area and ix.area.bEditing)
end

local function CanDrawSelector(client)
	if (not CanBrowse(client)) then return false end
	local weapon = client:GetActiveWeapon()
	return not IsValid(weapon) or not weapon.IsSuit
end

local function UsesSuitSelector(client)
	local hud = BlackMesaSuitsHUD
	return IsValid(client) and hud and hud.GetSuitPreset and hud.GetSuitPreset(client) ~= nil
end

local function GetGroups(client)
	local groups, inventoryOrder = {grenades = {}, visibleSlots = defaultSlotCount}, {}
	for slot = 1, maxSlotCount do groups[slot] = {} end

	local grenadeClasses = {weapon_frag = true}
	for _, item in pairs(ix.item.list) do
		if (item.class and item.isWeapon and not item.isBase and (item.isGrenade
			or (isstring(item.weaponCategory) and item.weaponCategory:lower() == "grenade"))) then
			grenadeClasses[item.class] = true
		end
	end

	for index, weapon in ipairs(client:GetWeapons()) do
		if (IsValid(weapon) and not weapon.IsSuit) then
			local slot = weapon:GetSlot() + 1
			local group = groups[slot]
			if (group) then
				group[#group + 1] = weapon
				inventoryOrder[weapon] = index
				groups.visibleSlots = math.max(groups.visibleSlots, slot)
				if (grenadeClasses[weapon:GetClass()] or weapon:GetHoldType() == "grenade"
					or weapon.IsSandGrenade or weapon.IsSandDetonator) then
					groups.grenades[weapon] = true
				end
			end
		end
	end

	local function SortWeapons(first, second)
		local firstPosition, secondPosition = first:GetSlotPos(), second:GetSlotPos()
		if (firstPosition == secondPosition) then return inventoryOrder[first] < inventoryOrder[second] end
		return firstPosition < secondPosition
	end

	for _, group in ipairs(groups) do table.sort(group, SortWeapons) end
	return groups
end

local function IndexOf(group, weapon)
	for index, entry in ipairs(group) do
		if (entry == weapon) then return index end
	end
end

local function WeaponName(weapon, width)
	local name = weapon:GetClass() == "ix_keys" and "Keyring" or language.GetPhrase(weapon:GetPrintName())
	if (name == "") then name = weapon:GetClass() end
	surface.SetFont(nameFont)
	if (surface.GetTextSize(name) <= width) then return name end

	local suffix = "…"
	local availableWidth = width - surface.GetTextSize(suffix)
	while (name ~= "" and surface.GetTextSize(name) > availableWidth) do
		name = name:sub(1, (utf8.offset(name, 0, #name) or #name) - 1)
	end
	return name .. suffix
end

local function GrenadeCount(client, weapon)
	if (weapon.IsSandGrenade) then return weapon:GetGrenadeCount() end
	if (weapon.IsSandDetonator) then return weapon:CountCharges() end

	local loaded = weapon:Clip1()
	local ammoType = weapon:GetPrimaryAmmoType()
	if (ammoType < 0 and loaded < 0) then return end

	local reserve = ammoType >= 0 and client:GetAmmoCount(ammoType) or 0
	if (weapon.IsSandSwep and weapon.GetSpareRounds) then
		reserve = reserve + weapon:GetSpareRounds()
	end
	return math.max(loaded, 0) + reserve
end

local function DrawTile(color, opacity, x, y, width, height)
	surface.SetDrawColor(color.r, color.g, color.b, color.a * opacity)
	surface.DrawRect(x, y, width, height)
end

local function ScreenScaleForSelector()
	return math.max(ScrH() / 1080, 0.6)
end

PLUGIN.expiresAt = 0
PLUGIN.opacity = 0

function PLUGIN:LoadFonts()
	local scale = ScreenScaleForSelector()
	if (self.fontScale == scale) then return end
	self.fontScale = scale

	surface.CreateFont(slotFont, {font = "Roboto", size = math.Round(19 * scale), weight = 400, extended = true})
	surface.CreateFont(nameFont, {font = "Roboto", size = math.Round(18 * scale), weight = 400, extended = true})
	surface.CreateFont(ammoFont, {font = "Roboto", size = math.Round(15 * scale), weight = 400, extended = true})
end

function PLUGIN:HUDShouldDraw(name)
	if (name == "CHudWeaponSelection" and not UsesSuitSelector(LocalPlayer())) then return false end
end

function PLUGIN:ShouldDrawBlackMesaWeaponSelector(client)
	return UsesSuitSelector(client) and CanDrawSelector(client)
end

function PLUGIN:GetGrenadeCount(weapon)
	if (self.groups and self.groups.grenades[weapon]) then return GrenadeCount(LocalPlayer(), weapon) end
end

function PLUGIN:HUDPaint()
	local client = LocalPlayer()
	if (not self.groups or UsesSuitSelector(client) or not CanDrawSelector(client)) then return end

	local open = self.expiresAt > RealTime()
	self.opacity = math.Approach(self.opacity, open and 1 or 0, RealFrameTime() * (open and 12 or 7))
	local opacity = self.opacity
	if (opacity <= 0) then
		if (not open) then self.groups = nil end
		return
	end
	self:LoadFonts()
	local scale = self.fontScale
	local width, height = ScrW(), ScrH()
	local x, y = math.Round(width * 0.025), math.Round(height * (252 / 1080))
	local tileSize, gap = math.Round(48 * scale), math.Round(4 * scale)
	local rowHeight = tileSize + gap
	local light = ColorAlpha(ink, ink.a * opacity)
	local muted = ColorAlpha(mutedInk, mutedInk.a * opacity)
	local highlight = ColorAlpha(selectedInk, selectedInk.a * opacity)

	for slot = 1, self.groups.visibleSlots do
		local group = self.groups[slot]
		local rowY = y + (slot - 1) * rowHeight
		local occupied = #group > 0
		local selected = occupied and slot == self.selectedSlot
		local fill = selected and selectedTile or (occupied and idleTile or emptyTile)
		DrawTile(fill, opacity, x, rowY, tileSize, tileSize)
		draw.SimpleText("[ " .. slot .. " ]", slotFont, x + tileSize / 2, rowY + tileSize / 2,
			selected and highlight or (occupied and light or muted), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end

	local group = self.groups[self.selectedSlot]
	local cardX, cardY = x + tileSize + gap * 2, y + (self.selectedSlot - 1) * rowHeight
	local cardWidth, inset = math.Round(144 * scale), math.Round(8 * scale)
	local stride = cardWidth + gap
	local visible = math.max(1, math.floor((width - x - cardX + gap) / stride))
	local selectedIndex = IndexOf(group, self.pendingWeapon) or 1
	local first = math.max(1, selectedIndex - visible + 1)
	for index = first, math.min(#group, first + visible - 1) do
		local weapon = group[index]
		if (IsValid(weapon)) then
			local selected = weapon == self.pendingWeapon
			DrawTile(selected and selectedTile or idleCard, opacity, cardX, cardY, cardWidth, tileSize)
			draw.SimpleText(WeaponName(weapon, cardWidth - inset * 2), nameFont, cardX + inset, cardY + 5 * scale,
				selected and highlight or light)
			local count = self:GetGrenadeCount(weapon)
			if (count) then
				draw.SimpleText(tostring(count), ammoFont, cardX + inset, cardY + 27 * scale, light)
			end
		end
		cardX = cardX + stride
	end
end

function PLUGIN:OnIndexChanged(client, groups, slot, weapon)
	local changed = self.expiresAt <= RealTime() or self.selectedSlot ~= slot or self.pendingWeapon ~= weapon
	self.groups = groups
	self.selectedSlot = slot
	self.pendingWeapon = weapon
	self.expiresAt = RealTime() + displayTime

	if (changed and IsValid(weapon)) then
		local sound, pitch = hook.Run("WeaponCycleSound")
		client:EmitSound(sound or "common/talk.wav", 50, pitch or 180)
	end
end

function PLUGIN:PlayerBindPress(client, bind, pressed)
	if (not pressed or not CanBrowse(client)) then return end
	bind = bind:lower()
	bind = (input.TranslateAlias(bind) or bind):lower():match("^%s*([^%s;]+)")
	local slot = tonumber(bind and bind:match("^slot(%d+)$"))
	local step = bind == "invnext" and 1 or (bind == "invprev" and -1 or nil)
	local open = self.expiresAt > RealTime()
	local currentWeapon = client:GetActiveWeapon()

	if (IsValid(currentWeapon) and currentWeapon.IsSuit) then
		self:ScoreboardShow()
		if (slot or step or bind == "lastinv") then return true end
		return
	end

	-- Helix runs this plugin before regular hooks, including Sandstorm's zoom handler.
	if (step and IsValid(currentWeapon) and currentWeapon.IsSandSwep) then
		local bindHooks = hook.GetTable().PlayerBindPress
		local zoom = bindHooks and bindHooks.SandSwep_VariableZoom
		if (zoom and zoom(client, bind, pressed)) then
			self:ScoreboardShow()
			return true
		end
	end

	if (UsesSuitSelector(client)) then return end

	if (IsValid(currentWeapon) and currentWeapon:GetClass() == "weapon_physgun" and client:KeyDown(IN_ATTACK)) then
		self.expiresAt = 0
		return
	end

	if (slot) then
		if (slot < 1 or slot > maxSlotCount) then return true end
		local groups = GetGroups(client)
		if (slot > groups.visibleSlots) then return true end
		local group = groups[slot]
		local index = open and slot == self.selectedSlot and IndexOf(group, self.pendingWeapon)
		local nextWeapon = group[1]
		if (index) then
			nextWeapon = group[index % #group + 1]
		end
		self:OnIndexChanged(client, groups, slot, nextWeapon)
		return true
	end

	if (step) then
		if (IsValid(currentWeapon) and currentWeapon:GetClass() == "gmod_tool") then
			local tool = client:GetTool()
			if (tool and tool.Scroll ~= nil) then return end
		end

		local groups, entries = GetGroups(client), {}
		local anchor, index = open and self.pendingWeapon or currentWeapon, nil
		for groupSlot, group in ipairs(groups) do
			for _, weapon in ipairs(group) do
				entries[#entries + 1] = {slot = groupSlot, weapon = weapon}
				if (weapon == anchor) then index = #entries end
			end
		end
		if (#entries == 0) then return true end
		index = index or (step == 1 and 0 or 1)
		local entry = entries[(index + step - 1) % #entries + 1]
		self:OnIndexChanged(client, groups, entry.slot, entry.weapon)
		return true
	end

	if (bind == "lastinv") then
		self.expiresAt = 0
	elseif (open and (bind == "+attack" or bind == "+attack2")) then
		local weapon = self.pendingWeapon
		self.expiresAt = 0
		if (IsValid(weapon) and weapon:GetOwner() == client) then
			client:EmitSound(hook.Run("WeaponSelectSound", weapon) or "HL2Player.Use")
			input.SelectWeapon(weapon)
		end
		return true
	end
end

function PLUGIN:Think()
	local client = LocalPlayer()
	if (self.groups and (UsesSuitSelector(client) or not CanDrawSelector(client))) then
		self:ScoreboardShow()
	end
end

function PLUGIN:ScoreboardShow()
	self.expiresAt = 0
	self.opacity = 0
	self.groups = nil
end

function PLUGIN:ShouldPopulateEntityInfo()
	if (self.expiresAt > RealTime()) then return false end
end
