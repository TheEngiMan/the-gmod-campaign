ITEM.name = "Vest Plate"
ITEM.restoreArmor = 20
ITEM.description = ("Restores up to %d armor points to an equipped vest."):format(ITEM.restoreArmor)
ITEM.category = "Armor"
ITEM.model = "models/bmbs/armor/w_battery.mdl"

ITEM.functions.use = {
	name = "Use Plate",
	icon = "icon16/shield_add.png",
	OnCanRun = function(item)
		local client = item.player
		local character = IsValid(client) and client:GetCharacter()
		local inventory = character and character:GetInventory()
		if (not inventory or item.invID ~= inventory:GetID() or IsValid(item.entity) or not client:Alive()) then return false end

		if (SERVER) then return ix.plugin.Get("black_mesa_hev"):GetVestForPlate(client) ~= nil end
		for _, worn in pairs(inventory:GetItems()) do
			if (worn.armorClass and worn.maxArmor and worn:GetData("equip", false)
				and worn:GetArmorCharge() < worn.maxArmor) then return true end
		end
		return false
	end,
	OnRun = function(item)
		local client = item.player
		local vest = ix.plugin.Get("black_mesa_hev"):GetVestForPlate(client)
		if (not vest) then return false end

		vest:SetData("charge", math.min(vest.maxArmor, vest:GetArmorCharge() + item.restoreArmor))
		client:EmitSound("Item_GuardBattery.PickUp")
	end
}
