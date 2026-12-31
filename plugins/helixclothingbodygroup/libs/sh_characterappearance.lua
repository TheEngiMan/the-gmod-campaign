local PLUGIN = PLUGIN

-- Source material proxy values are normalized (0-1), not Color's 0-255 range.
PLUGIN.defaultHairColor = PLUGIN.defaultHairColor or {
	r = 0.45,
	g = 0.32,
	b = 0.25
}
-- Use the complete normalized proxy range. Assign explicitly so a Lua/plugin
-- refresh also clears the old 0.25 (64/255) floor from an existing PLUGIN.
PLUGIN.minimumHairColorComponent = 0
Schema.defaultCharacterHairColor = Schema.defaultCharacterHairColor or PLUGIN.defaultHairColor

local APPEARANCE_GROUP_DATA_KEY = "appearanceGroups"
local APPEARANCE_GROUP_NAMES = {"hair", "beard"}
local WILLARD_VORTIGAUNT_MODEL = "models/willardnetworks/vortigaunt.mdl"

local function CopyColor(color)
	return {
		r = color.r,
		g = color.g,
		b = color.b
	}
end

local function IsFiniteNumber(value)
	value = tonumber(value)

	return value ~= nil and value == value and value ~= math.huge and value ~= -math.huge
end

local function SanitizeBodygroupValue(value, info)
	value = IsFiniteNumber(value) and math.floor(tonumber(value)) or 0

	if not info then
		-- Preserve a choice while switching through a model that does not expose
		-- that bodygroup (for example, male -> female -> male beard selection).
		return math.Clamp(value, 0, 255)
	end

	if info.allowed[value] then
		return value
	end

	return info.choices[1] or 0
end

function PLUGIN:GetPayloadModel(payload, client)
	if not istable(payload) then
		return nil
	end

	local faction = ix.faction.indices[payload.faction]

	if not faction then
		return nil
	end

	local models = faction:GetModels(client)
	local model = models and models[payload.model]

	if isstring(model) then
		return model, 0
	elseif istable(model) and isstring(model[1]) then
		return model[1], math.max(math.floor(tonumber(model[2]) or 0), 0)
	end

	return nil
end

function PLUGIN:IsWillardCitizenModel(model)
	if not isstring(model) then
		return false
	end

	model = string.lower(model)
	return string.find(model, "models/willardnetworks/citizens/", 1, true) == 1
		or string.find(model, "models/wnpm_citizens/", 1, true) == 1
end

function PLUGIN:IsWillardVortigauntModel(model)
	return isstring(model) and string.lower(model) == WILLARD_VORTIGAUNT_MODEL
end

function PLUGIN:HasWillardHair(model)
	return self:IsWillardCitizenModel(model) or (isstring(model) and string.lower(model):match("^models/willardnetworks/conscripts/") ~= nil)
end

function PLUGIN:IsSupportedAppearanceModel(model)
	return self:HasWillardHair(model) or self:IsWillardVortigauntModel(model)
end

function PLUGIN:IsAppearanceAllowed(payload, client)
	local model = self:GetPayloadModel(payload, client)

	return self:IsSupportedAppearanceModel(model)
end

function PLUGIN:GetPayloadSkinCount(payload, client)
	local model = self:GetPayloadModel(payload, client)

	if not model then
		return 1
	end

	if CLIENT and self.GetCreationPreviewEntities then
		for _, entity in ipairs(self:GetCreationPreviewEntities()) do
			if IsValid(entity) and string.lower(entity:GetModel() or "") == string.lower(model) then
				return math.max(math.floor(tonumber(entity:SkinCount()) or 1), 1)
			end
		end
	end

	if util.GetModelInfo then
		local modelInfo = util.GetModelInfo(model)
		local skinCount = modelInfo and tonumber(modelInfo.SkinCount)

		if skinCount and skinCount > 0 then
			return math.floor(skinCount)
		end
	end

	-- Compatibility fallback for older GMod branches without SkinCount in
	-- util.GetModelInfo.
	local entity

	if SERVER then
		entity = ents.Create("prop_dynamic")
	elseif ClientsideModel then
		entity = ClientsideModel(model, RENDERGROUP_OTHER)
	end

	if not IsValid(entity) then
		return 1
	end

	entity:SetModel(model)

	if CLIENT then
		entity:SetNoDraw(true)
	end

	local count = math.max(math.floor(tonumber(entity:SkinCount()) or 1), 1)
	entity:Remove()

	return count
end

