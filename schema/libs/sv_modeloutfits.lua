local function ApplyOutfitAppearance(client, outfit)
	local appearance = {model = client:GetModel(), skin = client:GetSkin(), bodygroups = {}, materials = {}}
	for _, group in ipairs(client:GetBodyGroups()) do
		appearance.bodygroups[group.id] = client:GetBodygroup(group.id)
	end
	for index in ipairs(client:GetMaterials()) do
		local material = client:GetSubMaterial(index - 1)
		if (material ~= "") then appearance.materials[index - 1] = material end
	end
	outfit.appearance = appearance

	client:SetSubMaterial()
	client:SetModel(outfit.model)
	client:SetSkin(outfit.item.outfitSkin or 0)
	client:ResetBodygroups()
	client:SetupHands()
end

local function RestoreOutfitAppearance(client, outfit)
	local appearance = outfit.appearance
	client:SetModel(appearance.model)
	client:SetSkin(appearance.skin)
	for index, value in pairs(appearance.bodygroups) do
		client:SetBodygroup(index, value)
	end
	client:SetSubMaterial()
	for index, material in pairs(appearance.materials) do
		client:SetSubMaterial(index, material)
	end
end

function Schema:PlayerSetHandsModel(client, hands)
	local outfit = client.ixModelOutfit
	local model = outfit and outfit.item.outfitHandsModel
	if (not model or client:GetModel() ~= outfit.model) then return end

	hands:SetModel(model)
	hands:SetSkin(0)
	for _, group in ipairs(hands:GetBodyGroups()) do
		hands:SetBodygroup(group.id, 0)
	end
	return true
end

function Schema:GetPlayerVoiceModel(client)
	local outfit = client.ixModelOutfit
	return outfit and outfit.appearance and outfit.appearance.model
end

function Schema:GetEquipmentSwapBlockReason(client, item)
	if (item.replacementClothingFamily) then
		local model = item:GetReplacementModel(client:GetCharacter():GetModel())
		if (not model or not util.IsValidModel(model)) then return "The Conscript model is unavailable." end
	end
	if (not item.GetOutfitModel) then return end
	local character = client:GetCharacter()
	if (not character or self:GetClothingModelFamily(client, character:GetModel()) == "vortigaunt") then
		return "This outfit does not fit your character."
	end

	local model = item:GetOutfitModel()
	if (not util.IsValidModel(model)) then return "Outfit player model unavailable: " .. model end

	local hands = item.outfitHandsModel
	if (hands and not util.IsValidModel(hands)) then return "Outfit hand model unavailable: " .. hands end
end

function Schema:EquipModelOutfit(client, item)
	if (client.ixModelOutfit or IsValid(client.ixHEVSuit)) then
		return false, "Remove your current outfit or HEV suit first."
	end

	local reason = self:GetEquipmentSwapBlockReason(client, item)
	if (reason) then return false, reason end

	local outfit = {item = item, character = client:GetCharacter(), model = string.lower(item:GetOutfitModel())}
	client.ixModelOutfit = outfit
	ApplyOutfitAppearance(client, outfit)
	client:SetNetVar("outfitSpeedMultiplier", item.moveSpeedMultiplier)
	client:SetLocalVar("outfitVisionTint", item.outfitVisionTint)
	client:SetLocalVar("outfitMaskOverlay", item.outfitMaskOverlay)
	if (item.noAfterburn and client:IsOnFire()) then client:Extinguish() end
	return true
end

function Schema:RemoveModelOutfit(client, item)
	local outfit = client.ixModelOutfit
	if (not outfit or (item and outfit.item ~= item)) then return end

	client.ixModelOutfit = nil
	client:SetNetVar("outfitSpeedMultiplier", nil)
	client:SetLocalVar("outfitVisionTint", nil)
	client:SetLocalVar("outfitMaskOverlay", nil)
	if (outfit.character == client:GetCharacter() and client:GetModel() == outfit.model) then
		RestoreOutfitAppearance(client, outfit)
		if (client:Alive()) then client:SetupHands() end
	end
end

function Schema:RestoreModelOutfitLoadout(client)
	local character = client:GetCharacter()
	if (not character) then return end

	-- Capture the character model after deferred clothing and appearance setup.
	timer.Simple(engine.TickInterval(), function()
		if (not IsValid(client) or not client:Alive() or client:GetCharacter() ~= character or client.ixModelOutfit) then return end
		local inventory = character:GetInventory()
		if (not inventory) then return end

		for _, item in pairs(inventory:GetItems(true)) do
			if (item.GetOutfitModel and item:GetData("equip", false)) then
				if (not self:EquipModelOutfit(client, item)) then
					item:SetData("equip", false)
				elseif (item.reservesClothingSlots) then
					for _, worn in ipairs(self:GetDisplacedEquipment(inventory, item)) do
						if (not worn.armorClass and not worn.hevClass) then
							if (worn.RemovePart) then
								worn:RemovePart(client)
							elseif (worn.RemoveOutfit) then
								worn:RemoveOutfit(client)
							end
						end
					end
				end
				return
			end
		end
	end)
end

function Schema:WithModelOutfitAppearance(client, action, item)
	local outfit = IsValid(client) and client.ixModelOutfit
	if (not outfit or client:GetModel() ~= outfit.model) then return action(item, client) end

	-- Other clothing still resolves bodygroups and materials on the underlying model.
	RestoreOutfitAppearance(client, outfit)
	local ok, result = xpcall(function() return action(item, client) end, debug.traceback)
	if (IsValid(client) and client.ixModelOutfit == outfit and client:GetCharacter() == outfit.character) then
		ApplyOutfitAppearance(client, outfit)
	end
	if (not ok) then error(result, 0) end
	return result
end

function Schema:ApplyOutfitFireResistance(client, damage)
	local outfit = client.ixModelOutfit
	local resistance = outfit and outfit.item.fireResistance
	if (not resistance or not (damage:IsDamageType(DMG_BURN) or damage:IsDamageType(DMG_SLOWBURN))) then return end

	damage:ScaleDamage(1 - resistance)
	if (resistance >= 1) then return true end
end

hook.Add("PlayerPostThink", "ixModelOutfitAfterburn", function(client)
	local outfit = client.ixModelOutfit
	if (outfit and outfit.item.noAfterburn and client:Alive() and client:IsOnFire()) then
		client:Extinguish()
	end
end)
