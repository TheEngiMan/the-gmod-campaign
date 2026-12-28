ITEM.name = "Medical Mask"
ITEM.category = "Armor - Masks"
ITEM.description = "A dime a dozen medic sterile mask. Usually given out for those who need them."
ITEM.model = Model("models/willardnetworks/clothingitems/medicmask_item.mdl")
ITEM.width = 1
ITEM.height = 1
ITEM.maxArmor = 0

ITEM.equipPriority = 3

ITEM.biohazardProtection = 0.3
ITEM.outfitCategory = {"mouth"}

ITEM.bodyGroups = {
	["face"] = 4
}

ITEM.clothingFamilies = {citizen = true, conscript = true}
ITEM.conscriptBodyGroups = {face = 2}
