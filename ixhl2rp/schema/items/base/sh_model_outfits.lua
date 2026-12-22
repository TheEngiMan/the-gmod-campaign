ITEM.name = "Outfit"
ITEM.category = "Outfit"
ITEM.outfitCategory = "outfit"

function ITEM:GetOutfitModel()
	return self.outfitModel or self:GetModel()
end

function ITEM:OnRegistered()
	if (not self.isBase) then
		ix.anim.SetModelClass(self:GetOutfitModel(), "player")
	end
end

local function IsInMainInventory(item)
	local client = item.player
	local character = IsValid(client) and client:Alive() and client:GetCharacter()
	local inventory = character and character:GetInventory()
	if (not inventory) then return false end
	return item.invID == inventory:GetID() and not IsValid(item.entity)
end

ITEM.functions.Equip = {
	name = "equip",
	tip = "equipTip",
	icon = "icon16/tick.png",
	OnRun = function(item)
		local success, reason = Schema:EquipModelOutfit(item.player, item)
		if (success) then
			item:SetData("equip", true)
		else
			item.player:Notify(reason)
		end
		return false
	end,
	OnCanRun = function(item)
		return IsInMainInventory(item) and not item:GetData("equip", false)
			and hook.Run("CanPlayerEquipItem", item.player, item) ~= false
	end
}

function ITEM:RemoveOutfit(client)
	Schema:RemoveModelOutfit(client, self)
	self:SetData("equip", false)
end

ITEM.functions.EquipUn = {
	name = "unequip",
	tip = "unequipTip",
	icon = "icon16/cross.png",
	OnRun = function(item)
		item:RemoveOutfit(item.player)
		return false
	end,
	OnCanRun = function(item)
		return IsInMainInventory(item) and item:GetData("equip", false)
			and hook.Run("CanPlayerUnequipItem", item.player, item) ~= false
	end
}

function ITEM:CanTransfer()
	return not self:GetData("equip", false)
end

function ITEM:OnRemoved()
	local client = self:GetOwner()
	if (IsValid(client)) then Schema:RemoveModelOutfit(client, self) end
end
