local CHAR = ix.meta.character

function CHAR:GetEquippedItems()
	local worn = {}

	for _, v in ipairs(self:GetInventory():GetItemsByBase("base_bodygroupclothes", true)) do
		if v:GetData("equip", false) then
			table.insert(worn, v)
		end
	end

	return worn
end