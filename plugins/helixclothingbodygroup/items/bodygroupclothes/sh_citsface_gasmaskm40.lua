ITEM.name = "M40 Gas Mask"
ITEM.category = "Armor - Masks"
ITEM.description = "A old military gas mask. Don't mistake military tier for better."
ITEM.model = Model("models/willardnetworks/clothingitems/m40_item.mdl")
ITEM.width = 1
ITEM.height = 1
ITEM.maxArmor = 0

ITEM.equipPriority = 3

ITEM.biohazardProtection = 1
ITEM.maskEquipAnimation = true
ITEM.equipSound = false
ITEM.unequipSound = false
ITEM.gasMaskFilter = true
ITEM.gasMaskFilterCapacity = 50
ITEM.legacyGasMaskDuration = 2 * 60 * 60
ITEM.maxBallisticHealth = 300
ITEM.outfitCategory = {"mouth","eyes"}

ITEM.bodyGroups = {
	["face"] = 3
}

ITEM.clothingFamilies = {citizen = true, conscript = true}
ITEM.conscriptBodyGroups = {face = 1}
