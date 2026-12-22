local PLUGIN = PLUGIN
local Schema = Schema

ITEM.base				= "base_outfit"
ITEM.name				= "Base clothes"
ITEM.description		= "If you see this, you will die."
ITEM.model				= Model("models/props_c17/suitcase_passenger_physics.mdl")
ITEM.category			= "Clothing - Citizen"
ITEM.permit				= "clothing"
ITEM.width				= 2
ITEM.height				= 2
ITEM.maxArmor			= 0

ITEM.invWidth			= 0
ITEM.invHeight			= 0
ITEM.isBag				= false

ITEM.toxinProtection	= 0 		-- Full protection
ITEM.toxinResistance	= 0			-- Partial protection, 0.5 multiplier

ITEM.equipPriority		= 1
ITEM.outfitCategory		= "torso"	-- Any string value. OR table values. {"torso","arms"} I suggest we standardize this for no conflicts since it can be *anything*.

ITEM.canColorize = false

--[[
This is a tricky function not handled in this plugin. 
I generalized it for our schema so we can later apply it to things outside of this plugin. Hair and otherwise..

-- These values are setting interal Source Engine VMT Floats! These are *0-1* NOT 0-255!
ITEM.proxyColorData = {
	["TorsoColor"] = Vector(0.8, 0.2, 1.0) 
}
--]]

ITEM.attribBoosts	= {}		-- optional attribute boosts. of the form {["attribute_id"] = value, ...}

								-- Singular .. = "string" or table .. = {".wav",".ogg"}
ITEM.equipSound		= {"npc/combine_soldier/zipline_clothing1.wav", "npc/combine_soldier/zipline_clothing2.wav"}
ITEM.unequipSound	= {"npc/combine_soldier/zipline_clip1.wav", "npc/combine_soldier/zipline_clip2.wav"}

--[[ 
	Code divers, developers, and those who may drudge. This code is NOT for you to dive into. 
	There is _so_ much fucking stuff in here I have to include from multiple bases.
	Just so I can have compatability with like maybe two items.

	Hours WILL be wasted trying to understand the order to everything here.
]]--
function ITEM:GetInventory()
	local index = self:GetData("id")

	if (index) then
		return ix.item.inventories[index]
	end
end
function ITEM:OnInstanced(invID, x, y)
	-- existing outfit setup
	if self.bodyGroups then
		self:SetData("groups", self.bodyGroups)
	end
	if self.replacements then
		self:SetData("replacements", self.replacements)
	end
	if self.newSkin then
		self:SetData("newSkin", self.newSkin)
	end
	self:SetData("isBag", self.isBag or false)

	-- Bag setup (borrowed from bag base)
	if (self:GetData("isBag",false) == true) and not self:GetData("id") then
		local inventory = ix.item.inventories[invID]
		ix.inventory.New(inventory and inventory.owner or 0, self.uniqueID, function(inv)
			local client = inv:GetOwner()
			inv.vars.isBag = self.uniqueID
			self:SetData("id", inv:GetID())

			if IsValid(client) then
				inv:AddReceiver(client)
			end
		end)
	end
end
function ITEM:OnRegistered()
	if self.isBag == true then
		ix.inventory.Register(self.uniqueID, self.invWidth, self.invHeight, true)
		ITEM.GetInv = ITEM.GetInventory
	end
end
function ITEM:OnSendData()
	local index = self:GetData("id")

	if self.isBag == true then
		if (index) then
			local inventory = ix.item.inventories[index]

			if (inventory) then
				inventory.vars.isBag = self.uniqueID
				inventory:Sync(self.player)
				inventory:AddReceiver(self.player)
			else
				local owner = self.player:GetCharacter():GetID()

				ix.inventory.Restore(self:GetData("id"), self.invWidth, self.invHeight, function(inv)
					inv.vars.isBag = self.uniqueID
					inv:SetOwner(owner, true)

					if (!inv.owner) then
						return
					end

					for client, character in ix.util.GetCharacters() do
						if (character:GetID() == inv.owner) then
							inv:AddReceiver(client)
							break
						end
					end
				end)
			end
		else
			ix.inventory.New(self.player:GetCharacter():GetID(), self.uniqueID, function(inv)
				self:SetData("id", inv:GetID())
			end)
		end
	end
