ITEM.name = "Long Jump Module"
ITEM.description = "Long Jump Module for MK4, propels you forward and prevents fall damage, double click space to jump."
ITEM.category = "Armor - HEV"
ITEM.model = "models/bm/w_longjump.mdl"

ITEM.functions.Equip = {
	name = "Install Long Jump Module",
	icon = "icon16/tick.png",
	OnCanRun = function(item, data)
		return ix.plugin.Get("black_mesa_hev"):GetMountSlot(item, data and data.hevSlot) ~= nil
	end,
	OnRun = function(item, data)
		ix.plugin.Get("black_mesa_hev"):MountItem(item, data and data.hevSlot)
		return false
	end
}

ITEM.functions.EquipUn = {
	name = "Remove Long Jump Module",
	icon = "icon16/cross.png",
	OnCanRun = function(item)
		local client = item.player
		return IsValid(client) and not IsValid(item.entity) and item:GetData("equip", false)
			and hook.Run("CanPlayerUnequipItem", client, item) ~= false
	end,
	OnRun = function(item)
		ix.plugin.Get("black_mesa_hev"):RemoveLongJumpModule(item.player, item)
		item:SetData("equip", false)
		return false
	end
}

function ITEM:CanTransfer()
	return not self:GetData("equip", false)
end

if (SERVER) then
	function ITEM:OnRemoved()
		local client = self:GetOwner()
		if (IsValid(client)) then ix.plugin.Get("black_mesa_hev"):RemoveLongJumpModule(client, self) end
	end
end
