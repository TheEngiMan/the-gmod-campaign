ix.campaignInventory = ix.campaignInventory or {}

function ix.campaignInventory.SlotGray(level)
	-- Source decodes VGUI draw colors with gamma 2.2 before writing sRGB.
	local srgb = level / 255
	local linear = srgb <= 0.04045 and srgb / 12.92 or ((srgb + 0.055) / 1.055) ^ 2.4
	local channel = math.Round(linear ^ (1 / 2.2) * 255)
	return Color(channel, channel, channel, 255)
end

local PANEL = {}
local defaultInventoryIcon = Material("icon16/briefcase.png", "smooth")
local slotIndicator = Material("icons/inventory/cmb_poly.png", "smooth")
local fallbackModel = "models/props_junk/popcan01a.mdl"
local slotColor = ix.campaignInventory.SlotGray(25)
local hoverColor = ix.campaignInventory.SlotGray(33)
ix.campaignInventory.slotHoverColor = hoverColor
local emptyCorner = ix.campaignInventory.SlotGray(30)
local genericCorner = Color(50, 50, 50)
local armorCorner = Color(0, 30, 125)
local hevCorner = Color(200, 100, 25)
local medicalCorner = Color(125, 40, 40)
local ammoCorner = Color(175, 155, 95)
local weaponCorner = Color(40, 75, 45)
local consumableStats = {
	{"restoreHealth", "Health"},
	{"restoreArmor", "Armor"},
	{"restoreHunger", "Hunger"},
	{"restoreThirst", "Thirst"}
}
local equipmentProtectionStats = {
	{"torsoResistance", "Torso protection"},
	{"armResistance", "Arm protection"},
	{"legResistance", "Leg protection"},
	{"visorMeleeResistance", "Full-body melee protection (visor down)"},
	{"helmetStackResistance", "Head protection (with helmet)"},
	{"fireResistance", "Fire protection"}
}

-- Layout constants (unscaled pixels). A grid is drawn with GRID_SIDE_INSET of padding on each side,
-- and its scroll panel reserves SCROLL_ALLOWANCE extra for the scrollbar.
local GRID_SIDE_INSET = 4
local GRID_PADDING = GRID_SIDE_INSET * 2
local SCROLL_ALLOWANCE = 6
local INVENTORY_CHROME = GRID_PADDING + SCROLL_ALLOWANCE
local GRID_SPACING = 5
local INSPECTOR_SCROLL_ALLOWANCE = 7
local INSPECTOR_BOTTOM_PADDING = 5
local SLOT_TEXTURE_SIZE = 128
local INDICATOR_UV_START = 96 / SLOT_TEXTURE_SIZE -- The lower-right 32 pixels contain the triangle.
local INDICATOR_SIZE_FRACTION = 40 / SLOT_TEXTURE_SIZE
local SLOT_ART_INSET_FRACTION = 2 / SLOT_TEXTURE_SIZE
local STATS_FONT = "ixCampaignItemText"

local function GetGutter()
	return ix.campaignMenu.ReferenceSize(2)
end

