ITEM.base = "base_weapons"
ITEM.name = "Medical dose"
ITEM.category = "Medical"

local function IsDoseSpent(item)
	return item.healthKitSpent or item:GetData("medicalDoseSpent")
end

local function IsEquippedDose(item)
	return item and item:GetData("equip") and not item:GetData("hevSlot") and not IsDoseSpent(item)
end

ITEM.IsEquippedMedicalDose = IsEquippedDose

if (CLIENT) then return end

-- These weapons do not store ammunition in the inventory item.
ITEM.OnSave = false

local function AssignDose(weapon, item)
	weapon.ixItem = item
	weapon:SetNWInt("ixMedicalDoseItemID", item.id)
end

local function FindEquippedDose(character, item)
	local inventory = character and character:GetInventory()
	local nextDose

	for _, candidate in pairs(inventory and inventory:GetItems(true) or {}) do
		if (candidate ~= item and candidate.uniqueID == item.uniqueID and IsEquippedDose(candidate)
			and (not nextDose or candidate.id < nextDose.id)) then
			nextDose = candidate
		end
	end

	return nextDose
end

local function RemoveSpentDose(item)
	if (item and ix.item.instances[item.id] == item) then
		item:Remove()
	end
end

function ITEM:OnEquipWeapon(client, weapon)
	if (weapon.ixMedicalDoseManaged) then return true end
	if (not weapon.ixSupportsMedicalTreatment) then return false end

	weapon.ixMedicalDoseManaged = true
	local character = client:GetCharacter()

	weapon:CallOnRemove("ixMedicalDose", function(removed)
		local spent = removed.ixSpentMedicalDose
		local assignedDose = removed.ixItem

		if (IsValid(client) and client.carryWeapons and client.carryWeapons[self.weaponCategory] == removed) then
			client.carryWeapons[self.weaponCategory] = nil
		end
		if (not spent and not removed.ixMedicalRearm) then return end

		timer.Simple(0, function()
			RemoveSpentDose(spent)

			if (IsValid(client) and client:Alive() and not IsValid(client.ixRagdoll) and client:GetCharacter() == character) then
				local nextDose = FindEquippedDose(character, assignedDose)
				if (nextDose) then
					nextDose:Equip(client, IsValid(client:GetActiveWeapon()), true)
				end
			end
		end)
	end)

	return true
end

function ITEM:Equip(client, noSelect, noSound)
	if (self:GetData("hevSlot") or IsDoseSpent(self)) then return false end

	local weapon = client:GetWeapon(self.class)
	local alreadyHeld = IsValid(weapon)
	if (not alreadyHeld) then weapon = client:Give(self.class, true) end
	if (not IsValid(weapon) or weapon.ixMedicalRemoving) then return false end
	if (not self:OnEquipWeapon(client, weapon)) then
		if (not alreadyHeld) then weapon:Remove() end
		return false
	end

	if (not self:GetData("equip")) then
		self:SetData("equip", true)
	end
	if (not weapon.ixSpentMedicalDose and not IsEquippedDose(weapon.ixItem)) then
		AssignDose(weapon, self)
	end

	client.carryWeapons = client.carryWeapons or {}
	client.carryWeapons[self.weaponCategory] = weapon
	if (not noSelect) then client:SelectWeapon(self.class) end
	if (not noSound) then client:EmitSound(self.useSound, 80) end
	return true
end

local function ReleaseDose(client, item)
	local weapon = client:GetWeapon(item.class)
	if (not IsValid(weapon) or weapon.ixItem ~= item or weapon.ixMedicalRemoving) then return end

	local nextDose = FindEquippedDose(client:GetCharacter(), item)
	if (nextDose and not weapon.ixSpentMedicalDose and not weapon.MedicalTreatment) then
		AssignDose(weapon, nextDose)
		return
	end

	weapon.ixMedicalRemoving = true
	weapon.ixMedicalRearm = nextDose ~= nil
	weapon:Remove()
end

function ITEM:Unequip(client, playSound, removeItem)
	if (not IsDoseSpent(self)) then
		self:SetData("equip", nil)
	end
	ReleaseDose(client, self)
	if (playSound) then client:EmitSound(self.useSound, 80) end
	if (removeItem) then self:Remove() end
end

function ITEM:OnLoadout()
	if (self:GetData("equip")) then
		self:Equip(self.player, true, true)
	end
end

function ITEM:OnRestored()
	if (IsDoseSpent(self)) then
		timer.Simple(0, function() RemoveSpentDose(self) end)
	end
end

function ITEM:OnRemoved()
	local owner = self:GetOwner()
	if (IsValid(owner)) then ReleaseDose(owner, self) end
end

ITEM:Hook("drop", function(item)
	if (IsDoseSpent(item)) then return false end
	local owner = item:GetOwner()
	if (item:GetData("equip") and IsValid(owner)) then
		item:Unequip(owner, true)
	end
end)

