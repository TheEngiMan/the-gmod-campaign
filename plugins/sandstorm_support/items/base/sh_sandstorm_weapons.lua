ITEM.base = "base_weapons"
ITEM.name = "Sandstorm Weapon"
ITEM.category = "Sandstorm - Weapons"
ITEM.isSandstormWeapon = true
ITEM.width = 1
ITEM.height = 1

local function Slot(category)
	category = string.lower(category or "")
	if (category == "secondary") then return "sidearm" end
	if (category == "knife") then return "melee" end
	return category
end

function ITEM:GetStoredThrowables(data)
	data = data or self.data or {}
	local state = data.sandstorm or {}
	if (state.rounds ~= nil) then return state.rounds end

	-- Older items stored a clip and magazines even for reserve-fed throwables.
	-- An empty legacy record came from the old equip path, which supplied no throws.
	local rounds = state.clip or data.ammo or 0
	for _, count in ipairs(state.mags or {}) do rounds = rounds + count end
	return math.max(rounds, 1)
end

if (CLIENT) then
	local spawnMenuIcons = {}
	local renderedSpawnIcons = {}
	local weaponIconCameras = {}
	-- These world models already render upright with the default camera.
	local uprightModels = {
		["w_ash-12"] = true,
		w_gsh18 = true,
		w_ron_grizzly = true,
		w_sand_mk23 = true,
		w_sand_sr2m = true,
		w_vityaz = true
	}

	function ITEM:GetSandstormSpawnMenuIcon()
		local class = self.class
		if (not class) then return end
		local material = spawnMenuIcons[class]
		if (material ~= nil) then return material or nil end

		local path = "sandswep/hud/weapons/icon/" .. class
		if (file.Exists("materials/" .. path .. ".vmt", "GAME")) then
			material = Material(path, "smooth")
		end

		if (not material or material:IsError()) then
			local entry = list.Get("Weapon")[class]
			local path = entry and entry.IconOverride or ("entities/" .. class .. ".png")
			material = Material(path, "smooth")
			if (material:IsError()) then
				material = Material(path:Replace("entities/", "VGUI/entities/"):Replace(".png", ""), "smooth")
			end
		end

		spawnMenuIcons[class] = not material:IsError() and material or false
		return spawnMenuIcons[class] or nil
	end

	function ITEM:GetIconCamera()
		if (self.iconCam) then return self.iconCam end

		local model = self.iconModel or self:GetModel()
		local modelKey = model:lower()
		local name = modelKey:match("^models/weapons/sandswep/([^/]+)%.mdl$")
		if (not name or uprightModels[name] or self:GetSandstormSpawnMenuIcon()) then return end

		local cached = weaponIconCameras[modelKey]
		if (cached) then return cached end
		if (not file.Exists(model, "GAME")) then return end

		local entity = ClientsideModel(model, RENDERGROUP_OTHER)
		if (not IsValid(entity)) then return end
		entity:SetNoDraw(true)
		local camera = PositionSpawnIcon(entity, vector_origin)
		entity:Remove()
		if (not camera) then return end

		camera.angles.r = camera.angles.r + 180
		cached = {pos = camera.origin, ang = camera.angles, fov = camera.fov}
		weaponIconCameras[modelKey] = cached
		return cached
	end

	function ITEM:PaintSandstormSpawnMenuIcon(icon)
		local material = self:GetSandstormSpawnMenuIcon()
		if (not material) then return end

		local image = icon.Icon
		local x, y = image:GetPos()
		local width, height = image:GetSize()
		local materialWidth, materialHeight = material:Width(), material:Height()
		local scale = math.min(width / materialWidth, height / materialHeight)
		local drawWidth, drawHeight = materialWidth * scale, materialHeight * scale

		if (image:IsVisible()) then image:SetVisible(false) end
		surface.SetMaterial(material)
		surface.SetDrawColor(255, 255, 255, 255)
		surface.DrawTexturedRect(x + (width - drawWidth) * 0.5, y + (height - drawHeight) * 0.5, drawWidth, drawHeight)
		return true
	end

	function ITEM:PaintOver(item)
		item:PaintSandstormSpawnMenuIcon(self)
	end

	function ITEM:RebuildSandstormSpawnIcon(icon, force)
		local camera = self:GetIconCamera()
		if (not camera) then return end

		local width, height = icon:GetSize()
		local key = table.concat({icon:GetModelName(), icon:GetSkinID(), icon:GetBodyGroup(), width, height}, ":")
		if (force or not renderedSpawnIcons[key]) then
			renderedSpawnIcons[key] = true
			icon:RebuildSpawnIconEx({
				cam_pos = camera.pos,
				cam_ang = camera.ang,
				cam_fov = camera.fov
			})
		end

		return true
	end

	function ITEM:PopulateTooltip(tooltip)
		if (self:GetData("equip")) then
			tooltip:GetRow("name"):SetBackgroundColor(derma.GetColor("Success", tooltip))
			return
		end

		local swep = weapons.Get(self.class)
		if (not swep or swep.NoAmmo or swep.HideExactAmmo or self.isSandstormDetonator
			or self.isSandstormBinoculars) then return end
		if (self.isGrenade) then
			local row = tooltip:AddRow("sandstormAmmo")
			row:SetText(("%d remaining"):format(self:GetStoredThrowables()))
			row:SizeToContents()
			return
		end

		local state = self:GetData("sandstorm", {})
		local spare = 0
		for _, rounds in ipairs(state.mags or {}) do spare = spare + rounds end

		local firstRound = (swep.Disposable or swep.StripWhenEmpty) and 1 or 0
		local row = tooltip:AddRow("sandstormAmmo")
		row:SetText(("%d loaded  /  %d spare"):format((state.clip or self:GetData("ammo", firstRound))
			+ (state.tube or 0), spare))
		row:SizeToContents()
	end
