ITEM.name = "Manhack"
ITEM.description = "Flying device with three razor-sharp blades that constantly spin at extremely high speeds."
ITEM.model = Model("models/manhack.mdl")
ITEM.category = "Deployables"
ITEM.iconCam = {
	pos = Vector(522.42, 432.85, 280.27),
	ang = Angle(22.42, 219.6, 0),
	fov = 1.6
}
ITEM.exRender = true

ITEM.functions.place = {
    name = "Deploy",
	tip = "Deploy a manhack",
	icon = "icon16/wrench.png",
	OnRun = function(item)
        local client = item.player

        if (!client:Alive()) then return false end
        local model = string.lower(client:GetModel())

        if (ix.anim.GetModelClass(model) == "metrocop") then
            client:ForceSequence("deploy")
        elseif (ix.anim.GetModelClass(model) == "overwatch") then
            client:ForceSequence("grenDrop")  
        end

        client:EmitSound("NPC_Combine.Zipline_End", 60)

        timer.Simple(1.1, function()
        if (!client:Alive()) then return end

        local emplacement = ents.Create("npc_manhack")
        emplacement:SetPos(client:GetPos() + Angle(0, client:GetAngles().y, 0):Right() * -10 + Angle(0, client:GetAngles().y, 0):Up() * 85 )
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
