-- Use a fresh definition so the old consumable base and its actions are discarded.
ITEM = {
	uniqueID = ITEM.uniqueID,
	isBase = false,
	base = "base_medical_weapon",
	name = "Health Vial",
	description = "A vial of oozey liquid that helps with treatment of injuries.",
	model = Model("models/synapse/props/healthvial.mdl"),
	class = "weapon_healthvial",
	weaponCategory = "medical_healthvial"
}
