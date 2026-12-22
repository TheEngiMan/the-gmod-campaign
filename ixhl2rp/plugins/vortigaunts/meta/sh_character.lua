 
local CHAR = ix.meta.character

function CHAR:IsVortigaunt()
	local faction = self:GetFaction()
	return faction == FACTION_VORT
end