ITEM.name = "Conscript Radio Pouch"
ITEM.description = "A Conscription Force radio pouch with a built-in radio."
ITEM.model = "models/willardnetworks/clothingitems_conscripts/torso_radio.mdl"
ITEM.category = "Clothing - Conscript"
ITEM.permit = "conscript"
ITEM.width = 1
ITEM.height = 1

ITEM.clothingFamilies = {conscript = true}
ITEM.outfitCategory = "radio"
ITEM.bodyGroups = {radio = 1}
ITEM.wornRadioChannel = "freq_1_1_1"

function ITEM:GetChannel()
	if self:GetData("equip", false) then return self:GetData("channel", self.wornRadioChannel) end
end

function ITEM:OnEquipped(client)
	if SERVER and ix.radio then ix.radio:AddListenerToChannel(client, self:GetChannel()) end
end

function ITEM:OnUnequipped(client)
	if SERVER and ix.radio then
		ix.radio:RemoveListenerFromChannel(client, self:GetData("channel", self.wornRadioChannel))
	end
end
