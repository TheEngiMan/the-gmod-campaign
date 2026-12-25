-- Keep every unit's database ID and item data. The grid shows one representative
-- per occupied cell, so crafting, selling, equipping and consuming still use one unit.
Schema.inventoryStackLimit = 5

local itemStackLimits = {
	medkit = 1,
	stim = 1,
	health_vial = 3,
	long_jump_module = 1
}

function Schema:GetInventoryItemStackLimit(item)
	if (item.outfitCategory or (item.isWeapon and item.base ~= "base_medical_weapon")) then return 1 end
	return itemStackLimits[item.uniqueID] or self.inventoryStackLimit
end

local function SameValue(first, second)
	if (first == second) then return true end
	if (not istable(first) or not istable(second)) then return false end
	for k, v in pairs(first) do
		if (not SameValue(v, second[k])) then return false end
	end
	for k in pairs(second) do
		if (first[k] == nil) then return false end
	end
	return true
end

function Schema:CanStackInventoryItems(first, second, data)
	if (not istable(first) or not istable(second) or first.uniqueID ~= second.uniqueID
		or first.width ~= 1 or first.height ~= 1 or second.width ~= 1 or second.height ~= 1
		or self:GetInventoryItemStackLimit(first) == 1 or self:GetInventoryItemStackLimit(second) == 1
		or first.isBag or first.base == "base_bags") then
		return false
	end
	if (first.gridX == 0 or first:GetData("equip", false)
		or (data or second.data or {}).equip) then return false end
	local incoming = data or second.data or {}
	local existing = first.data or {}
	for key, value in pairs(existing) do
		if (key ~= "equip" and key ~= "equipmentRowSlot" and key ~= "hotbarSlot"
			and not SameValue(incoming[key], value)) then return false end
	end
	for key in pairs(incoming) do
		if (key ~= "equip" and key ~= "equipmentRowSlot" and key ~= "hotbarSlot" and existing[key] == nil) then return false end
	end
	return true
end
