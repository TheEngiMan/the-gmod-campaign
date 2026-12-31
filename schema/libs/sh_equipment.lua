Schema.equipmentRowSize = 7

local outfitExtraSlots = {headgear = true, face = true}
local hevExtraSlots = {headgear = true, face = true, outfit = true}
local vestExtraSlots = {outfit = true}
local noExtraSlots = {}
local accessorySlots = {"bag", "satchel", "patch", "ifak", "radio"}

if (CLIENT) then
	function Schema:PaintArmorDurability(item, w, h)
		local maximum = item:GetMaxArmorDurability()
		if (not maximum and not item.gasMaskFilter) then return end

		local size = math.min(w, h)
		local margin = math.max(2, math.Round(size * 0.06))
		local width = math.max(2, math.Round(size * 0.045))
		local height = h - margin * 2
		if (height <= 0) then return end

		if (maximum) then
			local fill = math.Round(height * item:GetArmorDurability() / maximum)
			surface.SetDrawColor(35, 31, 28, 230)
			surface.DrawRect(margin, margin, width, height)
			surface.SetDrawColor(180, 164, 130, 255)
			surface.DrawRect(margin, margin + height - fill, width, fill)
		end
		if (item.gasMaskFilter) then
			local x = maximum and margin + width + 2 or margin
			local fill = math.Round(height * self:GetGasMaskFilterCharge(item) / self:GetGasMaskMaxFilterCharge(item))
			surface.SetDrawColor(20, 28, 21, 230)
			surface.DrawRect(x, margin, width, height)
			surface.SetDrawColor(44, 99, 55, 255)
			surface.DrawRect(x, margin + height - fill, width, fill)
		end
	end
end

local function GetWornArmorClass(client)
	local vest = client:GetNW2Entity("BMBS_GUARD_VEST")
	if (IsValid(vest) and vest:GetNWInt("BMBS_ArmorStage", 0) > 0) then
		return vest:GetClass()
	end
end

function Schema:IsWearingSuperheavyArmor(client)
	return GetWornArmorClass(client) == "item_guard_vest_superheavy"
end

function Schema:GetBodygroupHelmet(client)
	local item = ix.item.instances[client:GetNetVar("bodygroupHelmet")]
	if item and item.bodygroupHeadResistance and item:GetData("equip", false) and item:CanWearClothing(client) then
		return item
	end
end

function Schema:GetMedicalCarrySpeedMultiplier(client)
	local helmet = self:GetBodygroupHelmet(client)
	if not helmet or not helmet.medicalCarrySpeedMultiplier then return 1 end

	local weapon = client:GetActiveWeapon()
	if not IsValid(weapon) then return 1 end

	local dose = ix.item.instances[weapon:GetNWInt("ixMedicalDoseItemID", 0)]
	if dose and dose:IsEquippedMedicalDose() then
		return helmet.medicalCarrySpeedMultiplier
	end
	if weapon.IsHoldingObject and client:GetLocalVar("holdingMedicalItem", false) then
		return helmet.medicalCarrySpeedMultiplier
	end
	return 1
end

function Schema:GetStaminaCostMultiplier(client)
	if (client:GetHEVSuitMark() == "IV") then return 0 end

	local armorClass = GetWornArmorClass(client)
	if (armorClass == "item_guard_vest_superheavy") then return 1.5 end
	if (armorClass == "item_guard_vest_heavy") then return 1.25 end
end

local function HasOutfitCategory(item, category)
	local categories = item.outfitCategory
	return categories == category or (istable(categories) and table.HasValue(categories, category))
end

function Schema:GetClothingModelFamily(client, model)
	model = string.lower(model or "")
	if (model:find("vortigaunt", 1, true) or (FACTION_VORT and client:Team() == FACTION_VORT)) then
		return "vortigaunt"
	elseif (model:match("^models/willardnetworks/conscripts/")) then
		return "conscript"
	elseif (model:match("^models/wnpm_citizens/") or model:match("^models/willardnetworks/citizens/")) then
		return "citizen"
	elseif (model:match("^models/wn7new/metropolice_c24/") or model:match("^models/wn7new/metropolice_rebel_c24/")) then
		return "metropolice"
	end
end

