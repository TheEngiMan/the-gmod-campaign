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

function ITEM:GetMaxArmorDurability()
	if (self.bodygroupHeadResistance) then return math.Round(self.bodygroupHeadResistance * 2000) end
	return self.maxBallisticHealth
end

function ITEM:GetArmorDurability()
	local maximum = self:GetMaxArmorDurability()
	if (not maximum) then return end
	if (self.maxBallisticHealth) then return math.Clamp(Schema:GetGasMaskBallisticHealth(self), 0, maximum) end
	return math.Clamp(self:GetData("durability", maximum), 0, maximum)
end

if (CLIENT) then
	function ITEM:PaintOver(item, w, h)
		Schema:PaintArmorDurability(item, w, h)
	end
end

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
function ITEM:FitsClothingFamily(family)
	if self.clothingFamilies then return self.clothingFamilies[family] == true end
	if self.uniqueID:match("^vort") then return family == "vortigaunt" end
	if self.uniqueID:match("^mpf") then
		return family == "metropolice" or (family == "citizen" and self:IsModelReplacing())
	end
	return family == "citizen"
end

function ITEM:GetReplacementModel(model)
	if isfunction(self.OnGetReplacement) then return self:OnGetReplacement() end
	if isstring(self.replacement) then return self.replacement end
	if not istable(self.replacements) then return end
	if #self.replacements == 2 and isstring(self.replacements[1]) then
		return (model:gsub(self.replacements[1], self.replacements[2]))
	end
	for _, replacement in ipairs(self.replacements) do
		model = model:gsub(replacement[1], replacement[2])
	end
	return model
end

function ITEM:CanWearClothing(client)
	local character = client:GetCharacter()
	if not character then return false end
	local model = client:GetNetVar("clothingReplacementModel") or character:GetModel()
	local family = Schema:GetClothingModelFamily(client, model)
	if CLIENT then
		-- Helix's custom model setter replicates the player model, not the character variable.
		local visibleModel = client:GetModel()
		local visibleFamily = Schema:GetClothingModelFamily(client, visibleModel)
		if visibleFamily then model, family = visibleModel, visibleFamily end
	end
	if self.replacementClothingFamily then
		if self:GetData("equip", false) then model = character:GetModel() end
		family = Schema:GetClothingModelFamily(client, model)
		if family ~= "citizen" or not model:match("/[a-z]+_%d%d%.mdl$") then return false end
	end
	return self:FitsClothingFamily(family) and (not self.femaleOnly or model:match("/female_") ~= nil)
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
	local inventory = self.player:GetCharacter():GetInventory()
	for _, worn in pairs(inventory:GetItems(true)) do
		if worn:GetData("equip", false) and Schema:DoesEquipmentConflict(self, worn) then
			if worn.RemovePart then
				worn:RemovePart(self.player)
			elseif worn.RemoveOutfit then
				worn:RemoveOutfit(self.player)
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

function ITEM:GetClothingBodygroups(client)
	local groups = self:ShouldRestoreBodygroups() and self:GetData("groups") or self.bodyGroups
	if self.conscriptBodyGroups and Schema:GetClothingModelFamily(client, client:GetModel()) == "conscript" then
		return self.conscriptBodyGroups
	end
	return groups or self.bodyGroups or {}
end

function ITEM:ApplyClothingBodygroups(client)
	for name, value in pairs(self:GetClothingBodygroups(client)) do
		local index = client:FindBodygroupByName(name)
		if index >= 0 then
			if value == PLUGIN.specialMarkers.noHair then
				local info = PLUGIN:GetBodygroupInfo(client:GetModel())
				value = info and info.noHair or client:GetBodygroupCount(index) - 1
			end
			if isnumber(value) and value >= 0 and value < client:GetBodygroupCount(index) then
				client:SetBodygroup(index, value)
			end
		end
	end
end

function ITEM:ApplyClothingReplacement(client)
	local character = client:GetCharacter()
	local model = self:GetReplacementModel(character:GetModel())
	if not model or not util.IsValidModel(model) then return false end

	if client:GetModel() ~= model then
		if client:GetModel() == character:GetModel() then
			PLUGIN:PreserveCharacterBodygroups(client, character)
		end
		client:SetModel(model)
		client:ResetBodygroups()
	end
	client:SetNetVar("clothingReplacementModel", model)
	return true
end

