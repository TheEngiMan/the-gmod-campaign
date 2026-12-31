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
	local inventoryType = ix.item.inventoryTypes[item.uniqueID]
	if (item.isBag or item.base == "base_bags" or (inventoryType and inventoryType.isBag)) then return 1 end

	local sandstormGrenade = item.isSandstormWeapon and item.isGrenade
	if (item.outfitCategory or (item.isWeapon and not sandstormGrenade and item.base ~= "base_medical_weapon")) then
		return 1
	end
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

local function IsStackData(key, sandstormGrenade)
	return key ~= "equip" and key ~= "equipmentRowSlot" and key ~= "hotbarSlot"
		and not (sandstormGrenade and (key == "sandstorm" or key == "ammo"))
end

function Schema:CanStackInventoryItems(first, second, data)
	if (not istable(first) or not istable(second) or first.uniqueID ~= second.uniqueID
		or first.width ~= 1 or first.height ~= 1 or second.width ~= 1 or second.height ~= 1
		or self:GetInventoryItemStackLimit(first) == 1 or self:GetInventoryItemStackLimit(second) == 1) then
		return false
	end
	if (first.gridX == 0 or first:GetData("equip", false)
		or (data or second.data or {}).equip) then return false end
	local incoming = data or second.data or {}
	local existing = first.data or {}
	local sandstormGrenade = first.isSandstormWeapon and first.isGrenade
	if (sandstormGrenade and first:GetStoredThrowables(existing) ~= second:GetStoredThrowables(incoming)) then
		return false
	end
	for key, value in pairs(existing) do
		if (IsStackData(key, sandstormGrenade) and not SameValue(incoming[key], value)) then return false end
	end
	for key in pairs(incoming) do
		if (IsStackData(key, sandstormGrenade) and existing[key] == nil) then return false end
	end
	return true
end