local function ActionLabel(action)
	local suffix = (action.options and #action.options > 0) and "  ›" or ""

	return tostring(action.label or action.key or "") .. suffix
end

local function AddLabel(parent, text, font, color)
	local label = parent:Add("DLabel")
	label:SetText(text)
	label:SetFont(font)
	label:SetTextColor(color)
	label:SizeToContents()
	return label
end

local function AddTooltipRow(tooltip, id, text, font)
	local row = tooltip:AddRow(id)
	row:SetText(text)
	row:SetFont(font)
	row:SetTextColor(ix.campaignMenu.text)
	row:SetMaxWidth(ix.campaignMenu.ReferenceSize(130))
	row:SizeToContents()
	return row
end

local function AddEquipmentStats(lines, item)
	if (item.brokenMarkIII) then
		lines[#lines + 1] = "Charge ?"
	elseif (item.hevClass) then
		lines[#lines + 1] = string.format("Charge  %d", item:GetArmorCharge())
	elseif (item.armorClass and item.maxArmor) then
		lines[#lines + 1] = string.format("Armor  %g / %d", math.Round(item:GetArmorCharge(), 1), item.maxArmor)
	end

	local maximum = item.GetMaxArmorDurability and item:GetMaxArmorDurability()
	if (maximum) then
		lines[#lines + 1] = string.format("Durability  %g / %d",
			math.Round(item:GetArmorDurability(), 1), maximum)
	end

	local headResistance = item.headResistance or item.bodygroupHeadResistance
	if (headResistance) then
		local label = item.bulletOnly and "Ballistic head protection" or "Head protection"
		lines[#lines + 1] = string.format("%s  %g%%", label, math.Round(headResistance * 100, 1))
	end
	for _, stat in ipairs(equipmentProtectionStats) do
		local resistance = item[stat[1]]
		if (resistance and resistance ~= 0) then
			lines[#lines + 1] = string.format("%s  %g%%", stat[2], math.Round(resistance * 100, 1))
		end
	end
	if (item.noAfterburn) then
		lines[#lines + 1] = "Afterburn immunity"
	end
	if (item.moveSpeedMultiplier and item.moveSpeedMultiplier ~= 1) then
		local speedChange = math.Round((item.moveSpeedMultiplier - 1) * 100, 1)
		lines[#lines + 1] = string.format("Move speed  %+g%%", speedChange)
	end
	if (item.medicalCarrySpeedMultiplier) then
		lines[#lines + 1] = string.format("Move speed while holding medical supplies  +%d%%", math.Round((item.medicalCarrySpeedMultiplier - 1) * 100))
	end
	local brokenMask = item.gasMaskFilter and Schema:IsGasMaskBroken(item)
	local filterCharge = item.gasMaskFilter and Schema:GetGasMaskFilterCharge(item)
	if (item.biohazardProtection and not brokenMask and (not filterCharge or filterCharge > 0)) then
		local protection = Schema:GetBiohazardProtectionLabel(item.biohazardProtection)
		lines[#lines + 1] = protection
	end
	if (brokenMask) then
		lines[#lines + 1] = "Gas mask broken"
	elseif (filterCharge) then
		lines[#lines + 1] = filterCharge > 0 and string.format("Filter charge  %d%%",
			math.ceil(filterCharge / Schema:GetGasMaskMaxFilterCharge(item) * 100)) or "Filter depleted"
	end
end

function ix.campaignInventory.PopulateItemTooltip(tooltip, item)
	AddTooltipRow(tooltip, "name", item:GetName(), "ixCampaignItemHeading")
	AddTooltipRow(tooltip, "description", item:GetDescription() or "", "ixCampaignItemText")

	local category = AddTooltipRow(tooltip, "category", L(item.category or "misc"), "ixCampaignItemSection")
	category.Paint = function(_, width)
		surface.SetDrawColor(ix.campaignMenu.line)
		surface.DrawRect(4, 0, width - 8, 1)
	end

	local equipmentStats = {}
	AddEquipmentStats(equipmentStats, item)
	for index, text in ipairs(equipmentStats) do
		AddTooltipRow(tooltip, "equipmentStat" .. index, text, "ixCampaignItemText")
	end

	local paint = tooltip.Paint
	tooltip.Paint = function(panel, width, height)
		if (not dragndrop.IsDragging()) then
			paint(panel, width, height)
		end
	end
end

-- Number of stacked items occupying a grid cell (1 when the position is unknown).
local function GetStackCount(invID, x, y)
	local inventory = ix.item.inventories[invID]

	if (inventory and x and x > 0) then
		return inventory:GetCellCount(x, y) or 1
	end

	return 1
end

local function StatLines(item)
	local lines = {L(item.category or "misc")}
	local portions = item.maxPortions and item:GetData("portionLeft", item.maxPortions)

	if (portions and item.maxPortions > 1) then
		local label = item.portionVerb and item.portionVerb[1] or "Portions"
		lines[#lines + 1] = label .. "  " .. portions .. " / " .. item.maxPortions
	end

	local stacks = GetStackCount(item.invID, item.gridX, item.gridY)

	if (stacks > 1) then
		lines[#lines + 1] = "Stack size  " .. stacks
	end

	for _, attribute in ipairs(consumableStats) do
		local value = item[attribute[1]]

		if (isnumber(value) and value != 0) then
			lines[#lines + 1] = attribute[2] .. "  " .. (value > 0 and "+" or "") .. value
		end
	end

	AddEquipmentStats(lines, item)

	if (item.bDropOnDeath) then
		lines[#lines + 1] = "Drops on death"
	end

	if (item:GetData("equip", false)) then
		lines[#lines + 1] = "Equipped"
	end

	return table.concat(lines, "\n")
end

local function GetItemCornerColor(item)
	if (not item) then return emptyCorner end
	if (item.hevClass or item.uniqueID == "long_jump_module") then return hevCorner end
	if (item.GetOutfitModel or item.outfitCategory == "outfit") then return color_white end
	if (item.category == "Armor" or (item.category or ""):sub(1, 8) == "Armor - "
		or item.armorClass or (item.maxArmor or 0) > 0) then
		return armorCorner
	end
	if (item.category == "Medical" or item.weaponCategory == "medical") then return medicalCorner end
	if (item.category == "Ammunition" or item.base == "base_ammo") then return ammoCorner end
	if (item.isWeapon) then return weaponCorner end

	return genericCorner
end

function ix.campaignInventory.PaintSlotIndicator(width, height, item, cellSize)
	local size = math.min(width, height, cellSize or width)
	if (size < 1) then
		return
	end

	local inset = math.Round(size * SLOT_ART_INSET_FRACTION)
	local indicatorSize = math.max(1, math.Round(size * INDICATOR_SIZE_FRACTION))
	surface.SetMaterial(slotIndicator)
	surface.SetDrawColor(GetItemCornerColor(item))
	surface.DrawTexturedRectUV(width - inset - indicatorSize, height - inset - indicatorSize,
		indicatorSize, indicatorSize, INDICATOR_UV_START, INDICATOR_UV_START, 1, 1)
end

local function PaintGridSlot(_, slot, width, height)
	local gutter = GetGutter()
	local tileWidth, tileHeight = width - gutter, height - gutter
	ix.campaignInventory.PaintSlotBackground(tileWidth, tileHeight, slot:IsHovered())
	ix.campaignInventory.PaintSlotIndicator(tileWidth, tileHeight)
end

local function GetGridItemPreviewBounds(grid, width, height)
	if (width < 1 or height < 1) then
		return 0, 0, width, height
	end

	local gutter = GetGutter()
	local tileWidth = math.max(1, width - gutter)
	local tileHeight = math.max(1, height - gutter)
	local cellSize = math.max(1, math.min(tileWidth, tileHeight, grid:GetIconSize() - gutter))
	local inset = math.Round(cellSize * SLOT_ART_INSET_FRACTION)
	local availableWidth = math.max(1, tileWidth - inset * 2)
	local availableHeight = math.max(1, tileHeight - inset * 2)
	local scale = math.min(availableWidth / width, availableHeight / height)
	local previewWidth = math.max(1, math.Round(width * scale))
	local previewHeight = math.max(1, math.Round(height * scale))

	return math.floor((tileWidth - previewWidth) * 0.5), math.floor((tileHeight - previewHeight) * 0.5),
		previewWidth, previewHeight
end

local function CanReturnEquipment(grid, item, x, y)
	if (grid.invID != item.invID) then
		return grid:IsAllEmpty(x, y, 1, 1)
	end

	local inventory = ix.item.inventories[grid.invID]

	if (not inventory) then
		return false
	end

	local data = table.Copy(item.data or {})
	data.equip = nil

	return inventory:CanPlaceItem(item, data, x, y)
end

-- Module API -----------------------------------------------------------------------------------

function ix.campaignInventory.GetGridPitch()
	return SLOT_TEXTURE_SIZE + GetGutter()
end

function ix.campaignInventory.PaintSlotBackground(width, height, hovered)
	if (width < 1 or height < 1) then return end

	surface.SetDrawColor(hovered and hoverColor or slotColor)
	surface.DrawRect(0, 0, width, height)
end

function ix.campaignInventory.StyleGrid(grid)
	grid.bCampaignSlotStyle = true
	grid.PopulateItemTooltip = ix.campaignInventory.PopulateItemTooltip
	grid.slotHoverColor = hoverColor
	grid.PlaySlotHoverSound = ix.campaignMenu.PlayHoverSound
	grid.PlaySlotClickSound = ix.campaignMenu.PlayClickSound
	grid.PaintGridSlot = PaintGridSlot
	grid.GetItemPreviewBounds = GetGridItemPreviewBounds
	grid.OnItemPressed = function(panel, icon, code)
		if (code ~= MOUSE_LEFT or Schema:HasInventoryShortcutCursor() or input.IsKeyDown(KEY_LSHIFT)
			or input.IsKeyDown(KEY_RSHIFT)) then
			return Schema:PressInventoryShortcut(panel, icon.gridX, icon.gridY, code)
		end
	end
	grid.OnItemReleased = function(panel, icon, clicked)
		if (clicked and not panel.viewOnly and hook.Run("CanPlayerViewInventory") ~= false) then
			Schema:ClickInventoryItem(icon, true)
		end
	end
	grid.OnEmptySlotPressed = function(panel, code, x, y)
		return Schema:PressInventoryShortcut(panel, x, y, code)
	end

	grid.PaintItemBackground = function(_, icon, width, height)
		if (icon.PaintingDragging) then return end
		local gutter = GetGutter()
		ix.campaignInventory.PaintSlotBackground(width - gutter, height - gutter, icon:IsHovered())
	end

	grid.PaintItemOverlay = function(_, icon, width, height)
		local item = icon:GetItemTable()

		if (not item) then
			return
		end

		local palette = ix.campaignMenu
		local size = palette.ReferenceSize
		local count

		if (icon.PaintingDragging) then
			count = icon:GetDraggedStackSize()
		else
			local gutter = GetGutter()
			ix.campaignInventory.PaintSlotIndicator(width - gutter, height - gutter, item,
				grid:GetIconSize() - gutter)
			count = GetStackCount(grid.invID, icon.gridX, icon.gridY)
		end

		if (count > 1) then
			draw.SimpleText(count, "ixCampaignItemText", size(4), size(3), palette.text)
		end
	end

	grid.Paint = function(panel, width, height)
		if (panel:GetHighlighted()) then
			surface.SetDrawColor(hoverColor)
			surface.DrawOutlinedRect(0, 0, width, height)
		end
	end

	grid:SetDraggable(false)
	grid:SetSizable(false)
	grid.bNoBackgroundBlur = true
	grid.lblTitle:SetFont("ixCampaignItemSection")
	grid.lblTitle:SetTextColor(ix.campaignMenu.text)
end

function ix.campaignInventory.SizeGrid(grid, cell)
	if (grid:GetIconSize() == cell) then
		return
	end

	grid:SetIconSize(cell)

	local width = grid.gridW * cell + GRID_PADDING
	local height = grid.gridH * cell + grid:GetPadding(2) + grid:GetPadding(4)

	grid:SetMinWidth(width)
	grid:SetMinHeight(height)
	grid:SetSize(width, height)
	grid:RebuildItems()
end

-- Panel -----------------------------------------------------------------------------------------

function PANEL:StyleGrid(grid)
	ix.campaignInventory.StyleGrid(grid)

	grid.bCampaignInventory = true
	local pressEmpty = grid.OnEmptySlotPressed
	grid.OnEmptySlotPressed = function(panel, code, x, y)
		if (not pressEmpty(panel, code, x, y) and code == MOUSE_LEFT) then
			self:SelectItem()
		end
	end
	local releaseItem = grid.OnItemReleased
	grid.OnItemReleased = function(panel, icon, clicked)
		if (not clicked or panel.viewOnly or hook.Run("CanPlayerViewInventory") == false) then return end
		if (IsValid(self.storagePanel)) then
			releaseItem(panel, icon, true)
		elseif (not Schema:ClickInventoryItem(icon, false)) then
			self:SelectItem(icon:GetItemTable())
		end
	end
	grid.OnEquipmentDrop = function(panel, icon, x, y)
		return self:DropEquipment(panel, icon, x, y)
	end
	grid.PaintEquipmentDropPreview = function(panel, x, y, proxy)
		local item = proxy:GetItemTable()

		if (not item) then
			return
		end

		local targetX, targetY = panel:GetDropCoordinates(x, y, proxy)
		local cell = panel:GetIconSize()
		local top = panel:GetPadding(2)
		local palette = ix.campaignMenu
		local gutter = palette.ReferenceSize(2)

		if (CanReturnEquipment(panel, item, targetX, targetY)) then
			palette.DrawTile((targetX - 1) * cell + GRID_SIDE_INSET, (targetY - 1) * cell + top,
				cell - gutter, cell - gutter, hoverColor)
		else
			palette.DrawTile(GRID_SIDE_INSET, top, panel.gridW * cell - gutter, panel.gridH * cell - gutter,
				ColorAlpha(palette.action, 38))
		end
	end
end

function PANEL:GetGridIcon(item)
	if (not self.inventory or not item.invID) then
		return
	end

	local panelIndex = item.invID == self.inventory:GetID() and 1 or item.invID
	local grid = ix.gui["inv" .. panelIndex]
	local icon = IsValid(grid) and grid.panels and grid.panels[item.id]

	if (IsValid(icon) and icon:GetParent() == grid) then
		return icon
	end
end

function PANEL:DropEquipment(grid, proxy, x, y)
	local item = proxy:GetItemTable()

	if (not item or not self.inventory or not self.inventory:GetItems()[item.id] or
		self.pendingEquipmentMoves[item.id]) then
		return
	end

	local targetX, targetY = grid:GetDropCoordinates(x, y, proxy)
	if (not CanReturnEquipment(grid, item, targetX, targetY)) then
		return
	end

	-- same inventory: the equipment action can place the item directly
	if (grid.invID == item.invID) then
		return ix.item.RunInventoryEquipmentAction(item, false, {inventory = grid.invID, x = targetX, y = targetY})
	end

	-- different inventory: unequip first, then move the icon once the unequip lands
	if (ix.item.RunInventoryEquipmentAction(item, false)) then
		self.pendingEquipmentMoves[item.id] = {
			item = item,
			grid = grid,
			x = targetX,
			y = targetY,
			expires = RealTime() + 3
		}

		return true
	end
end

function PANEL:UpdateEquipmentMoves()
	local now = RealTime()
	local pending = LocalPlayer():GetLocalVar("equipmentQueue") or {}

	for id, move in pairs(self.pendingEquipmentMoves) do
		local grid = move.grid
		for _, request in ipairs(pending) do
			if (request.id == id and not request.equip) then
				move.expires = now + 3
				break
			end
		end

		if (now >= move.expires or not IsValid(grid)) then
			self.pendingEquipmentMoves[id] = nil
		elseif (not move.item:GetData("equip", false)) then
			local icon = self:GetGridIcon(move.item)

			-- right after unequipping the icon may not exist yet; keep the move queued until it does
			-- (or it expires) instead of silently discarding it
			if (IsValid(icon)) then
				local inventory = ix.item.inventories[grid.invID]

				if (inventory and grid:IsAllEmpty(move.x, move.y, icon.gridW, icon.gridH)) then
					icon:OnDrop(true, grid, inventory, move.x, move.y)
				end

				self.pendingEquipmentMoves[id] = nil
			end
		end
	end
end

function PANEL:BuildInspector()
	local palette = ix.campaignMenu

	self.inspectorScroll = self:Add("DScrollPanel")
	self.inspectorScroll:GetVBar():SetWide(5)
	self.inspector = self.inspectorScroll:Add("DPanel")
	self.inspector.Paint = function(panel, width)
		if (self.selectedItem and panel.dividerY) then
			surface.SetDrawColor(palette.line)
			surface.DrawRect(0, panel.dividerY, width, 1)
		end
	end

	local inspector = self.inspector
	self.itemName = AddLabel(inspector, "", "ixCampaignItemHeading", palette.text)
	self.itemName:SetWrap(true)
	self.description = AddLabel(inspector, "", "ixCampaignItemText", palette.muted)
	self.description:SetWrap(true)
	self.statsTitle = AddLabel(inspector, "STATS", "ixCampaignItemSection", palette.text)
	self.stats = inspector:Add("DPanel")
	self.stats:SetMouseInputEnabled(false)
	self.stats:SetKeyboardInputEnabled(false)
	self.stats.lines = {}
	self.stats.Paint = function(panel)
		surface.SetFont(STATS_FONT)
		surface.SetTextColor(palette.muted)

		for index, line in ipairs(panel.lines) do
			surface.SetTextPos(0, (index - 1) * panel.lineHeight)
			surface.DrawText(line)
		end
	end
	self.actionsTitle = AddLabel(inspector, "ACTIONS", "ixCampaignItemSection", palette.text)
	self.preview = inspector:Add("SpawnIcon")
	self.preview:SetMouseInputEnabled(false)
	self.preview:SetKeyboardInputEnabled(false)
	self.preview:SetVisible(false)
	self.preview.Paint = function(panel, width, height)
		palette.DrawTile(0, 0, width, height, slotColor)

		local item = self.selectedItem
		if (item and item.PaintSandstormSpawnMenuIcon and item:PaintSandstormSpawnMenuIcon(panel)) then return end

		local icon = item and item.exRender and ikon:GetIcon(item.uniqueID)
		panel.Icon:SetVisible(not icon)

		if (icon) then
			surface.SetMaterial(icon)
			surface.SetDrawColor(color_white)
			surface.DrawTexturedRect(0, 0, width, height)
		end
	end

	self.actionButtons = {}
end

function PANEL:BuildInventory()
	local palette = ix.campaignMenu

	self.inventoryHeading = self:Add("DPanel")

	local inventoryIcon = palette.GetIcon and (palette.GetIcon("inventory/backpack_icon.png") or
		palette.GetIcon("icon_inventory64.png")) or defaultInventoryIcon

	self.inventoryHeading.Paint = function(_, width, height)
		local iconSize = math.min(palette.ReferenceSize(17), math.max(1, height - 2))
		local spacing = palette.ReferenceSize(3)
		local heading = L("inv"):utf8upper()

		surface.SetFont("ixCampaignItemHeading")

		local labelWidth = surface.GetTextSize(heading)
		local x = math.max(0, math.floor((width - labelWidth - iconSize - spacing) * 0.5))

		surface.SetMaterial(inventoryIcon)
		surface.SetDrawColor(palette.text)
		surface.DrawTexturedRect(x, (height - iconSize) * 0.5, iconSize, iconSize)
		draw.SimpleText(heading, "ixCampaignItemHeading", x + iconSize + spacing, height * 0.5, palette.text,
			TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end

	self.inventoryScroll = self:Add("DScrollPanel")
	self.inventoryScroll:GetVBar():SetWide(5)
	self.inventoryCanvas = self.inventoryScroll:GetCanvas()
	self.inventoryCanvas.OnMousePressed = Schema.PressInventoryBackground
	self.inventoryCanvas.ConfigureInventoryGrid = function(_, grid)
		if (not grid.bCampaignInventory) then
			self:StyleGrid(grid)
		end
	end

	local grid = self.inventoryCanvas:Add("ixInventory")
	self.grid = grid
	grid:SetTitle(nil)
	self:StyleGrid(grid)
	ix.gui.inv1 = grid

	if (self.inventory) then
		grid:SetInventory(self.inventory)
	end
end

function PANEL:Init()
	local client = LocalPlayer()

	self.character = IsValid(client) and client:GetCharacter()
	self.inventory = self.character and self.character:GetInventory()
	self.pendingEquipmentMoves = {}

	self:BuildInspector()
	self:BuildInventory()
	self:SelectItem()
end

function PANEL:OnMousePressed(code)
	Schema:PressInventoryBackground(code)
end

function PANEL:SetMenuActive(active)
	if (not active) then
		if (IsValid(ix.gui.clothingColorEditor)) then ix.gui.clothingColorEditor:Remove() end
		ix.item.CancelInventoryToggleDrag()
		Schema:ClearInventoryShortcutCursor()
		if (IsValid(self.storagePanel)) then
			self.storagePanel:Close()
		end

		if (ix.gui.menuInventoryContainer == self.inventoryCanvas) then
			ix.gui.menuInventoryContainer = nil
		end

		return
	end

	ix.gui.menuInventoryContainer = self.inventoryCanvas
	ix.gui.inv1 = self.grid
	self:InvalidateLayout()

	if (self.bagsLoaded or not self.inventory or not ix.option.Get("openBags", true)) then
		return
	end

	self.bagsLoaded = true

	for _, item in pairs(self.inventory:GetItems()) do
		local bagID = item.isBag and item:GetData("id")
		local view = item.functions and item.functions.View

		if (bagID and ix.item.inventories[bagID] and view and view.OnClick) then
			view.OnClick(item)
		end
	end
end

function PANEL:SelectItem(item, equipmentSlot)
	self.selectedItem = item
	self.selectedEquipmentSlot = equipmentSlot
	self.selectedCell = item and item.invID and item.gridX and item.gridX > 0 and {
		inventory = item.invID, x = item.gridX, y = item.gridY, uniqueID = item.uniqueID
	}
	self:RefreshSelection()
end

function PANEL:GetSelectedItemPosition()
	local item = self.selectedItem
	if (not item) then return end

	local icon = self:GetGridIcon(item)
	if (IsValid(icon) and icon:IsVisible()) then
		local x, y = icon:LocalToScreen(icon:GetWide() * 0.5, icon:GetTall() * 0.5)
		local scroll = self.inventoryScroll
		local localX, localY = scroll:ScreenToLocal(x, y)

		if (localX >= 0 and localX < scroll:GetWide() and localY >= 0 and localY < scroll:GetTall()) then
			return x, y
		end
	end

	local slot = self.selectedEquipmentSlot
	if (IsValid(slot) and slot:IsVisible() and slot:GetItemTable() == item) then
		return slot:LocalToScreen(slot:GetWide() * 0.5, slot:GetTall() * 0.5)
	end
end

function PANEL:RunAction(key)
	for _, action in ipairs(self.actions or {}) do
		if (action.key == key) then
			if (key == "drop") then
				self:SelectItem(self.selectedItem)
			end

			return ix.campaignMenu.RunItemAction(action)
		end
	end
end

-- If the selected item is gone (dropped, consumed, moved away), fall back to whatever now occupies
-- the cell it used to be in, provided it is the same kind of item.
function PANEL:ResolveSelection(items)
	local item = self.selectedItem

	if (items[item.id]) then
		return
	end

	local cell = self.selectedCell
	local inventory = cell and ix.item.inventories[cell.inventory]
	local remaining = inventory and inventory:GetItemAt(cell.x, cell.y)

	self.selectedItem = istable(remaining) and remaining.uniqueID == cell.uniqueID and items[remaining.id] or nil
	self.selectedEquipmentSlot = nil

	if (not self.selectedItem) then
		self.selectedCell = nil
	end
end

function PANEL:CreateActionButton(key)
	local palette = ix.campaignMenu
	local button = self.inspector:Add("DButton")
	button.actionKey = key
	button:SetFont("ixCampaignItemText")
	button:SetTextColor(palette.text)
	button:SetContentAlignment(4)
	button:SetTextInset(palette.ReferenceSize(3), 0)
	button:SetCursor("hand")
	button.Paint = function(panel, width, height)
		local hover = panel:IsHovered() and 1 or 0
		panel.hoverAmount = math.Approach(panel.hoverAmount or 0, hover, RealFrameTime() * 11)

		local press = panel.Depressed and 1 or math.Clamp(((panel.clickedUntil or 0) - RealTime()) / 0.16, 0, 1)
		local amount = math.max(panel.hoverAmount * 0.45, press)
		local color = palette.action

		surface.SetDrawColor(color.r, color.g, color.b, 92 * amount)
		surface.DrawRect(0, 0, width, height)
		surface.SetDrawColor(color.r, color.g, color.b, 220 * amount)
		surface.DrawRect(0, 0, palette.ReferenceSize(2), height)
	end
	palette.SetButtonAction(button, function(panel)
		panel.clickedUntil = RealTime() + 0.16
		self:RefreshSelection()
		self:RunAction(key)
	end)
	return button
end

local function UpdateInspectorText(label, text)
	if (label:GetText() == text) then return false end
	label:SetText(text)
	return true
end

function PANEL:UpdateActionButtons(actions)
	local previous = {}
	for _, button in ipairs(self.actionButtons) do
		previous[button.actionKey or button] = button
	end

	local buttons = {}
	for i, action in ipairs(actions) do
		local key = action.key
		local button = previous[key] or self:CreateActionButton(key)
		UpdateInspectorText(button, ActionLabel(action))
		buttons[i] = button
		previous[key] = nil
	end

	for _, button in pairs(previous) do
		button:Remove()
	end
	self.actionButtons = buttons
end

function PANEL:RefreshSelection()
	self.nextItemRefresh = RealTime() + 0.1

	if (self.selectedItem) then
		self:ResolveSelection(self.inventory and self.inventory:GetItems() or {})
	end

	local item = self.selectedItem
	self.inspectorScroll:SetVisible(item != nil and not IsValid(self.storagePanel))

	local name = item and item:GetName() or ""
	local description = item and (item:GetDescription() or "") or ""
	local stats = item and StatLines(item) or ""
	local model = item and (item.iconModel or item:GetModel() or fallbackModel)
	local skin = item and item:GetSkin()
	local bodygroups = item and item.iconBodygroups
	local actions = item and ix.item.GetInventoryActions(item, item.invID) or {}
	local labels = {}

	for i, action in ipairs(actions) do
		labels[i] = action.key .. "\n" .. ActionLabel(action)
	end

	self.actions = actions

	local actionRevision = table.concat(labels, "\n")

	if (model and (self.previewModel != model or self.previewSkin != skin or self.previewBodygroups != bodygroups)) then
		self.preview:SetModel(model, skin, bodygroups)
	end

	if (item and item.RebuildSandstormSpawnIcon) then
		item:RebuildSandstormSpawnIcon(self.preview)
	end

	self.previewModel = model
	self.previewSkin = skin
	self.previewBodygroups = bodygroups

	local actionsChanged = self.actionRevision ~= actionRevision
	if (actionsChanged) then
		self.actionRevision = actionRevision
		self:UpdateActionButtons(actions)
		self.actionsTitle:SetVisible(#actions > 0)
	end

	local itemChanged = self.inspectedItem ~= item
	self.inspectedItem = item
	local nameChanged = UpdateInspectorText(self.itemName, name:utf8upper())
	local descriptionChanged = UpdateInspectorText(self.description, description)
	local statsChanged = self.statsText != stats
	self.statsText = stats
	if (itemChanged) then
		self.preview:SetVisible(item ~= nil)
	end

	if (itemChanged or nameChanged or descriptionChanged or statsChanged or actionsChanged) then
		self:InvalidateLayout()
	end
end

function PANEL:LayoutInspector(width)
	local inspector = self.inspector
	local palette = ix.campaignMenu
	local size = palette.ReferenceSize
	local item = self.selectedItem
	local spacing = size(5)
	local portraitSize = math.min(width, palette.SquareSize())
	local textWidth = item and math.max(1, width - portraitSize - spacing) or width

	self.preview:SetPos(width - portraitSize, 0)
	self.preview:SetSize(portraitSize, portraitSize)
	self.itemName:SetPos(0, 0)
	self.itemName:SetWide(textWidth)
	-- Measure wrapped labels in this pass before positioning the panels below them.
	self.itemName:SizeToContentsY()
	self.description:SetPos(0, self.itemName:GetTall() + size(2))
	self.description:SetWide(textWidth)
	self.description:SizeToContentsY()

	local textBottom = self.itemName:GetTall() + self.description:GetTall() + size(2)
	inspector.dividerY = math.max(textBottom, item and portraitSize or 0) + size(10)

	local contentTop = inspector.dividerY + size(9)
	local sideBySide = width >= size(140)
	local actionWidth = sideBySide and size(66) or width

	self.statsTitle:SetPos(0, contentTop)

	local statsY = contentTop + self.statsTitle:GetTall() + size(3)
	local statsWidth = sideBySide and (width - actionWidth - spacing) or width
	local statLines = {}
	-- Measure and draw the same lines so a selection change cannot reuse the old label height.
	for stat in (self.statsText or ""):gmatch("[^\n]+") do
		for _, line in ipairs(ix.util.WrapText(stat, statsWidth, STATS_FONT)) do
			statLines[#statLines + 1] = line
		end
	end

	surface.SetFont(STATS_FONT)
	local _, lineHeight = surface.GetTextSize("W")
	self.stats.lines = statLines
	self.stats.lineHeight = lineHeight
	local statsHeight = #statLines * lineHeight
	self.stats:SetPos(0, statsY)
	self.stats:SetSize(statsWidth, statsHeight)

	local statsBottom = statsY + statsHeight
	local actionsX = width - actionWidth
	local actionsY = sideBySide and contentTop or (statsBottom + spacing)

	self.actionsTitle:SetPos(actionsX, actionsY)
	actionsY = actionsY + self.actionsTitle:GetTall() + size(3)

	local buttonHeight = math.max(size(12), self.actionsTitle:GetTall())

	for _, button in ipairs(self.actionButtons) do
		button:SetPos(actionsX, actionsY)
		button:SetSize(actionWidth, buttonHeight)
		actionsY = actionsY + buttonHeight
	end

	-- the (hidden) actions header must not stretch the panel when there are no actions
	local actionsBottom = #self.actionButtons > 0 and actionsY or statsBottom
	local contentBottom = item and math.max(statsBottom, actionsBottom) or textBottom

	inspector:SetSize(width, contentBottom + INSPECTOR_BOTTOM_PADDING)
end

function PANEL:LayoutGrids()
	if (not IsValid(self.grid) or not self.grid.gridW or not IsValid(self.inventoryCanvas)) then
		return
	end

	local width = self.inventoryScroll:GetWide() - SCROLL_ALLOWANCE

	if (width <= GRID_PADDING) then
		return
	end

	local grids = {}
	local columns = self.grid.gridW

	for _, child in ipairs(self.inventoryCanvas:GetChildren()) do
		if (child.gridW and child != self.grid) then
			if (not child.PaintGridSlot) then
				self:StyleGrid(child)
			end

			if (child:IsVisible()) then
				grids[#grids + 1] = child
				columns = math.max(columns, child.gridW)
			end
		end
	end

	table.sort(grids, function(a, b) return (a.invID or 0) < (b.invID or 0) end)
	table.insert(grids, 1, self.grid)

	if (columns != self.layoutColumns) then
		self.layoutColumns = columns
		self:InvalidateLayout()
	end

	local pitch = self.gridPitch or ix.campaignInventory.GetGridPitch()
	local cell = math.Clamp(math.floor((width - GRID_PADDING) / math.max(columns, 1)), 1, pitch)

	local y = 0
	local storage = self.storagePanel
	local money = IsValid(storage) and storage.localMoney
	local dossier = self.characterDossier

	for _, grid in ipairs(grids) do
		ix.campaignInventory.SizeGrid(grid, cell)

		local x = math.max(0, width - grid:GetWide())
		grid:SetPos(x, y)
		local gridBottom = y + grid:GetTall()
		y = gridBottom + GRID_SPACING

		if (grid == self.grid) then
			if (IsValid(dossier)) then
				local right = x + GRID_SIDE_INSET + grid.gridW * cell
				local top = gridBottom - grid:GetPadding(4)
				local height = dossier:LayoutHEVSlots(self.inventoryCanvas, right, top, cell, grid.gridW, GetGutter())
				if (height > 0) then y = top + height + GRID_SPACING end
			end
			if (IsValid(money)) then
				money:SetPos(x + GRID_SIDE_INSET, y)
				money:SetWide(grid:GetWide() - GRID_PADDING)
				y = y + money:GetTall() + GRID_SPACING
			end
		end
	end
end

function PANEL:PerformLayout(width, height)
	if (not IsValid(self.inventoryScroll) or not IsValid(self.inspectorScroll)) then
		return
	end

	local scale = ix.campaignMenu.ReferenceSize
	local gap = scale(5)
	local columns = self.layoutColumns or (IsValid(self.grid) and self.grid.gridW) or 6
	local pitch = ix.campaignInventory.GetGridPitch()
	local available = math.max(1, width - scale(153))
	local cell = math.Clamp(math.floor((available - INVENTORY_CHROME) / columns), 1, pitch)
	local inventoryWidth = math.min(columns * cell + INVENTORY_CHROME, available)
	local headerHeight = scale(20)
	local storage = self.storagePanel
	local storageColumns = IsValid(storage) and IsValid(storage.grid) and storage.grid.gridW

	if (storageColumns) then
		storageColumns = math.max(4, storageColumns)

		-- inventory and storage grids each carry their own chrome
		local gridWidth = width - gap - INVENTORY_CHROME * 2
		cell = math.Clamp(math.floor(gridWidth / (columns + storageColumns)), 1, pitch)
		inventoryWidth = columns * cell + INVENTORY_CHROME

		local storageWidth = math.max(1, width - inventoryWidth - gap)
		storage:SetPos(0, 0)
		storage:SetSize(storageWidth, height)
		headerHeight = storage:LayoutStorage(storageWidth, height, headerHeight, cell)
	end

	local inventoryX = width - inventoryWidth

	if (not storageColumns) then
		local inspectorTop = scale(25)
		local inspectorWidth = math.max(1, inventoryX - gap)

		self.inspectorScroll:SetPos(0, inspectorTop)
		self.inspectorScroll:SetSize(inspectorWidth, math.max(1, height - inspectorTop))
		self:LayoutInspector(math.max(1, inspectorWidth - INSPECTOR_SCROLL_ALLOWANCE))
	end

	-- despite the name, this is the cell size currently in use; LayoutGrids never exceeds it
	self.gridPitch = cell

	self.inventoryHeading:SetPos(inventoryX, 0)
	self.inventoryHeading:SetSize(inventoryWidth, headerHeight)
	self.inventoryScroll:SetPos(inventoryX, headerHeight)
	self.inventoryScroll:SetSize(inventoryWidth, math.max(1, height - headerHeight))
	self:LayoutGrids()
end

function PANEL:Think()
	local now = RealTime()

	if (now >= (self.nextItemRefresh or 0)) then
		self:RefreshSelection()
	end

	if (now >= (self.nextGridRefresh or 0)) then
		self.nextGridRefresh = now + 0.1
		if (not self.inventory) then
			local character = LocalPlayer():GetCharacter()
			local inventory = character and character:GetInventory()
			if (inventory) then
				self.character, self.inventory = character, inventory
				self.grid:SetInventory(inventory)
				self:InvalidateLayout()
			end
		end
		self:UpdateEquipmentMoves()
		self:LayoutGrids()
	end
end

function PANEL:OnRemove()
	if (ix.gui.inv1 == self.grid) then
		ix.gui.inv1 = nil
	end

	self:SetMenuActive(false)
end

vgui.Register("ixSchemaInventoryView", PANEL, "Panel")
