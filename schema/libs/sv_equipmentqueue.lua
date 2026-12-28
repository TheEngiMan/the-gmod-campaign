local equipmentDelay = 0.5
local outfitDelay = 4
local equipmentActions = {Equip = true, AEquip = true, EquipUn = false, BUnequip = false, LowerVisor = true}

function Schema:SetEquipmentProgress(client, item, equip, start, finish)
	local label = (equip and "Equipping " or "Unequipping ") .. item:GetName()
	local progress = {text = label, start = start, finish = finish, slowMovement = equip and finish > start + equipmentDelay}
	client:SetLocalVar("equipmentProgress", progress)
	return progress
end

function Schema:ClearEquipmentProgress(client, progress)
	if (progress and client:GetLocalVar("equipmentProgress") == progress and CurTime() < progress.finish) then
		client:SetLocalVar("equipmentProgress", nil)
	end
end

local function StartMaskAnimation(client, item, removing)
	local model = item:GetModel()
	if (not model or not file.Exists(model, "GAME") or not file.Exists("models/bmbs/c_hands.mdl", "GAME")) then return end

	local previous = client:GetActiveWeapon()
	local weapon = client:Give("ix_mask_equip", true)
	if (not IsValid(weapon)) then return end

	weapon.ixEquipOwner = client
	weapon.ixEquipCharacter = client:GetCharacter()
	weapon.ixEquipItem = item
	weapon.BMBSPreviousWeapon = previous
	weapon:SetNW2String("ixMaskEquipModel", model)
	weapon:SetNW2Bool("ixMaskUnequipping", removing)
	client:SelectWeapon(weapon:GetClass())

	local holsterUntil = IsValid(previous) and previous.GetHolsterTo and previous:GetHolsterTo() == weapon
		and previous.GetHolsterAt and previous:GetHolsterAt()
	local switchTimeout = math.max(0.75, (holsterUntil or CurTime()) - CurTime() + 0.75)
	timer.Simple(switchTimeout, function()
		if (IsValid(weapon) and weapon:GetNW2Float("ixMaskEquipStart", 0) <= 0) then weapon:Remove() end
	end)

	return weapon
end

local function ClearEquipmentQueue(client)
	client.ixEquipmentQueue = nil
	client:SetLocalVar("equipmentQueue", nil)
	client:SetLocalVar("equipmentProgress", nil)
end

function Schema:PrePlayerDowned(client)
	ClearEquipmentQueue(client)
end

