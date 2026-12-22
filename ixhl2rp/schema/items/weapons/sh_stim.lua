-- Use a fresh definition so the old consumable base and its actions are discarded.
ITEM = {
	uniqueID = ITEM.uniqueID,
	isBase = false,
	base = "base_medical_weapon",
	name = "Stim Dose",
	description = "An advanced stim for quickly treating injuries and helping others during combat.",
	model = Model("models/hls/alyxport/hla_stimdose.mdl"),
	class = "weapon_stimdose",
	weaponCategory = "medical_stimdose",
	functions = {
		Equip = {
			name = "equip",
			tip = "equipTip",
			icon = "icon16/tick.png",
			OnCanRun = function(item, data)
				if (item:GetData("hevSlot")) then return false end
				if (data and data.hevSlot ~= nil) then
					local plugin = ix.plugin.Get("black_mesa_hev")
					return plugin and plugin:GetMountSlot(item, data.hevSlot) ~= nil or false
				end

				return ix.item.base.base_weapons.functions.Equip.OnCanRun(item)
			end,
			OnRun = function(item, data)
				if (data and data.hevSlot ~= nil) then
					ix.plugin.Get("black_mesa_hev"):MountItem(item, data.hevSlot)
					return false
				end

				return ix.item.base.base_weapons.functions.Equip.OnRun(item)
			end
		}
	}
}
