ITEM.name = "Deployable Sterilizer"
ITEM.description = "Fully autonomous tripodal pulse weapons used by the Combine to guard choke points and vital areas."
ITEM.model = Model("models/Combine_turrets/Floor_turret.mdl")
ITEM.width = 4
ITEM.height = 7
ITEM.class = "weapon_cp_turret_placer"
ITEM.category = "Deployables"
ITEM.iconCam = {
	pos = Vector(607.09, 389.29, 65.53),
	ang = Angle(2.62, 212.85, 0),
	fov = 2.25
}
ITEM.exRender = true

ITEM.pacData = {
    [1] = {
        ["children"] = {
            [1] = {
                ["children"] = {
                },
                ["self"] = {
                    ["Skin"] = 0,
                    ["Invert"] = false,
                    ["LightBlend"] = 1,
                    ["CellShade"] = 0,
                    ["AimPartName"] = "",
                    ["IgnoreZ"] = false,
                    ["AimPartUID"] = "",
                    ["Passes"] = 1,
                    ["Name"] = "",
                    ["Angles"] = Angle(23.017513275146, 95.208702087402, 2.4037530422211),
                    ["DoubleFace"] = false,
                    ["PositionOffset"] = Vector(-1.5, 0, -28.200000762939),
                    ["BlurLength"] = 0,
                    ["OwnerEntity"] = false,
                    ["Brightness"] = 1,
                    ["DrawOrder"] = 0,
                    ["BlendMode"] = "",
                    ["TintColor"] = Vector(0, 0, 0),
                    ["Alpha"] = 1,
                    ["LodOverride"] = -1,
                    ["TargetEntityUID"] = "",
                    ["BlurSpacing"] = 0,
                    ["UsePlayerColor"] = false,
                    ["Material"] = "",
                    ["UseWeaponColor"] = false,
                    ["EyeAngles"] = false,
                    ["UseLegacyScale"] = false,
                    ["Bone"] = "chest",
                    ["Color"] = Vector(255, 255, 255),
                    ["Fullbright"] = false,
                    ["BoneMerge"] = false,
                    ["IsDisturbing"] = false,
                    ["Position"] = Vector(-10.6220703125, -0.10140991210938, 0.029675483703613),
                    ["NoTextureFiltering"] = false,
                    ["AlternativeScaling"] = false,
                    ["Hide"] = false,
                    ["Translucent"] = false,
                    ["Scale"] = Vector(1, 1, 1),
                    ["ClassName"] = "model",
                    ["EditorExpand"] = false,
                    ["Size"] = 1,
                    ["ModelFallback"] = "",
                    ["AngleOffset"] = Angle(0, 0, 0),
                    ["TextureFilter"] = 3,
                    ["Model"] = "models/combine_turrets/floor_turret_prop.mdl",
                    ["UniqueID"] = "cb9a67cb65a30a04e4689dfd4dfbc7e64bfcfca6e53ba373d711a412c92a3a56",
                },
            },
        },
        ["self"] = {
            ["DrawOrder"] = 0,
            ["UniqueID"] = "478c5be45cf3bbae016839539e7589eb98d1d4039e7d1a332cc550618f948c25",
            ["Hide"] = false,
            ["TargetEntityUID"] = "",
            ["EditorExpand"] = true,
            ["OwnerName"] = "self",
            ["IsDisturbing"] = false,
            ["Name"] = "my outfit",
            ["Duplicate"] = false,
            ["ClassName"] = "group",
        },
    },
}
