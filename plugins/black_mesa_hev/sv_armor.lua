local vestResistance = {
	[HITGROUP_GENERIC] = "torsoResistance",
	[HITGROUP_GEAR] = "torsoResistance",
	[HITGROUP_CHEST] = "torsoResistance",
	[HITGROUP_STOMACH] = "torsoResistance",
	[HITGROUP_LEFTARM] = "armResistance",
	[HITGROUP_RIGHTARM] = "armResistance",
	[HITGROUP_LEFTLEG] = "legResistance",
	[HITGROUP_RIGHTLEG] = "legResistance"
}
local bulletTypes = bit.bor(DMG_BULLET, DMG_BUCKSHOT, DMG_SNIPER)
local meleeTypes = bit.bor(DMG_CLUB, DMG_SLASH)
local plateBypassTypes = bit.bor(DMG_FALL, DMG_DROWN, DMG_POISON, DMG_RADIATION)
local gasMaskResistance = 0.25

local function GetDirectHitGroup(client, damage, bullet)
	local position = damage:GetDamagePosition()
	local attacker = damage:GetAttacker()
	if (not IsValid(attacker) or attacker:IsWorld() or attacker == client) then return HITGROUP_GENERIC end

	-- Direct damage can leave LastHitGroup set to an older shot.
	local start = attacker:EyePos()
	local finish
	if (position == vector_origin) then
		local aim = attacker:IsPlayer() and attacker:GetAimVector() or attacker:GetForward()
		finish = start + aim * (bullet and 8192 or 100)
	else
		local force = damage:GetDamageForce()
		local direction = bullet and force ~= vector_origin and force:GetNormalized() or (position - start):GetNormalized()
		if (bullet) then start = position - direction * 32 end
		finish = position + direction * 8
	end
	local trace = util.TraceLine({
		start = start,
		endpos = finish,
		mask = MASK_SHOT,
		filter = function(entity) return entity == client end
	})
	if (trace.Entity == client and trace.HitGroup ~= HITGROUP_GENERIC) then return trace.HitGroup end

	if (position ~= vector_origin) then
		local eyes = client:EyePos()
		if (position:DistToSqr(eyes) <= 100) then return HITGROUP_HEAD end
	end
	return HITGROUP_GENERIC
end

local function GetActiveArmor(client, slot)
	local armor = client.ixBMArmor and client.ixBMArmor[slot]
	if (IsValid(armor) and armor:GetNWInt("BMBS_ArmorStage", 0) > 0) then return armor.ixBMArmorItem, armor end
end

local function PlayArmorImpact(armor, damage)
	local now = CurTime()
	if (armor.ixBMArmorImpactAt == now) then return end
	armor.ixBMArmorImpactAt = now
	armor:EmitSound("Metal_Barrel.BulletImpact")

	local position = damage:GetDamagePosition()
	if (position == vector_origin) then return end

	local effect = EffectData()
	effect:SetOrigin(position)
	local force = damage:GetDamageForce()
	effect:SetNormal(force == vector_origin and Vector(0, 0, 1) or -force:GetNormalized())
	util.Effect("MetalSpark", effect, true, true)
end

local function DamageArmor(plugin, client, item, amount)
	if (amount <= 0) then return end
	local remaining = math.max(0, item:GetArmorDurability() - amount)
	item:SetData("durability", remaining)
	if (remaining > 0) then return end

	if (item.bodygroupHeadResistance) then
		item:RemoveOutfit(client)
	else
		plugin:RemoveArmor(client, item)
	end
	item:Remove()
	client:Notify(item:GetName() .. " broke.")
end

