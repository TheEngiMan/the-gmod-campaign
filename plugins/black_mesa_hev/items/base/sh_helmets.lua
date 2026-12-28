ITEM.base = "base_armor"
ITEM.category = "Armor - Helmets"
ITEM.outfitCategory = "headgear"

local function VisorAction(raised)
	return {
		name = raised and "Raise Visor" or "Lower Visor",
		icon = raised and "icon16/arrow_up.png" or "icon16/arrow_down.png",
		OnCanRun = function(item)
			local client = item.player
			if (not item.hasVisor or not IsValid(client) or not client:Alive() or IsValid(item.entity)
				or not item:GetData("equip", false) or item:GetData("visorRaised", true) == raised) then return false end

			local character = client:GetCharacter()
			local inventory = character and character:GetInventory()
			if (not inventory or item.invID ~= inventory:GetID()) then return false end

			local helmet = client:GetNW2Entity("BMBS_GUARD_HELMET")
			return IsValid(helmet) and helmet:GetClass() == item.armorClass
				and helmet:GetNWInt("BMBS_ArmorStage", 0) > 0
				and (CLIENT or helmet.ixBMArmorItem == item)
		end,
		OnRun = function(item)
			local client = item.player
			if (not raised) then
				local inventory = client:GetCharacter():GetInventory()
				if (#Schema:GetDisplacedEquipment(inventory, item, "LowerVisor") > 0) then return false end
			end

			item:SetData("visorRaised", raised)
			client:GetNW2Entity("BMBS_GUARD_HELMET"):SetNW2Bool("BMBS_VisorRaised", raised)
			return false
		end
	}
end

ITEM.functions.RaiseVisor = VisorAction(true)
ITEM.functions.LowerVisor = VisorAction(false)
