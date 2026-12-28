local NET_SET_COLOR = "HelixMat_SetProxyColor"
local NET_REQUEST_COLORS = "HelixMat_RequestProxyColors"

local DEFAULT_COLOR = Vector(1, 1, 1)
local PROXY_NAMES = {
	"PantsColor",
	"TorsoColor",
	"HairColor",
	"HeadGearColor",
	"ShoesColor"
}

-- Preserve names a schema registered before this library loads, then merge in
-- the proxies used by these models and clothing items.
Schema.matproxynames = Schema.matproxynames or {}

for _, proxyName in ipairs(PROXY_NAMES) do
	Schema.matproxynames[proxyName] = true
end

local function IsFiniteNumber(value)
	value = tonumber(value)

	return value ~= nil and value == value and value ~= math.huge and value ~= -math.huge
end

function Schema:NormalizeProxyColor(value)
	local red, green, blue
	local scale = 1

	-- Vectors and plain tables are already 0-1. A real Color is the only
	-- accepted 0-255 input and is converted at this boundary.
	if isvector(value) then
		red, green, blue = value.x, value.y, value.z
	elseif IsColor and IsColor(value) then
		red, green, blue = value.r, value.g, value.b
		scale = 255
	elseif istable(value) then
		red = value.r or value.x or value[1]
		green = value.g or value.y or value[2]
		blue = value.b or value.z or value[3]
	else
		return nil
	end

	if not IsFiniteNumber(red) or not IsFiniteNumber(green) or not IsFiniteNumber(blue) then
		return nil
	end

	return Vector(
		math.Clamp(tonumber(red) / scale, 0, 1),
		math.Clamp(tonumber(green) / scale, 0, 1),
		math.Clamp(tonumber(blue) / scale, 0, 1)
	)
end

if SERVER then
	local PLUGIN = PLUGIN

	function PLUGIN:RefreshClothingColors(client, proxies)
		local character = client:GetCharacter()
		local inventory = character and character:GetInventory()
		if not inventory then return end

		local worn = {}
		local selection = character:GetData("clothingColorItems", {})
		selection = istable(selection) and selection or {}
		for _, item in pairs(inventory:GetItems()) do
			if item.proxyColorData and item:GetData("equip", false) and item:CanWearClothing(client) then
				for proxyName in pairs(proxies) do
					local previous = worn[proxyName]
					local selected = selection[proxyName]
					if item.proxyColorData[proxyName] and (not previous or item.id == selected
						or (previous.id ~= selected and item.id > previous.id)) then
						worn[proxyName] = item
					end
				end
			end
		end

		local stored = character:GetData("proxyColors", {})
		for proxyName in pairs(proxies) do
			local item = worn[proxyName]
			local fallback = istable(stored) and Schema:NormalizeProxyColor(stored[proxyName]) or DEFAULT_COLOR
			Schema:SetProxyColor(client, proxyName, item and item:GetClothingColor(proxyName) or fallback)
		end
	end

	util.AddNetworkString(NET_SET_COLOR)
	util.AddNetworkString(NET_REQUEST_COLORS)

	function Schema:GetProxyColorData(entity)
		if not IsValid(entity) then
			return {}
		end

		entity.MatP_ProxyColors = entity.MatP_ProxyColors or {}

		return entity.MatP_ProxyColors
	end

	local function WriteProxyColor(entity, proxyName, color, receiver)
		net.Start(NET_SET_COLOR)
			net.WriteEntity(entity)
			net.WriteString(proxyName)
			net.WriteUInt(math.floor(color.x * 255 + 0.5), 8)
			net.WriteUInt(math.floor(color.y * 255 + 0.5), 8)
			net.WriteUInt(math.floor(color.z * 255 + 0.5), 8)

		if receiver ~= nil then
			net.Send(receiver)
		else
			net.Broadcast()
		end
	end

	function Schema:SetProxyColor(entity, proxyName, value)
		if not IsValid(entity) or not self.matproxynames[proxyName] then
			return false
		end

		local color = self:NormalizeProxyColor(value)

		if not color then
			return false
		end

		self:GetProxyColorData(entity)[proxyName] = color
		WriteProxyColor(entity, proxyName, color)

		return true
	end

	function Schema:ResetProxyColors(entity)
		if not IsValid(entity) then
			return false
		end

		for proxyName in pairs(self.matproxynames) do
			self:SetProxyColor(entity, proxyName, DEFAULT_COLOR)
		end

		return true
	end

	function Schema:SyncProxyColors(receiver, entity)
		if not IsValid(receiver) or not IsValid(entity) then
			return
		end

		for proxyName, value in pairs(entity.MatP_ProxyColors or {}) do
			if self.matproxynames[proxyName] then
				local color = self:NormalizeProxyColor(value)

				if color then
					WriteProxyColor(entity, proxyName, color, receiver)
				end
			end
		end
	end

	function Schema:SyncAllProxyColors(receiver)
		if not IsValid(receiver) then
			return
		end

		-- These proxies are used by player models and their clothing. Restricting
		-- the late-join pass to players avoids scanning every entity on the map.
		for _, entity in ipairs(player.GetAll()) do
			self:SyncProxyColors(receiver, entity)
		end
	end

	net.Receive(NET_REQUEST_COLORS, function(_, client)
		if (client.ixNextProxyColorSync or 0) > RealTime() then
			return
		end

		client.ixNextProxyColorSync = RealTime() + 2
		Schema:SyncAllProxyColors(client)
	end)

	-- Replace the reference schema's expensive ents.GetAll() spawn hook when
	-- this plugin is installed on top of it.
	hook.Remove("PlayerSpawn", "MatP_SyncProxyColors")
	hook.Add("PlayerSpawn", "ixSyncProxyColors", function(client)
		timer.Simple(0.5, function()
			if IsValid(client) then
				Schema:SyncAllProxyColors(client)
			end
		end)
	end)
