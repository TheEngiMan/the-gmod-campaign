 
local PLUGIN = PLUGIN;

--[[
function PLUGIN:ShouldDisableLegs()
	if(!LocalPlayer():GetCharacter()) then return false end
	
	local faction = LocalPlayer():GetCharacter():GetFaction()

	if(faction == FACTION_VORT or faction == FACTION_BIOTIC) then
		return true
	end
end
]]