function Schema:GetEquipmentSlot(item)
	if (not item.functions or not (item.functions.Equip or item.functions.AEquip)) then return end
	if (item.uniqueID == "long_jump_module") then return "hevModule" end

	if (isstring(item.weaponCategory)) then
		local category = string.lower(item.weaponCategory)
		if (category == "primary") then
			return "primary"
		elseif (category == "secondary" or category == "sidearm") then
			return "secondary"
		elseif (category == "knife" or category == "melee") then
			return "melee"
		end
		return "equipmentRow"
	end

	if (!item.outfitCategory) then
		return "equipmentRow"
	end

	if (HasOutfitCategory(item, "outfit")) then return "outfit" end

	local model = string.lower(item:GetModel() or "")
	if (HasOutfitCategory(item, "vest") or HasOutfitCategory(item, "armor")
		or string.find(model, "/torso_vest", 1, true)) then
		return "vest"
	end

	if (HasOutfitCategory(item, "face") or HasOutfitCategory(item, "mouth") or HasOutfitCategory(item, "eyes")) then
		return "face"
	elseif (HasOutfitCategory(item, "hat") or HasOutfitCategory(item, "head") or HasOutfitCategory(item, "headgear")) then
		return "headgear"
	elseif (HasOutfitCategory(item, "torso") or HasOutfitCategory(item, "model") or HasOutfitCategory(item, "arms")) then
		return "torso"
	elseif (HasOutfitCategory(item, "hands")) then
		return "hands"
	elseif (HasOutfitCategory(item, "legs") or HasOutfitCategory(item, "skirt")) then
		return "legs"
	elseif (HasOutfitCategory(item, "feet")) then
		return "feet"
	end

	for _, slot in ipairs(accessorySlots) do
		if (HasOutfitCategory(item, slot)) then return slot end
	end

	return "equipmentRow"
end

function Schema:GetAdditionalEquipmentSlots(item)
	if (item.additionalEquipmentSlots) then return item.additionalEquipmentSlots end
	if (item.hevClass) then return hevExtraSlots end
	if (item.occupiesOutfitSlot) then return vestExtraSlots end
	if (HasOutfitCategory(item, "outfit")) then return outfitExtraSlots end
	return noExtraSlots
end

local function IsEquipmentRowIndex(index)
	return isnumber(index) and index == math.floor(index) and index >= 1 and index <= Schema.equipmentRowSize
end

