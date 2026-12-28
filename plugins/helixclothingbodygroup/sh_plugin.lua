local PLUGIN = PLUGIN

PLUGIN.name = "Helix Clothing to Bodygroups."
PLUGIN.description = "An attempt where if you have a shirt, you can wear that." -- Killer fucking tagline.
PLUGIN.author = "Umbree"
PLUGIN.schema = "Any"
PLUGIN.license = [[
Copyright 2025 Umbree Jones

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
]]
-- BASED ON THE bonemerged_clothing PLUGIN. --
ix.util.IncludeDir(PLUGIN.folder .. "/meta", true)

function PLUGIN:RestoreClothingBodygroups(client, character)
	local inventory = character:GetInventory()
	for _, item in pairs(inventory and inventory:GetItems() or {}) do
		if item.ApplyClothingBodygroups and item:GetData("equip", false) and item:CanWearClothing(client) then
			item:ApplyClothingBodygroups(client)
		end
	end
end

function PLUGIN:PlayerLoadedCharacter(client, character, lastChar)
	if not SERVER then return end

	timer.Simple(0, function()
		if not IsValid(client) then return end
		if client:GetCharacter() ~= character then return end

		-- A player entity survives character switches, so clear the previous
		-- character's material state before applying this one's appearance/items.
		Schema:ResetProxyColors(client)

		local inv = character:GetInventory()
		if not inv then return end

		local equipped = {}

		for _, item in pairs(inv:GetItems()) do
			if item:GetData("equip", false) and item.AddOutfitBody then
				table.insert(equipped, item)
			end
		end

		table.sort(equipped, function(a, b) -- Sorting algorith noises --
			local pa = a.equipPriority or 1
			local pb = b.equipPriority or 1
			return pa > pb
		end)

		self:ApplyCharacterAppearance(client, character)
		for _, item in ipairs(equipped) do
			if item:CanWearClothing(client) then
				item:AddOutfitBody(client)
			else
				item:SetData("equip", false)
			end
		end
		self:ApplyCharacterBodygroups(client, character)
	end)
end

function PLUGIN:PlayerSpawn(client)
	if not SERVER then return end

	timer.Simple(0, function()
		if not IsValid(client) then return end

		local character = client:GetCharacter()

		if character and client:GetModel() == character:GetModel() then
			self:ApplyCharacterAppearance(client, character)
			self:RestoreClothingBodygroups(client, character)
		end
	end)
end

PLUGIN.specialMarkers = {
	noHair = 1337
}
PLUGIN.lookupBodyGroups = {}
-- Female Metropolice models
for i = 1, 6 do
	local path = "models/wn7new/metropolice_c24/female_0" .. i .. ".mdl"
	PLUGIN.lookupBodyGroups[path] = {
		noHair = 17
	}
end
-- Male Metropolice models
for i = 1, 9 do
	local path = "models/wn7new/metropolice_c24/male_0" .. i .. ".mdl"
	PLUGIN.lookupBodyGroups[path] = {
		noHair = 15
	}
end
-- Male Metropolice models: 10 -- Lazy.
PLUGIN.lookupBodyGroups["models/wn7new/metropolice_c24/male_10.mdl"] = {
	noHair = 15
}
--[[
PLUGIN.clothingTypes = {}
for i = 1, 6 do
	local path = "models/willardnetworks/citizens/female_0"..i..".mdl"
	PLUGIN.clothingTypes[path] = {
		noHair = 17
	}
end
for i = 1, 9 do
	local path = "models/willardnetworks/citizens/male_0"..i..".mdl"
	PLUGIN.clothingTypes[path] = {
		noHair = 17
	}
end

PLUGIN.clothingTypes["models/willardnetworks/citizens/male_10.mdl"] = {
	noHair = 15
}--]]
