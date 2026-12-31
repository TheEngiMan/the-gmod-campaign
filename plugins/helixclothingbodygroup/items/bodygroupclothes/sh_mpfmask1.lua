ITEM.name = "MPF Mask"
ITEM.description = "Your standard issue MPF mask. Software not included."
ITEM.model = Model("models/wn7new/metropolice_c24/cp_gasmask1.mdl")
ITEM.width = 1
ITEM.height = 1
ITEM.maxArmor = 0
ITEM.category			= "Clothing - Combine"
ITEM.permit				= "combine"

ITEM.biohazardProtection = 1
ITEM.maskEquipAnimation = true
ITEM.equipSound = false
ITEM.unequipSound = false
ITEM.gasMaskFilter = true
ITEM.legacyBiohazardDurability = 2000
ITEM.equipPriority = 2

ITEM.outfitCategory = {"head","mouth","eyes"}

ITEM.bodyGroups = {
	["cp_head"] = 1,
	["hair"] = 1337
}
