ITEM.name = "Armor"
ITEM.description = "Protective equipment."
ITEM.category = "Armor"
ITEM.outfitCategory = "armor"
ITEM.width = 1
ITEM.height = 1

function ITEM:GetModel()
	if (self.armorFallbackModel and not file.Exists(self.model, "GAME")) then
		return self.armorFallbackModel
	end
	return self.model
end

function ITEM:GetArmorCharge()
	if (self.hevClass) then
		if (CLIENT) then
			local client = LocalPlayer()
			local suit = IsValid(client) and client:GetNW2Entity("BMBS_GUARD_VEST")
			if (IsValid(suit) and suit:GetNWInt("ixBMArmorItemID", 0) == self.id) then return client:Armor() end
		end
		return math.max(0, self:GetData("charge", 0))
	end

	return math.Clamp(self:GetData("charge", self.maxArmor), 0, self.maxArmor)
end

function ITEM:GetMaxArmorDurability()
	if (self.hevClass) then return end
	if (self.maxArmor) then return self.maxArmorDurability or self.maxArmor * 10 end
	if (self.headResistance) then return math.Round(self.headResistance * 2000) end
end

function ITEM:GetArmorDurability()
	local maximum = self:GetMaxArmorDurability()
	return math.Clamp(self:GetData("durability", maximum), 0, maximum)
end

if (CLIENT) then
	function ITEM:PaintOver(item, w, h, hideStatusMarker)
		local maximum = item:GetMaxArmorDurability()
		if (maximum) then
			local size = math.min(w, h)
			local margin = math.max(2, math.Round(size * 0.06))
			local width = math.max(2, math.Round(size * 0.045))
			local height = h - margin * 2

			if (height > 0) then
				local fill = math.Round(height * item:GetArmorDurability() / maximum)
				surface.SetDrawColor(35, 31, 28, 230)
				surface.DrawRect(margin, margin, width, height)
				surface.SetDrawColor(180, 164, 130, 255)
				surface.DrawRect(margin, margin + height - fill, width, fill)
			end
		end

		if (not hideStatusMarker and item:GetData("equip", false)) then
			surface.SetDrawColor(110, 255, 110, 100)
			surface.DrawRect(w - 14, h - 14, 8, 8)
		end
	end
end

ITEM.functions.Equip = {
	name = "equip",
	tip = "equipTip",
	icon = "icon16/tick.png",
	OnRun = function(item)
		local client = item.player
		local plugin = ix.plugin.Get("black_mesa_hev")
		local success, reason
		if (item.armorClass) then
			success, reason = plugin:EquipArmor(client, item)
		else
			success, reason = plugin:EquipSuit(client, item)
		end

		if (success) then
			item:SetData("equip", true)
		else
			client:Notify(reason)
		end

		return false
	end,
	OnCanRun = function(item)
		local client = item.player
		local character = IsValid(client) and client:GetCharacter()
		local inventory = character and character:GetInventory()

		if (not inventory or item.invID ~= inventory:GetID()) then return false end

		return not IsValid(item.entity)
			and client:Alive() and not item:GetData("equip", false)
			and (not item.armorClass or item:GetArmorDurability() > 0)
			and hook.Run("CanPlayerEquipItem", client, item) ~= false
	end
}

ITEM.functions.EquipUn = {
	name = "unequip",
	tip = "unequipTip",
	icon = "icon16/cross.png",
	OnRun = function(item)
		local plugin = ix.plugin.Get("black_mesa_hev")
		if (item.armorClass) then
			plugin:RemoveArmor(item.player, item)
		else
			plugin:RemoveSuit(item.player, item)
		end
		item:SetData("equip", false)
		return false
	end,
	OnCanRun = function(item)
		local client = item.player
		local character = IsValid(client) and client:GetCharacter()
		local inventory = character and character:GetInventory()

		if (not inventory or item.invID ~= inventory:GetID()) then return false end

		return not IsValid(item.entity)
			and item:GetData("equip", false) and hook.Run("CanPlayerUnequipItem", client, item) ~= false
	end
}

function ITEM:CanTransfer()
	return not self:GetData("equip", false)
end

if (CLIENT) then return end

function ITEM:OnEntityCreated(entity)
	if (not self.armorClass) then return end

	local armor = scripted_ents.Get(self.armorClass)
	if (armor and armor.ArmorColor) then entity:SetColor(armor.ArmorColor) end
end

function ITEM:OnSave()
	if (self.armorClass or not IsValid(self.player)) then return end
	local suit = self.player.ixHEVSuit
	if (IsValid(suit) and suit.ixHEVItem == self) then
		self:SetData("charge", self.player:Armor())
	end
end

function ITEM:OnRemoved()
	local client = self:GetOwner()
	if (IsValid(client) and client:IsPlayer()) then
		local plugin = ix.plugin.Get("black_mesa_hev")
		if (self.armorClass) then
			plugin:RemoveArmor(client, self)
		else
			plugin:RemoveSuit(client, self, true)
		end
	end
end
