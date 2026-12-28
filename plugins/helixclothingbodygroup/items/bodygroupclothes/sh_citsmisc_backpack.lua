ITEM.name = "Backpack"
ITEM.description = "A bag able to sling around you for a bit more space!"
ITEM.model = Model("models/willardnetworks/clothingitems/backpack.mdl")
ITEM.width = 3
ITEM.height = 4
ITEM.maxArmor = 0
ITEM.invWidth = 6
ITEM.invHeight = 4
ITEM.isBag = true

ITEM.equipPriority = 3

ITEM.outfitCategory = {"bag"}

ITEM.bodyGroups = {
	["bag"] = 1,
	["cp_Bag"] = 1
}

ITEM.clothingFamilies = {citizen = true, metropolice = true}
