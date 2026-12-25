local PLUGIN = PLUGIN
local nativeHUD = GetConVar("cl_sandswep_hud")
local conVarMeta = FindMetaTable("ConVar")
local drawHUD = GetConVar("cl_drawhud")
local fallbackHUD = CreateClientConVar("cl_ix_sandstorm_ammo", "1", true, false,
	"Show the Helix ammo display when the Sandstorm HUD is off.")

local function IsSandstormWeapon(weapon)
	return IsValid(weapon) and weapon.IsSandSwep and weapon.GetSpareRounds
end

local function HideNativeVitals()
	local paint = SandSwep and SandSwep.PaintHUD
	if (not isfunction(paint) or paint == PLUGIN.sandstormPaintHUD) then return end

	-- Sandstorm reads this setting inside its painter. Suppress that read only during its draw.
	PLUGIN.sandstormPaintHUD = function(...)
		if (ix.plugin.unloaded[PLUGIN.uniqueID]) then return paint(...) end

		local getBool = conVarMeta.GetBool
		conVarMeta.GetBool = function(conVar)
			return conVar:GetName() ~= "cl_sandswep_hud_health" and getBool(conVar)
		end

		local success, message = pcall(paint, ...)
		conVarMeta.GetBool = getBool
		if (not success) then error(message, 0) end
	end
	SandSwep.PaintHUD = PLUGIN.sandstormPaintHUD
end

HideNativeVitals()

local function HasNativeHUD()
	nativeHUD = nativeHUD or GetConVar("cl_sandswep_hud")
	return nativeHUD and nativeHUD:GetBool() and SandSwep and isfunction(SandSwep.PaintHUD)
end

function PLUGIN:CanDrawAmmoHUD(weapon)
	if (IsSandstormWeapon(weapon)) then return false end
end

function PLUGIN:HUDPaint()
	HideNativeVitals()
	if (HasNativeHUD() or not fallbackHUD:GetBool() or not drawHUD:GetBool()) then return end

	local client = LocalPlayer()
	if (not IsValid(client) or not client:Alive() or not client:GetCharacter() or
		hook.Run("ShouldHideBars") or (IsValid(ix.gui.characterMenu) and ix.gui.characterMenu:IsVisible())) then return end

	local weapon = client:GetActiveWeapon()
	if (not IsSandstormWeapon(weapon) or weapon.NoAmmo or weapon.DrawAmmo == false) then return end
	if (hook.Run("ShouldDrawSandstormAmmoHUD", weapon) == false) then return end

	local launcherActive = weapon:GetGLMode() and weapon:GetGLDef()
	local mode = launcherActive and "Launcher" or weapon:GetFireModeName()
	local ammo
	if (launcherActive) then
		ammo = ("%d / %d"):format(math.max(weapon:Clip2(), 0), weapon:GetGLReserve())
	elseif (weapon.HideExactAmmo) then
		local count = weapon:GetMagCount()
		ammo = ("%d spare %s"):format(count, count == 1 and "magazine" or "magazines")
	else
		local loaded = tostring(math.max(weapon:Clip1(), 0))
		if (weapon.Tubes) then loaded = loaded .. " + " .. weapon:GetOtherTube() end
		ammo = ("%s / %d"):format(loaded, weapon:GetSpareRounds())
	end

	local width, height = 140, 60
	local x, y = ScrW() - width - 16, ScrH() - height - 16
	ix.util.DrawBlurAt(x, y, width, height)
	surface.SetDrawColor(255, 255, 255, 8)
	surface.DrawRect(x, y, width, height)
	ix.util.DrawText(mode, x + width / 2, y + 15, nil, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, "ixSmallFont")
	ix.util.DrawText(ammo, x + width / 2, y + 38, nil, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, "ixMediumFont")
end
