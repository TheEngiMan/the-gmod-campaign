local function SetSingleCell(item)
	item.width = 1
	item.height = 1
end

function Schema:OnItemRegistered(item)
	SetSingleCell(item)
end

function Schema:InitializedPlugins()
	-- Framework items load before the schema can receive registration hooks.
	for _, registry in ipairs({ix.item.base, ix.item.list, ix.item.instances}) do
		for _, item in pairs(registry) do
			SetSingleCell(item)
		end
	end

	if (SERVER) then
		-- On a live reload, old large items still occupy their secondary cells.
		-- Saved rows contain only anchors, so a cold restore needs no migration.
		for _, inventory in pairs(ix.item.inventories) do
			for x, column in pairs(inventory.slots or {}) do
				if (x > 0) then
					for y, item in pairs(column) do
						if (istable(item) and item.gridX and item.gridY and (x != item.gridX or y != item.gridY)) then
							column[y] = nil
						end
					end
				end
			end
			if (inventory.GetItems and inventory.slots) then
				for _, item in pairs(inventory:GetItems(true)) do
					if (item.gridX and item.gridX > 0 and item:GetData("equip", false)) then
						self:InventoryEquipmentChanged(inventory, item)
					end
				end
				inventory:NormalizeStackSizes()
				self:InventoryEquipmentRestored(inventory)
			end
		end
	end
end

-- called when the client wants to view the combine data for the given target
function Schema:CanPlayerViewData(client, target)
	return client:IsCombine() and (!target:IsCombine() and target:Team() != FACTION_ADMIN)
end

-- called when the client wants to edit the combine data for the given target
function Schema:CanPlayerEditData(client, target)
	return client:IsCombine() and (!target:IsCombine() and target:Team() != FACTION_ADMIN)
end

function Schema:CanPlayerViewObjectives(client)
	return client:IsCombine()
end

function Schema:CanPlayerEditObjectives(client)
	if (!client:IsCombine() or !client:GetCharacter()) then
		return false
	end

	local bCanEdit = false
	local name = client:GetCharacter():GetName()

	for k, v in ipairs({"OfC", "EpU", "DvL", "SeC"}) do
		if (self:IsCombineRank(name, v)) then
			bCanEdit = true
			break
		end
	end

	return bCanEdit
end

function Schema:CanDrive()
	return false
end

local function BlockMarkIIISprint(client, command)
	if (not IsValid(client) or client:GetMoveType() ~= MOVETYPE_WALK) then return end
	if (client:IsHEVSprintBlocked()) then
		command:RemoveKey(IN_SPEED)
	end
end

function Schema:StartCommand(client, command)
	BlockMarkIIISprint(client, command)
end

if (CLIENT) then
	function Schema:CreateMove(command)
		-- Clear sprint input before client-side weapon prediction.
		BlockMarkIIISprint(LocalPlayer(), command)
	end
end

function Schema:Move(client, moveData)
	if (client:GetMoveType() ~= MOVETYPE_WALK or not client:Alive() or not client:GetCharacter()) then return end

	local multiplier = client:GetNetVar("outfitSpeedMultiplier", 1) * self:GetMedicalCarrySpeedMultiplier(client)
	local progress = client:GetLocalVar("equipmentProgress")
	if (progress and progress.slowMovement and CurTime() < progress.finish) then multiplier = multiplier * 0.25 end
	if (client:IsCriticallyInjured()) then multiplier = multiplier * 0.7 end
	if (self:IsWearingSuperheavyArmor(client)) then multiplier = multiplier * 0.7 end
	local blocksSprint = client:IsHEVSprintBlocked()
	if (multiplier == 1 and not blocksSprint) then return end

	local speed = moveData:GetMaxSpeed()
	local clientLimit = moveData:GetMaxClientSpeed()
	if (clientLimit > 0) then speed = math.min(speed, clientLimit) end
	if (blocksSprint) then speed = math.min(speed, client:GetWalkSpeed()) end
	-- Helix sets the slow-walk input separately from the movement speed limits.
	if (moveData:KeyDown(IN_WALK)) then
		local walkSpeed = client:GetWalkSpeed() * ix.config.Get("walkRatio")
		local movingForward = moveData:KeyDown(IN_FORWARD) or moveData:KeyDown(IN_BACK)
		local movingSideways = moveData:KeyDown(IN_MOVELEFT) or moveData:KeyDown(IN_MOVERIGHT)
		if (movingForward and movingSideways) then walkSpeed = walkSpeed * math.sqrt(2) end
		speed = math.min(speed, walkSpeed)
	end
	speed = speed * multiplier
	moveData:SetMaxSpeed(speed)
	moveData:SetMaxClientSpeed(speed)
end