end
function ITEM:GetOutfitCategories()
	if istable(self.outfitCategory) then
		return self.outfitCategory
	elseif isstring(self.outfitCategory) then
		return { self.outfitCategory }
	end
	return {}
end
function ITEM:IsModelReplacing()
	return isfunction(self.OnGetReplacement)
		or self.replacement ~= nil
		or self.replacements ~= nil
end
function PLUGIN:GetBodygroupInfo(model)
	return self.lookupBodyGroups[string.lower(model)]
end
function ITEM:CheckForOverlappingSlots(current)
    if !current.outfitCategory then return false end

    local slots1 = {}
    if isstring(self.outfitCategory) then
        slots1[self.outfitCategory] = true
    elseif istable(self.outfitCategory) then
        for _, slot in ipairs(self.outfitCategory) do
            slots1[slot] = true
        end
    end

    if isstring(current.outfitCategory) then
        if slots1[current.outfitCategory] then
            return true
        end
    elseif istable(current.outfitCategory) then
        for _, slot in ipairs(current.outfitCategory) do
            if slots1[slot] then
                return true
            end
        end
    end

    return false
end
function ITEM:EmptyOutfitSlots()
	for k, _ in self.player:GetCharacter():GetInventory():Iter() do
		if k:GetData("equip", false) and k.outfitCategory and (k.id != self.id) then
			if self:CheckForOverlappingSlots(k) then
				if k.RemovePart then -- Pac3 compat. May remove.
					k:RemovePart(self.player)
				elseif k.RemoveOutfit then
					k:RemoveOutfit(self.player)
				end
				break
			end
		end
	end
end
local function ApplyClothingChange(client, action, item)
	local suit = IsValid(client) and client.ixHEVSuit
	if IsValid(suit) and suit.WithHelixClothing then
		return suit:WithHelixClothing(client, action, item)
	end
	return Schema:WithModelOutfitAppearance(client, action, item)
end

