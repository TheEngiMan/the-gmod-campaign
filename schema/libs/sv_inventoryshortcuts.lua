local shortcuts = ix.inventory.shortcuts
local message = "ixCampaignInventoryShortcut"
util.AddNetworkString(message)

local function GetStorage(client)
	local storage = client.ixOpenStorage
	local info = storage and storage.storageInfo
	if (info and IsValid(info.entity) and storage:OnCheckAccess(client)) then return storage end
end

local function GetCell(client, personal, storage, id, x, y, equipmentID)
	local inventory = ix.item.inventories[id]
	if (not inventory or id == 0 or not inventory:OnCheckAccess(client)) then return end
	local info = inventory.storageInfo
	local inStorage = storage and info and info.entity == storage.storageInfo.entity
	if (inventory ~= personal and inventory.owner ~= client:GetCharacter():GetID() and not inStorage) then return end
	if (x == 0) then
		if (inventory == personal and y == 0 and equipmentID) then
			local item = (inventory.slots[0] or {})[equipmentID]
			if (item) then return {inventory = inventory, x = 0, y = 0, items = {item}} end
		end
		return
	elseif (x > inventory.w or y < 1 or y > inventory.h) then
		return
	end
	return {inventory = inventory, x = x, y = y, items = inventory:GetCellItems(x, y)}
end

local function SameCell(first, second)
	return second and first.inventory == second.inventory and first.x == second.x and first.y == second.y
end

local function Matches(cell, id, count)
	local item = cell and cell.items[1]
	return cell and #cell.items == count and (item and item.id or 0) == id
end

local function CanMove(client, item, source, target)
	if (item.invID ~= source.id or item:GetData("equip", false) or item.width ~= 1 or item.height ~= 1) then return false end
	local playerID, characterID = item:GetPlayerID(), item:GetCharacterID()
	local character = client:GetCharacter()
	if (not item.bAllowMultiCharacterInteraction and playerID == client:SteamID64()
		and characterID and characterID ~= character:GetID()) then return false end
	if (hook.Run("CanPlayerInteractItem", client, "transfer", item.id, {}) == false
		or hook.Run("CanTransferItem", item, source, target) == false) then return false end
	if (source == target) then return not item.CanTransfer or item:CanTransfer(source, nil) ~= false end

	local info = target.storageInfo
	if (info and info.data and info.data.withdrawOnly) then return false end
	local owner = target:GetOwner()
	if (not item.bAllowMultiCharacterInteraction and IsValid(owner) and owner:GetCharacter()
		and playerID == owner:SteamID64() and characterID ~= owner:GetCharacter():GetID()) then return false end
	if (hook.Run("CanTransferItem", item, ix.item.inventories[0], target) == false) then return false end
	return (target.OnAuthorizeTransfer and target:OnAuthorizeTransfer(client, source, item))
		or not item.CanTransfer or item:CanTransfer(source, target) ~= false
end