local function AddOutfitBody(self, client)
	if not client then return end
	local char = client:GetCharacter()
	if not char or not self:CanWearClothing(client) then return end

	local newModel
	if self.replacementClothingFamily then
		if not self:ApplyClothingReplacement(client) then return end
	else
		newModel = self:GetReplacementModel(client:GetModel())
	end

	self:SetData("didReplaceModel", self:IsModelReplacing())
	self:SetData("equip", true)
	if self.bodygroupHeadResistance then client:SetNetVar("bodygroupHelmet", self.id) end

	local groups = char:GetData("groups", {})

	if not self.replacementClothingFamily and self:IsModelReplacing() then
		for _, cat in ipairs(self:GetOutfitCategories()) do
			if not table.IsEmpty(groups) then
				char:SetData("oldGroups" .. cat, groups)
				char:SetData("groups", {})
				client:ResetBodygroups()
			end
		end
	end

	if newModel and newModel ~= client:GetModel() then
		for _, category in ipairs(self:GetOutfitCategories()) do
			char:SetData("oldModel" .. category, char:GetData("oldModel" .. category, client:GetModel()))
		end
		char:SetModel(newModel)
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

	self:ApplyClothingBodygroups(client)
	if self.replacementClothingFamily then
		PLUGIN:ApplyCharacterAppearance(client, char)
		PLUGIN:RestoreClothingBodygroups(client, char)
	end
	if self.proxyColorData then PLUGIN:RefreshClothingColors(client, self.proxyColorData) end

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
	self:OnEquipped(client)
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
	if client:GetNetVar("bodygroupHelmet") == self.id then client:SetNetVar("bodygroupHelmet", nil) end
	if self.replacementClothingFamily then
		local inventory = char:GetInventory()
		for _, item in pairs(inventory and inventory:GetItems() or {}) do
			if item:GetData("equip", false) and item.FitsClothingFamily
				and item:FitsClothingFamily(self.replacementClothingFamily) and not item:FitsClothingFamily("citizen") then
				item:RemoveOutfit(client)
			end
		end
	end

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

	if self.proxyColorData then PLUGIN:RefreshClothingColors(client, self.proxyColorData) end

	for group in pairs(self:GetClothingBodygroups(client)) do
		local index = client:FindBodygroupByName(group)
		if index >= 0 then client:SetBodygroup(index, 0) end
	end
	-- Restore models and skins for all categories
	if self.replacementClothingFamily then
		client:SetNetVar("clothingReplacementModel", nil)
		client:SetModel(char:GetModel())
		client:ResetBodygroups()
		for index, value in pairs(char:GetData("groups", {})) do
			local group = tonumber(index)
			if group then client:SetBodygroup(group, value) end
		end
	elseif self:GetData("didReplaceModel", false) then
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

	if self.replacementClothingFamily then
		PLUGIN:ApplyCharacterAppearance(client, char)
		PLUGIN:RestoreClothingBodygroups(client, char)
		PLUGIN:RefreshClothingColors(client, Schema.matproxynames)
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
	self:OnUnequipped(client)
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
		if not item:CanWearClothing(client) then return false end
		if item.replacementClothingFamily then
			local reason = Schema:GetEquipmentSwapBlockReason(client, item)
			if reason then
				client:Notify(reason)
				return false
			end
		end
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
		return false
	end,
	OnCanRun = function(item)
		local client = item.player

		return !IsValid(item.entity) and IsValid(client) and item:GetData("equip") != true and item:CanWearClothing(client) and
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
function ITEM:GetClothingColor(proxyName)
	local default = self.proxyColorData and self.proxyColorData[proxyName]
	if not default then return end
	local colors = self:GetData("clothingColors")
	local custom = istable(colors) and Schema:NormalizeProxyColor(colors[proxyName])
	return custom or Schema:NormalizeProxyColor(default)
end

local function CanEditClothingColor(item)
	if not item.canColorize or not item.proxyColorData or IsValid(item.entity) or not IsValid(item.player) then return false end
	local character = item.player:GetCharacter()
	local inventory = character and character:GetInventory()
	return inventory ~= nil and inventory:GetItemByID(item.id) == item
end

ITEM.functions.EditColor = {
	name = "Edit Color",
	icon = "icon16/color_wheel.png",
	contextOnly = true,
	OnCanRun = CanEditClothingColor,
	OnRun = function(item, data)
		local proxyName = istable(data) and data.proxy
		if not isstring(proxyName) or not Schema.matproxynames[proxyName] or not item.proxyColorData[proxyName] then return false end
		local color = Schema:NormalizeProxyColor(data.color)
		if not color then return false end

		local colors = item:GetData("clothingColors")
		colors = istable(colors) and table.Copy(colors) or {}
		colors[proxyName] = {r = color.x, g = color.y, b = color.z}
		item:SetData("clothingColors", colors)
		local client = item.player
		if item:GetData("equip", false) then
			local character = client:GetCharacter()
			local selected = character:GetData("clothingColorItems", {})
			selected = istable(selected) and table.Copy(selected) or {}
			selected[proxyName] = item.id
			character:SetData("clothingColorItems", selected)
			PLUGIN:RefreshClothingColors(client, {[proxyName] = true})
		end
		return false
	end,
	OnClick = function(item)
		local proxyName = next(item.proxyColorData)
		local color = item:GetClothingColor(proxyName)
		if not color then return false end

		if IsValid(ix.gui.clothingColorEditor) then ix.gui.clothingColorEditor:Remove() end
		local frame = vgui.Create("DFrame", IsValid(ix.gui.menu) and ix.gui.menu or nil)
		ix.gui.clothingColorEditor = frame
		frame:SetTitle("Select Color")
		frame:SetSize(math.min(320, ScrW() - 32), math.min(285, ScrH() - 32))
		frame:Center()
		frame:MakePopup()
		frame:SetDrawOnTop(true)
		frame:MoveToFront()

		local mixer = frame:Add("DColorMixer")
		mixer:Dock(FILL)
		mixer:DockMargin(8, 8, 8, 8)
		mixer:SetAlphaBar(false)
		mixer:SetWangs(true)
		mixer:SetColor(Color(color.x * 255, color.y * 255, color.z * 255))

		local apply = frame:Add("DButton")
		apply:Dock(BOTTOM)
		apply:DockMargin(8, 0, 8, 8)
		apply:SetTall(28)
		apply:SetText("Apply")
		local inventoryID = item.invID
		apply.DoClick = function()
			local selected = mixer:GetColor()
			net.Start("ixInventoryAction")
				net.WriteString("EditColor")
				net.WriteUInt(item.id, 32)
				net.WriteUInt(inventoryID, 32)
				net.WriteTable({proxy = proxyName, color = {r = selected.r / 255, g = selected.g / 255, b = selected.b / 255}})
			net.SendToServer()
			frame:Close()
		end
		return false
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
