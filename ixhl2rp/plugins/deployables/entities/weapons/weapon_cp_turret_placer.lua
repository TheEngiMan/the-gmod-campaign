AddCSLuaFile()

//
SWEP.PrintName				= "Sterilizer"
SWEP.Author				= "JohnyReaper"
SWEP.Purpose				= ""
SWEP.Category				= "LRH Deployables"
SWEP.Base				= "weapon_cp_turret_placer_base"

SWEP.Slot				= 1
SWEP.SlotPos				= 1

SWEP.HoldType = "magic"
SWEP.ViewModelFOV = 70
SWEP.ViewModelFlip = false
SWEP.UseHands = false
SWEP.ViewModel = "models/props_junk/PopCan01a.mdl"
SWEP.WorldModel = "models/props_junk/PopCan01a.mdl"
SWEP.ShowViewModel = true
SWEP.ShowWorldModel = true
SWEP.ViewModelBoneMods = {}

SWEP.VElements = {
	["element_name"] = { type = "Model", model = "models/combine_turrets/floor_turret.mdl", bone = "static_prop", rel = "", pos = Vector(23, -10.322, -18.237), angle = Angle(0.345, -1.053, 55.796), size = Vector(0.5, 0.5, 0.5), color = Color(255, 255, 255, 255), surpresslightning = false, material = "", skin = 0, bodygroup = {} }
}

/*
SWEP.WElements = {
	["element_name"] = { type = "Model", model = "models/combine_turrets/floor_turret.mdl", bone = "ValveBiped.Bip01_R_Hand", rel = "", pos = Vector(-15.32, -10.502, 16.106), angle = Angle(43.068, -16.952, 173.944), size = Vector(0.95, 0.95, 0.95), color = Color(255, 255, 255, 255), surpresslightning = false, material = "", skin = 0, bodygroup = {} }
}
SWEP.WElements = {
	["element_name"] = { type = "Model", model = "models/combine_turrets/floor_turret.mdl", bone = "ValveBiped.Bip01_R_Hand", rel = "", pos = Vector(31.155, 5.289, 4.402), angle = Angle(-156.193, 170.136, 3.644), size = Vector(0.994, 0.994, 0.994), color = Color(255, 255, 255, 255), surpresslightning = false, material = "", skin = 0, bodygroup = {} }
}*/
SWEP.WElements = {
	["element_name"] = { type = "Model", model = "models/combine_turrets/floor_turret.mdl", bone = "ValveBiped.Bip01_R_Hand", rel = "", pos = Vector(-5.677, 0.722, 48.786), angle = Angle(-1.088, 21.055, 174.703), size = Vector(1, 1, 1), color = Color(255, 255, 255, 255), surpresslightning = false, material = "", skin = 0, bodygroup = {} }
}

SWEP.EMPEnt				= "npc_turret_floor"
SWEP.PreviewModel 			= "models/combine_turrets/floor_turret.mdl"

SWEP.Spawnable = true

SWEP.Primary.ClipSize		= -1
SWEP.Primary.DefaultClip	= -1
SWEP.Primary.Automatic		= false
SWEP.Primary.Ammo		= "none"

SWEP.Secondary.ClipSize		= -1
SWEP.Secondary.DefaultClip	= -1
SWEP.Secondary.Automatic	= false
SWEP.Secondary.Ammo			= "none"

SWEP.DrawAmmo				= false


local SwingSound = Sound( "WeaponFrag.Throw" )

function SWEP:Initialize()
	self:SetWeaponHoldType( self.HoldType )
	if CLIENT then
		self:GhostProp()
	end

	if CLIENT then
	
		// Create a new table for every weapon instance
		self.VElements = table.FullCopy( self.VElements )
		self.WElements = table.FullCopy( self.WElements )
		self.ViewModelBoneMods = table.FullCopy( self.ViewModelBoneMods )

		self:CreateModels(self.VElements) // create viewmodels
		self:CreateModels(self.WElements) // create worldmodels
		
		// init view model bone build function
		if IsValid(self.Owner) then
			local vm = self.Owner:GetViewModel()
			if IsValid(vm) then
				self:ResetBonePositions(vm)
				
				// Init viewmodel visibility
				if (self.ShowViewModel == nil or self.ShowViewModel) then
					vm:SetColor(Color(255,255,255,255))
				else
					// we set the alpha to 1 instead of 0 because else ViewModelDrawn stops being called
					vm:SetColor(Color(255,255,255,1))
					// ^ stopped working in GMod 13 because you have to do Entity:SetRenderMode(1) for translucency to kick in
					// however for some reason the view model resets to render mode 0 every frame so we just apply a debug material to prevent it from drawing
					vm:SetMaterial("Debug/hsv")			
				end
			end
		end
		
	end
end

function SWEP:Deploy()
    if CLIENT then
        self:GhostProp()
    end
