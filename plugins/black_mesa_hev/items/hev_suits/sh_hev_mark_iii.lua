ITEM.name = "H.E.V. Mark III"
ITEM.description = "HEV Mark 3, a heavily upgraded version of Mk2 which was used for first expeditions of Xen. Mark 3 is designed for work, construction and combat in Xen. As it was used around outposts, it sacrificed mobility for protection and stability."
ITEM.model = "models/bmbs/hev_mark3_suit.mdl"
ITEM.iconModel = "models/bmbs/hev_mark3_bonemerge.mdl"
ITEM.hevClass = "item_hev_mark_iii"
ITEM.biohazardProtection = 1
ITEM.hevSlots = {"stim", "stim", "stim"}
local camera = Vector(85, -160, 67)
ITEM.iconCam = {
	pos = camera,
	ang = (Vector(0, 0, 35) - camera):Angle(),
	fov = 30
}