local function ApplyArmorResistance(plugin, client, damage, hitGroup, bullet, bodygroupHelmet, gasMask, visorProtects)
	local raw = damage:GetDamage()
	if (raw <= 0) then return end

	if (hitGroup == HITGROUP_HEAD) then
		local helmet, helmetEntity = GetActiveArmor(client, "headgear")
		local mask, maskEntity = GetActiveArmor(client, "face")
		local helmetResistance = 0
		if (helmet) then
			if (bullet or (not helmet.bulletOnly and not visorProtects)) then helmetResistance = helmet.headResistance end
		elseif (bodygroupHelmet) then
			helmet = bodygroupHelmet
			helmetResistance = helmet.bodygroupHeadResistance
		end
		local maskResistance = mask and (helmetResistance > 0 and mask.helmetStackResistance or mask.headResistance)
			or (gasMask and gasMaskResistance or 0)
		local impactArmor = (maskResistance > 0 and maskEntity) or (helmetResistance > 0 and helmetEntity)
		if (helmetResistance <= 0 and maskResistance <= 0) then return end

		local scale = (1 - helmetResistance) * (1 - maskResistance)
		damage:ScaleDamage(scale)
		if (impactArmor) then PlayArmorImpact(impactArmor, damage) end

		if (helmet and helmetResistance > 0) then DamageArmor(plugin, client, helmet, raw) end
		if (mask and maskResistance > 0) then
			DamageArmor(plugin, client, mask, raw)
		elseif (gasMask) then
			Schema:DamageGasMask(client, gasMask, raw)
		end
		return scale
	end

	local field = vestResistance[hitGroup]
	if (not field) then return end
	local vest, vestEntity = GetActiveArmor(client, "vest")
	local resistance = vest and vest[field]
	if (not resistance) then return end

	local scale = 1 - resistance
	damage:ScaleDamage(scale)
	PlayArmorImpact(vestEntity, damage)
	return scale, raw
end

local function ApplyVisorResistance(plugin, client, damage, helmet, helmetEntity)
	local absorbed = damage:GetDamage() * helmet.visorMeleeResistance
	if (absorbed <= 0) then return end
	damage:ScaleDamage(1 - helmet.visorMeleeResistance)
	PlayArmorImpact(helmetEntity, damage)

	-- Let the visor spend armor on the damage it intercepts. Material takes the remainder.
	local engineCharge = client:Armor()
	local engineSpent = math.min(engineCharge, math.ceil(absorbed))
	if (engineSpent > 0) then client:SetArmor(engineCharge - engineSpent) end
	local remaining = math.max(0, absorbed - engineSpent)
	local vest = GetActiveArmor(client, "vest")
	if (remaining > 0 and vest) then
		local charge = vest:GetArmorCharge()
		local spent = math.min(charge, remaining)
		if (spent > 0) then vest:SetData("charge", charge - spent) end
		remaining = remaining - spent
	end
	if (remaining > 0) then DamageArmor(plugin, client, helmet, remaining) end
end

local function CanArmorTakeDamage(client)
	return client:Alive() and not client:HasGodMode() and not client.ixCampaignDowned
		and (client.ixReviveProtectedUntil or 0) <= CurTime()
end

function PLUGIN:ScalePlayerDamage(client, hitGroup, damage)
	if (not CanArmorTakeDamage(client) or not damage:IsDamageType(bulletTypes)) then return end
	local bodygroupHelmet = Schema:GetBodygroupHelmet(client)
	local gasMask = Schema:GetWornBallisticGasMask(client)
	if (not client.ixBMArmor and not bodygroupHelmet and not gasMask and not client.ixBMArmorTrace) then return end

	-- Resolve each bullet trace before the base gamemode scales hitgroups or combines pellets.
	local now, attacker, inflictor = CurTime(), damage:GetAttacker(), damage:GetInflictor()
	local trace = client.ixBMArmorTrace
	if (not trace or trace.time ~= now or trace.attacker ~= attacker or trace.inflictor ~= inflictor) then
		trace = {time = now, attacker = attacker, inflictor = inflictor, rawDamage = 0, remainingDamage = 0, vestDamage = 0}
		client.ixBMArmorTrace = trace
	end
	trace.position = damage:GetDamagePosition()
	local raw = math.max(0, damage:GetDamage())
	local scale, coveredDamage = ApplyArmorResistance(self, client, damage, hitGroup, true, bodygroupHelmet, gasMask)
	trace.rawDamage = trace.rawDamage + raw
	trace.remainingDamage = trace.remainingDamage + raw * (scale or 1)
	trace.vestDamage = trace.vestDamage + (coveredDamage or 0)