function PLUGIN:GetModelAppearanceBodygroups(entity, model)
	local result = {}

	if not IsValid(entity) then
		return result
	end

	model = string.lower(model or entity:GetModel() or "")

	for _, groupName in ipairs(APPEARANCE_GROUP_NAMES) do
		local index = entity:FindBodygroupByName(groupName)

		if index and index >= 0 then
			local rawCount = math.max(math.floor(tonumber(entity:GetBodygroupCount(index)) or 1), 1)
			local groupData

			for _, candidate in pairs(entity:GetBodyGroups() or {}) do
				if tonumber(candidate.id) == index or string.lower(candidate.name or "") == groupName then
					groupData = candidate
					break
				end
			end

			local choices = {}
			local allowed = {}
			local bald = {}
			local submodels = groupData and groupData.submodels

			if istable(submodels) then
				local zeroBased = submodels[0] ~= nil

				for key, submodel in pairs(submodels) do
					local value = tonumber(key)

					if value then
						value = math.floor(value - (zeroBased and 0 or 1))

						-- The final WN hair submodels are internal "fake" meshes used
						-- by equipment. They are not character hairstyles.
						local hairName = groupName == "hair" and isstring(submodel) and string.lower(submodel)
						local isTechnicalHair = hairName and string.find(hairName, "fake", 1, true)

						if value >= 0 and value < rawCount and not isTechnicalHair then
							choices[#choices + 1] = value
							allowed[value] = true
							if hairName and (hairName == "" or hairName:match("^empty") or hairName:match("^blank")
								or string.find(hairName, "bald", 1, true)) then
								bald[value] = true
							end
						end
					end
				end
			end

			-- Compatibility fallback if GetBodyGroups() does not include submodel
			-- names on an older branch. These limits match the shipped WN models.
			if #choices == 0 then
				local maximum = rawCount - 1

				if groupName == "hair" and self:HasWillardHair(model) then
					if string.find(model, "/female_", 1, true) then
						maximum = math.min(maximum, 15)
					elseif string.find(model, "/male_", 1, true) then
						maximum = math.min(maximum, 14)
						if model:match("/male_04%.mdl$") then bald[0] = true end
					end
				end

				for value = 0, maximum do
					choices[#choices + 1] = value
					allowed[value] = true
				end
			end

			table.sort(choices)
			result[groupName] = {
				index = index,
				choices = choices,
				allowed = allowed,
				bald = bald
			}
		end
	end

	return result
end

function PLUGIN:GetPayloadBodygroupInfo(payload, client)
	local model = self:GetPayloadModel(payload, client)

	if not model then
		return {}, nil
	end

	local cacheKey = string.lower(model)
	self.appearanceBodygroupCache = self.appearanceBodygroupCache or {}

	if CLIENT and self.GetCreationPreviewEntities then
		for _, entity in ipairs(self:GetCreationPreviewEntities()) do
			if IsValid(entity) and string.lower(entity:GetModel() or "") == cacheKey then
				local info = self:GetModelAppearanceBodygroups(entity, model)
				self.appearanceBodygroupCache[cacheKey] = info

				return info, model
			end
		end
	end

	if self.appearanceBodygroupCache[cacheKey] then
		return self.appearanceBodygroupCache[cacheKey], model
	end

	local entity

	if SERVER then
		entity = ents.Create("prop_dynamic")
	elseif ClientsideModel then
		entity = ClientsideModel(model, RENDERGROUP_OTHER)
	end

	if not IsValid(entity) then
		return {}, model
	end

	entity:SetModel(model)

	if CLIENT then
		entity:SetNoDraw(true)
	end

	local info = self:GetModelAppearanceBodygroups(entity, model)
	entity:Remove()
	self.appearanceBodygroupCache[cacheKey] = info

	return info, model
end

function PLUGIN:SanitizeAppearance(value, skinCount, defaultSkin, bodygroupInfo)
	value = istable(value) and value or {}
	skinCount = IsFiniteNumber(skinCount) and math.max(math.floor(tonumber(skinCount)), 1) or 1
	defaultSkin = IsFiniteNumber(defaultSkin) and math.max(math.floor(tonumber(defaultSkin)), 0) or 0

	local hairColor = Schema:NormalizeProxyColor(value.hairColor or value.color or self.defaultHairColor)

	if not hairColor then
		hairColor = Schema:NormalizeProxyColor(self.defaultHairColor)
	end

	-- Proxy colors use normalized components, so retain the complete 0-1 range.
	hairColor = Vector(
		math.Clamp(hairColor.x, self.minimumHairColorComponent, 1),
		math.Clamp(hairColor.y, self.minimumHairColorComponent, 1),
		math.Clamp(hairColor.z, self.minimumHairColorComponent, 1)
	)

	local skin = IsFiniteNumber(value.skin) and math.floor(tonumber(value.skin)) or defaultSkin
	skin = math.Clamp(skin, 0, skinCount - 1)
	local hairStyle = SanitizeBodygroupValue(value.hairStyle or value.hair, bodygroupInfo and bodygroupInfo.hair)
	local beardStyle = SanitizeBodygroupValue(value.beardStyle or value.beard, bodygroupInfo and bodygroupInfo.beard)

	return {
		skin = skin,
		hairStyle = hairStyle,
		beardStyle = beardStyle,
		hairColor = {
			r = hairColor.x,
			g = hairColor.y,
			b = hairColor.z
		}
	}
end

function PLUGIN:GetCharacterHairColor(character)
	if not character then
		return Schema:NormalizeProxyColor(self.defaultHairColor)
	end

	local proxyColors = character:GetData("proxyColors", {})
	local storedColor = istable(proxyColors) and proxyColors.HairColor or nil

	-- Compatibility with early/local versions that stored the color directly.
	storedColor = storedColor or character:GetData("hairColor")

	local appearance = self:SanitizeAppearance({hairColor = storedColor}, 1, 0)

	return Schema:NormalizeProxyColor(appearance.hairColor)
end

local function BodygroupDataHidesHair(groups, noHairMarker)
	if not istable(groups) then
		return false, nil
	end

	local headwear = tonumber(groups.headwear)
	local hair = tonumber(groups.hair)
	local hasHeadwear = headwear ~= nil and headwear > 0
	local hasNoHairMarker = noHairMarker ~= nil and hair == tonumber(noHairMarker)

	return hasHeadwear or hasNoHairMarker, hasHeadwear and math.floor(headwear) or nil
end

local function CoversFace(item)
	local categories = item.outfitCategory
	return categories == "mouth" or categories == "face"
		or (istable(categories) and (table.HasValue(categories, "mouth") or table.HasValue(categories, "face")))
end

function PLUGIN:GetClothingAppearanceOverrides(client, character)
	if not character or not isfunction(character.GetInventory) then
		return false
	end

	local inventory = character:GetInventory()

	if not inventory or not isfunction(inventory.GetItems) then
		return false
	end

	local noHairMarker = self.specialMarkers and self.specialMarkers.noHair
	local hideHair, headwearStyle, hideBeard

	for _, item in pairs(inventory:GetItems() or {}) do
		if item and isfunction(item.GetData) and item:GetData("equip", false)
			and (not item.CanWearClothing or item:CanWearClothing(client)) then
			-- Armor changes its worn state before the inventory flag is updated.
			if not item.armorClass then hideBeard = hideBeard or CoversFace(item) end

			if not hideHair then
				local groups = item.GetClothingBodygroups and item:GetClothingBodygroups(client)
					or item:GetData("groups") or item.bodyGroups
				hideHair, headwearStyle = BodygroupDataHidesHair(groups, noHairMarker)
			end

			if hideHair and hideBeard then
				break
			end
		end
	end

	return hideHair, headwearStyle, hideBeard
end

local function HasWornArmor(client, key)
	local armor = client:GetNW2Entity(key)
	return IsValid(armor) and armor:GetNWInt("BMBS_ArmorStage", 0) > 0
		and not (armor.IsWornArmorHidden and armor:IsWornArmorHidden())
end

local function ApplyHelmetHairBodygroup(client, model, noHair, helmetHidesHair, clothingHidesHair)
	local saved = client.ixHelmetHair
	if saved and saved.model ~= model then
		client.ixHelmetHair = nil
		saved = nil
	end

	if not helmetHidesHair then
		if not saved or clothingHidesHair then return false end

		client:SetBodygroup(saved.index, saved.style)
		client.ixHelmetHair = nil
		return true
	end

	if noHair == nil then return false end

	local index = client:FindBodygroupByName("hair")
	if index == nil or index < 0 or noHair >= client:GetBodygroupCount(index) then return false end

	local style = client:GetBodygroup(index)
	if not saved or style ~= noHair then
		client.ixHelmetHair = {model = model, index = index, style = style}
	end
	client:SetBodygroup(index, noHair)
	return true
end

function PLUGIN:PreserveCharacterBodygroups(client, character, info)
	local stored = character:GetData(APPEARANCE_GROUP_DATA_KEY)
	if istable(stored) then return stored end

	info = info or self:GetModelAppearanceBodygroups(client, client:GetModel())
	local native = character:GetData("groups", {})
	stored = {}
	for _, groupName in ipairs(APPEARANCE_GROUP_NAMES) do
		local group = info[groupName]
		if group then
			local saved = istable(native) and (native[group.index] or native[tostring(group.index)])
			stored[groupName] = SanitizeBodygroupValue(saved or client:GetBodygroup(group.index), group)
		end
	end
	character:SetData(APPEARANCE_GROUP_DATA_KEY, stored)
	return stored
end

function PLUGIN:ApplyCharacterBodygroups(client, character)
	if not SERVER or not IsValid(client) or not character then
		return false
	end

	local model = client:GetModel()
	local isReplacement = client:GetNetVar("clothingReplacementModel") == model
	local helmetHidesHair = HasWornArmor(client, "BMBS_GUARD_HELMET")
	local armorMaskHidesHair = HasWornArmor(client, "BMBS_GUARD_MASK")
	local armorHidesHair = helmetHidesHair or armorMaskHidesHair
	local hideHair, headwearStyle, hideBeard = self:GetClothingAppearanceOverrides(client, character)
	if not self:HasWillardHair(model) then
		local modelPath = string.lower(model or "")
		local info = self.lookupBodyGroups and self.lookupBodyGroups[modelPath]
		local noHair = info and info.noHair
		-- Both police model sets end in a blank mesh. Its index varies between heads.
		if armorHidesHair and (modelPath:match("^models/wn7new/metropolice_rebel_c24/")
			or modelPath:match("^models/wn7new/metropolice_c24/")) then
			local index = client:FindBodygroupByName("hair")
			if index and index >= 0 then noHair = math.max(client:GetBodygroupCount(index) - 1, 0) end
		end
		return ApplyHelmetHairBodygroup(client, modelPath, noHair, armorHidesHair, hideHair)
	end
	client.ixHelmetHair = nil

	local stored = character:GetData(APPEARANCE_GROUP_DATA_KEY)
	hideBeard = hideBeard or armorMaskHidesHair
	hideHair = hideHair or armorHidesHair or hideBeard

	if not istable(stored) and not hideHair and not hideBeard then
		return false
	end

	local info = self:GetModelAppearanceBodygroups(client, model)

	stored = self:PreserveCharacterBodygroups(client, character, info)

	local nativeGroups = character:GetData("groups", {})
	nativeGroups = istable(nativeGroups) and nativeGroups or {}
	local nativeChanged = false
	local storedChanged = false
	local applied = false

	if istable(stored) then
		for _, groupName in ipairs(APPEARANCE_GROUP_NAMES) do
			local groupInfo = info[groupName]

			if groupInfo then
				local style = SanitizeBodygroupValue(stored[groupName], groupInfo)
				local visibleStyle = style
				if groupName == "hair" and hideHair then
					if armorHidesHair or (hideBeard and not headwearStyle) then
						visibleStyle = 0
					elseif not groupInfo.bald[style] then
						-- Use the hat mesh only when the character has hair to cover.
						visibleStyle = client:GetBodygroupCount(groupInfo.index) - 1
					end
				elseif groupName == "beard" and hideBeard then
					visibleStyle = 0
				end
				client:SetBodygroup(groupInfo.index, visibleStyle)
				applied = true

				if not isReplacement and tonumber(nativeGroups[groupInfo.index] or nativeGroups[tostring(groupInfo.index)]) ~= style then
					nativeGroups[groupInfo.index] = style
					nativeGroups[tostring(groupInfo.index)] = nil
					nativeChanged = true
				end

				if not isReplacement and tonumber(stored[groupName]) ~= style then
					stored[groupName] = style
					storedChanged = true
				end
			end
		end
	end

	if hideHair and headwearStyle then
		-- Player model setup can clear outfit bodygroups on respawn. Reapply only
		-- this hat group here; calling the full equip routine would repeat boosts,
		-- sounds, bags, and model-replacement side effects.
		local headwearIndex = client:FindBodygroupByName("headwear")

		if headwearIndex and headwearIndex >= 0 then
			local headwearCount = math.max(
				math.floor(tonumber(client:GetBodygroupCount(headwearIndex)) or 1),
				1
			)
			client:SetBodygroup(headwearIndex, math.Clamp(headwearStyle, 0, headwearCount - 1))
			applied = true
		end
	end

	-- The clothing base clears character.data.groups while equipping items.
	-- Restore these permanent appearance groups by name so they survive future
	-- reconnects, character switches, and respawns.
	if nativeChanged then
		character:SetData("groups", nativeGroups)
	end

	if storedChanged then
		character:SetData(APPEARANCE_GROUP_DATA_KEY, stored)
	end

	return applied
end

function PLUGIN:BlackMesaHelmetChanged(client)
	if SERVER and IsValid(client) then
		self:ApplyCharacterBodygroups(client, client:GetCharacter())
	end
end

function PLUGIN:PlayerModelChanged(client)
	if not SERVER or not IsValid(client) then return end
	if not client.ixHelmetHair and not HasWornArmor(client, "BMBS_GUARD_HELMET")
		and not HasWornArmor(client, "BMBS_GUARD_MASK") then return end

	local character = client:GetCharacter()
	local model = client:GetModel()
	timer.Simple(0, function()
		if IsValid(client) and client:GetCharacter() == character and client:GetModel() == model then
			self:ApplyCharacterBodygroups(client, character)
		end
	end)
end

function PLUGIN:ApplyCharacterAppearance(client, character)
	if not SERVER or not IsValid(client) or not character then
		return false
	end

	local model = client:GetModel()

	if not self:IsSupportedAppearanceModel(model) then
		return false
	end

	local skinCount = math.max(math.floor(tonumber(client:SkinCount()) or 1), 1)
	local skin = IsFiniteNumber(character:GetData("skin"))
		and math.floor(tonumber(character:GetData("skin"))) or 0
	client:SetSkin(math.Clamp(skin, 0, skinCount - 1))

	-- Vortigaunt variants are model skins. Citizen-only hair bodygroups and
	-- HairColor proxy data must not leak onto the Vortigaunt model.
	if self:IsWillardVortigauntModel(model) then
		return true
	end

	local bodygroupsApplied = self:ApplyCharacterBodygroups(client, character)
	local hairColor = self:GetCharacterHairColor(character)

	if not hairColor then
		return bodygroupsApplied
	end

	-- Willard's scalp and facial-hair VMTs both use HairColor.
	return Schema:SetProxyColor(client, "HairColor", hairColor) or bodygroupsApplied
end

function PLUGIN:WriteCreationAppearance(client, payload, newData)
	if not istable(payload.appearance) or not self:IsAppearanceAllowed(payload, client) then
		return
	end

	local model, defaultSkin = self:GetPayloadModel(payload, client)
	local bodygroupInfo = self:GetPayloadBodygroupInfo(payload, client)
	local appearance = self:SanitizeAppearance(
		payload.appearance,
		self:GetPayloadSkinCount(payload, client),
		defaultSkin,
		bodygroupInfo
	)

	newData.data = newData.data or {}
	newData.data.skin = appearance.skin

	-- Vortigaunts only use the selected skin. The remaining appearance fields
	-- belong to the Willard citizen hair and beard setup.
	if not self:HasWillardHair(model) then
		return
	end

	newData.data.proxyColors = newData.data.proxyColors or {}
	newData.data.proxyColors.HairColor = CopyColor(appearance.hairColor)
	newData.data.groups = newData.data.groups or {}
	newData.data[APPEARANCE_GROUP_DATA_KEY] = newData.data[APPEARANCE_GROUP_DATA_KEY] or {}

	for _, groupName in ipairs(APPEARANCE_GROUP_NAMES) do
		local groupInfo = bodygroupInfo[groupName]

		if groupInfo then
			local field = groupName == "hair" and "hairStyle" or "beardStyle"
			local style = appearance[field]
			newData.data.groups[groupInfo.index] = style
			newData.data[APPEARANCE_GROUP_DATA_KEY][groupName] = style
		end
	end
end

-- This runs after Helix has adjusted all registered variables. Reapplying the
-- appearance here also keeps the chosen face if a faction later uses model
-- table entries whose model var writes a default skin.
function PLUGIN:AdjustCreationPayload(client, payload, newData)
	self:WriteCreationAppearance(client, payload, newData)
end

local appearanceVar = {
	default = {},
	-- Helix's model chooser is Dock(FILL), so this panel must be created first
	-- to reserve its space above that chooser.
	index = 2.9,
	category = "description",
	ShouldDisplay = function(_, _, payload)
		return PLUGIN:IsAppearanceAllowed(payload, LocalPlayer())
	end,
	OnValidate = function(_, value, payload, client)
		if value == nil then
			return nil
		end

		-- A user can back out after customizing a Survivor and select another
		-- whitelisted faction. Ignore that stale hidden value for unsupported
		-- models instead of blocking creation.
		if not PLUGIN:IsAppearanceAllowed(payload, client) then
			return nil
		end

		local _, defaultSkin = PLUGIN:GetPayloadModel(payload, client)
		local skinCount = PLUGIN:GetPayloadSkinCount(payload, client)
		local bodygroupInfo = PLUGIN:GetPayloadBodygroupInfo(payload, client)

		return PLUGIN:SanitizeAppearance(value, skinCount, defaultSkin, bodygroupInfo)
	end,
	OnAdjust = function(_, client, payload, _, newData)
		PLUGIN:WriteCreationAppearance(client, payload, newData)
	end
}

if CLIENT then
	local hookedCreationPanels = setmetatable({}, {__mode = "k"})

	function PLUGIN:GetCreationPreviewEntities()
		local menu = ix.gui.characterMenu
		local creation = IsValid(menu) and menu.newCharacterPanel or nil
		local entities = {}

		if not IsValid(creation) then
			return entities
		end

		for _, field in ipairs({"factionModel", "descriptionModel", "attributesModel"}) do
			local modelPanel = creation[field]

			if IsValid(modelPanel) and IsValid(modelPanel.Entity) then
				entities[#entities + 1] = modelPanel.Entity
			end
		end

		return entities
	end

	function PLUGIN:ApplyCreationAppearance(value)
		local entities = self:GetCreationPreviewEntities()
		local skinCount = 1
		local bodygroupInfo = {}

		for _, entity in ipairs(entities) do
			skinCount = math.max(skinCount, math.floor(tonumber(entity:SkinCount()) or 1))

			if not bodygroupInfo.hair and not bodygroupInfo.beard then
				bodygroupInfo = self:GetModelAppearanceBodygroups(entity, entity:GetModel())
			end
		end

		local appearance = self:SanitizeAppearance(value, skinCount, 0, bodygroupInfo)
		local hairColor = Schema:NormalizeProxyColor(appearance.hairColor)

		for _, entity in ipairs(entities) do
			local skinCount = math.max(math.floor(tonumber(entity:SkinCount()) or 1), 1)
			local model = entity:GetModel()
			entity:SetSkin(math.Clamp(appearance.skin, 0, skinCount - 1))

			if self:HasWillardHair(model) then
				local entityGroups = self:GetModelAppearanceBodygroups(entity, model)

				if entityGroups.hair then
					entity:SetBodygroup(entityGroups.hair.index,
						SanitizeBodygroupValue(appearance.hairStyle, entityGroups.hair))
				end

				if entityGroups.beard then
					entity:SetBodygroup(entityGroups.beard.index,
						SanitizeBodygroupValue(appearance.beardStyle, entityGroups.beard))
				end

				Schema:SetProxyColor(entity, "HairColor", hairColor)
			end
		end
	end

	local function GetButtonTextColor(color)
		local luminance = color.r * 0.299 + color.g * 0.587 + color.b * 0.114

		return luminance > 150 and color_black or color_white
	end

	local function PopulateStyleCombo(combo, info, selected, isBeard)
		combo.updating = true
		combo:Clear()
		combo.bodygroupInfo = info

		if info then
			for _, value in ipairs(info.choices) do
				local label

				if value == 0 then
					label = L(isBeard and "characterBeardNone" or "characterHairDefault")
				else
					label = L("characterStyleNumber", value)
				end

				combo:AddChoice(label, value, value == selected)
			end
		end

		combo:SetEnabled(info ~= nil and #info.choices > 1)
		combo.updating = false
	end

	local vortigauntBodyKeys = {
		"characterVortBodyBase",
		"characterVortBodyBaseWrinkled",
		"characterVortBodyBaseVeryWrinkled",
		"characterVortBodyGrey",
		"characterVortBodyGreyWrinkled",
		"characterVortBodyGreyVeryWrinkled",
		"characterVortBodySage",
		"characterVortBodySageWrinkled",
		"characterVortBodySageVeryWrinkled",
		"characterVortBodyYoungling",
		"characterVortBodyYounglingWrinkled",
		"characterVortBodyYounglingVeryWrinkled"
	}
	local vortigauntEyeKeys = {
		"characterVortEyesRed",
		"characterVortEyesBlue",
		"characterVortEyesPurple",
		"characterVortEyesYellow",
		"characterVortEyesOrange"
	}

	local function GetVortigauntSkinLabel(skin)
		-- Skin 1 is a standalone legacy material. Removing it from the sequence
		-- leaves twelve body variants with five eye colors each.
		if skin == 1 then
			return L("characterVortLegacyBlue")
		end

		local sequenceIndex = skin > 1 and skin - 1 or skin
		local bodyKey = vortigauntBodyKeys[math.floor(sequenceIndex / 5) + 1]
		local eyeKey = vortigauntEyeKeys[(sequenceIndex % 5) + 1]

		if not bodyKey or not eyeKey then
			return L("characterFaceNumber", skin + 1)
		end

		return L("characterVortSkinChoice", L(bodyKey), L(eyeKey))
	end

	function PLUGIN:RefreshAppearancePanel(payload)
		local panel = self.creationAppearancePanel

		if not IsValid(panel) or panel.payload ~= payload then
			return
		end

		local model, defaultSkin = self:GetPayloadModel(payload, LocalPlayer())
		local isCitizen = self:HasWillardHair(model)
		local isVortigaunt = self:IsWillardVortigauntModel(model)
		local skinCount = self:GetPayloadSkinCount(payload, LocalPlayer())
		local bodygroupInfo = self:GetPayloadBodygroupInfo(payload, LocalPlayer())
		local appearance = self:SanitizeAppearance(payload.appearance, skinCount, defaultSkin, bodygroupInfo)

		payload:Set("appearance", appearance)
		panel.bodygroupInfo = bodygroupInfo

		panel.faceCombo.updating = true
		panel.faceCombo:Clear()
		panel.faceLabel:SetText(L(isVortigaunt and "characterVortSkin" or "characterFace"):utf8upper())

		for skin = 0, skinCount - 1 do
			local label = isVortigaunt and GetVortigauntSkinLabel(skin)
				or L("characterFaceNumber", skin + 1)
			panel.faceCombo:AddChoice(label, skin, skin == appearance.skin)
		end

		panel.faceCombo:SetEnabled(skinCount > 1)
		panel.faceCombo.skinCount = skinCount
		panel.faceCombo.updating = false

		PopulateStyleCombo(panel.hairCombo, bodygroupInfo.hair, appearance.hairStyle, false)
		PopulateStyleCombo(panel.beardCombo, bodygroupInfo.beard, appearance.beardStyle, true)

		local hairVisible = isCitizen and bodygroupInfo.hair ~= nil
		local beardVisible = isCitizen and bodygroupInfo.beard ~= nil
		local colorVisible = isCitizen
		local panelHeight = 34
		panel.hairRow:SetVisible(hairVisible)
		panel.beardRow:SetVisible(beardVisible)
		panel.colorRow:SetVisible(colorVisible)

		if hairVisible then
			panelHeight = panelHeight + 42
		end

		if beardVisible then
			panelHeight = panelHeight + 42
		end

		if colorVisible then
			panelHeight = panelHeight + 44
		end

		panel:SetTall(panelHeight)
		panel:InvalidateLayout(true)

		panel.hairColor = Color(
			math.floor(appearance.hairColor.r * 255 + 0.5),
			math.floor(appearance.hairColor.g * 255 + 0.5),
			math.floor(appearance.hairColor.b * 255 + 0.5)
		)

		panel.hairColorButton:InvalidateLayout(true)
		self:ApplyCreationAppearance(appearance)
	end

	appearanceVar.OnDisplay = function(_, container, payload)
		local panel = container:Add("DPanel")
		panel:Dock(TOP)
		panel:SetTall(78)
		panel.payload = payload
		panel.Paint = nil
		PLUGIN.creationAppearancePanel = panel

		local faceRow = panel:Add("DPanel")
		faceRow:Dock(TOP)
		faceRow:SetTall(34)
		faceRow.Paint = nil

		local faceLabel = faceRow:Add("DLabel")
		faceLabel:Dock(LEFT)
		faceLabel:SetWide(ScreenScale(82))
		faceLabel:SetFont("ixMenuButtonLabelFont")
		faceLabel:SetText(L("characterFace"):utf8upper())
		faceLabel:SetContentAlignment(4)
		panel.faceLabel = faceLabel

		panel.faceCombo = faceRow:Add("DComboBox")
		panel.faceCombo:Dock(FILL)
		panel.faceCombo:SetSortItems(false)
		panel.faceCombo.OnSelect = function(combo, _, _, skin)
			if combo.updating then
				return
			end

			local appearance = PLUGIN:SanitizeAppearance(
				payload.appearance,
				combo.skinCount or 1,
				0,
				panel.bodygroupInfo
			)
			appearance.skin = tonumber(skin) or 0
			payload:Set("appearance", appearance)
			PLUGIN:ApplyCreationAppearance(appearance)
		end

		local function OnStyleSelected(combo, _, _, style)
			if combo.updating then
				return
			end

			local appearance = PLUGIN:SanitizeAppearance(
				payload.appearance,
				panel.faceCombo.skinCount or 1,
				0,
				panel.bodygroupInfo
			)
			appearance[combo.appearanceField] = SanitizeBodygroupValue(style, combo.bodygroupInfo)
			payload:Set("appearance", appearance)
			PLUGIN:ApplyCreationAppearance(appearance)
		end

		panel.hairRow = panel:Add("DPanel")
		panel.hairRow:Dock(TOP)
		panel.hairRow:DockMargin(0, 8, 0, 0)
		panel.hairRow:SetTall(34)
		panel.hairRow.Paint = nil

		local hairLabel = panel.hairRow:Add("DLabel")
		hairLabel:Dock(LEFT)
		hairLabel:SetWide(ScreenScale(82))
		hairLabel:SetFont("ixMenuButtonLabelFont")
		hairLabel:SetText(L("characterHair"):utf8upper())
		hairLabel:SetContentAlignment(4)

		panel.hairCombo = panel.hairRow:Add("DComboBox")
		panel.hairCombo:Dock(FILL)
		panel.hairCombo:SetSortItems(false)
		panel.hairCombo.appearanceField = "hairStyle"
		panel.hairCombo.OnSelect = OnStyleSelected

		panel.beardRow = panel:Add("DPanel")
		panel.beardRow:Dock(TOP)
		panel.beardRow:DockMargin(0, 8, 0, 0)
		panel.beardRow:SetTall(34)
		panel.beardRow.Paint = nil

		local beardLabel = panel.beardRow:Add("DLabel")
		beardLabel:Dock(LEFT)
		beardLabel:SetWide(ScreenScale(82))
		beardLabel:SetFont("ixMenuButtonLabelFont")
		beardLabel:SetText(L("characterBeard"):utf8upper())
		beardLabel:SetContentAlignment(4)

		panel.beardCombo = panel.beardRow:Add("DComboBox")
		panel.beardCombo:Dock(FILL)
		panel.beardCombo:SetSortItems(false)
		panel.beardCombo.appearanceField = "beardStyle"
		panel.beardCombo.OnSelect = OnStyleSelected

		panel.colorRow = panel:Add("DPanel")
		panel.colorRow:Dock(TOP)
		panel.colorRow:DockMargin(0, 8, 0, 0)
		panel.colorRow:SetTall(36)
		panel.colorRow.Paint = nil

		local colorLabel = panel.colorRow:Add("DLabel")
		colorLabel:Dock(LEFT)
		colorLabel:SetWide(ScreenScale(82))
		colorLabel:SetFont("ixMenuButtonLabelFont")
		colorLabel:SetText(L("hairAndBeardColor"):utf8upper())
		colorLabel:SetContentAlignment(4)

		panel.hairColorButton = panel.colorRow:Add("DButton")
		panel.hairColorButton:Dock(FILL)
		panel.hairColorButton:SetText("")
		panel.hairColorButton.Paint = function(_, width, height)
			local color = panel.hairColor or Color(255, 255, 255)
			surface.SetDrawColor(color)
			surface.DrawRect(0, 0, width, height)
			surface.SetDrawColor(255, 255, 255, 110)
			surface.DrawOutlinedRect(0, 0, width, height)
			draw.SimpleText(L("chooseHairColor"), "DermaDefaultBold", width * 0.5, height * 0.5,
				GetButtonTextColor(color), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		end
		panel.hairColorButton.DoClick = function()
			if IsValid(panel.colorPicker) then
				panel.colorPicker:MakePopup()
				panel.colorPicker:MoveToFront()
				return
			end

			local frame = vgui.Create("DFrame", ix.gui.characterMenu)
			frame:SetTitle(L("hairAndBeardColor"))
			frame:SetSize(math.min(360, ScrW() - 32), math.min(300, ScrH() - 32))
			frame:Center()
			frame:MakePopup()
			panel.colorPicker = frame

			local mixer = frame:Add("DColorMixer")
			mixer:Dock(FILL)
			mixer:DockMargin(8, 8, 8, 8)
			mixer:SetPalette(true)
			mixer:SetAlphaBar(false)
			mixer:SetWangs(true)
			mixer:SetColor(panel.hairColor or color_white)
			mixer.ValueChanged = function(_, color)
				if mixer.updating or not IsValid(panel) then
					return
				end

				local skinCount = panel.faceCombo.skinCount or 1
				local appearance = PLUGIN:SanitizeAppearance(
					payload.appearance,
					skinCount,
					0,
					panel.bodygroupInfo
				)
				appearance.hairColor = {
					r = color.r / 255,
					g = color.g / 255,
					b = color.b / 255
				}
				appearance = PLUGIN:SanitizeAppearance(appearance, skinCount, 0, panel.bodygroupInfo)

				local appliedColor = Color(
					math.floor(appearance.hairColor.r * 255 + 0.5),
					math.floor(appearance.hairColor.g * 255 + 0.5),
					math.floor(appearance.hairColor.b * 255 + 0.5)
				)
				panel.hairColor = appliedColor

				-- Keep the mixer's controls aligned if normalization adjusted a
				-- component before applying it to the material proxy.
				if color.r ~= appliedColor.r or color.g ~= appliedColor.g or color.b ~= appliedColor.b then
					mixer.updating = true
					mixer:SetColor(appliedColor)
					mixer.updating = false
				end

				payload:Set("appearance", appearance)
				PLUGIN:ApplyCreationAppearance(appearance)
			end
		end

		panel.OnRemove = function()
			if IsValid(panel.colorPicker) then
				panel.colorPicker:Remove()
			end
		end

		local menu = ix.gui.characterMenu
		local creation = IsValid(menu) and menu.newCharacterPanel or nil

		if IsValid(creation) and not hookedCreationPanels[creation] then
			hookedCreationPanels[creation] = true
			payload:AddHook("model", function()
				timer.Simple(0, function()
					if IsValid(creation) then
						PLUGIN:RefreshAppearancePanel(creation.payload)
					end
				end)
			end)
		end

		timer.Simple(0, function()
			PLUGIN:RefreshAppearancePanel(payload)
		end)

		return panel
	end
end

ix.char.RegisterVar("appearance", appearanceVar)
