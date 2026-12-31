ITEM.name = "Gas mask"
ITEM.category = "Armor - Masks"
ITEM.description = "A heavy duty gas mask. Don't need to change the filters! .. Yet."
ITEM.model = Model("models/willardnetworks/clothingitems/head_gasmask.mdl")
ITEM.width = 1
ITEM.height = 1
ITEM.maxArmor = 0

ITEM.equipPriority = 3

ITEM.biohazardProtection = 1
ITEM.maskEquipAnimation = true
ITEM.equipSound = false
ITEM.unequipSound = false
ITEM.gasMaskFilter = true
ITEM.legacyGasMaskDuration = 60 * 60
ITEM.maxBallisticHealth = 200
ITEM.outfitCategory = {"mouth","eyes"}

ITEM.bodyGroups = {
	["face"] = 2
}
