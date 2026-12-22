-- Use a fresh definition so the old consumable base and its actions are discarded.
ITEM = {
	uniqueID = ITEM.uniqueID,
	isBase = false,
	base = "base_medical_weapon",
	name = "Bandage",
	description = "A large piece of cloth that could be used in an emergency to stop bleeding.",
	model = Model("models/synapse/props/medical_rag.mdl"),
	class = "weapon_medicalrag",
	weaponCategory = "medical_bandage"
}