local function SyncEquipmentQueue(client, queue)
	local pending
	if (#queue > 0) then
		pending = {}
		for index, request in ipairs(queue) do
			local data = istable(request.data) and request.data
			pending[index] = {
				id = request.item.id,
				equip = request.equip,
				row = data and isnumber(data.equipmentRowSlot) and data.equipmentRowSlot or nil,
				hevSlot = data and isnumber(data.hevSlot) and data.hevSlot or nil
			}
		end
	else
		client.ixEquipmentQueue = nil
	end
	client:SetLocalVar("equipmentQueue", pending)
end

local function IsCurrent(request)
	local item = request.item
	return ix.item.instances[item.id] == item and item.invID == request.invID and not IsValid(item.entity)
end

function Schema:GetDisplacedEquipment(inventory, incoming, action)
	local displaced = {}
	for _, item in pairs(inventory:GetItems()) do
		if (item:GetData("equip", false) and self:DoesEquipmentConflict(incoming, item, action)) then
			displaced[#displaced + 1] = item
		end
	end
	return displaced
end

local function PlanSwapRemovals(inventory, request, displaced)
	-- Find return cells without changing the real inventory. An occupied inventory
	-- can use the incoming item's footprint once the replacement is equipped.
	local grid = setmetatable({slots = {}}, {__index = inventory})
	for x = 1, inventory.w do
		grid.slots[x] = {}
		for y, occupant in pairs(inventory.slots[x] or {}) do
			grid.slots[x][y] = occupant
		end
	end

	local steps, waiting = {}, {}
	local function addStep(item, x, y)
		steps[#steps + 1] = {
			item = item,
			action = item.functions.EquipUn and "EquipUn" or "BUnequip",
			equip = false,
			inventory = inventory,
			invID = inventory.id,
			data = x and {inventory = inventory.id, x = x, y = y} or {},
			replacement = request
		}
	end

	local function reserve(item)
		local x, y = grid:FindEmptySlot(item.width, item.height, true)
		if (not x) then return false end
		for column = x, x + item.width - 1 do
			for row = y, y + item.height - 1 do
				grid.slots[column][row] = item
			end
		end
		addStep(item, x, y)
		return true
	end

	for _, item in ipairs(displaced) do
		if (not (item.functions.EquipUn or item.functions.BUnequip)) then return end
		if (item.gridX ~= 0) then
			addStep(item)
		elseif (not reserve(item)) then
			waiting[#waiting + 1] = item
		end
	end
	if (#waiting == 0) then return steps end

	local incoming = request.item
	if (incoming.invID ~= inventory.id or (incoming.gridX or 0) < 1) then return end
	for x = incoming.gridX, incoming.gridX + incoming.width - 1 do
		for y = incoming.gridY, incoming.gridY + incoming.height - 1 do
			if (grid.slots[x][y] == incoming and not (inventory.stackReservations and inventory.stackReservations[x + y * 64])) then
				grid.slots[x][y] = nil
			end
		end
	end
	for _, item in ipairs(waiting) do
		if (not reserve(item)) then return end
	end
	return steps
end

local function PlanEquipmentSwap(client, request, displaced)
	local groups = {}
	for _, item in ipairs(displaced) do
		local id = item.invID
		groups[id] = groups[id] or {}
		table.insert(groups[id], item)
	end

	local steps = {}
	for id, group in SortedPairs(groups) do
		local inventory = ix.item.inventories[id]
		if (not inventory or not inventory:OnCheckAccess(client)) then return end
		table.sort(group, function(first, second)
			local firstArea, secondArea = first.width * first.height, second.width * second.height
			if (firstArea ~= secondArea) then return firstArea > secondArea end
			return first.id < second.id
		end)
		local removals = PlanSwapRemovals(inventory, request, group)
		if (not removals) then return end
		for _, step in ipairs(removals) do steps[#steps + 1] = step end
	end
	return steps
end

function Schema:CanReturnEquipmentAfterSwap(client, item, inventory)
	local queue = client.ixEquipmentQueue
	local step = queue and queue.running
	if (not step or step.item ~= item or not step.replacement or not IsCurrent(step.replacement)) then return end
	local data = step.data
	local incoming = step.replacement.item
	return data.x and inventory.id == incoming.invID and inventory:CanItemFit(data.x, data.y, item.width, item.height, incoming)
end

function Schema:QueueInventoryEquipmentAction(client, action, item, inventory, data)
	local equip = equipmentActions[action]
	if (equip == nil or IsValid(item.entity)) then return end
	if (not client:Alive()) then return true end

	local queue = client.ixEquipmentQueue
	local running = queue and queue.running
	if (running and running.item == item and running.action == action) then
		local main = queue.character:GetInventory()
		if (equip and (item.outfitCategory or item.isWeapon) and main) then
			local displaced = self:GetDisplacedEquipment(main, item, action)
			if (#displaced > 0) then
				if (item.isWeapon) then
					local definition = item.class and weapons.Get(item.class)
					local registered = item.class and list.Get("Weapon")[item.class]
					if ((not definition and not registered)
						or (item.isSandstormWeapon and not item:IsSupportedSandstormWeapon(definition))) then
						client:Notify("This weapon is unavailable.")
						return true
					end
					if (definition and definition.AdminOnly and not client:IsAdmin()) then return true end
					local held = client:GetWeapon(item.class)
					if (item.isSandstormWeapon and IsValid(held) and not table.HasValue(displaced, held.ixItem)) then
						client:Notify("You already have this weapon equipped.")
						return true
					end
				end
				local reason = hook.Run("GetEquipmentSwapBlockReason", client, item)
				local steps = not reason and PlanEquipmentSwap(client, running, displaced)
				if (not steps) then
					if (reason) then client:Notify(reason) else client:NotifyLocalized("noFit") end
					return true
				end
				-- Reuse the elapsed delay for gear that has the shorter removal timer.
				if (self:GetEquipmentSlot(steps[1].item) ~= "outfit") then
					steps[1].readyAt = running.readyAt
				end
				if (not item.isWeapon) then running.readyAt = nil end
				for index, step in ipairs(steps) do table.insert(queue, index, step) end
				running.deferred = true
				return true
			end
		elseif (not equip and not item.maskEquipAnimation and not running.removalStarted) then
			local weapon = hook.Run("StartEquipmentRemovalAnimation", client, item)
			if (IsValid(weapon)) then
				running.removalStarted = true
				running.deferred = true
				return true
			end
		end
		if (item.maskEquipAnimation and not running.maskAnimationStarted) then
			local weapon = StartMaskAnimation(client, item, not equip)
			if (IsValid(weapon)) then
				running.maskAnimationStarted = true
				running.maskAnimationWeapon = weapon
				running.deferred = true
				return true
			end
		end
		if (running.waitingForOutfitSwap) then
			-- The shorter delay was for removing gear that no longer blocks the outfit.
			running.waitingForOutfitSwap = nil
			running.readyAt = nil
			running.deferred = true
			return true
		end
		return
	end

	if (not queue) then
		queue = {character = client:GetCharacter()}
		client.ixEquipmentQueue = queue
	end
	for _, request in ipairs(queue) do
		if (request.item == item and request.action == action) then return true end
	end
	local request = {item = item, action = action, equip = equip, inventory = inventory, invID = item.invID, data = data}
	if (not equip and hook.Run("CanInterruptEquipmentAnimation", client, item)) then
		table.insert(queue, 1, request)
	else
		queue[#queue + 1] = request
	end
	SyncEquipmentQueue(client, queue)
	return true
end

function Schema:PlayerPostThink(client)
	local queue = client.ixEquipmentQueue
	if (not queue) then return end
	if (client.ixCampaignDowned or not client:Alive() or client:GetCharacter() ~= queue.character) then
		ClearEquipmentQueue(client)
		return
	end

	local changed = false
	for index = #queue, 1, -1 do
		local request = queue[index]
		local replacement = request.replacement
		if (not IsCurrent(request) or (replacement and not IsCurrent(replacement))) then
			self:ClearEquipmentProgress(client, request.progress)
			if (IsValid(request.maskAnimationWeapon)) then request.maskAnimationWeapon:Remove() end
			table.remove(queue, index)
			changed = true
		end
	end
	if (changed) then SyncEquipmentQueue(client, queue) end
	local request = queue[1]
	if (not request) then return end

	local now = CurTime()
	local busy = IsValid(request.maskAnimationWeapon) or hook.Run("IsEquipmentAnimationPlaying", client)
	local interrupt = busy and not request.equip and not request.removalStarted
		and hook.Run("CanInterruptEquipmentAnimation", client, request.item)
	if (busy and not interrupt) then
		queue.resumeAt = now + engine.TickInterval()
		return
	end
	if (not interrupt and queue.resumeAt and now <= queue.resumeAt) then return end
	if (not request.readyAt) then
		local outfit = self:GetEquipmentSlot(request.item) == "outfit"
		if (request.equip and outfit) then
			local main = queue.character:GetInventory()
			request.waitingForOutfitSwap = main and #self:GetDisplacedEquipment(main, request.item, request.action) > 0
		end
		local delay = outfit and not request.waitingForOutfitSwap and outfitDelay or equipmentDelay
		request.readyAt = now + delay
		if (request.equip and request.item.GetOutfitModel and delay == outfitDelay) then
			client:EmitSound("foley/inventory/choreo_foley_jacket3.wav", 60)
		end
		if (request.action ~= "LowerVisor") then
			request.progress = self:SetEquipmentProgress(client, request.item, request.equip, now, request.readyAt)
		end
	end
	if (now < request.readyAt) then return end

	local replacement = request.replacement
	if (not replacement or replacement.inventory:OnCheckAccess(client)) then
		queue.running = request
		ix.item.PerformInventoryAction(client, request.action, request.item.id, request.inventory.id, request.data)
		queue.running = nil
	end
	if (request.deferred) then
		request.deferred = nil
		SyncEquipmentQueue(client, queue)
		return
	end

	table.remove(queue, 1)
	if (replacement and request.item:GetData("equip", false)) then
		-- A failed removal must also cancel the replacement it was preparing.
		for index = #queue, 1, -1 do
			if (queue[index] == replacement or queue[index].replacement == replacement) then
				table.remove(queue, index)
			end
		end
	end
	SyncEquipmentQueue(client, queue)
end