end

function PLUGIN:BlackMesaApplyArmorResistance(client, damage)
	local bullet = damage:IsDamageType(bulletTypes)
	local trace = bullet and client.ixBMArmorTrace
	if (bullet) then client.ixBMArmorTrace = nil end
	if (not CanArmorTakeDamage(client) or damage:GetDamage() <= 0) then return end

	-- A combined bullet hit keeps the last pellet's impact position.
	if (trace and trace.time == CurTime() and trace.attacker == damage:GetAttacker()
		and trace.inflictor == damage:GetInflictor() and trace.position == damage:GetDamagePosition()) then
		if (trace.rawDamage > 0) then
			return trace.remainingDamage / trace.rawDamage, trace.vestDamage
		end
	elseif (bullet or damage:IsDamageType(meleeTypes)) then
		local bodygroupHelmet = Schema:GetBodygroupHelmet(client)
		local gasMask = bullet and Schema:GetWornBallisticGasMask(client)
		if (not client.ixBMArmor and not bodygroupHelmet and not gasMask) then return end
		local helmet, helmetEntity = GetActiveArmor(client, "headgear")
		local visorProtects = not bullet and helmet and helmet.visorMeleeResistance
			and Schema:HelmetReservesFaceSlot(helmet) and not helmetEntity:IsWornArmorHidden()
		local scale, coveredDamage = ApplyArmorResistance(self, client, damage,
			GetDirectHitGroup(client, damage, bullet), bullet, bodygroupHelmet, gasMask, visorProtects)
		if (visorProtects) then
			ApplyVisorResistance(self, client, damage, helmet, helmetEntity)
			scale = (scale or 1) * (1 - helmet.visorMeleeResistance)
		end
		return scale, coveredDamage
	end
end

function PLUGIN:BlackMesaApplyVestPlates(client, damage, incoming, resistanceScale, coveredDamage)
	if (not CanArmorTakeDamage(client)) then return end

	local vest = GetActiveArmor(client, "vest")
	local scale = resistanceScale or 1
	if (vest and incoming > 0 and not damage:IsDamageType(plateBypassTypes)) then
		-- Engine armor and vest plates share the same absorption limit.
		local absorbable = incoming * 0.8
		local engineAbsorbed = incoming - damage:GetDamage()
		local remaining = math.max(0, absorbable - engineAbsorbed)
		local charge = vest:GetArmorCharge()
		local spent = math.min(charge, remaining)
		if (spent > 0) then
			damage:SetDamage(damage:GetDamage() - spent)
			vest:SetData("charge", charge - spent)
			scale = scale * (1 - spent / incoming)
		end

		-- Hits that used the vest's passive resistance wear the material as armor runs out.
		if (coveredDamage and spent < remaining) then
			DamageArmor(self, client, vest, coveredDamage * (remaining - spent) / absorbable)
		end
	end

	if (scale < 1) then hook.Run("BlackMesaArmorScaledDamage", client, scale) end
end

function PLUGIN:GetVestForPlate(client)
	if (not IsValid(client) or not client:Alive()) then return end

	local vest = GetActiveArmor(client, "vest")
	if (vest and vest:GetArmorCharge() < vest.maxArmor) then return vest end
end

function PLUGIN:BlackMesaVestPlatePickup(client, plate)
	local character = client:Alive() and client:GetCharacter()
	local inventory = character and character:GetInventory()
	if (not inventory or plate.ixNextPickup and plate.ixNextPickup > CurTime()) then return true end

	plate.ixNextPickup = CurTime() + 1
	local success, reason = inventory:Add("vest_plate")
	if (success) then
		plate:Remove()
	else
		client:NotifyLocalized(reason or "noFit")
	end
	return true
end
