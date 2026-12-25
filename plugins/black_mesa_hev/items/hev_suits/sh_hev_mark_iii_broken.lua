ITEM.name = "H.E.V. Mark III"
ITEM.description = "HEV Mark 3, a heavily upgraded version of Mk2 which was used for first expeditions of Xen. Mark 3 is designed for work, construction and combat in Xen. As it was used around outposts, it sacrificed mobility for protection and stability. Though this one doesn't look like it can do that."
ITEM.model = "models/bmbs/hev_mark3_suit.mdl"
ITEM.skin = 2
ITEM.iconModel = "models/jofoyo/hev_mark3_corpse.mdl"
ITEM.iconBodygroups = "020000000" -- Helmet bodygroup 1, broken variant 2.
ITEM.hevClass = "ix_hev_mark_iii_broken"
ITEM.hevSlots = {"stim", "stim", "stim"}
ITEM.brokenMarkIII = true

local camera = Vector(85, -160, 67)
ITEM.iconCam = {
	pos = camera,
	ang = (Vector(0, 0, 35) - camera):Angle(),
	fov = 30
}
