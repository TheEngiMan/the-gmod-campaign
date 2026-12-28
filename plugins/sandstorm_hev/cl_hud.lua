local suitClasses = {
	item_hev_mark_iii = true,
	ix_hev_mark_iii_broken = true,
	item_hev_mark_iv = true
}

local fireModeRounds = {auto = 4, semi = 1, pump = 1}

local function GetHEVWeapon(client)
	local hud = BlackMesaSuitsHUD
	if (not hud or not hud.ShouldDraw or not IsValid(client) or not client:Alive() or not client:GetCharacter()) then return end
	if (client:InVehicle() and not client:GetAllowWeaponsInVehicle()) then return end

	local suit = client:GetNW2Entity("BMBS_GUARD_VEST")
	if (not IsValid(suit)) then return end
	local suitClass = suit:GetClass()
	if (not suitClasses[suitClass]) then return end
	if (not hud.ShouldDraw()) then return end
	if (hud.ShouldDrawElement and not hud.ShouldDrawElement("HudAmmo")) then return end

	local weapon = client:GetActiveWeapon()
	if (IsValid(weapon) and weapon.IsSandSwep and not weapon.IsSandRTBR and weapon.GetSpareRounds
		and not weapon.NoAmmo and weapon.DrawAmmo ~= false) then
		return weapon, suitClass
	end
end

local function GetFireModeStack(weapon)
	if (not weapon.GetFireMode or not weapon.GetFireModes) then return end

	local mode = weapon:GetFireMode()
	local count = mode == "burst" and weapon.BurstCount or fireModeRounds[mode]
	if (not count or count < 1) then return end

	local hasCurrent, hasAlternative = false, false
	for _, option in ipairs(weapon:GetFireModes()) do
		if (option == mode) then
			hasCurrent = true
		elseif (option ~= "safe" and option ~= "launcher") then
			hasAlternative = true
		end
		if (hasCurrent and hasAlternative) then
			return count, mode
		end
	end
end

local function ExactAmmo(client, weapon, display, suitClass)
	if (weapon.IsSandGrenade or weapon.IsSandDetonator) then
		display.PrimaryClip = weapon.IsSandGrenade and weapon:GetGrenadeCount() or weapon:CountCharges()
		display.PrimaryAmmo = -1
		display.PrimaryAmmoType = weapon:GetPrimaryAmmoType()
		display.SecondaryAmmoType, display.SecondaryAmmo = -1, -1
		return display
	end

	local hasLauncher = weapon.GetGLDef and weapon:GetGLDef()
	local launcherAmmoType = hasLauncher and weapon.GetGLAmmoType and weapon:GetGLAmmoType() or -1
	local launcherActive = hasLauncher and weapon.GetGLMode and weapon:GetGLMode()
	if (hasLauncher and launcherAmmoType < 0) then launcherAmmoType = game.GetAmmoID("SMG1_Grenade") end

	local count, mode
	if (launcherActive) then
		display.PrimaryClip = math.max(weapon:Clip2(), 0)
		display.PrimaryAmmo = weapon:GetGLReserve()
		display.PrimaryAmmoType = launcherAmmoType
		display.SecondaryAmmoType, display.SecondaryAmmo = -1, 0
	else
		display.PrimaryClip = math.max(weapon:Clip1(), 0) + (weapon.Tubes and weapon:GetOtherTube() or 0)
		local ammoType = weapon:GetPrimaryAmmoType()
		local loose = ammoType >= 0 and client:GetAmmoCount(ammoType) or 0
		display.PrimaryAmmo = weapon:GetSpareRounds() + loose
		display.PrimaryAmmoType = ammoType
		display.SecondaryAmmoType = launcherAmmoType
		display.SecondaryAmmo = launcherAmmoType >= 0 and weapon:GetGLReserve() or 0
		count, mode = GetFireModeStack(weapon)
	end

	display.FireModeCount = count
	display.FireModeDiagonal = count and mode == "burst"
	display.FireModeSpacing = mode == "auto" and 0.30 or nil
	display.FireModeIcon = nil
	if (count and suitClass == "item_hev_mark_iv") then
		local defaultIcons = BlackMesaSuitsHUD.scheme.DefaultSettings().HudTextures.AmmoInv
		display.FireModeIcon = defaultIcons[game.GetAmmoName(display.PrimaryAmmoType)]
	end

	return display
end

function PLUGIN:RestoreAmmoDisplay()
	local weapon = self.hevWeapon
	if (IsValid(weapon) and weapon.CustomAmmoDisplay == self.hevAmmoDisplay) then
		weapon.CustomAmmoDisplay = self.originalAmmoDisplay
	end
	self.hevWeapon, self.hevAmmoDisplay, self.originalAmmoDisplay = nil, nil, nil
end

function PLUGIN:ShouldDrawSandstormAmmoHUD(weapon)
	if (IsValid(weapon) and weapon == self.hevWeapon and weapon.CustomAmmoDisplay == self.hevAmmoDisplay
		and GetHEVWeapon(LocalPlayer()) == weapon) then
		return false
	end
end

function PLUGIN:Think()
	if (ix.plugin.unloaded[self.uniqueID]) then return end

	local weapon = GetHEVWeapon(LocalPlayer())
	if (weapon ~= self.hevWeapon or (weapon and weapon.CustomAmmoDisplay ~= self.hevAmmoDisplay)) then
		self:RestoreAmmoDisplay()
		if (weapon) then
			local original = weapon.CustomAmmoDisplay
			local display = {Draw = true}
			self.hevWeapon, self.originalAmmoDisplay = weapon, original
			self.hevAmmoDisplay = function(active, ...)
				local client = LocalPlayer()
				local hevWeapon, suitClass = GetHEVWeapon(client)
				if (active == self.hevWeapon and hevWeapon == active) then
					return ExactAmmo(client, active, display, suitClass)
				end
				if (original) then return original(active, ...) end
			end
			weapon.CustomAmmoDisplay = self.hevAmmoDisplay
		end
	end

	-- Both the native HUDPaint hook and the SWEP's DrawHUD call this renderer.
	local paint = SandSwep and SandSwep.PaintHUD
	if (weapon and isfunction(paint) and paint ~= self.hevSandstormPaint) then
		self.originalSandstormPaint = paint
		self.hevSandstormPaint = function(...)
			if (self:ShouldDrawSandstormAmmoHUD(self.hevWeapon) ~= false) then return paint(...) end
		end
		SandSwep.PaintHUD = self.hevSandstormPaint
	end
end

function PLUGIN:OnUnload()
	self:RestoreAmmoDisplay()
	if (SandSwep and self.hevSandstormPaint and SandSwep.PaintHUD == self.hevSandstormPaint) then
		SandSwep.PaintHUD = self.originalSandstormPaint
	end
	self.hevSandstormPaint, self.originalSandstormPaint = nil, nil
end
