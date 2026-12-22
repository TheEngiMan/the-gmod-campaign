local PLUGIN = PLUGIN
PLUGIN.name = "Deploys stuff"
PLUGIN.author = "JohnyReaper"
PLUGIN.description = "Deploy manhack and turrets"

ALWAYS_RAISED["weapon_cp_turret_placer"] = true
ALWAYS_RAISED["weapon_cp_ar3_placer"] = true
ALWAYS_RAISED["weapon_cp_canon_placer"] = true
ALWAYS_RAISED["weapon_res_lmg_placer"] = true


if (SERVER) then

	local nextturretUse = CurTime()
	function PLUGIN:PlayerUse(client, entity)
		
		if (entity:GetClass() == "npc_turret_floor") and (nextturretUse < CurTime()) then

		client:SetAction("Taking...", 3) -- for displaying the progress bar
		client:DoStaredAction(entity, function()
			client:EmitSound("physics/metal/metal_box_impact_soft3.wav", 50)
			local character = client:GetCharacter()
			local inv = character:GetInventory()

			if (!inv:Add("cp_turret")) then 
				client:Notify("You don't have enough space in your inventory")
				return false
			end
			entity:Remove()
		end, 3, function()
				client:SetAction()
			end)


		nextturretUse = CurTime() + 3

		end

		if (entity:GetClass() == "ent_mannable_ar3") and (nextturretUse < CurTime()) then

			client:SetAction("Taking...", 5) -- for displaying the progress bar
			client:DoStaredAction(entity, function()
				
				local character = client:GetCharacter()
				local inv = character:GetInventory()

				if (!inv:Add("cp_emplacment")) then 
					client:Notify("You don't have enough space in your inventory")
					return false
				end

				if (inv:Add("cp_emplacment")) then 
					client:EmitSound("weapons/ar2/npc_ar2_reload.wav", 50)
				end
				entity:Remove()
			end, 5, function()
					client:SetAction()
			end)
	
	
			nextturretUse = CurTime() + 5
	
		end

		if (entity:GetClass() == "ent_mannable_airboatgun") and (nextturretUse < CurTime()) then

			client:SetAction("Taking...", 4) -- for displaying the progress bar
			client:DoStaredAction(entity, function()
				
				local character = client:GetCharacter()
				local inv = character:GetInventory()

				if (!inv:Add("res_lmg")) then 
					client:Notify("You don't have enough space in your inventory")
					return false
				end
				
				if (inv:Add("res_lmg")) then 
					client:EmitSound("weapons/ar2/npc_ar2_reload.wav", 50)
				end
				entity:Remove()
			end, 4, function()
					client:SetAction()
			end)
	
	
			nextturretUse = CurTime() + 4
	
		end

		if (entity:GetClass() == "ent_mannable_combinecannon") and (nextturretUse < CurTime()) then

			client:SetAction("Taking...", 8) -- for displaying the progress bar
			client:DoStaredAction(entity, function()
				
				local character = client:GetCharacter()
				local inv = character:GetInventory()

				if (!inv:Add("cp_cannon")) then 
					client:Notify("You don't have enough space in your inventory")
					return false
				end
				
				if (inv:Add("cp_cannon")) then 
					client:EmitSound("weapons/ar2/npc_ar2_reload.wav", 50)
				end
				entity:Remove()
			end, 8, function()
					client:SetAction()
			end)
	
	
			nextturretUse = CurTime() + 8
	
		end

	end

end




if (CLIENT) then

	function PLUGIN:PopulateEntityInfo(ent, tooltip)
		if (!LocalPlayer():IsCombine()) then return end
		if (ent:GetClass() != "npc_turret_floor") then return end

		local panel = tooltip:AddRow("name")
		panel:SetText("Combine Turret")
  		panel:SetBackgroundColor(Color(250,250,0))
  	 	panel:SizeToContents()

  	 	tooltip:SizeToContents()
	end

end