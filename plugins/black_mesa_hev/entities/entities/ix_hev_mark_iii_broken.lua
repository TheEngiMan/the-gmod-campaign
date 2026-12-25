ENT.Base = "item_hev_mark_iii"
ENT.PrintName = "H.E.V. Mark III"
ENT.Spawnable = false
ENT.SuitType = "III"
ENT.OverchargeDuration = 3
ENT.OverchargePeak = 200

if (CLIENT) then return end

ENT.HEVStartString = "bmbs/hev_vox_m3_z/"
ENT.NoAfterburn = false
ENT.ixHEVHandsModel = "models/jofoyo/weapons/c_arms_mark3.mdl"
ENT.ixHEVHandsSkin = 2

local bootErrors = {
	"ERR 02: ARMOR CALIBRATION FAILED",
	"ERR 05: MEDICAL SYSTEM OFFLINE",
	"ERR 08: POWER REGULATOR UNSTABLE",
	"ERR 11: VITAL SENSOR DESYNC",
	"ERR 14: VISOR SIGNAL LOST",
	"ERR 19: FIRMWARE CHECKSUM MISMATCH"
}

local armorVoiceNumber = 8
local blastRadius, blastDamage = 225, 100

local function BrokenVoice(suit, prefix, number)
	return suit.HEVStartString .. string.format("hzv%s%02d.wav", prefix, number)
end

local function RandomAlert(suit)
	local number = math.random(1, 9)
	if (number >= armorVoiceNumber) then number = number + 1 end
	return BrokenVoice(suit, "", number)
end

function ENT:Init()
	self:SetSkin(2)
	self.ScaleDamageTable = table.Copy(self.ScaleDamageTable)
	for _, protection in pairs(self.ScaleDamageTable) do protection.scale = 0.7 end
end

function ENT:ApplySuitPlayerModel(client, model)
	client:SetModel(model)
	-- Corpse model bodygroups: broken helmet, male corpse or female compost, open backplate.
	client:SetBodygroup(1, 2)
	client:SetBodygroup(2, self.ixHEVFemale and 2 or 1)
	client:SetBodygroup(3, 1)
end

function ENT:AttachHelixSuit(client, model, charge, restoring)
	self.ixHEVFemale = client:IsFemaleDesc()
	self:SetNWBool("ixHEVBrokenMarkIII", true)
	self.BaseClass.AttachHelixSuit(self, client, model, charge, true)

	self.ixHEVNextChatter = CurTime() + math.Rand(25, 35)
	if (restoring) then return end

	self:PlayBrokenVoice(self.HEVStartString .. "hzv_brokenintro.wav")
	if (GetConVar("lima_bmbs_bootup"):GetBool()) then self:StartHelixBootup(client) end
end

