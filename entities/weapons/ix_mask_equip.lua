AddCSLuaFile()

SWEP.PrintName = "Mask Equipment"
SWEP.Spawnable = false
SWEP.UseHands = true
SWEP.IsSuit = true
SWEP.Weight = -1
SWEP.ViewModel = "models/bmbs/c_hands.mdl"
SWEP.ViewModelFOV = 80
SWEP.WorldModel = ""
SWEP.DrawAmmo = false
SWEP.DrawCrosshair = false
local equipLastFrame = 51
local unequipLastFrame = 31
local sealDelay = 39 / 30
SWEP.Primary.Ammo = "none"
SWEP.Secondary.Ammo = "none"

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

if (SERVER) then
	function SWEP:Think()
		local owner = self:GetOwner()
		if (not IsValid(owner) or not owner:Alive() or owner.ixCampaignDowned
			or owner:GetCharacter() ~= self.ixEquipCharacter) then self:Remove() return end
		if (owner:GetActiveWeapon() ~= self) then return end

		local item = self.ixEquipItem
		if (not item) then self:Remove() return end

		local removing = self:GetNWBool("ixMaskUnequipping", false)
		local duration = (removing and unequipLastFrame or equipLastFrame) / 30
		local now = CurTime()
		local start = self:GetNWFloat("ixMaskEquipStart", 0)
		if (start > 0) then
			local elapsed = now - start
			if (elapsed >= duration) then
				self:Remove()
			elseif (not removing and item.gasMaskFilter
				and not self.ixPlayedSeal and elapsed >= sealDelay) then
				self.ixPlayedSeal = true
				owner:EmitSound("bmbs/masks/on.wav", 60)
			end
			return
		end

		self:SetNWFloat("ixMaskEquipStart", now)
		self.ixEquipProgress = Schema:SetEquipmentProgress(owner, item, not removing, now, now + duration)
		owner:EmitSound(removing and "bmbs/masks/off.wav" or "bmbs/masks/draw.wav", 60)
	end

	function SWEP:OnDrop()
		self:Remove()
	end

	function SWEP:OnRemove()
		local owner, character, previous = self.ixEquipOwner, self.ixEquipCharacter, self.BMBSPreviousWeapon
		if (not IsValid(owner)) then return end
		Schema:ClearEquipmentProgress(owner, self.ixEquipProgress)
		if (self.BMBSInterrupted) then return end

		timer.Simple(0, function()
			if (not IsValid(owner) or not owner:Alive() or owner.ixCampaignDowned or owner.ixReviveWeaponState
				or owner:GetCharacter() ~= character) then return end
			local active = owner:GetActiveWeapon()
			if (IsValid(active) and active.IsSuit) then return end
			if (IsValid(previous) and previous:GetOwner() == owner) then
				owner:SelectWeapon(previous:GetClass())
			elseif (owner:HasWeapon("ix_hands")) then
				owner:SelectWeapon("ix_hands")
			end
		end)
	end

	return
end

local function PoseMatrix(track, first, nextFrame, fraction)
	local position = Vector(
		Lerp(fraction, track[first], track[nextFrame]),
		Lerp(fraction, track[first + 1], track[nextFrame + 1]),
		Lerp(fraction, track[first + 2], track[nextFrame + 2])
	)

	-- Interpolate on the same hemisphere so the quaternion follows the shorter rotation.
	local dot = track[first + 3] * track[nextFrame + 3] + track[first + 4] * track[nextFrame + 4]
		+ track[first + 5] * track[nextFrame + 5] + track[first + 6] * track[nextFrame + 6]
	local sign = dot < 0 and -1 or 1
	local x = Lerp(fraction, track[first + 3], sign * track[nextFrame + 3])
	local y = Lerp(fraction, track[first + 4], sign * track[nextFrame + 4])
	local z = Lerp(fraction, track[first + 5], sign * track[nextFrame + 5])
	local w = Lerp(fraction, track[first + 6], sign * track[nextFrame + 6])
	local scale = 2 / (x * x + y * y + z * z + w * w)

	return Matrix({
		{1 - scale * (y * y + z * z), scale * (x * y - w * z), scale * (x * z + w * y), position.x},
		{scale * (x * y + w * z), 1 - scale * (x * x + z * z), scale * (y * z - w * x), position.y},
		{scale * (x * z - w * y), scale * (y * z + w * x), 1 - scale * (x * x + y * y), position.z},
		{0, 0, 0, 1}
	})
end

function SWEP:PreDrawViewModel(viewModel, _, owner, flags)
	local start = self:GetNWFloat("ixMaskEquipStart", 0)
	local removing = self:GetNWBool("ixMaskUnequipping", false)
	local frames = removing and Schema.maskUnequipFrames or Schema.maskEquipFrames
	if (start <= 0 or not frames) then return true end

	local lastFrame = removing and unequipLastFrame or equipLastFrame
	local frame = math.Clamp((CurTime() - start) * 30, 0, lastFrame)
	local previous = math.floor(frame)
	local first, nextFrame = previous * 7 + 1, math.min(previous + 1, lastFrame) * 7 + 1
	local fraction = frame - previous
	local origin = Matrix()
	origin:SetAngles(viewModel:GetAngles())
	origin:SetTranslation(viewModel:GetPos())

	viewModel:SetupBones()
	for name, track in pairs(frames) do
		if (name ~= "mask") then
			local bone = viewModel:LookupBone(name)
			if (bone) then viewModel:SetBoneMatrix(bone, origin * PoseMatrix(track, first, nextFrame, fraction)) end
		end
	end

	local path = self:GetNWString("ixMaskEquipModel", "")
	if (not IsValid(self.ixMaskModel) and path ~= "" and file.Exists(path, "GAME")) then
		self.ixMaskModel = ClientsideModel(path, RENDERGROUP_VIEWMODEL)
		if (IsValid(self.ixMaskModel)) then self.ixMaskModel:SetNoDraw(true) end
	end

	local model = self.ixMaskModel
	if (IsValid(model)) then
		local pose = origin * PoseMatrix(frames.mask, first, nextFrame, fraction)
		local position, angles = pose:GetTranslation(), pose:GetAngles()
		local mins, maxs = model:GetRenderBounds()
		position = LocalToWorld(-(mins + maxs) * 0.5, angle_zero, position, angles)
		model:SetRenderOrigin(position)
		model:SetRenderAngles(angles)
		model:SetupBones()
		model:DrawModel(flags)
	end

	local hands = owner:GetHands()
	if (IsValid(hands)) then hands:InvalidateBoneCache() end
	hook.Run("PostDrawViewModel", viewModel, owner, self, flags)
	return true
end

function SWEP:OnRemove()
	if (IsValid(self.ixMaskModel)) then self.ixMaskModel:Remove() end
end