else
	-- Entity keys avoid the EntIndex() collision shared by all clientside
	-- DModelPanel entities. Weak keys let removed preview models clean up.
	local oldProxyColors = Schema.proxyColors
	Schema.proxyColors = setmetatable({}, {__mode = "k"})

	if istable(oldProxyColors) then
		for entity, colors in pairs(oldProxyColors) do
			if IsValid(entity) and istable(colors) then
				Schema.proxyColors[entity] = colors
			end
		end
	end

	local function ResolveProxyEntity(entity)
		if not IsValid(entity) then
			return nil
		end

		if entity.GetRagdollOwner then
			local owner = entity:GetRagdollOwner()

			if IsValid(owner) then
				return owner
			end
		end

		return entity
	end

	function Schema:GetProxyColorData(entity)
		entity = ResolveProxyEntity(entity)

		if not IsValid(entity) then
			return {}
		end

		self.proxyColors[entity] = self.proxyColors[entity] or {}

		return self.proxyColors[entity]
	end

	function Schema:GetProxyColor(entity, proxyName)
		if not self.matproxynames[proxyName] then
			return DEFAULT_COLOR
		end

		entity = ResolveProxyEntity(entity)

		if not IsValid(entity) then
			return DEFAULT_COLOR
		end

		local data = self:GetProxyColorData(entity)

		if data[proxyName] then
			return data[proxyName]
		end

		-- Character-load carousel models expose GetCharacter(). Their entities
		-- are clientside, so use the owning client's persisted proxy data when
		-- no networked entity color exists.
		if entity.GetCharacter then
			local character = entity:GetCharacter()
			local proxyColors = character and character:GetData("proxyColors", {})
			local storedColor = istable(proxyColors) and proxyColors[proxyName] or nil

			if not storedColor and character and proxyName == "HairColor" then
				storedColor = character:GetData("hairColor") or Schema.defaultCharacterHairColor
			end

			local color = self:NormalizeProxyColor(storedColor)

			if color then
				return color
			end
		end

		return DEFAULT_COLOR
	end

	function Schema:SetProxyColor(entity, proxyName, value)
		if not IsValid(entity) or not self.matproxynames[proxyName] then
			return false
		end

		local color = self:NormalizeProxyColor(value)

		if not color then
			return false
		end

		self:GetProxyColorData(entity)[proxyName] = color

		return true
	end

	function Schema:ResetProxyColors(entity)
		if not IsValid(entity) then
			return false
		end

		local data = self:GetProxyColorData(entity)

		for proxyName in pairs(self.matproxynames) do
			data[proxyName] = DEFAULT_COLOR
		end

		return true
	end

	for proxyName in pairs(Schema.matproxynames) do
		-- Localize the loop value for the material proxy's callbacks.
		local registeredName = proxyName

		-- matproxy.Add replaces an existing Lua proxy. Registering unconditionally
		-- makes clientside Lua refreshes take effect without a full game restart.
		matproxy.Add({
			name = registeredName,
			init = function(proxy, _, values)
				proxy.ResultTo = values.resultvar or "$color2"
			end,
			bind = function(proxy, material, entity)
				material:SetVector(proxy.ResultTo, Schema:GetProxyColor(entity, registeredName))
			end
		})
	end

	net.Receive(NET_SET_COLOR, function()
		local entity = net.ReadEntity()
		local proxyName = net.ReadString()
		local color = Vector(
			net.ReadUInt(8) / 255,
			net.ReadUInt(8) / 255,
			net.ReadUInt(8) / 255
		)

		if IsValid(entity) then
			Schema:SetProxyColor(entity, proxyName, color)
		end
	end)

	local requestedColors = false
	local function RequestProxyColors()
		if requestedColors or not IsValid(LocalPlayer()) then
			return
		end

		requestedColors = true
		net.Start(NET_REQUEST_COLORS)
		net.SendToServer()
	end

	hook.Add("InitPostEntity", "ixRequestProxyColors", RequestProxyColors)
	timer.Simple(1, RequestProxyColors)
end
