ITEM.name = "Old Glasses"
ITEM.description = "A pair of glasses from the 70's. Far out!"
ITEM.model = Model("models/willardnetworks/clothingitems/head_glasses_70s.mdl")
ITEM.width = 2
ITEM.height = 1
ITEM.maxArmor = 0

ITEM.equipPriority = 3

ITEM.outfitCategory = {"eyes"}

ITEM.bodyGroups = {
	["glasses"] = 3
}

ITEM.clothingFamilies = {citizen = true, conscript = true}

ITEM.ShouldRestoreBodygroups = function() return false end
