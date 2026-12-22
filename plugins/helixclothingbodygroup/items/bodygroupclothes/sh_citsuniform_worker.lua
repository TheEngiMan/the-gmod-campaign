ITEM.name = "Worker Uniform"
ITEM.description = "A uniform fit for those working in the CWU!"
ITEM.model = Model("models/willardnetworks/clothingitems/torso_worker_update.mdl")
ITEM.width = 2
ITEM.height = 2
ITEM.maxArmor = 0

ITEM.equipPriority = 3

ITEM.outfitCategory = {"torso","arms"}

ITEM.proxyColorData = {
	["TorsoColor"] = Vector(1.0, 1.0, 0.0)
}
ITEM.canColorize = true

ITEM.bodyGroups = {
	["torso"] = 6
}