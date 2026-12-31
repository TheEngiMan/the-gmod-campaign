local shortcuts = ix.inventory.shortcuts
hook.Remove("HUDPaint", "ixCampaignItemHotbar")
local message = "ixCampaignInventoryShortcut"
local doubleClickTime = 0.27
local cursor, cursorIcon, pending, itemClick
local requestID = 0
local qDown = input.IsKeyDown(KEY_Q)

local function IsShiftDown()
	return input.IsKeyDown(KEY_LSHIFT) or input.IsKeyDown(KEY_RSHIFT)
end

local function SameCell(first, second)
	return first and second and first.inventory == second.inventory and first.x == second.x and first.y == second.y
end

local function GetCell(inventory, x, y)
	if (not inventory) then return end
	local items = inventory:GetCellItems(x, y)
	return {inventory = inventory, x = x, y = y, item = items[1], count = #items}
end

local function IsCurrent(cell)
	if (not cell) then return false end
	local current = GetCell(cell.inventory, cell.x, cell.y)
	return current.item == cell.item and current.count == cell.count
end

local function GetGridCell(grid, x, y)
	if (grid.bCampaignSlotStyle and not grid.viewOnly and grid.invID and x and y
		and x >= 1 and x <= grid.gridW and y >= 1 and y <= grid.gridH) then
		return GetCell(ix.item.inventories[grid.invID], x, y)
	end
end

local function SetCursor(cell)
	if (IsValid(cursorIcon)) then cursorIcon:Remove() end
	cursorIcon = nil
	cursor = cell and cell.item and cell or nil
end

function Schema:ClearInventoryShortcutCursor()
	SetCursor()
	itemClick = nil
	if (pending) then pending.onResult = nil end
end

local function WriteCell(cell)
	net.WriteUInt(cell and cell.inventory.id or 0, 32)
	net.WriteUInt(cell and cell.x or 0, 6)
	net.WriteUInt(cell and cell.y or 0, 6)
	net.WriteUInt(cell and cell.item and cell.item.id or 0, 32)
	net.WriteUInt(cell and cell.count or 0, 16)
end

local function Send(action, source, target, onResult)
	if (pending or not source or not source.item) then return end
	requestID = (requestID + 1) % 65536
	pending = {id = requestID, onResult = onResult, expires = RealTime() + 5}
	local storage = ix.gui.openedStorage

	net.Start(message)
		net.WriteUInt(requestID, 16)
		net.WriteUInt(action, 3)
		net.WriteUInt(IsValid(storage) and storage:GetStorageID() or 0, 32)
		WriteCell(source)
		WriteCell(target)
	net.SendToServer()
end

net.Receive(message, function()
	local id, success = net.ReadUInt(16), net.ReadBool()
	if (not pending or pending.id ~= id) then return end
	local callback = pending.onResult
	pending = nil
	if (success and callback) then callback() end
end)

local function Move(source, target, one)
	if (SameCell(source, target)) then
		SetCursor()
		return true
	end
	if (not IsCurrent(source) or not source.item or target.item and target.item:GetData("equip", false)) then return end
	local onResult
	if (source == cursor) then
		onResult = function()
			SetCursor(GetCell(source.inventory, source.x, source.y))
		end
	end
	Send(one and shortcuts.placeOne or shortcuts.move, source, target, onResult)
	return true
end

local function RunDefaultItemAction(item)
	if (Schema:GetEquipmentSlot(item)
		and ix.item.RunInventoryEquipmentAction(item, not item:GetData("equip", false))) then return true end

	local onlyAction
	for _, action in ipairs(ix.item.GetInventoryActions(item, item.invID)) do
		if (not action.options and action.key ~= "drop" and action.key ~= "take") then
			if (action.key:lower() == "use") then
				action.run()
				return true
			end
			onlyAction = onlyAction == nil and action or false
		end
	end
	if (onlyAction) then
		onlyAction.run()
		return true
	end
	return onlyAction
end

local function RunItemShortcut(item, code)
	if (code ~= MOUSE_LEFT or not RunDefaultItemAction(item)) then
		ix.item.OpenInventoryItemMenu(item, vgui.GetHoveredPanel(), item.invID, code == MOUSE_MIDDLE)
	end
	return true
end

local function Click(cell, code)
	if (not cell or hook.Run("CanPlayerViewInventory") == false) then return end
	local item = cell.item
	if (code == MOUSE_MIDDLE and item) then
		return RunItemShortcut(item, code)
	end
	if (code ~= MOUSE_LEFT and code ~= MOUSE_RIGHT) then return end
	if (pending) then return true end
	itemClick = nil
	if (item and IsShiftDown()) then
		if (code == MOUSE_RIGHT) then return RunItemShortcut(item, code) end
		if (IsValid(ix.gui.openedStorage) and not item:GetData("equip", false)) then
			if (not SameCell(cell, cursor)) then Send(shortcuts.quickMove, cell, cursor) end
			return true
		end
		if (not cursor) then return RunItemShortcut(item, code) end
	end

	if (cursor) then
		Move(cursor, cell, code == MOUSE_RIGHT)
		return true
	end
	if (code == MOUSE_RIGHT and item and not item:GetData("equip", false)) then
		SetCursor(cell)
		return true
	end
end

function Schema:PressInventoryShortcut(grid, x, y, code)
	return Click(GetGridCell(grid, x, y), code)
end

function Schema:PressEquippedItemShortcut(item, code)
	if (not item) then return end
	if (code ~= MOUSE_MIDDLE and not (IsShiftDown() and (code == MOUSE_LEFT or code == MOUSE_RIGHT))) then return end
	if (not pending and hook.Run("CanPlayerViewInventory") ~= false) then
		itemClick = nil
		return RunItemShortcut(item, code)
	end
	return true
end

function Schema:GetInventoryShortcutItem()
	if (not pending and IsCurrent(cursor)) then return cursor.item end
end

function Schema:PressInventoryBackground(code)
	if (code == MOUSE_LEFT and not pending and IsCurrent(cursor)) then
		Send(shortcuts.dropStack, cursor)
	end
end

function Schema:HasInventoryShortcutCursor()
	return cursor ~= nil
end

function Schema:ClickInventoryItem(icon, openMenu)
	local item = icon:GetItemTable()
	if (not item) then return end
	if (not itemClick or itemClick.icon ~= icon or itemClick.item ~= item or RealTime() > itemClick.expires) then
		itemClick = {icon = icon, item = item, openMenu = openMenu, expires = RealTime() + doubleClickTime}
		return openMenu
	end
	itemClick = nil

	local ran = RunDefaultItemAction(item)
	if (not ran and openMenu) then
		ix.item.OpenInventoryItemMenu(item, icon, item.invID)
	end
	return openMenu or ran ~= nil
end

function Schema:IsShortcutCursorSource(inventory, x, y)
	return cursor and cursor.inventory.id == inventory and cursor.x == x and cursor.y == y
end

local function GetHoveredCell()
	local panel = vgui.GetHoveredPanel()
	while (IsValid(panel)) do
		local parent = panel:GetParent()
		if (panel.bCampaignSlotStyle and panel.GetItemTable and not panel.gridW) then
			local item = panel:GetItemTable()
			local inventory = item and ix.item.inventories[item.invID]
			if (inventory and item.gridX == 0) then
				return {inventory = inventory, x = 0, y = 0, item = item, count = 1}
			end
		end
		if (panel.gridX and IsValid(parent)) then
			local cell = GetGridCell(parent, panel.gridX, panel.gridY)
			if (cell) then return cell end
		end
		panel = parent
	end
end

local function UpdateIcon(icon, item)
	local model = item.iconModel or item:GetModel() or "models/props_junk/popcan01a.mdl"
	local skin = item:GetSkin()
	if (icon.shortcutModel ~= model or icon.shortcutSkin ~= skin) then
		icon.shortcutModel, icon.shortcutSkin = model, skin
		icon:SetModel(model, skin)
	end
	if (item.PaintSandstormSpawnMenuIcon and item:PaintSandstormSpawnMenuIcon(icon)) then return end
	if (item.RebuildSandstormSpawnIcon) then item:RebuildSandstormSpawnIcon(icon) end
	local texture = item.exRender and ikon and ikon:GetIcon(item.uniqueID)
	icon.Icon:SetVisible(not texture)
	if (texture) then
		surface.SetMaterial(texture)
		surface.SetDrawColor(color_white)
		surface.DrawTexturedRect(0, 0, icon:GetWide(), icon:GetTall())
	end
end

function Schema:ThinkInventoryShortcuts(menu)
	local now = RealTime()
	if (pending and now >= pending.expires) then pending = nil end
	if (itemClick and now >= itemClick.expires) then
		local click = itemClick
		itemClick = nil
		if (click.openMenu and IsValid(click.icon) and click.icon:GetItemTable() == click.item) then
			ix.item.OpenInventoryItemMenu(click.item, click.icon, click.item.invID)
		end
	end

	local pressed = input.IsKeyDown(KEY_Q)
	if (pressed and not qDown and hook.Run("CanPlayerViewInventory") ~= false and not dragndrop.IsDragging()) then
		local focus = vgui.GetKeyboardFocus()
		if (not IsValid(focus) or not focus.IsEditing or not focus:IsEditing()) then
			local control = input.IsKeyDown(KEY_LCONTROL) or input.IsKeyDown(KEY_RCONTROL)
			Send(control and shortcuts.dropStack or shortcuts.dropOne, GetHoveredCell() or cursor)
		end
	end
	qDown = pressed

	if (not cursor) then return end
	if (not pending and not IsCurrent(cursor)) then
		SetCursor()
		return
	end

	if (not IsValid(cursorIcon)) then
		cursorIcon = menu:Add("SpawnIcon")
		cursorIcon:SetZPos(32767)
		cursorIcon:SetMouseInputEnabled(false)
		cursorIcon:SetKeyboardInputEnabled(false)
		cursorIcon.Paint = function(icon)
			UpdateIcon(icon, cursor.item)
		end
		cursorIcon.PaintOver = function(_, w, h)
			if (cursor.count > 1) then
				draw.SimpleText(cursor.count, "ixCampaignItemHeading", w - 5, h - 4, color_white,
					TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)
			end
		end
	end
	local size = ix.campaignMenu.ReferenceSize(48)
	local x, y = menu:LocalCursorPos()
	cursorIcon:SetSize(size, size)
	cursorIcon:SetPos(x - size * 0.5, y - size * 0.5)
end
