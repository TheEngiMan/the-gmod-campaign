if (SERVER) then
	AddCSLuaFile("shared.lua");
end;

if (CLIENT) then
	SWEP.Slot = 0;
	SWEP.SlotPos = 5;
	SWEP.DrawAmmo = false;
	SWEP.PrintName = "vortessence";
	SWEP.DrawCrosshair = false;
	
	game.AddParticles("particles/Vortigaunt_FX.pcf");
end

PrecacheParticleSystem("vortigaunt_beam");
PrecacheParticleSystem("vortigaunt_beam_b");
PrecacheParticleSystem("vortigaunt_charge_token");

SWEP.Instructions = "Primary Fire: Fire your beam. \n Secondary Fire: Heal";
SWEP.Purpose = "Immediately kills the target that you fire it at.";
SWEP.Contact = "";
SWEP.Author	= "RJ";
SWEP.Category				= "Vort Swep"

SWEP.ViewModel = "";
SWEP.WorldModel 			= ""
SWEP.HoldType = 	"normal";

SWEP.AdminSpawnable = false;
SWEP.Spawnable = true;
  
SWEP.Primary.IsAlwaysRaised = false;
SWEP.Primary.DefaultClip = 0;
SWEP.Primary.Automatic = false;
SWEP.Primary.ClipSize = -1;
SWEP.Primary.Damage = 100;
SWEP.Primary.Delay = 3;
SWEP.Primary.Ammo = "";

SWEP.Secondary.DefaultClip = 0;
SWEP.Secondary.Automatic = false;
SWEP.Secondary.ClipSize = -1;
SWEP.Secondary.Delay = 0;
SWEP.Secondary.Ammo	= "";

SWEP.IsAlwaysRaised = false;

-- Called when the SWEP is deployed.
function SWEP:Deploy()	
	self:SendWeaponAnim(ACT_IDLE);

	if (SERVER) then
		if (!self.HealSound) then
		self.HealSound = CreateSound( self.Weapon, "npc/vort/health_charge.wav" );
		end
	end
end;

-- Called when the SWEP is holstered.
function SWEP:Holster(switchingTo)
	self:SendWeaponAnim(ACT_VM_HOLSTER);
	
	return true;
end;

-- Called when the SWEP is initialized.
function SWEP:Initialize()
	self:SetWeaponHoldType(self.HoldType);
end;

function SWEP:DispatchEffect(EFFECTSTR)
	local pPlayer=self.Owner;
	if !pPlayer then return end
	local view;
	if CLIENT then view=GetViewEntity() else view=pPlayer:GetViewEntity() end
		if ( !pPlayer:IsNPC() and view:IsPlayer() ) then
			ParticleEffectAttach( EFFECTSTR, PATTACH_POINT_FOLLOW, pPlayer, pPlayer:LookupAttachment( "leftclaw" ) );
		else
			ParticleEffectAttach( EFFECTSTR, PATTACH_POINT_FOLLOW, pPlayer, pPlayer:LookupAttachment( "leftclaw" ) );
		end
end
--[[
-- Called when the player attempts to primary fire.
function SWEP:PrimaryAttack()
	self:SetNextPrimaryFire(CurTime() + self.Primary.Delay);
	
	if (self.Owner:OnGround()) then
		self:SendWeaponAnim(ACT_RANGE_ATTACK1);
		if (SERVER) then
			self.Owner:ForceSequence("zapattack1", nil, 2.6, false);
		end;

		self.Owner:EmitSound( "npc/vort/attack_charge.wav", 65, math.random( 130, 160 ), 1, CHAN_AUTO )
		
		
		ParticleEffectAttach("vortigaunt_charge_token", PATTACH_POINT_FOLLOW, self.Owner, self.Owner:LookupAttachment("leftclaw"));
		ParticleEffectAttach("vortigaunt_beam_charge", PATTACH_POINT_FOLLOW, self.Owner, self.Owner:LookupAttachment("leftclaw"));

		ParticleEffectAttach("vortigaunt_charge_token", PATTACH_POINT_FOLLOW, self.Owner, self.Owner:LookupAttachment("rightclaw"));
		ParticleEffectAttach("vortigaunt_beam_charge", PATTACH_POINT_FOLLOW, self.Owner, self.Owner:LookupAttachment("rightclaw"));
		
		if (self.Owner:Alive()) then
			timer.Simple(1.5, function()
				self.Owner:StopSound( "npc/vort/attack_charge.wav" )
				self.Owner:EmitSound("npc/vort/attack_shoot.wav", 65, math.random( 110, 125 ), 1, CHAN_WEAPON);
				
				local tr = util.QuickTrace(self.Owner:EyePos(), self.Owner:EyeAngles():Forward()*1500, self.Owner);

				self.Owner:StopParticles();

				local leftClaw = self.Owner:LookupAttachment("leftclaw");

				if (leftClaw) then
					util.ParticleTracerEx(
						"vortigaunt_beam", self.Owner:GetAttachment(leftClaw).Pos, tr.HitPos, true, self.Owner:EntIndex(), leftClaw
					);
				end;
				
				util.BlastDamage(self.Owner, self.Owner, tr.HitPos, 15, 400);
			end);
		end
	end;
end;
]]

