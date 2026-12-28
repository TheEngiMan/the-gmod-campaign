ITEM.name = "Conscript Insignia"
ITEM.description = "A shoulder patch for the Conscription Force uniform."
ITEM.model = "models/props_c17/suitcase_passenger_physics.mdl"
ITEM.iconModel = "models/willardnetworks/conscripts/male_07.mdl"
ITEM.iconBodygroups = "00000001"
ITEM.category = "Clothing - Conscript"
ITEM.permit = "conscript"
ITEM.width = 1
ITEM.height = 1

ITEM.clothingFamilies = {conscript = true}
ITEM.outfitCategory = "patch"
ITEM.bodyGroups = {patch = 1}

function ITEM:ShouldRestoreBodygroups()
	return false
end
