AddCSLuaFile()

SWEP.PrintName = "Helmet Equipment"
SWEP.Spawnable = false
SWEP.IsSuit = true
SWEP.UseHands = true
SWEP.Weight = -1
SWEP.ViewModel = "models/bmbs/c_hands.mdl"
SWEP.ViewModelFOV = 80
SWEP.WorldModel = ""
SWEP.DrawAmmo = false
SWEP.DrawCrosshair = false
SWEP.Primary.Ammo = "none"
SWEP.Secondary.Ammo = "none"

-- The helmet segment of the Blue Shift hands model's admire1 sequence.
local firstCycle = 238 / 428
local lastCycle = 1
local removalStart = 4
local removalDuration = 2

function SWEP:Initialize()
	self:SetHoldType("normal")
end

function SWEP:PrimaryAttack()
end

function SWEP:SecondaryAttack()
end

function SWEP:Reload()
end

function SWEP:Holster()
	return false
end

if SERVER then
	function SWEP:Think()
		local owner = self:GetOwner()
		if not IsValid(owner) or not owner:Alive() or owner.ixCampaignDowned or owner:GetCharacter() ~= self.ixEquipCharacter then
			self:Remove()
			return
		end
		if owner:GetActiveWeapon() ~= self then return end

		local now = CurTime()
		if self.ixHelmetEquipFinish then
			if now >= self.ixHelmetEquipFinish then self:Remove() end
			return
		end

		local viewModel = owner:GetViewModel()
		if not IsValid(viewModel) then
			self:Remove()
			return
		end

		viewModel:SetWeaponModel(self.ViewModel, self)
		local sequence, duration = viewModel:LookupSequence("admire1")
		if sequence < 0 or duration <= 0 then
			self:Remove()
			return
		end

		local removing = self:GetNWBool("ixHelmetUnequipping")
		local sceneDuration = removing and removalDuration or duration * (lastCycle - firstCycle)
		viewModel:SendViewModelMatchingSequence(sequence)
		self:SetNWFloat("ixHelmetEquipDuration", duration)
		self:SetNWFloat("ixHelmetEquipStart", now)
		self.ixHelmetEquipFinish = now + sceneDuration
		self.ixEquipProgress = Schema:SetEquipmentProgress(owner, self.ixEquipItem, not removing, now, self.ixHelmetEquipFinish)
	end

	function SWEP:OnDrop()
		self:Remove()
	end

	function SWEP:OnRemove()
		local owner, character, previous = self.ixEquipOwner, self.ixEquipCharacter, self.BMBSPreviousWeapon
		if not IsValid(owner) then return end
		Schema:ClearEquipmentProgress(owner, self.ixEquipProgress)
		if self.BMBSInterrupted then return end

		timer.Simple(0, function()
			if not IsValid(owner) or not owner:Alive() or owner.ixCampaignDowned or owner.ixReviveWeaponState
				or owner:GetCharacter() ~= character then return end
			local active = owner:GetActiveWeapon()
			if IsValid(active) and active.IsSuit then return end
			if IsValid(previous) and previous:GetOwner() == owner then
				owner:SelectWeapon(previous:GetClass())
			elseif owner:HasWeapon("ix_hands") then
				owner:SelectWeapon("ix_hands")
			end
		end)
	end

	return
end

local helmetPosition = Vector(0, 0, -3)
local helmetAngles = Angle(0, 270, 0)

function SWEP:PreDrawViewModel(viewModel, _, owner, flags)
	local start = self:GetNWFloat("ixHelmetEquipStart", 0)
	local duration = self:GetNWFloat("ixHelmetEquipDuration", 0)
	if start <= 0 or duration <= 0 then return true end

	local elapsed = math.max(0, CurTime() - start)
	local cycle
	if self:GetNWBool("ixHelmetUnequipping") then
		local from = math.min(lastCycle, firstCycle + removalStart / duration)
		cycle = math.max(firstCycle, from - elapsed / duration)
	else
		cycle = math.min(lastCycle, firstCycle + elapsed / duration)
	end
	viewModel:SetCycle(cycle)
	viewModel:InvalidateBoneCache()
	viewModel:SetupBones()

	local path = self:GetNWString("ixHelmetEquipModel", "")
	if not IsValid(self.ixHelmetModel) and path ~= "" and file.Exists(path, "GAME") then
		self.ixHelmetModel = ClientsideModel(path, RENDERGROUP_VIEWMODEL)
		if IsValid(self.ixHelmetModel) then
			self.ixHelmetModel:SetNoDraw(true)
			self.ixHelmetModel:SetModelScale(1, 0)
		end
	end

	local bone = viewModel:LookupBone("Helmet_New")
	local transform = bone and viewModel:GetBoneMatrix(bone)
	local model = self.ixHelmetModel
	if transform and IsValid(model) then
		local position, angles = LocalToWorld(helmetPosition, helmetAngles, transform:GetTranslation(), transform:GetAngles())
		model:SetRenderOrigin(position)
		model:SetRenderAngles(angles)
		model:SetupBones()
		model:DrawModel(flags)
	end

	-- Draw the player's hands with the animated bones while hiding the viewmodel's stock gear.
	hook.Run("PostDrawViewModel", viewModel, owner, self, flags)
	return true
end

function SWEP:OnRemove()
	if IsValid(self.ixHelmetModel) then self.ixHelmetModel:Remove() end
end