end

function ITEM:SaveSandstormState(weapon, onDeath)
	if (self.isSandstormDetonator or self.isSandstormBinoculars) then return end

	local state = {
		attachments = weapon:GetAttData(),
		skins = weapon:GetAttSkins(),
		fireMode = weapon:GetFireMode(),
		lastFireMode = weapon:GetFireModes()[weapon:GetLastFireModeIndex()]
	}

	if (onDeath) then
		state.clip, state.mags = 0, {}
	else
		state.clip = math.max(weapon:Clip1(), 0)
		state.mags = table.Copy(weapon:GetMags())
		state.tube = weapon.Tubes and weapon:GetOtherTube() or nil
		state.tubeSwapped = weapon.Tubes and weapon:GetTubeSwapped() or nil
		state.needsCycle = weapon:GetNeedsCycle()
		state.reloadStage = weapon:GetReloadStage()
		state.reloadTime = weapon:GetReloadSaveTime()
		state.gl = weapon:GetGLDef() and math.max(weapon:Clip2(), 0) or 0
		state.glAmmo = state.gl > 0 and game.GetAmmoName(weapon:GetGLAmmoType()) or nil
	end

	self:SetData("sandstorm", state)
end

function ITEM:RestoreSandstormState(weapon)
	local state = self:GetData("sandstorm", {})

	-- The base may apply a player's session preset during Give. Start with the
	-- factory loadout so only this item's attachments can override it.
	weapon:SetAttData("")
	weapon:SetAttSkins("")
	weapon:ApplyDefaultAttachments()
	if (state.attachments) then
		-- ApplyLoadout validates against installed prerequisites. Retry until the
		-- slots settle so attachments that require another slot can be restored.
		for _ in pairs(weapon:GetAttachmentSlots()) do
			local previous = weapon:GetAttData()
			weapon:ApplyLoadout(state.attachments, state.skins)
			if (weapon:GetAttData() == previous) then break end
		end
	end
	weapon._lastMagKey = nil
	weapon:UpdateMagSize()

	local firstRound = (weapon.Disposable or weapon.StripWhenEmpty) and 1 or 0
	local clip = state.clip or self:GetData("ammo", firstRound)
	local size = math.max(weapon:GetMagSize(), 0)
	local chamber = weapon.ChamberRound and 1 or 0
	weapon:SetClip1(math.Clamp(clip, 0, size + chamber))
	weapon:SetMags(state.mags or {})
	if (weapon.Tubes) then
		weapon:SetOtherTube(math.Clamp(state.tube or 0, 0, size))
		weapon:SetTubeSwapped(state.tubeSwapped == true)
	end
	weapon:SetNeedsCycle(state.needsCycle == true)
	weapon:SetReloadStage(state.reloadStage or 0)
	weapon:SetReloadSaveTime(state.reloadTime or 0)
	weapon:SetGLGiven(true)
	local glAmmo = weapon:GetGLDef() and game.GetAmmoName(weapon:GetGLAmmoType())
	weapon:SetClip2(glAmmo and glAmmo == state.glAmmo and math.Clamp(state.gl or 0, 0, 1) or 0)

	local firstFiringMode = weapon:FirstFiringMode()
	local mode = weapon:FindFireMode(state.fireMode or weapon.DefaultFireMode) or firstFiringMode or 1
	weapon:SetFireModeIndex(mode)
	weapon:SetLastFireModeIndex(weapon:FindFireMode(state.lastFireMode) or firstFiringMode or mode)
