ITEM.base = "base_ammo"
ITEM.name = "Sandstorm Ammunition"
ITEM.description = "Contains %s rounds."
ITEM.category = "Ammunition"

-- The actual ammo type is supplied by the mounted weapon pack.
function ITEM:OnRegistered()
end

local function HasGrenadeLauncher(client, ammoType)
	for _, weapon in ipairs(client:GetWeapons()) do
		if (IsValid(weapon) and (weapon:GetPrimaryAmmoType() == ammoType
			or (weapon.GetGLDef and weapon.GetGLAmmoType and weapon:GetGLDef() and weapon:GetGLAmmoType() == ammoType)
			or (weapon:GetClass() == "weapon_smg1" and weapon:GetSecondaryAmmoType() == ammoType))) then
			return true
		end
	end
	return false
end

ITEM.functions.use = {
	name = "Load",
	tip = "useTip",
	icon = "icon16/add.png",
	OnRun = function(item)
		local client = item.player
		local ammoType = game.GetAmmoID(item.ammo)
		if (ammoType < 0) then return false end
		if (item.ammo:lower() == "smg1_grenade" and not HasGrenadeLauncher(client, ammoType)) then
			client:Notify("You need a weapon with a compatible grenade launcher to load this ammunition.")
			return false
		end

		local rounds = item:GetData("rounds", item.ammoAmount)
		local weapon = client:GetActiveWeapon()
		local feedsWeapon = IsValid(weapon) and weapon.IsSandSwep and not weapon.IsSandRTBR and weapon.AbsorbReserveAmmo
			and weapon:GetPrimaryAmmoType() == ammoType
		if (feedsWeapon) then weapon:AbsorbReserveAmmo() end

		local added = client:GiveAmmo(rounds, ammoType, true)
		if (added <= 0) then
			client:Notify("You cannot carry any more of this ammunition.")
			return false
		end
		if (feedsWeapon) then weapon:AbsorbReserveAmmo() end
		client:EmitSound(item.useSound, 80)

		if (added < rounds) then
			item:SetData("rounds", rounds - added)
			return false
		end
		return true
	end
}