local function Fits(target, items, amount, replacing)
	local first = items[1]
	local inventory, x, y = target.inventory, target.x, target.y
	local resident = not replacing and target.items[1]
	local reserved = inventory.stackReservations and inventory.stackReservations[x + y * 64]
	if (replacing and reserved) then return false end
	if (not replacing and not inventory:CanPlaceItem(first, first.data, x, y, amount)) then return false end
	if ((resident and #target.items or 0) + amount > inventory:GetItemStackLimit(first)) then return false end
	if (resident) then
		for index = 1, amount do
			if (not Schema:CanStackInventoryItems(resident, items[index])) then return false end
		end
	end
	return true
end

local function MoveUnits(client, source, target, amount, swap)
	if (not Fits(target, source.items, amount, swap)
		or (swap and not Fits(source, target.items, #target.items, true))) then return false end

	local moves = {}
	local function AddMoves(from, to, count)
		for index = 1, count do
			local item = from.items[index]
			if (not CanMove(client, item, from.inventory, to.inventory)) then return false end
			moves[#moves + 1] = {item = item, from = from.inventory, to = to}
		end
		return true
	end
	if (not AddMoves(source, target, amount) or (swap and not AddMoves(target, source, #target.items))) then return false end

	-- Remove every outgoing unit before filling either cell. Both sides of a swap
	-- are validated above so a rejected transfer never removes the other stack.
	local crossingInventories = source.inventory ~= target.inventory
	for _, move in ipairs(moves) do
		move.from:Remove(move.item.id, not crossingInventories, true, true)
	end
	for _, move in ipairs(moves) do
		local item, cell = move.item, move.to
		local inventory, x, y = cell.inventory, cell.x, cell.y
		item.invID = inventory.id
		inventory:PlaceUnit(item, x, y)

		local assignOwner = crossingInventories and not item.bAllowMultiCharacterInteraction
			and (not item:GetPlayerID() or not item:GetCharacterID())
		if (assignOwner or not inventory.noSave) then
			local query = mysql:Update("ix_items")
			if (not inventory.noSave) then
				query:Update("inventory_id", inventory.id)
				query:Update("x", x)
				query:Update("y", y)
			end
			if (assignOwner) then
				item.characterID = client:GetCharacter():GetID()
				item.playerID = client:SteamID64()
				query:Update("character_id", item.characterID)
				query:Update("player_id", item.playerID)
			end
			query:Where("item_id", item.id)
			query:Execute()
		end
	end
	for _, move in ipairs(moves) do
		local cell, item = move.to, move.item
		cell.inventory:SendSlot(cell.x, cell.y, item)
		if (crossingInventories) then
			if (item.OnTransferred) then item:OnTransferred(move.from, cell.inventory) end
			hook.Run("OnItemTransferred", item, move.from, cell.inventory)
		end
	end
	return true
end

local function FindRoom(inventory, source, amount, excluded)
	for y = 1, inventory.h do
		for x = 1, inventory.w do
			if (inventory:CanPlaceItem(source.items[1], source.items[1].data, x, y, amount)) then
				local target = {inventory = inventory, x = x, y = y}
				if (not SameCell(target, excluded)) then
					target.items = inventory:GetCellItems(x, y)
					return target
				end
			end
		end
	end
end

local function TransferToGrid(client, source, inventory, excluded)
	local amount = #source.items
	local target = FindRoom(inventory, source, amount, excluded)
	if (target and MoveUnits(client, source, target, amount)) then return end

	-- Use available room even when a full stack cannot fit in a single slot.
	for _, item in ipairs(source.items) do
		local unit = {inventory = source.inventory, x = source.x, y = source.y, items = {item}}
		target = FindRoom(inventory, unit, 1, excluded)
		if (target) then MoveUnits(client, unit, target, 1) end
	end
end

local function QuickMove(client, source, personal, storage, held)
	local item = source.items[1]
	if (item:GetData("equip", false) or SameCell(source, held)) then return end
	local info = source.inventory.storageInfo
	local inStorage = info and info.entity == storage.storageInfo.entity
	local destination = inStorage and personal or storage
	if (destination ~= source.inventory) then TransferToGrid(client, source, destination, held) end
end

local function ReadCell(client, personal, storage, equipment)
	local id, x, y = net.ReadUInt(32), net.ReadUInt(6), net.ReadUInt(6)
	local itemID, count = net.ReadUInt(32), net.ReadUInt(16)
	local cell = GetCell(client, personal, storage, id, x, y, equipment and itemID)
	if (Matches(cell, itemID, count)) then return cell end
end

net.Receive(message, function(_, client)
	local request, action = net.ReadUInt(16), net.ReadUInt(3)
	local character = client:GetCharacter()
	local personal = character and character:GetInventory()
	local storage = GetStorage(client)
	local storageID = net.ReadUInt(32)
	local dropping = action == shortcuts.dropOne or action == shortcuts.dropStack
	local source = personal and ReadCell(client, personal, storage, dropping)
	local target = personal and ReadCell(client, personal, storage)
	local item = source and source.items[1]
	local result = false

	if (item and client:Alive() and not client:IsRestricted()) then
		if (action == shortcuts.move or action == shortcuts.placeOne) then
			if (target and not SameCell(source, target)) then
				local resident = target.items[1]
				local merge = resident and Schema:CanStackInventoryItems(resident, item)
				local swap = resident ~= nil and not merge
				local moveOne = action == shortcuts.placeOne or source.inventory:GetItemStackLimit(item) == 1
				local amount = not swap and moveOne and 1 or #source.items
				if (merge) then
					local reservations = target.inventory.stackReservations
					local reserved = reservations and reservations[target.x + target.y * 64]
					local available = target.inventory:GetItemStackLimit(resident) - #target.items
						- (reserved and reserved.count or 0)
					amount = math.min(amount, available)
				end
				if (amount > 0) then result = MoveUnits(client, source, target, amount, swap) end
			end
		elseif (action == shortcuts.quickMove) then
			if (storage and storageID == storage.id) then
				QuickMove(client, source, personal, storage, target)
			end
		elseif (dropping) then
			local amount = action == shortcuts.dropOne and 1 or #source.items
			for index = 1, amount do
				local unit = source.items[index]
				ix.item.PerformInventoryAction(client, "drop", unit.id, source.inventory.id, {})
			end
		end
	end

	net.Start(message)
		net.WriteUInt(request, 16)
		net.WriteBool(result)
	net.Send(client)
end)