local function AddOutfitBody(self, client)
	if not client then return end
	local char = client:GetCharacter()
	if not char then return end
	
	self:SetData("didReplaceModel", self:IsModelReplacing())
	self:SetData("equip", true)
	--self:SetData("groups", (self.bodyGroups or {}))

	local groups = char:GetData("groups", {})

	-- Save existing bodygroups once for each slot category
	for _, cat in ipairs(self:GetOutfitCategories()) do
		if not table.IsEmpty(groups) then
			char:SetData("oldGroups" .. cat, groups)
			char:SetData("groups", {})
			if self:IsModelReplacing() then
				client:ResetBodygroups()
			end
		end
	end

	-- Handle model replacement
	if self:IsModelReplacing() then
		local newModel
		if isfunction(self.OnGetReplacement) then
			newModel = self:OnGetReplacement()
		elseif istable(self.replacements) then
			newModel = client:GetModel()
			if (#self.replacements == 2 and isstring(self.replacements[1])) then
				newModel = newModel:gsub(self.replacements[1], self.replacements[2])
			else
				for _, v in ipairs(self.replacements) do
					newModel = newModel:gsub(v[1], v[2])
				end
			end
		elseif isstring(self.replacement) then
			newModel = self.replacement
		end

		if newModel then
			for _, cat in ipairs(self:GetOutfitCategories()) do
				char:SetData("oldModel" .. cat, char:GetData("oldModel" .. cat, client:GetModel()))
			end
			char:SetModel(newModel)
		end
	end
	-- Handle skin
	if self.newSkin then
		for _, cat in ipairs(self:GetOutfitCategories()) do
			char:SetData("oldSkin" .. cat, client:GetSkin())
		end
		client:SetSkin(self.newSkin)
	end

	-- Model replacement resets the creator-selected hair and beard. Restore the
	-- permanent choices before this outfit applies its own bodygroup overrides.
	if PLUGIN.ApplyCharacterBodygroups then
		PLUGIN:ApplyCharacterBodygroups(client, char)
	end

	-- Apply saved or default bodygroups
	local model = string.lower(client:GetModel())
	local info = PLUGIN.lookupBodyGroups[model]
	local groups = self:GetData("groups", {})

	if not table.IsEmpty(groups) and self:ShouldRestoreBodygroups() then
		for k, v in pairs(groups) do
			local idx = client:FindBodygroupByName(k)
			if idx ~= -1 then
				--print("1 SetBody "..idx.." on "..k.." = "..v)
				client:SetBodygroup(idx, v)
			else
				--print("1 SetBody failed on k-".. k .." v-"..v)
			end
		end
	elseif istable(groups) then
		for k, v in pairs(groups) do
			local idx = client:FindBodygroupByName(k)
			if idx ~= -1 then
				--print("2 SetBody "..idx.." on "..k.." = "..v)
				client:SetBodygroup(idx, v)
			else
				--print("2 SetBody failed on k-".. k .." v-"..v)
			end
		end
	end
	
	if info and groups then
		--print("- Checking model bodygroup overrides for", model)
		for k, v in pairs(groups) do
			if v == PLUGIN.specialMarkers.noHair and info.noHair then
				--print("[OutfitBase] Applying noHair override: '"..model.."' -> "..info.noHair.." ("..k..")")
				local idx = client:FindBodygroupByName(k)
				client:SetBodygroup(idx, info.noHair)
			else
				--print("[OutfitBase] Skipped "..k..": value="..tostring(v))
			end
		end
	else
		--print("[OutfitBase] No model info or groups found.")
	end
	if self.proxyColorData then 
		client.MatP_ProxyColorCache = client.MatP_ProxyColorCache or {}
		for proxyName, vec in pairs(self.proxyColorData) do
			-- store current color before replacing
			local oldColor = Schema:GetProxyColorData(client)[proxyName]
			if oldColor then
				client.MatP_ProxyColorCache[proxyName] = oldColor
			end
			Schema:SetProxyColor(client, proxyName, vec)
		end
	end
	-- Apply saved submaterials
	local mats = self:GetData("submaterial", {})
	if not table.IsEmpty(mats) and self:ShouldRestoreSubMaterials() then
		for k, v in pairs(mats) do
			if isnumber(k) and isstring(v) then
				client:SetSubMaterial(k - 1, v)
			end
		end
	end

	-- Attribute boosts
	if istable(self.attribBoosts) then
		for k, v in pairs(self.attribBoosts) do
			char:AddBoost(self.uniqueID, k, v)
		end
	end

	if self.isBag == true then
		local bagInv = self:GetInventory()
		if bagInv then
			bagInv:AddReceiver(client)
			bagInv:SetOwner(client)
		end
	end
	
	client:SetupHands()
	if self.toxinProtection and self.toxinProtection > 0 then
		client:SetNetVar("toxinProtection", CurTime() + 999999)
	end
	if self.toxinResistance and self.toxinResistance > 0 then
		client:SetNetVar("toxinResistance", CurTime() + 999999)
	end
	self:OnEquipped()
end
function ITEM:AddOutfitBody(client)
	return ApplyClothingChange(client, AddOutfitBody, self)
end

local function ResetSubMaterials(client)
	for k, _ in ipairs(client:GetMaterials()) do
		if (client:GetSubMaterial(k - 1) != "") then
			client:SetSubMaterial(k - 1)
		end
	end
end
local function RemoveOutfit(self, client)
	if not client then return end
	local char = client:GetCharacter()
	if not char then return end

	self:SetData("equip", false)

	-- Save current submaterials
	local mats = {}
	for k, _ in ipairs(client:GetMaterials()) do
		if client:GetSubMaterial(k - 1) ~= "" then
			mats[k] = client:GetSubMaterial(k - 1)
		end
	end
	if not table.IsEmpty(mats) then
		self:SetData("submaterial", mats)
	end
	ResetSubMaterials(client)

	if self.proxyColorData then 
		if client.MatP_ProxyColorCache then
			for proxyName in pairs(self.proxyColorData) do
				local cached = client.MatP_ProxyColorCache[proxyName]
				if cached then
					Schema:SetProxyColor(client, proxyName, cached)
					client.MatP_ProxyColorCache[proxyName] = nil
				else
					Schema:SetProxyColor(client, proxyName, Vector(1,1,1))
				end
			end
		end 
	end
	-- Save current bodygroups
	local groups = {}
	for i = 0, (client:GetNumBodyGroups() - 1) do
		local bg = client:GetBodygroup(i)
		if bg > 0 then
			groups[i] = bg
		end
	end

	-- Reset only bodygroups that this outfit modified
	local groupsToReset = self:GetData("groups", {})

	for k, _ in pairs(groupsToReset) do
		local idx = client:FindBodygroupByName(k)
		if idx ~= -1 then
			client:SetBodygroup(idx, 0)
		end
	end

	-- Restore models and skins for all categories
	if self:GetData("didReplaceModel", false) then
		for _, cat in ipairs(self:GetOutfitCategories()) do
			local oldModel = char:GetData("oldModel" .. cat)
			if oldModel then
				char:SetModel(oldModel)
				char:SetData("oldModel" .. cat, nil)
			end
		end
	end
	for _, cat in ipairs(self:GetOutfitCategories()) do
		if self.newSkin then
			local oldSkin = char:GetData("oldSkin" .. cat)
			if oldSkin then
				client:SetSkin(oldSkin)
				char:SetData("oldSkin" .. cat, nil)
			else
				client:SetSkin(0)
			end
		end
	end
	-- Restore original bodygroups for each category
	for _, cat in ipairs(self:GetOutfitCategories()) do
		local oldGroups = char:GetData("oldGroups" .. cat, {})
		local groupsToRestore = self:GetData("groups", {})
	
		if not table.IsEmpty(oldGroups) then
			for k, v in pairs(groupsToRestore) do
				if oldGroups[k] ~= nil then
					client:SetBodygroup(k, oldGroups[k])
				end
			end
			char:SetData("oldGroups" .. cat, nil)
		end
	end	

	-- Returning from a replacement model resets its bodygroups again, so make
	-- the character-creator hair and beard visible immediately after removal.
	if PLUGIN.ApplyCharacterBodygroups then
		PLUGIN:ApplyCharacterBodygroups(client, char)
	end

	-- Remove attribute boosts
	if istable(self.attribBoosts) then
		for k, _ in pairs(self.attribBoosts) do
			char:RemoveBoost(self.uniqueID, k)
		end
	end

	-- Remove attachments if used
	for k, _ in pairs(self:GetData("outfitAttachments", {})) do
		self:RemoveAttachment(k, client)
	end

	if self.isBag == true then
		local bagInv = self:GetInventory()
		if bagInv then
			bagInv:RemoveReceiver(client)
			bagInv:SetOwner(nil)
		end
	end

	client:SetupHands()
	if self.toxinProtection and self.toxinProtection > 0 then
		client:SetNetVar("toxinProtection", 0)
	end
	if self.toxinResistance and self.toxinResistance > 0 then
		client:SetNetVar("toxinResistance", 0)
	end
	self:OnUnequipped()
end

function ITEM:RemoveOutfit(client)
	return ApplyClothingChange(client, RemoveOutfit, self)
end

ITEM.functions.Equip = {
	name = "Wear",
	tip = "equipTip",
	icon = "icon16/tick.png",
	OnRun = function(item)
		local client = item.player
		local char = client:GetCharacter()
		
		item:EmptyOutfitSlots()

		if item.equipSound then
			local snd = item.equipSound
			if istable(snd) then
				snd = snd[math.random(1, #snd)]
			end
			if char.PlaySound then -- play clientside
				char:PlaySound(snd)
			else -- if not possible, play serverside
				client:EmitSound(snd, 60, 105, 1)
			end
		end
		item:AddOutfitBody(client)
		item:SetData("equip", true)
		if item.attribBoosts then
			for k, v in pairs(item.attribBoosts) do
				char:AddBoost(item.uniqueID, k, v)
			end
		end
		item:OnEquipped()
		return false
	end,
	OnCanRun = function(item)
		local client = item.player

		return !IsValid(item.entity) and IsValid(client) and item:GetData("equip") != true and
			hook.Run("CanPlayerEquipItem", client, item) != false
	end
}
ITEM.functions.EquipUn = { -- sorry, for name order.
	name = "Remove",
	tip = "unequipTip",
	icon = "icon16/cross.png",
	OnRun = function(item)
		local client = item.player
		local char = client:GetCharacter()
		
		item:RemoveOutfit(client)

		if item.unequipSound then
			local snd = item.unequipSound
			if istable(snd) then
				snd = snd[math.random(1, #snd)]
			end
			if char.PlaySound then -- play clientside
				char:PlaySound(snd)
			else -- if not possible, play serverside
				client:EmitSound(snd, 60, 105, 1)
			end
		end

		return false
	end,
	OnCanRun = function(item)
		local client = item.player

		return !IsValid(item.entity) and IsValid(client) and item:GetData("equip") == true and
			hook.Run("CanPlayerUnequipItem", client, item) != false
	end
}
ITEM.functions.View = ITEM.functions.View or {
	icon = "icon16/briefcase.png",
	OnClick = function(item)
		-- Only proceed if this item is a bag and has an inventory id
		if not item.isBag then
			return false
		end

		local index = item:GetData("id", "")
		if not index or index == "" then
			return false
		end

		local panel = ix.gui["inv" .. index]
		local inventory = ix.item.inventories[index]
		local parent = IsValid(ix.gui.menuInventoryContainer) and ix.gui.menuInventoryContainer or ix.gui.openedStorage

		if IsValid(panel) then
			panel:Remove()
		end

		if inventory and inventory.slots then
			panel = vgui.Create("ixInventory", IsValid(parent) and parent or nil)
			panel:SetInventory(inventory)
			panel:ShowCloseButton(true)
			panel:SetTitle(item.GetName and item:GetName() or L(item.name))

			if parent != ix.gui.menuInventoryContainer then
				panel:Center()
				if parent == ix.gui.openedStorage then
					panel:MakePopup()
				end
			else
				panel:MoveToFront()
			end

			ix.gui["inv" .. index] = panel
		else
			ErrorNoHalt("[Helix] Attempt to view an uninitialized bag inventory '" .. tostring(index) .. "'\n")
		end

		return false
	end,
	OnCanRun = function(item)
		-- Return true only if item is a bag and conditions to open it are met.
		if not item.isBag then
			return false
		end

		return !IsValid(item.entity)
			and item:GetData("id")
			and !IsValid(ix.gui["inv" .. item:GetData("id", "")])
	end
}
ITEM.functions.combine = ITEM.functions.combine or {
	OnRun = function(item, data)
		if not item.isBag then
			return false
		end

		-- protect against bad data
		if not data or not data[1] then
			return false
		end

		local target = ix.item.instances[data[1]]
		if not target then return false end

		target:Transfer(item:GetData("id"), nil, nil, item.player)

		return false
	end,
	OnCanRun = function(item, data)
		-- Only allow combining if this is a bag and its inventory is valid.
		if not item.isBag then
			return false
		end

		local index = item:GetData("id", "")
		if not index or index == "" then
			return false
		end

		local inventory = ix.item.inventories[index]
		return inventory != nil
	end
}
