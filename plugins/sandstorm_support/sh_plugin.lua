PLUGIN.name = "Sandstorm Weapon Support"
PLUGIN.description = "Registers Sandstorm weapons, throwables, binoculars and ammunition as Helix inventory items."
PLUGIN.author = "Engi Man"

ix.config.Add("sandstormHUDHealth", false, "Show health and armor on Sandstorm's HUD.", nil, {
	category = "Sandstorm"
})

ix.util.Include("cl_hud.lua")

-- These Sandstorm world models already render upright with the default camera.
local uprightModels = {
	["w_ash-12"] = true,
	w_gsh18 = true,
	w_ron_grizzly = true,
	w_sand_mk23 = true,
	w_sand_sr2m = true,
	w_vityaz = true
}

-- These Fire Support SWEPs have no magazine or attachment state.
local binocularClasses = {
	weapon_sfs_binos_ins = true,
	weapon_sfs_binos_sec = true
}

local function GetWeaponIconCamera(model)
	local name = model:lower():match("^models/weapons/sandswep/([^/]+)%.mdl$")
	if (not name or uprightModels[name]) then return end

	local entity = ClientsideModel(model, RENDERGROUP_OTHER)
	if (not IsValid(entity)) then return end

	entity:SetNoDraw(true)
	local camera = PositionSpawnIcon(entity, vector_origin)
	entity:Remove()

	camera.angles.r = camera.angles.r + 180
	return {pos = camera.origin, ang = camera.angles, fov = camera.fov}
end

PLUGIN.recoilScales = PLUGIN.recoilScales or {}

function PLUGIN:WrapRecoilScale(swep)
	local original = swep.GetRecoilScale
	if (not swep.IsSandSwep or swep.IsSandRTBR or not isfunction(original)) then return end

	local wrapped = self.recoilScales[original]
	if (not wrapped) then
		wrapped = function(weapon, ...)
			local scale = original(weapon, ...)
			local owner = weapon:GetOwner()
			if (ix.plugin.unloaded[self.uniqueID] or not IsValid(owner) or not owner:IsPlayer()) then return scale end

			local suit = owner:GetNW2Entity("BMBS_GUARD_VEST")
			local mark = IsValid(suit) and suit.SuitType
			if (mark == "III" and not suit:GetNWBool("ixHEVBrokenMarkIII")) then return scale * 0.5 end
			if (mark ~= "IV" and owner:IsCriticallyInjured()) then scale = scale * 2 end
			if (Schema:IsWearingSuperheavyArmor(owner)) then scale = scale * 0.8 end
			return scale
		end
		self.recoilScales[original] = wrapped
		self.recoilScales[wrapped] = wrapped
	end

	if (original ~= wrapped) then swep.GetRecoilScale = wrapped end
end

PLUGIN.sprintChecks = PLUGIN.sprintChecks or {}

function PLUGIN:WrapSprintCheck(swep)
	local original = swep.WantsSprint
	if (not swep.IsSandSwep or not isfunction(original)) then return end

	local wrapped = self.sprintChecks[original]
	if (not wrapped) then
		wrapped = function(weapon, owner, ...)
			if (not ix.plugin.unloaded[self.uniqueID] and IsValid(owner) and owner:IsPlayer()
				and owner:IsHEVSprintBlocked()) then
				return false
			end
			return original(weapon, owner, ...)
		end
		self.sprintChecks[original] = wrapped
		self.sprintChecks[wrapped] = wrapped
	end

	if (original ~= wrapped) then swep.WantsSprint = wrapped end
end

function PLUGIN:OnLoaded()
	for _, swep in ipairs(weapons.GetList()) do
		self:WrapRecoilScale(swep)
		self:WrapSprintCheck(swep)
	end
	for _, entity in ents.Iterator() do
		if (entity:IsWeapon()) then
			self:WrapRecoilScale(entity)
			self:WrapSprintCheck(entity)
		end
	end
end

function PLUGIN:OnEntityCreated(entity)
	if (not entity:IsWeapon()) then return end
	-- Existing weapon entities can have their own copy of the inherited method.
	timer.Simple(0, function()
		if (IsValid(entity)) then
			self:WrapRecoilScale(entity)
			self:WrapSprintCheck(entity)
		end
	end)
end