function SWEP:PrimaryAttack()
    self:SetNextPrimaryFire(CurTime() + self.Primary.Delay)

    if self.Owner:OnGround() then
        self:SendWeaponAnim(ACT_RANGE_ATTACK1)
        if SERVER then
            self.Owner:ForceSequence("vort_operate", nil, 2.6, false)
			--local a = self.Owner:GetSequence("zapattack1")
			--self.Owner:AddGestureSequence(a,true)
        end

        self.Owner:EmitSound("npc/vort/attack_charge.wav", 65, math.random(130, 160), 0.5, CHAN_AUTO)

        ParticleEffectAttach("vortigaunt_charge_token", PATTACH_POINT_FOLLOW, self.Owner, self.Owner:LookupAttachment("leftclaw"))
        ParticleEffectAttach("vortigaunt_beam_charge", PATTACH_POINT_FOLLOW, self.Owner, self.Owner:LookupAttachment("leftclaw"))

        ParticleEffectAttach("vortigaunt_charge_token", PATTACH_POINT_FOLLOW, self.Owner, self.Owner:LookupAttachment("rightclaw"))
        ParticleEffectAttach("vortigaunt_beam_charge", PATTACH_POINT_FOLLOW, self.Owner, self.Owner:LookupAttachment("rightclaw"))

        if self.Owner:Alive() then
			timer.Simple(1.5, function()
				local tr = util.TraceLine({
					start = self.Owner:EyePos(),
					endpos = self.Owner:EyePos() + self.Owner:EyeAngles():Forward() * 1500,
					filter = self.Owner
				})

				self.Owner:StopSound("npc/vort/attack_charge.wav")
				self.Owner:EmitSound("npc/vort/attack_shoot.wav", 65, math.random(110, 125), 1, CHAN_WEAPON)

				local nearestEntity = nil
				local nearestDistance = 50 -- Set a maximum distance for the nearest entity check

				for _, ent in pairs(ents.FindInSphere(tr.HitPos, nearestDistance)) do
					if ent:IsValid() and (ent:IsPlayer() or ent:IsNPC()) and ent ~= self.Owner then
						local distance = self.Owner:EyePos():Distance(ent:GetPos())
						--print("ent GetPos ".. ent:GetPos())
						--print("distance ".. distance)
						--if distance < nearestDistance then
							nearestEntity = ent
							nearestDistance = distance
						--end
					end
				end

				if nearestEntity then
					--print("nearestEntity: "..nearestEntity)
					tr.HitPos = nearestEntity:GetPos() -- Set tr.HitPos to the position of the nearest player entity
					--print("tr.HitPos"..tr.HitPos)
				end

				self.Owner:StopParticles()

				local leftClaw = self.Owner:LookupAttachment("leftclaw")

				if leftClaw then
					util.ParticleTracerEx(
						"vortigaunt_beam", self.Owner:GetAttachment(leftClaw).Pos, tr.HitPos, true, self.Owner:EntIndex(), leftClaw
					)
				end

				util.BlastDamage(self.Owner, self.Owner, tr.HitPos, 15, 50)
			end);
        end
    end
end



function SWEP:SecondaryAttack()
	if (!self.Owner:Alive()) then return false end
	if (!self.Owner:GetCharacter():IsVortigaunt()) then return false end

	-- self.Owner:SetAnimation( PLAYER_ATTACK1 )

	local eye = self.Owner:GetEyeTrace()
	
	if (!eye.Entity:IsPlayer()) then return end
	if self.Owner:Health() <= 50 then
		if (SERVER) then
		self.Owner:NotifyLocalized("You are too weak to heal someone!")
		end
	return end
	
	local target = eye.Entity

	if target:GetPos():Distance(self.Owner:GetShootPos()) > 105 then return end

	if target:Health() >= target:GetMaxHealth() then 
		if (SERVER) then
		self.Owner:NotifyLocalized("The target is perfectly healthy!")
		end
	return end

	self:DispatchEffect("vortigaunt_charge_token")

	if (SERVER) then

		self.Owner:ForceSequence("heal_start", heal_cycle)

		function heal_cycle()
			self.Owner:ForceSequence("heal_cycle", heal_end)
		end

		function heal_end()
			self.Owner:ForceSequence("heal_end")
		end

		timer.Simple(0.5,function() 
			self.Owner:EmitSound( "npc/vort/health_charge.wav", 75, 100, 1, CHAN_AUTO )
			--self.Owner:Freeze(true)
		end)
	end
	timer.Simple(6,function() 
		self.Owner:StopParticles()
		if (!self.Owner:Alive()) then return end
		if (SERVER) then
			if target:GetPos():Distance(self.Owner:GetShootPos()) <= 105 then
				local randomNum = math.random(ix.config.Get("VortHealMin", 5),ix.config.Get("VortHealMax", 20))
				target:SetHealth(math.Clamp(target:Health()+randomNum, 0, target:GetMaxHealth())) 
				--self.Owner:Freeze(false)
			else
			--self.Owner:Freeze(false)
			end	
		end
	end)
	self:SetNextPrimaryFire( CurTime() + 7 )