end

function ITEM:IsSupportedSandstormWeapon(swep)
	return swep and (self.isSandstormBinoculars or (swep.IsSandSwep and swep.SetMags))
end

local function UpdateGrenadeWeaponItem(client, weapon)
	local grenades = weapon.ixSandstormGrenades
	weapon.ixItem = grenades.items[1]
	if (weapon.ixItem) then
		client.carryWeapons[grenades.category] = weapon
	elseif (client.carryWeapons[grenades.category] == weapon) then
		client.carryWeapons[grenades.category] = nil
	end
end

local function UpdateGrenadeItems(client, weapon, usedAmmo)
	local grenades = weapon.ixSandstormGrenades
	local items = grenades.items
	local equippedRounds = 0
	for _, item in ipairs(items) do equippedRounds = equippedRounds + item:GetStoredThrowables() end
	local spent = math.max(equippedRounds - client:GetAmmoCount(grenades.ammo), usedAmmo or 0)

	-- The SWEP uses one reserve pool. Charge throws to equipped items in equip order.
	while (spent > 0 and #items > 0) do
		local item = items[1]
		local rounds = item:GetStoredThrowables()
		local used = math.min(rounds, spent)
		spent = spent - used
		item:SetData("sandstorm", {rounds = rounds - used})
		if (used == rounds) then
			table.remove(items, 1)
			-- Wait for a throw or inventory transfer already in progress to finish.
			timer.Simple(0, function()
				if (ix.item.instances[item.id] == item) then item:Remove() end
			end)
		end
	end
	UpdateGrenadeWeaponItem(client, weapon)
end

local function BindGrenadeWeapon(client, weapon, item, ammo)
	local grenades = {items = {}, ammo = ammo, category = item.weaponCategory, character = client:GetCharacter()}
	weapon.ixSandstormGrenades = grenades

	-- The addon calls this for both its throw and live-drop paths.
	local takeAmmo = weapon.TakePrimaryAmmo
	function weapon:TakePrimaryAmmo(amount)
		local reserve = client:GetAmmoCount(ammo)
		takeAmmo(self, amount)
		UpdateGrenadeItems(client, self, reserve - client:GetAmmoCount(ammo))
	end

	weapon:CallOnRemove("ixSandstormGrenades", function(removed)
		if (not IsValid(client) or not client:Alive() or client:GetCharacter() ~= grenades.character
			or removed.ixItem ~= grenades.items[1] or #grenades.items == 0) then return end

		UpdateGrenadeItems(client, removed)
		local reserve = client:GetAmmoCount(ammo)
		for _, remaining in ipairs(grenades.items) do
			reserve = reserve - remaining:GetStoredThrowables()
			remaining:SetData("equip", nil)
			remaining:RemovePAC(client)
		end
		client:SetAmmo(reserve, ammo)
		grenades.items = {}
		UpdateGrenadeWeaponItem(client, removed)
	end)
	return grenades
end

function ITEM:EquipSandstormGrenade(client, swep, weapon)
	local ammo = game.GetAmmoID(swep.Primary.Ammo)
	local rounds = self:GetStoredThrowables()
	if (ammo < 0 or rounds <= 0) then return end

	local grenades = IsValid(weapon) and weapon.ixSandstormGrenades
	if (IsValid(weapon) and not grenades) then
		client:Notify("You already have this weapon equipped.")
		return
	end
	if (grenades and table.HasValue(grenades.items, self)) then return weapon end
	if (grenades) then UpdateGrenadeItems(client, weapon) end

	local reserve = client:GetAmmoCount(ammo)
	if (client:GiveAmmo(rounds, ammo, true) ~= rounds) then
		client:SetAmmo(reserve, ammo)
		client:Notify("You cannot carry any more of this throwable.")
		return
	end
	if (not grenades) then
		weapon = client:Give(self.class, true)
		if (not IsValid(weapon)) then
			client:SetAmmo(reserve, ammo)
			return
		end
		grenades = BindGrenadeWeapon(client, weapon, self, ammo)
	end

	client.carryWeapons = client.carryWeapons or {}
	grenades.items[#grenades.items + 1] = self
	UpdateGrenadeWeaponItem(client, weapon)
	self:SetData("equip", true)
	return weapon
end

function ITEM:UnequipSandstormGrenade(client, weapon, dropLive)
	local grenades = IsValid(weapon) and weapon.ixSandstormGrenades
	if (grenades and table.HasValue(grenades.items, self)) then
		if (dropLive and weapon:GetGFuseAt() > 0) then weapon:DropLiveGrenade() end
		UpdateGrenadeItems(client, weapon)
		if (table.RemoveByValue(grenades.items, self)) then
			client:SetAmmo(client:GetAmmoCount(grenades.ammo) - self:GetStoredThrowables(), grenades.ammo)
		end
		UpdateGrenadeWeaponItem(client, weapon)
		if (#grenades.items == 0) then client:StripWeapon(self.class) end
	end
	self:SetData("equip", nil)
	self:RemovePAC(client)
end

function ITEM:Equip(client, noSelect, noSound)
	if (not IsValid(client) or not client:Alive() or self:GetOwner() ~= client) then return false end

	local character = client:GetCharacter()
	local swep = weapons.Get(self.class)
	if (not character or not self:IsSupportedSandstormWeapon(swep)) then
		client:Notify("This Sandstorm weapon is unavailable.")
		return false
	end
	if (swep.AdminOnly and not client:IsAdmin()) then return false end
	local weapon = client:GetWeapon(self.class)
	if (self.isGrenade) then
		weapon = self:EquipSandstormGrenade(client, swep, weapon)
		if (not IsValid(weapon)) then return false end
		if (self.OnEquipWeapon) then self:OnEquipWeapon(client, weapon) end
		if (not noSelect) then client:SelectWeapon(self.class) end
		if (not noSound) then client:EmitSound(self.useSound, 80) end
		return true
	end

	local hasWeapon = IsValid(weapon)
	-- The addon gives a remote when a charge is placed. Bind an existing
	-- untracked remote if the player equips the matching inventory item.
	if (hasWeapon and (not self.isSandstormDetonator or weapon.ixItem)) then
		client:Notify("You already have this weapon equipped.")
		return false
	end

	local slot = Slot(self.weaponCategory)
	for _, other in ipairs(client:GetWeapons()) do
		local item = other.ixItem
		if (item and Slot(item.weaponCategory) == slot) then
			client:NotifyLocalized("weaponSlotFilled", self.weaponCategory)
			return false
		end
	end

	if (self.isSandstormDetonator or self.isSandstormBinoculars) then
		if (not hasWeapon) then weapon = client:Give(self.class, true) end
		if (not IsValid(weapon)) then return false end
	else
		-- Sandstorm can absorb loose primary ammo before Give returns.
		local reserve = {}
		for _, fire in ipairs({swep.Primary or {}, swep.Secondary or {}}) do
			local ammoType = isstring(fire.Ammo) and game.GetAmmoID(fire.Ammo) or -1
			if (ammoType >= 0) then reserve[ammoType] = client:GetAmmoCount(ammoType) end
		end
		weapon = client:Give(self.class, true)
		for ammoType, amount in pairs(reserve) do
			if (client:GetAmmoCount(ammoType) ~= amount) then client:SetAmmo(amount, ammoType) end
		end
		if (not IsValid(weapon)) then return false end

		self:RestoreSandstormState(weapon)
		weapon:AbsorbReserveAmmo()
	end
	weapon.ixItem = self
	client.carryWeapons = client.carryWeapons or {}
	client.carryWeapons[self.weaponCategory] = weapon
	self:SetData("equip", true)
	self:SaveSandstormState(weapon)

	-- Disposable weapons can strip their SWEP when spent.
	weapon:CallOnRemove("ixSandstormItem", function(removed)
		if (removed.ixItem ~= self or not IsValid(client)) then return end
		if (client.carryWeapons and client.carryWeapons[self.weaponCategory] == removed) then
			client.carryWeapons[self.weaponCategory] = nil
		end

		if (not client:Alive()
			or client:GetCharacter() ~= character or not self:GetData("equip")) then return end

		local spent = not self.isSandstormDetonator and not self.isSandstormBinoculars
			and (removed.Disposable or removed.StripWhenEmpty)
			and removed:Clip1() <= 0 and removed:GetSpareRounds() <= 0
		self:DetachSandstormWeapon(client, removed, not spent)
		if (spent) then self:Remove() end
	end)

	if (self.OnEquipWeapon) then self:OnEquipWeapon(client, weapon) end
	if (not noSelect) then client:SelectWeapon(self.class) end
	if (not noSound) then client:EmitSound(self.useSound, 80) end
	return true
end

function ITEM:DetachSandstormWeapon(client, weapon, save)
	if (save) then self:SaveSandstormState(weapon) end
	if (weapon) then weapon.ixItem = nil end

	if (client.carryWeapons and client.carryWeapons[self.weaponCategory] == weapon) then
		client.carryWeapons[self.weaponCategory] = nil
	end
	self:SetData("equip", nil)
	self:RemovePAC(client)
end

function ITEM:Unequip(client, playSound, removeItem)
	if (not IsValid(client)) then return false end

	local weapon = client:GetWeapon(self.class)
	if (self.isGrenade) then
		self:UnequipSandstormGrenade(client, weapon, true)
	elseif (IsValid(weapon) and weapon.ixItem == self) then
		if (not self.isSandstormBinoculars) then weapon:InterruptReload() end
		self:DetachSandstormWeapon(client, weapon, true)
		client:StripWeapon(self.class)
	else
		self:DetachSandstormWeapon(client, nil, false)
	end

	if (playSound) then client:EmitSound(self.useSound, 80) end
	if (self.OnUnequipWeapon) then self:OnUnequipWeapon(client, weapon) end
	if (removeItem) then self:Remove() end
	return true
end

function ITEM:OnLoadout()
	if (not self:GetData("equip")) then return end

	local client = self.player
	local weapon = IsValid(client) and client:GetWeapon(self.class)
	if (IsValid(weapon) and weapon.ixItem == self) then return end
	if (not self:Equip(client, true, true)) then
		self:SetData("equip", nil)
	end
end

function ITEM:OnSave()
	local client = self.player
	if (not IsValid(client) or not self:GetData("equip") or self:GetOwner() ~= client) then return end

	local weapon = client:GetWeapon(self.class)
	if (not IsValid(weapon)) then return end
	if (self.isGrenade) then
		if (weapon.ixSandstormGrenades) then UpdateGrenadeItems(client, weapon) end
	elseif (weapon.ixItem == self) then
		self:SaveSandstormState(weapon)
	end
end

-- The inherited drop hook strips before Transfer has succeeded.
ITEM:Hook("drop", function()
end)

function ITEM:OnTransferred(oldInventory)
	if (not self:GetData("equip")) then return end

	local owner = oldInventory and oldInventory.GetOwner and oldInventory:GetOwner()
	if (IsValid(owner)) then
		self:Unequip(owner)
	else
		self:SetData("equip", nil)
	end
end

function ITEM:OnRemoved()
	local owner = self:GetOwner()
	if (not IsValid(owner)) then return end

	local weapon = owner:GetWeapon(self.class)
	if (self.isGrenade) then
		if (IsValid(weapon) and weapon.ixSandstormGrenades and table.HasValue(weapon.ixSandstormGrenades.items, self)) then
			self:UnequipSandstormGrenade(owner, weapon)
		end
	elseif (IsValid(weapon) and weapon.ixItem == self) then
		self:DetachSandstormWeapon(owner, weapon, false)
		owner:StripWeapon(self.class)
	end
end