function Schema:GetEquipmentRowItems(items, excludedItem)
	local row, equipped = {}, {}
	for _, item in pairs(items) do
		if (item ~= excludedItem and item:GetData("equip", false) and not item:GetData("hevSlot")
			and self:GetEquipmentSlot(item) == "equipmentRow") then
			equipped[#equipped + 1] = item
		end
	end
	table.sort(equipped, function(first, second) return first.id < second.id end)

	local unassigned = {}
	for _, item in ipairs(equipped) do
		local index = item:GetData("equipmentRowSlot")
		if (IsEquipmentRowIndex(index) and not row[index]) then
			row[index] = item
		else
			unassigned[#unassigned + 1] = item
		end
	end

	local nextItem = 1
	for index = 1, self.equipmentRowSize do
		if (not row[index]) then
			row[index] = unassigned[nextItem]
			nextItem = nextItem + 1
		end
	end

	return row
end

function Schema:CanPlayerEquipItem(client, item)
	local character = client:GetCharacter()
	if (character and (item.armorClass or item.hevClass or item.GetOutfitModel)
		and self:GetClothingModelFamily(client, character:GetModel()) == "vortigaunt") then return false end
	if (self:GetEquipmentSlot(item) ~= "equipmentRow") then return end

	local inventory = character and character:GetInventory()
	if (not inventory) then return false end
	if (item.invID ~= inventory.id) then return false end

	local row = self:GetEquipmentRowItems(inventory:GetItems(true), item)
	for index = 1, self.equipmentRowSize do
		if (not row[index] or self:DoesEquipmentConflict(item, row[index])) then return end
	end

	return false
end

function Schema:HelmetReservesFaceSlot(item)
	return item and item.hasVisor and not item:GetData("visorRaised", true)
end

function Schema:DoesEquipmentConflict(incoming, worn, action)
	if (not worn or incoming == worn) then return false end
	if (incoming.isWeapon and worn.isWeapon and incoming.category ~= "Medical" and worn.category ~= "Medical") then
		if (incoming.class and incoming.class == worn.class) then
			return not (incoming.isSandstormWeapon and incoming.isGrenade and worn.isSandstormWeapon and worn.isGrenade)
		end
		local incomingSlot = self:GetEquipmentSlot(incoming)
		local wornSlot = self:GetEquipmentSlot(worn)
		if (incomingSlot == "equipmentRow" and wornSlot == "equipmentRow") then
			return incoming.weaponCategory ~= nil and incoming.weaponCategory == worn.weaponCategory
		end
		return incomingSlot ~= nil and incomingSlot == wornSlot
	end
	if (not incoming.outfitCategory or not worn.outfitCategory) then return false end
	local incomingSlot = self:GetEquipmentSlot(incoming)
	local wornSlot = self:GetEquipmentSlot(worn)
	if (action == "LowerVisor") then return incoming.hasVisor and wornSlot == "face" end

	if (incoming.replacementClothingFamily and worn.FitsClothingFamily
		and not worn:FitsClothingFamily(incoming.replacementClothingFamily)) then return true end

	local armor = incoming.armorClass or incoming.hevClass or worn.armorClass or worn.hevClass
	if (not armor and (incoming.reservesClothingSlots or worn.reservesClothingSlots)) then return true end

	return (incomingSlot == wornSlot and (armor or incomingSlot == "outfit"))
		or (wornSlot == "face" and self:HelmetReservesFaceSlot(incoming))
		or (not (incoming.reservesClothingSlots and worn.armorClass) and self:GetAdditionalEquipmentSlots(incoming)[wornSlot])
		or (not (worn.reservesClothingSlots and incoming.armorClass) and self:GetAdditionalEquipmentSlots(worn)[incomingSlot])
		or (incoming.hevClass and (worn.armorClass or worn.isHelmet))
		or (incoming.CheckForOverlappingSlots and incoming:CheckForOverlappingSlots(worn))
		or (worn.CheckForOverlappingSlots and worn:CheckForOverlappingSlots(incoming))
		or incoming.outfitCategory == worn.outfitCategory
end

if (SERVER) then
	-- Some items unequip another garment inside their own Equip callback.
	-- Retry the displaced item's return after the new garment releases its cell.
	local waiting = {}

	local function Place(inventory, item, x, y)
		inventory:Remove(item.id, true, true, true)
		inventory:PlaceUnit(item, x, y)

		if (not inventory.noSave) then
			local query = mysql:Update("ix_items")
			query:Update("x", x)
			query:Update("y", x == 0 and 0 or y)
			query:Update("data", util.TableToJSON(item.data))
			query:Where("item_id", item.id)
			query:Execute()
		end
		inventory:SendSlot(x, x == 0 and 0 or y, item)
	end

	function Schema:InventoryEquipmentChanged(inventory, item)
		local category = self:GetEquipmentSlot(item)
		if (not inventory or not inventory.slots or (not category and not item:GetData("hotbarSlot"))) then return end
		if ((not inventory.slots[item.gridX] or inventory.slots[item.gridX][item.gridY] ~= item)
			and not (inventory.slots[-1] and inventory.slots[-1][item.id])) then return end

		if (item:GetData("equip", false)) then
			waiting[item.id] = nil
			if (item.gridX == 0) then return end

			if (category == "equipmentRow" and not item:GetData("hevSlot")) then
				local row = self:GetEquipmentRowItems(inventory:GetItems(true), item)
				local index = item.actionData and item.actionData.equipmentRowSlot
				if (not IsEquipmentRowIndex(index) or row[index]) then
					index = nil
					for candidate = 1, self.equipmentRowSize do
						if (not row[candidate]) then
							index = candidate
							break
						end
					end
				end
				item.data.equipmentRowSlot = index
			end

			Place(inventory, item, 0, item.id)
		elseif (item.gridX == 0) then
			item.data.hevSlot = nil
			item.data.hotbarSlot = nil
			item.data.equipmentRowSlot = nil
			local drop = item.actionData
			local x, y
			if (istable(drop) and drop.inventory == inventory.id and inventory:CanPlaceItem(item, item.data, drop.x, drop.y)) then
				x, y = drop.x, drop.y
			else
				x, y = inventory:FindItemSlot(item, item.data, true)
			end
			if (x) then
				Place(inventory, item, x, y)
				waiting[item.id] = nil
			else
				waiting[item.id] = inventory
			end
		end
	end

	function Schema:InventoryEquipmentRestored(inventory)
		for _, item in pairs(inventory.slots[0] or {}) do
			if (not item:GetData("equip", false)) then
				waiting[item.id] = inventory
			end
		end
	end

	timer.Create("ixReturnUnequippedGear", 0.25, 0, function()
		for id, inventory in pairs(waiting) do
			local item = inventory.slots[0] and inventory.slots[0][id]
			if (not item or item:GetData("equip", false) or ix.item.inventories[inventory.id] ~= inventory) then
				waiting[id] = nil
			else
				Schema:InventoryEquipmentChanged(inventory, item)
			end
		end
	end)
end

function Schema:CanPlayerUnequipItem(client, item)
	if (item.gridX ~= 0 or (SERVER and self:IsUnequippingToDrop(client, item))) then return end
	local inventory = ix.item.inventories[item.invID]
	local data = table.Copy(item.data or {})
	data.equip = nil
	if (inventory and not inventory:FindItemSlot(item, data, true)
		and not (SERVER and self:CanReturnEquipmentAfterSwap(client, item, inventory))) then
		return false
	end
end
