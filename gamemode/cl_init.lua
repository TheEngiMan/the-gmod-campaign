
DeriveGamemode("helix")

function GM:HUDShouldDraw(element)
	if (element == "CHudCrosshair") then
		return gamemode.Get("base").HUDShouldDraw(self, element)
	end

	return self.BaseClass.HUDShouldDraw(self, element)
end