end


local vars = {
	crosshair_enabled = CreateConVar("cl_nte_crosshair", 1, FCVAR_ARCHIVE),
	crosshair_outline = CreateConVar("cl_nte_crosshair_outline", 1, FCVAR_ARCHIVE),
	crosshair_color = {
		r = CreateConVar("cl_nte_crosshair_r", 255, FCVAR_ARCHIVE),
		g = CreateConVar("cl_nte_crosshair_g", 255, FCVAR_ARCHIVE),
		b = CreateConVar("cl_nte_crosshair_b", 255, FCVAR_ARCHIVE),
		a = CreateConVar("cl_nte_crosshair_a", 255, FCVAR_ARCHIVE),
	},
	crosshair_color_hidden = {
		r = CreateConVar("cl_nte_crosshair_hidden_r", 100, FCVAR_ARCHIVE),
		g = CreateConVar("cl_nte_crosshair_hidden_g", 100, FCVAR_ARCHIVE),
		b = CreateConVar("cl_nte_crosshair_hidden_b", 100, FCVAR_ARCHIVE),
		a = CreateConVar("cl_nte_crosshair_hidden_a", 255, FCVAR_ARCHIVE),
	},
}

local function draw_circle(x, y, radius, seg)
	local cir = {}

	table.insert(cir, {
		x = x,
		y = y,
		u = 0.5,
		v = 0.5
	})

	for i = 0, seg do
		local a = math.rad((i / seg) * -360)

		table.insert(cir, {
			x = x + math.sin(a) * radius,
			y = y + math.cos(a) * radius,
			u = math.sin(a) / 2 + 0.5,
			v = math.cos(a) / 2 + 0.5
		})
	end

	local a = math.rad(0)

	table.insert(cir, {
		x = x + math.sin(a) * radius,
		y = y + math.cos(a) * radius,
		u = math.sin(a) / 2 + 0.5,
		v = math.cos(a) / 2 + 0.5
	})

	draw.NoTexture()
	surface.DrawPoly(cir)
end


function SWEP:DrawHUD()
	local tr = util.TraceLine({
		start = LocalPlayer():EyePos(),
		endpos = LocalPlayer():EyePos() + LocalPlayer():EyeAngles():Forward() * 1500,
		filter = LocalPlayer()
	})

	local nearestEntity = nil
	local nearestDistance = 10 -- Set a maximum distance for the nearest entity check

	for _, ent in pairs(ents.FindInSphere(tr.HitPos, nearestDistance)) do
		if ent:IsValid() and (ent:IsPlayer() or ent:IsNPC()) and ent ~= LocalPlayer() then
			local distance = LocalPlayer():EyePos():Distance(ent:GetPos())
			--print("ent GetPos ".. ent:GetPos())
			--print("distance ".. distance)
			if distance < nearestDistance then
				nearestEntity = ent
				nearestDistance = distance
			end
		end
	end
	
	if nearestEntity then
		tr.HitPos = nearestEntity:GetPos() -- Set tr.HitPos to the position of the nearest player entity
	end

	debugoverlay.Line(lerped_pos, tr.HitPos, cv_ft, Color(100, 255, 100), true)

	local color = nil

	if tr.Fraction <= 0.99 then
		color = Color(vars.crosshair_color_hidden.r:GetFloat(), vars.crosshair_color_hidden.g:GetFloat(), vars.crosshair_color_hidden.b:GetFloat(), vars.crosshair_color_hidden.a:GetFloat())
	else
		color = Color(vars.crosshair_color.r:GetFloat(), vars.crosshair_color.g:GetFloat(), vars.crosshair_color.b:GetFloat(), vars.crosshair_color.a:GetFloat())
	end

	local tos = tr.HitPos:ToScreen()

	surface.SetDrawColor(color:Unpack())
	draw_circle(tos.x, tos.y, 2 , 10)
end