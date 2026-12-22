ITEM.name = "H.E.V. Mark III"
ITEM.description = "A Mark III Hazardous Environment Suit."
ITEM.model = "models/bmbs/hev_mark3_suit.mdl"
ITEM.iconModel = "models/bmbs/hev_mark3_bonemerge.mdl"
ITEM.hevClass = "item_hev_mark_iii"
ITEM.hevSlots = {"stim", "stim", "stim"}
local camera = Vector(85, -160, 67)
ITEM.iconCam = {
	pos = camera,
	ang = (Vector(0, 0, 35) - camera):Angle(),
	fov = 30
}