function PLUGIN:RegisterWeapons()
	if (not weapons.GetStored("weapon_sand_base")) then return end

	local registeredWeapons, registeredAmmo = {}, {}
	for _, item in pairs(ix.item.list) do
		if (item.isWeapon and item.class) then registeredWeapons[item.class] = true end
		if (isstring(item.ammo) and item.functions.use) then registeredAmmo[item.ammo:lower()] = true end
	end

	local ammoTypes = {}
	local function AddAmmo(ammoType, amount)
		if (not isstring(ammoType) or game.GetAmmoID(ammoType) < 0) then return end
		ammoType = ammoType:lower()
		if (registeredAmmo[ammoType]) then return end
		ammoTypes[ammoType] = math.max(ammoTypes[ammoType] or 0, math.Clamp(amount or 1, 1, 60))
	end

	local attachments = SandSwep and SandSwep.Attachments or {}
	local previousItem = ITEM
	for _, entry in ipairs(weapons.GetList()) do
		local class = entry.ClassName
		if (not entry.Spawnable or not class) then continue end

		local swep = weapons.Get(class)
		local isBinoculars = binocularClasses[class] == true
		if (not swep or swep.AdminOnly or (not isBinoculars and (not swep.IsSandSwep or not swep.SetMags))) then continue end

		local id = "sandstorm_" .. class
		local item = ix.item.list[id]
		if ((not item and not registeredWeapons[class]) or (item and item.plugin == self.uniqueID)) then
			item = item or ix.item.Register(id, "base_sandstorm_weapons", false, nil, true)
			item.plugin = self.uniqueID
			item.class = class
			item.name = swep.PrintName or class
			item.description = isstring(swep.Description) and swep.Description ~= "" and swep.Description or item.name
			local category = isstring(swep.SubCategory) and swep.SubCategory or "Weapons"
			item.category = "Sandstorm - " .. category
			item.isSandstormBinoculars = isBinoculars
			item.isGrenade = swep.IsSandGrenade == true
			item.isSandstormDetonator = swep.IsSandDetonator == true
			-- Each class has its own ammo pool and can use a separate hotbar cell.
			item.weaponCategory = isBinoculars and "binoculars"
				or (item.isGrenade or item.isSandstormDetonator) and ("throwable_" .. class)
				or swep.Slot == 0 and "melee" or swep.Slot == 1 and "sidearm"
				or swep.StripWhenEmpty and "throwable" or "Primary"
			if (isstring(swep.WorldModel) and file.Exists(swep.WorldModel, "GAME")) then
				item.model = swep.WorldModel
			end
		end

		if (isBinoculars) then continue end
		if (not swep.NoAmmo and swep.Primary) then AddAmmo(swep.Primary.Ammo, swep.Primary.ClipSize) end
		if (swep.Secondary) then AddAmmo(swep.Secondary.Ammo, swep.Secondary.ClipSize) end
		for _, slot in pairs(swep.AttachmentSlots or {}) do
			for _, attachment in ipairs(slot.Attachments or {}) do
				local definition = attachments[attachment]
				local launcher = definition and definition.GL
				if (launcher) then
					local ammoType = istable(launcher) and launcher.Ammo
					AddAmmo(ammoType or (swep.GLDefaults and swep.GLDefaults.Ammo), 3)
				end
			end
		end
	end

	for ammoType, amount in pairs(ammoTypes) do
		local id = "sandstorm_ammo_" .. ammoType:gsub("[^%w_]", "_")
		if (not ix.item.list[id]) then
			local item = ix.item.Register(id, "base_sandstorm_ammo", false, nil, true)
			item.plugin = self.uniqueID
			item.ammo = ammoType
			item.ammoAmount = amount
			item.name = ammoType .. " Ammo"
			if (ammoType == "smg1_grenade") then
				item.name = "Underbarrel Grenades"
				item.model = "models/Items/AR2_Grenade.mdl"
			end
		end
	end
	ITEM = previousItem
end

function PLUGIN:InitializedPlugins()
	self:RegisterWeapons()
end

-- Some packs define their ammo types in Initialize, after Helix loads its plugins.
function PLUGIN:InitPostEntity()
	self:RegisterWeapons()

	if (CLIENT) then
		for _, item in pairs(ix.item.list) do
			if (item.isSandstormWeapon and not item.iconCam and not item:GetSandstormSpawnMenuIcon()) then
				item.iconCam = GetWeaponIconCamera(item.model)
			end
		end
	end
end

if (SERVER) then
	function PLUGIN:PlayerDeath(client)
		if (not client:GetCharacter()) then return end

		for _, weapon in ipairs(client:GetWeapons()) do
			local item = weapon.ixItem
			if (item and item.isSandstormWeapon and item:GetData("equip")) then
				if (item.isGrenade and weapon:GetGrenadeCount() == 0) then
					item:Remove()
				else
					item:SaveSandstormState(weapon, true)
				end
			end
		end
	end
end
