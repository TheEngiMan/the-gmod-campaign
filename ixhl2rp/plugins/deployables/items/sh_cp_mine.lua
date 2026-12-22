ITEM.name = "Combine Mine"
ITEM.description = "Vaguely dome-shaped mine with three sharp \"legs\"."
ITEM.model = Model("models/props_combine/combine_mine01.mdl")
ITEM.category = "Deployables"
ITEM.width = 3
ITEM.height = 3
ITEM.iconCam = {
	pos = Vector(509.64, 427.61, 310.24),
	ang = Angle(24.66, 219.99, 0),
	fov = 3.17
}
ITEM.exRender = true

ITEM.functions.place = {
    name = "Arm",
	tip = "Arm a combine mine",
	icon = "icon16/wrench.png",
	OnRun = function(item)
        local client = item.player

        if (!client:Alive()) then return false end
        local model = string.lower(client:GetModel())

        if (ix.anim.GetModelClass(model) == "metrocop") then
            client:ForceSequence("pickup")
        elseif (ix.anim.GetModelClass(model) == "overwatch") then
            client:ForceSequence("grenDrop")  
        end

        client:EmitSound("NPC_Combine.Zipline_End", 60)

        timer.Simple(1.1, function()
        if (!client:Alive()) then return end

        client:LeaveSequence()

        local emplacement = ents.Create("ix_combine_mine")
        emplacement:SetPos(client:GetPos() + Angle(0, client:GetAngles().y, 0):Right() * -10 + Angle(0, client:GetAngles().y, 0):Up() * 10 + Angle(0, client:GetAngles().y, 0):Forward() * 35 )
        emplacement:SetAngles(client:GetAngles())
        emplacement:Spawn()
        emplacement:Activate()


        end)
    		
        return true
    end,
    OnCanRun = function(item)
		return (!IsValid(item.entity))
	end
}