function ENT:ShowBrokenBootup(client, weapon, duration)
	local function DuringBoot(fraction, callback)
		timer.Simple(duration * fraction, function()
			if (IsValid(self) and IsValid(client) and IsValid(weapon) and client:Alive()
				and client.ixHEVSuit == self and client:GetActiveWeapon() == weapon) then
				callback()
			end
		end)
	end

	local function Caption(text, font, y, lifetime)
		self:AddHUDText(client, "HEV_III_BROKEN_CAPTION", text, font, 0.65,
			CurTime() + lifetime, Color(255, 255, 100), 0.5, y)
	end

	Caption("#hev_hud_hev_iii", "BM_HEV_FONT", 0.15, duration * 0.32)
	Caption("#hev_hud_hev_iii_os", "BM_HEV_FONT_Small", 0.2, duration * 0.32)
	DuringBoot(0.32, function()
		Caption("#hev_hud_hev_iii_startupHasdots", "BM_HEV_FONT", 0.18, duration * 0.46)
	end)
	DuringBoot(0.78, function()
		Caption("#hev_hud_hev_iii_startup_end", "BM_HEV_FONT", 0.15, duration * 0.22 + 2)
		Caption("#hev_hud_hev_iii_startup_end_b", "BM_HEV_FONT_Small", 0.2, duration * 0.22 + 2)
	end)

	local errors = table.Copy(bootErrors)
	for _, fraction in ipairs({0.12, 0.42, 0.72}) do
		local message = table.remove(errors, math.random(#errors))
		DuringBoot(fraction, function()
			self:AddHUDText(client, "HEV_III_BROKEN_ERROR", message, "BM_HEV_FONT_Small", 0.9,
				CurTime() + math.min(duration * 0.24, 3), Color(255, 55, 55), 0.5, 0.26)
		end)
	end
end

function ENT:StopBrokenVoice()
	local client = self:GetOwner()
	if (self.ixHEVBrokenVoice and IsValid(client)) then client:StopSound(self.ixHEVBrokenVoice) end
	self.ixHEVBrokenVoice = nil
end

function ENT:OnRemove()
	self:StopBrokenVoice()
end

function ENT:PlayBrokenVoice(path)
	local client = self:GetOwner()
	if (not IsValid(client) or not path or not string.StartsWith(path, self.HEVStartString)) then return end

	self:StopBrokenVoice()
	self.ixHEVBrokenVoice = path
	client:EmitSound(path, 75, 100, 1, CHAN_VOICE2)
	self.NextHEVVoice1 = CurTime() + SoundDuration(path)
end

function ENT:DoHEVVoice(_speaker, _delay, lines)
	local path = #lines == 1 and lines[1].path
	if (path and string.StartsWith(path, self.HEVStartString)) then
		self:PlayBrokenVoice(path)
	elseif (#lines > 0) then
		self:RequestBrokenAlert()
	end
end

-- Multiple warnings from one hit should produce a single damaged line.
function ENT:RequestBrokenAlert(number)
	if (self.ixHEVOverchargeStart or self.ixHEVDetonating) then return end
	if (not number) then
		self.pendingBrokenAlert = true
		return
	end

	local path = BrokenVoice(self, "", number)
	for _, entry in ipairs(self.HEVVoiceQueue or {}) do
		if (entry.sounds[1].path == path) then return end
	end
	self:QueueHEVVoice({{path = path}})
end

function ENT:DoHEVDamageCheck(damage)
	if (self.SendHEVDamageIcon) then self:SendHEVDamageIcon(damage) end
	local amount = damage:GetDamage()
	if (amount <= 0) then return end
	local fracture = amount > 9 and damage:IsDamageType(bit.bor(DMG_CLUB, DMG_FALL))
	if (damage:IsDamageType(DMG_POISON)) then
		local now = CurTime()
		if (now >= (self.NextBrokenToxinAlert or 0)) then
			self.NextBrokenToxinAlert = now + 30
			self:RequestBrokenAlert(11)
		end
	elseif (fracture and amount >= 15) then
		self:RequestBrokenAlert(9)
	elseif (fracture or damage:IsDamageType(bit.bor(DMG_SLASH, DMG_NERVEGAS, DMG_RADIATION))
		or (amount > 3 and damage:IsDamageType(DMG_ACID))) then
		self:RequestBrokenAlert()
	end
end

local function IsAmmoDepleted(client, weapon)
	if (not IsValid(weapon) or weapon.NoAmmo or weapon:Clip1() ~= 0 or weapon:GetMaxClip1() <= 0) then return false end
	local ammoType = weapon:GetPrimaryAmmoType()
	if (ammoType < 0 or client:GetAmmoCount(ammoType) > 0) then return false end
	return not (weapon.IsSandSwep and weapon.GetSpareRounds and weapon:GetSpareRounds() > 0)
end

function ENT:CheckBrokenAlerts(client, armor, now)
	local weapon = client:GetActiveWeapon()
	local depleted = IsAmmoDepleted(client, weapon)
	if (depleted and self.emptyWeapon ~= weapon) then self:RequestBrokenAlert() end
	self.emptyWeapon = depleted and weapon or nil

	local health = client:Health() / math.max(client:GetMaxHealth(), 1)
	local previous = self.previousHealthFraction or 1
	if ((health < 0.5 and previous >= 0.5) or (health < 0.2 and previous >= 0.2)
		or (health < 0.06 and previous >= 0.06)) then
		self:RequestBrokenAlert()
	end
	self.previousHealthFraction = health

	if (armor ~= self.PowerLevel) then
		self.PowerAnnouncementAt = armor > self.PowerLevel and now + 0.6 or nil
		self.PowerLevel = armor
	end
end

function ENT:StartOvercharge(power, now)
	if (self.ixHEVOverchargeStart) then return end

	self.ixHEVOverchargeStart = now
	self.PowerAnnouncementAt = nil
	self.pendingBrokenAlert = nil
	self:SetNWFloat("ixHEVOverchargeStartedAt", now)
	self:SetNWInt("ixHEVOverchargePower", math.min(power, self.OverchargePeak - 1))
	self:SetNWBool("ixHEVOvercharging", true)
	self:PlayBrokenVoice(BrokenVoice(self, "_overcharge", math.random(1, 7)))
end

function ENT:Detonate(client, now)
	self.ixHEVOverchargeStart = nil
	self:SetNWBool("ixHEVOvercharging", false)
	self:StopBrokenVoice()
	local path = self.HEVStartString .. "hzv_overcharge_explode.wav"
	self.NextHEVVoice1 = now + SoundDuration(path)

	local origin = client:WorldSpaceCenter()
	local effect = EffectData()
	effect:SetOrigin(origin)
	util.Effect("Explosion", effect, true, true)
	sound.Play(path, origin)

	-- The failing suit can't absorb the damage from its own power supply.
	self.ixHEVDetonating = true
	client:SetArmor(0)
	util.BlastDamage(self, client, origin, blastRadius, blastDamage)
	if (not IsValid(self) or not IsValid(client) or not client:Alive() or client.ixHEVSuit ~= self) then return end

	local damage = DamageInfo()
	damage:SetDamage(300)
	damage:SetDamageType(DMG_DIRECT)
	damage:SetDamagePosition(origin)
	damage:SetAttacker(client)
	damage:SetInflictor(self)
	client:TakeDamageInfo(damage)

	if (IsValid(self) and client.ixHEVSuit == self and client:Alive()) then
		self.ixHEVDetonating = nil
		self.PowerLevel = client:Armor()
		self:QueueHEVVoice({{path = RandomAlert(self)}}, nil, {
			afterWarnings = true,
			canPlay = function() return not self.ixHEVOverchargeStart end
		})
	end
end

function ENT:DoHEVThink()
	local client = self:GetOwner()
	if (not IsValid(client) or not client:Alive() or client.ixHEVSuit ~= self) then return end

	local now, armor = CurTime(), client:Armor()
	local maxArmor = client:GetMaxArmor()
	if (armor > maxArmor) then
		client:SetArmor(maxArmor)
		self:StartOvercharge(armor, now)
	end
	if (self.ixHEVOverchargeStart) then
		if (now >= self.ixHEVOverchargeStart + self.OverchargeDuration) then self:Detonate(client, now) end
		return
	end

	self:CheckBrokenAlerts(client, armor, now)
	self:PlayQueuedHEVVoice()
	if (client.ixCampaignDowned) then
		self.pendingBrokenAlert = nil
		self.PowerAnnouncementAt = nil
		return
	end
	if (now < self.NextHEVVoice1) then return end
	if (self.PowerAnnouncementAt and now >= self.PowerAnnouncementAt) then
		self.PowerAnnouncementAt = nil
		self:PlayBrokenVoice(BrokenVoice(self, "", armorVoiceNumber))
	elseif (self.pendingBrokenAlert) then
		self.pendingBrokenAlert = nil
		self:PlayBrokenVoice(RandomAlert(self))
	elseif (now >= self.ixHEVNextChatter) then
		self:PlayBrokenVoice(RandomAlert(self))
		self.ixHEVNextChatter = now + math.Rand(25, 35)
	end
end
