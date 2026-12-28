ITEM.name = "CA suit jacket longer"
ITEM.description = "The Combine Civil Authority suit jacket. Stylishly opressive.. Now with a longer skirt that reaches the knees!"
ITEM.model = Model("models/willardnetworks/clothingitems/torso_ca_suit_coat.mdl")
ITEM.width = 2
ITEM.height = 2
ITEM.maxArmor = 0

ITEM.equipPriority = 3

ITEM.outfitCategory = {"torso","arms"}

ITEM.bodyGroups = {
	["torso"] = 35
}
ITEM.proxyColorData = {
	["TorsoColor"] = Vector(1.0, 1.0, 1.0)
}
ITEM.canColorize = true
ITEM.ShouldRestoreBodygroups = function() return false end
