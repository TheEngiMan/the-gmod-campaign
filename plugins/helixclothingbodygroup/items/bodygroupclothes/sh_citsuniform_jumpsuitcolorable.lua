ITEM.name = "Colourable Jumpsuit"
ITEM.description = "Your standard issue citizen jumpsuit. Now in fashionable colours!"
ITEM.model = Model("models/willardnetworks/clothingitems/torso_jumpsuit_recolorable.mdl")
ITEM.width = 2
ITEM.height = 2
ITEM.maxArmor = 0

ITEM.equipPriority = 3

ITEM.outfitCategory = {"torso","arms"}

ITEM.proxyColorData = {
	["TorsoColor"] = Vector(1.0, 1.0, 1.0)
}
ITEM.canColorize = true

ITEM.bodyGroups = {
	["torso"] = 31
}