self:SetWeaponHoldType( self.HoldType )
end

function SWEP:GhostProp()
	if (IsValid(self.ghostProp)) then self.ghostProp:Remove() end
	self.ghostProp = ents.CreateClientProp()
	self.ghostProp:SetModel( self.PreviewModel )
	self.ghostProp:SetMaterial("models/wireframe")
	self.ghostProp:Spawn()
	self.ghostProp:Activate()
	self.ghostProp:SetParent(self.Owner)
	self.ghostProp:SetRenderMode(RENDERMODE_TRANSALPHA)
end

function SWEP:CheckCollisionBox()

	local tr = self.Owner:GetEyeTrace()

	local hitVector = tr.HitPos

	local check = true

	for k, v in pairs( ents.FindInSphere( tr.HitPos, 25 ) ) do

		if (check) then
			check = false
		end
	end

	return check

end

function SWEP:PlaceTurret()

	local emplacement = ents.Create(self.EMPEnt)
	emplacement:SetPos(self.Owner:GetPos() + Angle(0, self.Owner:GetAngles().y, 0):Forward() * 45)
	emplacement:SetAngles(Angle(0,self.Owner:GetAngles().y,0))
	emplacement:Spawn()
	emplacement:Activate()
	-- emplacement:DropToFloor()

	self.Owner:EmitSound("NPC_FloorTurret.Deploy")

	self.Owner:SelectWeapon("ix_hands")

	local character = self.Owner:GetCharacter()
    local inventory = character:GetInventory()
    local turretItem = inventory:HasItem("cp_turret")

	inventory:Remove(turretItem.id)

	self:Remove()
end

function SWEP:PrimaryAttack()

	local tr = self.Owner:GetEyeTrace()

	if (SERVER) then
		self.Owner:SetAnimation( PLAYER_ATTACK1 )

		--if (tr.HitWorld) then
			if self:CheckCollisionBox() then

				local model = string.lower(self.Owner:GetModel())

				if (ix.anim.GetModelClass(model) == "metrocop") then
					self.Owner:ForceSequence("pickup")
				elseif (ix.anim.GetModelClass(model) == "overwatch") then
					self.Owner:ForceSequence("Turret_Drop")
				end

				if (ix.anim.GetModelClass(model) == "overwatch") then
					timer.Simple(1, function()
						self:PlaceTurret()
					end)
				elseif (ix.anim.GetModelClass(model) == "metrocop") then
					timer.Simple(0.3, function()
						self:PlaceTurret()
					end)
				else	
					self:PlaceTurret()
				end	
				
			end
		--end
	end

end

--[[
function SWEP:SecondaryAttack()
	
	if (SERVER) then
		local character = self.Owner:GetCharacter()
		local inv = character:GetInventory()

		if (!inv:Add("cp_turret")) then
			self.Owner:Notify("You don't have enough space in your inventory")
		end

		if (self.Owner.previousWep) then
			self.Owner:SelectWeapon(self.Owner.previousWep)
			self.Owner.previousWep = nil
		end

		self:Remove()

	end

end
]]

if (CLIENT) then
	function SWEP:DrawHUD()
		local ply = LocalPlayer()
		if (!ply:Alive()) then return end

 		draw.SimpleTextOutlined( "Press LMB to place", "DermaLarge", ScrW() / 2, ScrH()-230, Color(250,250,250), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(25, 25, 25, 250) )
		--draw.SimpleTextOutlined( "Press RMB to exit", "DermaLarge", ScrW() / 2, ScrH()-200, Color(250,250,250), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(25, 25, 25, 250) )

	end
end

function SWEP:Think()
	local tr = self.Owner:GetEyeTrace()

	if (CLIENT) then

		if (IsValid(self.ghostProp)) then
			
			self.ghostProp:SetPos(self.Owner:GetPos() + Angle(0, self.Owner:GetAngles().y, 0):Forward() * 45 )
			self.ghostProp:SetAngles(Angle(0, self.Owner:GetAngles().y, 0))

		else
			self:GhostProp()
		end
	end

end

function SWEP:PreDrawViewModel()
	if (CLIENT) then
		if (!IsValid(self.ghostProp)) then
			self:GhostProp()
		end
	end
end

function SWEP:Holster()
	if (CLIENT) then
		if (IsValid(self.ghostProp)) then
			self.ghostProp:Remove()
		end
	end

	if CLIENT and IsValid(self.Owner) then
		local vm = self.Owner:GetViewModel()
		if IsValid(vm) then
			self:ResetBonePositions(vm)
		end
	end
	
	return true
end

function SWEP:OnDrop()
	self:Remove()
end

function SWEP:OnRemove()
	if (CLIENT) then
		if (IsValid(self.ghostProp)) then
			self.ghostProp:Remove()
		end
	end
	self:Holster()
end
