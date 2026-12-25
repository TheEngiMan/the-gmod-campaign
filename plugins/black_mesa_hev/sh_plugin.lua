PLUGIN.name = "HEV Suits and Armor"
PLUGIN.description = "HEV suits from black mesa suits and armor sets"
PLUGIN.author = "Engi Man"

ix.util.Include("sv_armor.lua")

function PLUGIN:GetEquippedSuit(items)
	for _, item in pairs(items) do
		if (item.hevSlots and item:GetData("equip", false)) then return item end
	end
end

function PLUGIN:GetInstalledItems(items, suit)
	local installed = {}
	for _, item in pairs(items) do
		local slot = item:GetData("hevSlot")
		if (slot and suit.hevSlots[slot] == item.uniqueID and item.gridX == 0 and item:GetData("equip", false)) then
			installed[slot] = item
		end
	end
	return installed
end

function PLUGIN:GetSelfReviveDose(client)
	local character = IsValid(client) and client:GetCharacter()
	local inventory = character and character:GetInventory()
	if (not inventory) then return end

	local items = inventory:GetItems(true)
	local suit = self:GetEquippedSuit(items)
	if (not suit or suit.brokenMarkIII) then return end
	if (SERVER and (not IsValid(client.ixHEVSuit) or client.ixHEVSuit.ixHEVItem ~= suit)) then return end

	local installed = self:GetInstalledItems(items, suit)
	for slot, uniqueID in ipairs(suit.hevSlots) do
		local dose = installed[slot]
		if (uniqueID == "stim" and dose and not dose:GetData("medicalDoseSpent")) then
			return dose, inventory
		end
	end
end

function PLUGIN:GetMountSlot(item, requestedSlot)
	local client = item.player
	local character = IsValid(client) and client:Alive() and client:GetCharacter()
	local inventory = character and character:GetInventory()
	if (not inventory or item.invID ~= inventory:GetID() or IsValid(item.entity) or not item.gridX or item.gridX < 1
		or item:GetData("equip", false) or item:GetData("medicalDoseSpent")) then return end

	local items = inventory:GetItems(true)
	if (items[item.id] ~= item) then return end
	local suit = self:GetEquippedSuit(items)
	if (not suit) then return end

	local installed = self:GetInstalledItems(items, suit)
	for slot, uniqueID in ipairs(suit.hevSlots) do
		if (uniqueID == item.uniqueID and not installed[slot] and (requestedSlot == nil or requestedSlot == slot)) then
			return slot, suit
		end
	end
end

function PLUGIN:CanPlayerEquipItem(client, item)
	local slot = Schema:GetEquipmentSlot(item)
	if (slot ~= "headgear" and slot ~= "face") then return end

	local character = client:GetCharacter()
	local inventory = character and character:GetInventory()
	if (not inventory) then return false end
	local items = inventory:GetItems(true)
	if (self:GetEquippedSuit(items)) then return false end
	if (slot == "face") then
		for _, worn in pairs(items) do
			if (worn:GetData("equip", false) and Schema:HelmetReservesFaceSlot(worn)) then return false end
		end
	end
end

local suits = {"III", "IV"}
local brokenSuitModel = "models/jofoyo/hev_mark3_corpse_pm.mdl"
local brokenVoicePath = "bmbs/hev_vox_m3_z/"
ix.anim.SetModelClass(brokenSuitModel, "player")

function PLUGIN:PlayerModelChanged(_, model)
	if (not isstring(model)) then return end

	local lowerModel = string.lower(model)
	for _, mark in ipairs(suits) do
		local setting = GetConVar("lima_bm_playermodel_" .. mark)
		if (setting and lowerModel == string.lower(string.Trim(setting:GetString()))) then
			ix.anim.SetModelClass(model, "player")
			return
		end
	end
end

function PLUGIN:GetPlayerVoiceModel(client)
	local suit = client:GetNW2Entity("BMBS_GUARD_VEST")
	if (not IsValid(suit) or not suit:GetNWBool("BM_HEV_Helix")) then return end

	local character = client:GetCharacter()
	local appearance = suit.ixHEVAppearance
	if (appearance and appearance.character == character) then return appearance.model end
	return character and character:GetModel()
end

local function IsStockHEVVoice(path)
	local folder = string.lower(path or ""):gsub("\\", "/"):match("(hev_vox[^/]*/)")
	return folder and folder ~= "hev_vox_m3_z/"
end

function PLUGIN:EntityEmitSound(data)
	local emitter = data.Entity
	if (not IsValid(emitter) or not (IsStockHEVVoice(data.SoundName) or IsStockHEVVoice(data.OriginalSoundName))) then return end
	if (emitter:GetNWBool("ixHEVBrokenMarkIII")) then return false end

	local wearer = emitter:IsPlayer() and emitter or emitter:GetOwner()
	if (not IsValid(wearer) or not wearer:IsPlayer()) then return end
	local suit = wearer:GetNW2Entity("BMBS_GUARD_VEST")
	if (IsValid(suit) and suit:GetNWBool("ixHEVBrokenMarkIII")) then return false end
end

if (CLIENT) then
	function PLUGIN:BlackMesaSuitHUDArmor(client)
		local vest = client:GetNW2Entity("BMBS_GUARD_VEST")
		if (not IsValid(vest) or vest:GetNWInt("BMBS_ArmorStage", 0) <= 0) then return end

		local item = ix.item.instances[vest:GetNWInt("ixBMArmorItemID", 0)]
		if (item and item.maxArmor) then return math.ceil(item:GetArmorCharge()) end
	end

	local function GetBrokenSuit(client)
		local suit = client:GetNW2Entity("BMBS_GUARD_VEST")
		if (IsValid(suit) and suit:GetNWBool("ixHEVBrokenMarkIII")) then return suit end
	end

	local glitchCharacters = {"?", "#", "0", "_"}
	local digitSymbols = {"?", "_", "-"}
	local vitalOffsets = {-15, -9, -4, 5, 10, 15}
	local criticalHUDFrames = {
		{text = "?_?", offset = 15, alpha = 0.85, x = 16, y = -7},
		{offset = -11, alpha = 0.45, x = -10, y = 5},
		{text = "_?_", offset = 7, alpha = 0.7, x = 5, y = -10},
		{blackout = true, offset = -15, alpha = 0.05, x = 0, y = 0},
		{text = "--?", offset = 12, alpha = 0.35, x = -14, y = -4},
		{offset = -6, alpha = 0.65, x = 7, y = 8}
	}
	local ammoFields = {clip = true, reserve = true, secondary = true}
	local readoutElements = {HudHealth = true, HudAmmo = true, HudAmmoSecondary = true}
	local damageIcons = {"burn", "drown", "fall", "paralyze", "poison", "radiation", "shock"}
	local damageIconJumps = {1, -0.45, 0, 0.35}
	local movingElements = {
		HudHealth = true, HudSuit = true, HudSuitPower = true,
		HudAmmo = true, HudAmmoSecondary = true, HudFlashlight = true, HudWeaponSelection = true
	}

	local healthSuit, lastHealth, healthGainUntil
	function PLUGIN:Think()
		local client = LocalPlayer()
		local suit = IsValid(client) and client:Alive() and GetBrokenSuit(client)
		if (not suit) then
			healthSuit, lastHealth, healthGainUntil = nil, nil, nil
			return
		end

		local health = client:Health()
		if (suit ~= healthSuit) then
			healthSuit, healthGainUntil = suit, nil
		elseif (health > lastHealth) then
			local duration = math.Clamp(0.65 + (health - lastHealth) * 0.025, 0.65, 1.4)
			healthGainUntil = math.max(healthGainUntil or 0, CurTime() + duration)
		end
		lastHealth = health
	end

	local function GetHUDImpact(suit, isHealth)
		local untilTime = suit:GetNW2Float("ixHEVHUDImpactUntil", 0)
		if (isHealth and suit == healthSuit and healthGainUntil) then
			untilTime = math.max(untilTime, healthGainUntil)
		end
		return math.max(0, untilTime - CurTime())
	end

	local function GetOverchargeProgress(suit)
		if (not suit:GetNWBool("ixHEVOvercharging")) then return end
		local now = CurTime()
		local startedAt = suit:GetNWFloat("ixHEVOverchargeStartedAt", now)
		return math.Clamp((now - startedAt) / suit.OverchargeDuration, 0, 1), startedAt
	end

	local function GetCriticalHUDFrame(client, suit)
		local health = client:Health()
		local fraction = health / math.max(client:GetMaxHealth(), 1)
		local severity
		if (health > 0 and fraction <= 0.15) then
			severity = 0.4 + 0.6 * math.Clamp((0.15 - fraction) / 0.1, 0, 1)
		end

		local ticks = RealTime() * 8
		local overloadProgress = GetOverchargeProgress(suit)
		if (overloadProgress) then
			severity = Lerp(overloadProgress ^ 2, math.max(severity or 0, 0.45), 1.45)
			ticks = overloadProgress * suit.OverchargeDuration * (8 + 3 * overloadProgress)
		end
		if (not severity) then return end

		-- Replace the readable frames with more corruption near detonation.
		local index = math.floor(ticks) % (#criticalHUDFrames + 2) + 1
		if (overloadProgress) then
			if (index == #criticalHUDFrames + 1 and overloadProgress >= 0.55) then index = 1 end
			if (index == #criticalHUDFrames + 2 and overloadProgress >= 0.8) then index = 4 end
		end
		return severity, criticalHUDFrames[index]
	end

	local function GetCriticalHUDAlpha(severity, frame)
		return frame and math.max(0, 1 - (1 - frame.alpha) * severity) or 1
	end

	function PLUGIN:BlackMesaSuitHUDOverchargeGlow(client)
		local suit = GetBrokenSuit(client)
		if (not suit) then return end
		local progress, startedAt = GetOverchargeProgress(suit)
		if (not progress) then return end

		local now = RealTime()
		local pulse = suit.ixHEVOverchargeGlowPulse
		if (not pulse or pulse.startedAt ~= startedAt or now >= pulse.nextAt) then
			pulse = {startedAt = startedAt, nextAt = now + math.Rand(0.09, 0.24), intensity = math.Rand(0.05, 1)}
			suit.ixHEVOverchargeGlowPulse = pulse
		end
		return pulse.intensity * Lerp(progress, 0.8, 1.8)
	end

	local function OffsetHUDLayout(layout, name, x, y)
		local moved = setmetatable({}, {__index = layout})
		if (layout.xpos) then moved.xpos = math.max(0, layout.xpos + math.Round(x)) end
		if (layout.ypos) then moved.ypos = math.max(0, layout.ypos + math.Round(y)) end
		if (layout.xoffset or name == "HudWeaponSelection") then
			moved.xoffset = (layout.xoffset or 0) + math.Round(x)
		end
		if (layout.yoffset) then moved.yoffset = layout.yoffset + math.Round(y) end
		return moved
	end

	function PLUGIN:BlackMesaSuitHUDPosition(client, name, layout)
		local suit = GetBrokenSuit(client)
		if (not suit) then return end

		local severity, frame = GetCriticalHUDFrame(client, suit)
		if (severity) then
			if (frame) then return OffsetHUDLayout(layout, name, frame.x * severity, frame.y * severity) end
			return layout
		end
		if (not movingElements[name]) then return end

		local power = math.Clamp(client:Armor() / 200, 0, 1)
		local impact = readoutElements[name] and GetHUDImpact(suit, name == "HudHealth") or 0
		if (impact > 0) then power = power + impact end
		local now = RealTime()
		suit.ixHEVShifts = suit.ixHEVShifts or {}
		local shift = suit.ixHEVShifts[name]
		if (not shift or now >= shift.nextCheck) then
			local interval = impact > 0 and 0.13 or math.Rand(0.35, 0.65)
			shift = {nextCheck = now + interval}
			suit.ixHEVShifts[name] = shift
			if (math.Rand(0, 1) < 0.08 + 0.8 * power * power) then
				shift.started = now
				shift.x = math.Rand(-1, 1)
				shift.y = math.Rand(-1, 1)
			end
		end
		if (not shift.started) then return end

		local phase = (now - shift.started) / (0.12 + 0.2 * power)
		if (phase >= 1) then return end

		-- Jump, briefly overshoot on the way back, then settle at the original position.
		local distance = (2 + 15 * power) * (phase < 0.65 and 1 or -0.35)
		return OffsetHUDLayout(layout, name, shift.x * distance, shift.y * distance * 0.65)
	end

	function PLUGIN:BlackMesaSuitHUDFrameVisible(client)
		local suit = GetBrokenSuit(client)
		if (not suit) then return end
		local _, frame = GetCriticalHUDFrame(client, suit)
		if (frame and frame.blackout) then return false end
	end

	local function GetHUDGlitch(client, suit, field, minimumDelay, maximumDelay, duration)
		local now = RealTime()
		local power = math.Clamp(client:Armor() / 200, 0, 1)
		local delayScale = 0.85 - 0.62 * power
		minimumDelay = minimumDelay * delayScale
		maximumDelay = maximumDelay * delayScale
		suit.ixHEVHUDGlitches = suit.ixHEVHUDGlitches or {}
		local glitch = suit.ixHEVHUDGlitches[field]
		if (not glitch) then
			suit.ixHEVHUDGlitches[field] = {nextAt = now + math.Rand(minimumDelay, maximumDelay), endsAt = 0}
			return
		end

		glitch.nextAt = math.min(glitch.nextAt, math.max(now, glitch.endsAt) + maximumDelay)
		if (now >= glitch.nextAt) then
			glitch.endsAt = glitch.nextAt + duration
			glitch.nextAt = math.max(now, glitch.endsAt) + math.Rand(minimumDelay, maximumDelay)
			glitch.variant = math.random(1, 6)
		end

		if (now < glitch.endsAt) then return glitch.variant end
	end

	function PLUGIN:BlackMesaSuitHUDReadout(client, field, value)
		local suit = GetBrokenSuit(client)
		if (not suit) then return end

		local impact = GetHUDImpact(suit, field == "health")
		local frame = math.floor(RealTime() * 12)
		local severity, criticalFrame = GetCriticalHUDFrame(client, suit)
		if (ammoFields[field]) then
			if (not isnumber(value) or value < 0) then return end
			if (severity) then
				return criticalFrame and (value + criticalFrame.offset * 7) % 100 or value
			end
			if (impact > 0.15) then
				local offset = 11 + frame % 5 * 17
				return (value + offset) % 100
			end

			local variant = GetHUDGlitch(client, suit, field, 4, 8, 1.2)
			if (variant) then return (value + variant * 13) % 100 end
			return
		end

		if (isnumber(value)) then
			local isHealth = field == "health"
			if (not isHealth and field ~= "armor") then return end
			local overloadProgress = not isHealth and GetOverchargeProgress(suit)
			if (overloadProgress) then
				local power = suit:GetNWInt("ixHEVOverchargePower", 100)
				value = math.floor(Lerp(overloadProgress, power, suit.OverchargePeak))
			end
			if (severity) then
				if (not criticalFrame) then return value end
				if (isHealth and criticalFrame.text) then return criticalFrame.text end
				local offset = isHealth and criticalFrame.offset or -criticalFrame.offset
				return math.max(0, value + offset)
			end

			if (impact > 0.15) then
				if (isHealth and frame % 2 == 0) then
					local index = frame
					return (tostring(value):gsub("%d", function()
						index = index + 1
						return digitSymbols[index % #digitSymbols + 1]
					end))
				end
				local tick = math.floor(frame / 2)
				return math.max(0, value + vitalOffsets[tick % #vitalOffsets + 1])
			end

			local variant
			if (isHealth) then
				variant = GetHUDGlitch(client, suit, field, 1.1, 3.5, 0.38)
			else
				variant = GetHUDGlitch(client, suit, field, 2.5, 6, 0.2)
			end
			if (variant) then return math.max(0, value + vitalOffsets[variant]) end
			return
		end

		local tick = math.floor(RealTime() * 8)
		local index = tick
		return (value:gsub("%a", function(letter)
			index = index + 1
			if (index % 4 == 0) then return glitchCharacters[(tick + index) % #glitchCharacters + 1] end
			return letter
		end))
	end

	function PLUGIN:BlackMesaSuitReadoutAlpha(client, name)
		local suit = GetBrokenSuit(client)
		if (not suit) then return end

		local severity, frame = GetCriticalHUDFrame(client, suit)
		if (severity) then return GetCriticalHUDAlpha(severity, frame) end
		if (not readoutElements[name]) then return end

		local phase = math.floor(RealTime() * 12) % 4
		if (GetHUDImpact(suit, name == "HudHealth") > 0.15) then
			if (phase == 0) then return 0.05 end
			if (phase == 2) then return 0.28 end
		elseif (phase == 0 and GetHUDGlitch(client, suit, name, 3, 6, 0.4)) then
			return 0.38
		end
	end

	function PLUGIN:BlackMesaSuitHideWeaponSelectorFrame(client)
		local suit = GetBrokenSuit(client)
		if (not suit) then return end
		local severity, frame = GetCriticalHUDFrame(client, suit)
		if (severity) then return frame and frame.alpha <= 0.35 end
		if (GetHUDGlitch(client, suit, "weaponSelector", 0.65, 1.8, 0.09)) then return true end
	end

	function PLUGIN:BlackMesaSuitIconAlpha(client)
		local suit = GetBrokenSuit(client)
		if (not suit) then return end
		local severity, frame = GetCriticalHUDFrame(client, suit)
		if (severity) then return GetCriticalHUDAlpha(severity, frame) end
		if (GetHUDGlitch(client, suit, "icons", 3, 7, 0.16)) then return 0.55 end
	end

	function PLUGIN:BlackMesaSuitDamageIcon(client, entry)
		local suit = GetBrokenSuit(client)
		if (not suit or entry.ent ~= suit) then return end
		if (BlackMesaSuitsHUD and BlackMesaSuitsHUD.ShouldDraw and not BlackMesaSuitsHUD.ShouldDraw()) then
			return entry.icon, 0
		end

		local severity, frame = GetCriticalHUDFrame(client, suit)
		if (severity) then
			if (not frame) then return entry.icon, 1 end
			if (frame.blackout) then return entry.icon, 0 end
			local icon = frame.text and (entry.icon == "shock" and "burn" or "shock") or entry.icon
			return icon, GetCriticalHUDAlpha(severity, frame), frame.x * severity / 55, frame.y * severity / 55
		end

		local now = RealTime()
		local glitchDuration = 0.56
		local glitchStarted = entry.ixHEVDamageGlitchStarted
		if (not glitchStarted or entry.ixHEVLastIconExpiry ~= entry.time or (entry.icon == "bleeding" and now - glitchStarted >= 3)) then
			entry.ixHEVLastIconExpiry = entry.time
			-- Repeated damage can refresh the same warning every tick.
			if (not entry.ixHEVDamageGlitchStarted or now - entry.ixHEVDamageGlitchStarted >= glitchDuration) then
				local icon = damageIcons[math.random(1, #damageIcons - 1)]
				entry.ixHEVWrongIcon = icon == entry.icon and damageIcons[#damageIcons] or icon
				entry.ixHEVDamageGlitchStarted = now
				entry.ixHEVDamageJumpX = math.random(0, 1) == 0 and -0.12 or 0.12
				entry.ixHEVDamageJumpY = math.Rand(-0.09, 0.09)
			end
		end

		local elapsed = now - entry.ixHEVDamageGlitchStarted
		if (elapsed < glitchDuration) then
			local phase = math.floor(elapsed / 0.08) % 4
			local jump = damageIconJumps[phase + 1]
			local x = (entry.ixHEVDamageJumpX or 0) * jump
			local y = (entry.ixHEVDamageJumpY or 0) * jump
			if (phase == 0) then return entry.icon, 1, x, y end
			if (phase == 1) then return entry.ixHEVWrongIcon, 0.8, x, y end
			if (phase == 2) then return entry.icon, 0.07 end
			return entry.ixHEVWrongIcon, 0.45, x, y
		end
		return entry.icon, 1
	end
	return
end

function PLUGIN:EntityTakeDamage(entity, damage)
	local suit = entity.ixHEVSuit
	-- The wearer takes the suit's direct hit. The radial blast handles nearby targets.
	if (IsValid(suit) and suit.ixHEVDetonating and damage:GetInflictor() == suit
		and damage:IsDamageType(DMG_BLAST)) then return true end
end

function PLUGIN:PostEntityTakeDamage(client, damage, tookDamage)
	if (not tookDamage or not client:IsPlayer() or damage:GetDamage() <= 0) then return end

	local suit = client.ixHEVSuit
	if (not IsValid(suit) or not suit:GetNWBool("ixHEVBrokenMarkIII")) then return end

	local now = CurTime()
	local duration = math.Clamp(0.50 + damage:GetDamage() * 0.025, 0.55, 1.4)
	suit:SetNW2Float("ixHEVHUDImpactUntil", math.max(now + duration, suit:GetNW2Float("ixHEVHUDImpactUntil", 0)))
end

local suitItems = {
	item_hev_mark_iii = "hev_mark_iii",
	ix_hev_mark_iii_broken = "hev_mark_iii_broken",
	item_hev_mark_iv = "hev_mark_iv"
}

local armorItems = {
	item_guard_vest = "bm_light_vest",
	item_guard_vest_medium_light = "bm_light_medium_vest",
	item_guard_vest_medium = "bm_medium_armor",
	item_guard_vest_heavy = "bm_heavy_armor",
	item_guard_vest_superheavy = "bm_superheavy_armor",
	item_guard_helmet = "bm_light_helmet",
	item_guard_helmet_medium = "bm_medium_helmet",
	item_guard_helmet_heavy = "bm_heavy_helmet",
	item_guard_helmet_superheavy = "bm_superheavy_helmet",
	item_guard_helmet_riot_light = "bm_riot_helmet",
	item_guard_helmet_riot = "bm_heavy_riot_helmet",
	item_guard_helmet_ballistic = "bm_ballistic_helmet"
}

local armorSlots = {"vest", "headgear", "face"}
local vestEquipSound = "bmbs/vest_pickup.wav"
local armorUnequipSound = "bmbs/armorpickup1.wav"
local superheavyEquipSound = "keeper_ultima.wav"
local footstepSurfaces = {
	{"metalgrate", "metal_walkway"},
	{"metalwalkway", "metal_walkway"},
	{"metal", "metal_solid"},
	{"concrete", "concrete"},
	{"gravel", "gravel"},
	{"dirt", "dirt"},
	{"wood", "wood"}
}
local suitShutdownSound = "bm/hev_dead_shutdown01.wav"
local brokenShutdownSound = brokenVoicePath .. "hzv_die06.wav"
local brokenDeathVoiceCount = 14
local overchargeSound = brokenVoicePath .. "hzv_overcharge_explode.wav"

local function BrokenVoice(name, number)
	return brokenVoicePath .. string.format("hzv%s%02d.wav", name, number)
end

local flatlineSounds = {
	III = "bmbs/hev_vox_m3/flatline.wav",
	IV = "bm/hev_vox/flatline.wav"
}

for _, path in pairs(flatlineSounds) do
	if (file.Exists("sound/" .. path, "GAME")) then resource.AddFile("sound/" .. path) end
end

for _, path in ipairs({
	"sound/" .. vestEquipSound,
	"sound/" .. armorUnequipSound,
	"sound/bmbs/vest_equip.wav",
	"sound/bmbs/helmet_equip.wav",
	"sound/" .. superheavyEquipSound,
	"sound/" .. suitShutdownSound,
	"sound/" .. brokenVoicePath .. "hzv_brokenintro.wav",
	"sound/bmbs/hev_vox_m3/blood_loss.wav",
	"sound/bm/hev_vox/blood_loss.wav",
	"sound/bm/hev_vox/boop.wav",
	"sound/bmbs/hev_vox_m3/hiss.wav",
	"sound/bm/hev_vox/hiss.wav",
	"sound/bmbs/hev_vox_m3/wound_sterilized.wav",
	"sound/bm/hev_vox/wound_sterilized.wav"
}) do
	if (file.Exists(path, "GAME")) then resource.AddFile(path) end
end

for _, range in ipairs({{"_die", brokenDeathVoiceCount}, {"", 10}, {"_overcharge", 7}}) do
	for number = 1, range[2] do
		local path = "sound/" .. BrokenVoice(range[1], number)
		if (file.Exists(path, "GAME")) then resource.AddFile(path) end
	end
end
if (file.Exists("sound/" .. overchargeSound, "GAME")) then resource.AddFile("sound/" .. overchargeSound) end

for _, path in ipairs(file.Find("sound/armors/step_*.wav", "GAME")) do
	resource.AddFile("sound/armors/" .. path)
end

function PLUGIN:PlayerFootstep(client, _, _, soundName, volume)
	if (not Schema:IsWearingSuperheavyArmor(client)) then return end

	local surface = soundName:lower():gsub("_", "")
	local material = "dirt"
	for _, entry in ipairs(footstepSurfaces) do
		if (surface:find(entry[1], 1, true)) then
			material = entry[2]
			break
		end
	end

	client:EmitSound("armors/step_" .. material .. "_" .. math.random(1, 6) .. ".wav", 75, 100, math.min(volume * 1.5, 1))
	local recipients = RecipientFilter()
	recipients:AddPlayer(client)
	util.ScreenShake(client:WorldSpaceCenter(), 0.18, 10, 0.12, 96, false, recipients)
	return true
end

function PLUGIN:BlackMesaArmorPickup(client, armor)
	local uniqueID = armorItems[armor:GetClass()]
	if (not uniqueID) then return end
	if (armor.ixBMArmorPickingUp) then return true end

	local character = client:GetCharacter()
	local inventory = character and character:GetInventory()
	if (not inventory) then return true end

	armor.ixBMArmorPickingUp = true
	local data
	if (armor.ArmorSlot == "vest" and armor.PowerLevel ~= nil) then
		data = {charge = armor:GetArmorCharge()}
	end
	local success, reason = inventory:Add(uniqueID, 1, data)
	if (success) then
		armor:Remove()
	else
		armor.ixBMArmorPickingUp = nil
		armor.NextPick = CurTime() + 1
		client:NotifyLocalized(reason or "noFit")
	end

	return true
end

function PLUGIN:IsEquipmentAnimationPlaying(client)
	for _, weapon in ipairs(client:GetWeapons()) do
		if (weapon.IsSuit) then return true end
	end
end

function PLUGIN:PrePlayerDowned(client)
	local active = client:GetActiveWeapon()
	local previous = IsValid(active) and active.IsSuit and active.BMBSPreviousWeapon
	local interrupted = false

	for _, weapon in ipairs(client:GetWeapons()) do
		if (weapon.IsSuit) then
			local armor = weapon.MyVest
			if (IsValid(armor) and armor.ixBMArmorItem and armor:GetOwner() == client) then
				-- Keep equipment that already committed, including a helmet whose removal is interrupted.
				armor.BMBSHelmetRemoval = nil
				armor:SetWornArmorHidden(false)
				armor:RevealArmor()
			end

			weapon.BMBSInterrupted = true
			weapon:Remove()
			interrupted = true
		end
	end

	if (not interrupted) then return end
	-- Helix snapshots the active weapon immediately after this hook.
	if (IsValid(previous) and not previous.IsSuit and previous:GetOwner() == client) then
		client:SetActiveWeapon(previous)
	elseif (not IsValid(client:GetActiveWeapon())) then
		local fallback = client:GetWeapon("ix_hands")
		if (not IsValid(fallback)) then fallback = client:GetWeapons()[1] end
		if (IsValid(fallback)) then client:SetActiveWeapon(fallback) end
	end
end

function PLUGIN:CanInterruptEquipmentAnimation(client, item)
	local helmet = client.ixBMArmor and client.ixBMArmor.headgear
	local weapon = client:GetWeapon("weapon_guard_vest")
	if (IsValid(helmet) and helmet.ixBMArmorItem == item and IsValid(weapon) and weapon.MyVest == helmet
		and weapon.ReverseHelmetEquip and weapon:GetNWFloat("BMBS_EquipDuration", 0) > 0
		and not weapon:GetNWBool("BMBS_RemoveHelmet")) then
		return true
	end
end

function PLUGIN:BlackMesaEquipmentAnimationStarted(client, weapon, armor, removing, start, finish)
	local item = IsValid(armor) and (armor.ixBMArmorItem or armor.ixHEVItem)
	if (not item or not IsValid(client)) then return end

	local progress = Schema:SetEquipmentProgress(client, item, not removing, start, finish)
	weapon:CallOnRemove("ixEquipmentProgress", function()
		if (IsValid(client)) then Schema:ClearEquipmentProgress(client, progress) end
	end)

	if (not removing and armor.ShowBrokenBootup) then
		armor:ShowBrokenBootup(client, weapon, finish - start)
	end
end

function PLUGIN:StartEquipmentRemovalAnimation(client, item)
	local helmet = client.ixBMArmor and client.ixBMArmor.headgear
	if (IsValid(helmet) and helmet.ixBMArmorItem == item and helmet.StartHelmetRemoval) then
		return helmet:StartHelmetRemoval(client)
	end
end

local function GetSuitPlayerModel(suitType, item)
	local setting = suitType and GetConVar("lima_bm_playermodel_" .. suitType)
	local model = item.brokenMarkIII and brokenSuitModel or (setting and string.Trim(setting:GetString()) or "")
	if (model ~= "" and util.IsValidModel(model)) then return string.lower(model) end
	return nil, "HEV player model unavailable: " .. (model ~= "" and model or "no model configured")
end

function PLUGIN:GetEquipmentSwapBlockReason(_, item)
	local class = item.armorClass or item.hevClass
	if (not class) then return end
	if (not scripted_ents.GetStored(class)) then return "Black Mesa Suits is required to equip this item." end

	if (item.armorClass) then
		if (not scripted_ents.GetMember(class, "AttachArmor") or not scripted_ents.GetMember(class, "CanAttachArmor")
			or scripted_ents.GetMember(class, "ArmorSlot") ~= Schema:GetEquipmentSlot(item)) then
			return "The updated Black Mesa Suits addon is required."
		end
	else
		if (not scripted_ents.GetMember(class, "AttachHelixSuit") or not scripted_ents.GetMember(class, "RestoreHelixAppearance")) then
			return "The updated Black Mesa Suits addon is required."
		end
		local _, reason = GetSuitPlayerModel(scripted_ents.GetMember(class, "SuitType"), item)
		return reason
	end
end

local function ClearReservedSlots(client, item)
	local slots = Schema:GetAdditionalEquipmentSlots(item)
	local inventory = client:GetCharacter():GetInventory()
	for _, worn in pairs(inventory:GetItems(true)) do
		if (worn:GetData("equip", false) and slots[Schema:GetEquipmentSlot(worn)]) then
			if (worn.RemovePart) then
				worn:RemovePart(client)
			elseif (worn.RemoveOutfit) then
				worn:RemoveOutfit(client)
			else
				worn:SetData("equip", false)
			end
		end
	end
end

function PLUGIN:EquipArmor(client, item, restoring)
	local slot = Schema:GetEquipmentSlot(item)
	local equipment = client.ixBMArmor or {}
	local equipped = equipment[slot]
	if (IsValid(equipped)) then
		return equipped.ixBMArmorItem == item, "Remove the armor in that slot first."
	end

	if (not restoring and self:IsEquipmentAnimationPlaying(client)) then
		return false, "Finish equipping your current gear first."
	end
	if (item:GetArmorDurability() <= 0) then
		return false, "This armor is broken."
	end

	local armor = ents.Create(item.armorClass)
	if (not IsValid(armor)) then
		return false, "Black Mesa Suits is required to equip this item."
	end
	if (not armor.AttachArmor or armor.ArmorSlot ~= slot) then
		armor:Remove()
		return false, "The updated Black Mesa Suits addon is required."
	end
	if (not armor:CanAttachArmor(client)) then
		armor:Remove()
		return false, "Remove your current armor or HEV suit first."
	end

	if (restoring and item.occupiesOutfitSlot) then ClearReservedSlots(client, item) end
	armor.ixBMArmorItem = item
	if (item.maxArmor) then armor:SetNWInt("ixBMArmorItemID", item.id) end
	armor:SetPos(client:GetPos())
	armor:Spawn()
	if (item.hasVisor) then armor:SetNW2Bool("BMBS_VisorRaised", item:GetData("visorRaised", true)) end
	equipment[slot] = armor
	client.ixBMArmor = equipment
	local equippingVest = not restoring and slot == "vest"
	if (equippingVest) then client:EmitSound(vestEquipSound) end

	armor:AttachArmor(client, 0, restoring)
	armor:SetTransmitWithParent(true)
	armor:CallOnRemove("ixBlackMesaArmor", function(removed)
		if (not IsValid(client) or equipment[slot] ~= removed) then return end

		equipment[slot] = nil
		removed:ReleaseArmor(client)
		item:SetData("equip", false)
	end)

	if (equippingVest and item.armorClass == "item_guard_vest_superheavy") then
		armor.MyMusic = superheavyEquipSound
		armor:EmitSound(superheavyEquipSound)
	end
	return true
end

function PLUGIN:RemoveArmor(client, item, playSound)
	local equipment = client.ixBMArmor
	if (not equipment) then return end

	local slot = Schema:GetEquipmentSlot(item)
	local armor = equipment[slot]
	if (not IsValid(armor) or armor.ixBMArmorItem ~= item) then return end

	equipment[slot] = nil
	armor:ReleaseArmor(client)
	armor:Remove()

	if (playSound and (slot == "vest" or slot == "headgear")) then
		client:EmitSound(armorUnequipSound)
	end
end

function PLUGIN:RemoveArmorLoadout(client)
	for _, slot in ipairs(armorSlots) do
		local armor = client.ixBMArmor and client.ixBMArmor[slot]
		if (IsValid(armor)) then self:RemoveArmor(client, armor.ixBMArmorItem) end
	end
	client.ixBMArmor = nil
end

function PLUGIN:BlackMesaHEVPickup(client, suit)
	local uniqueID = suitItems[suit:GetClass()]
	if (not uniqueID) then return end
	if (not IsValid(client) or not client:IsPlayer() or not client:Alive() or suit.ixHEVPickingUp) then return true end

	local character = client:GetCharacter()
	local inventory = character and character:GetInventory()
	if (not inventory) then return true end

	suit.ixHEVPickingUp = true
	local success, reason = inventory:Add(uniqueID, 1, {charge = math.max(suit.PowerLevel or 0, 0)})

	if (success) then
		suit:Remove()
	else
		suit.ixHEVPickingUp = nil
		suit.NextPick = CurTime() + 1
		client:NotifyLocalized(reason or "noFit")
	end

	return true
end

function PLUGIN:BlackMesaLongJumpPickup(client, module)
	if (not IsValid(client) or not client:IsPlayer() or not client:Alive() or module.ixHEVPickingUp) then return true end
	local character = client:GetCharacter()
	local inventory = character and character:GetInventory()
	if (not inventory) then return true end

	module.ixHEVPickingUp = true
	local success, reason = inventory:Add("long_jump_module")
	if (success) then
		module:Remove()
	else
		module.ixHEVPickingUp = nil
		module.NextPick = CurTime() + 1
		client:NotifyLocalized(reason or "noFit")
	end
	return true
end

function PLUGIN:InstallLongJumpModule(client, item)
	if (IsValid(client:GetNW2Entity("BM_LONG_JUMP_MODULE"))) then
		return false, "Remove your current Long Jump Module first."
	end

	local module = ents.Create("item_long_jump_module")
	if (not IsValid(module)) then return false, "The Black Mesa Long Jump Module is unavailable." end
	if (not module.DoPickUp) then
		module:Remove()
		return false, "The Black Mesa Long Jump Module is unavailable."
	end

	module.ixHEVItem = item
	module:SetPos(client:GetPos())
	module:Spawn()
	client:SetNW2Entity("BM_LONG_JUMP_MODULE", module)
	module:DoPickUp(client)
	-- Older Black Mesa Suits builds queue a black fade when the module attaches.
	client:ScreenFade(bit.bor(SCREENFADE.IN, SCREENFADE.PURGE), Color(0, 0, 0, 0), 0, 0)
	return true
end

function PLUGIN:RemoveLongJumpModule(client, item)
	local module = client:GetNW2Entity("BM_LONG_JUMP_MODULE")
	if (IsValid(module) and module.ixHEVItem and (not item or module.ixHEVItem == item)) then
		client:SetNW2Entity("BM_LONG_JUMP_MODULE", NULL)
		module:Remove()
	end
end

function PLUGIN:MountItem(item, requestedSlot)
	local slot, suit = self:GetMountSlot(item, requestedSlot)
	if (not slot) then return end

	local client = item.player
	if (not IsValid(client.ixHEVSuit) or client.ixHEVSuit.ixHEVItem ~= suit) then return end

	if (item.uniqueID ~= "stim") then
		local success, reason = self:InstallLongJumpModule(client, item)
		if (not success) then
			client:Notify(reason)
			return
		end
	end

	item.data.hevSlot = slot
	item:SetData("equip", true)
end

local depletedVoicePaths = {
	III = brokenVoicePath,
	IV = "bm/hev_vox_m4_z/"
}

for _, path in pairs(depletedVoicePaths) do
	for number = 11, 14 do
		local filePath = "sound/" .. path .. "hzv" .. number .. ".wav"
		if (file.Exists(filePath, "GAME")) then resource.AddFile(filePath) end
	end
end

local function IsDownedSuitActive(client, state, suit)
	local revive = ix.plugin.Get("revive")
	return IsValid(client) and IsValid(suit) and client.ixCampaignDowned == state
		and client.ixHEVSuit == suit and state.hevMedicalSuit == suit and revive and revive:GetBleedoutTimeLeft(state) > 0
end

local selfReviveDelay = 0.5
local automaticSelfReviveLead = selfReviveDelay + 0.5

local function ShowStimDepleted(client, state, suit)
	client:SetLocalVar("hevMedicalStatus", "depleted")
	local path = depletedVoicePaths[suit.SuitType]
	if (not path) then return end

	local line = "hzv" .. math.random(11, 14)
	suit:QueueHEVVoice({{sd = line, path = path .. line .. ".wav"}}, nil, {
		afterWarnings = true,
		canPlay = function() return IsDownedSuitActive(client, state, suit) end
	})
end

function PLUGIN:OnPlayerStartedBleeding(client, bleeding)
	local suit = client.ixHEVSuit
	if (not IsValid(suit) or not suit.QueueHEVVoice) then return end
	suit:SetNW2Bool("BM_HEV_Bleeding", true)
	if (suit.ixHEVItem.brokenMarkIII) then
		suit:RequestBrokenAlert(2)
		return
	end

	local revive = ix.plugin.Get("revive")
	if (not revive) then return end

	local treated = false
	local beepPath = "bm/hev_vox/boop.wav"
	suit:QueueHEVVoice({
		{sd = "Item_HEV.Boop3", durationPath = beepPath},
		{sd = "Item_HEV.Boop3", durationPath = beepPath},
		{sd = "Item_HEV.Boop3", durationPath = beepPath, t = 0.2},
		{sd = "blood_loss", t = 0.1},
		{
			sd = "hiss",
			func = function()
				treated = true
				revive:ClearBleeding(client)
				client:SetHealth(math.min(client:Health() + suit.WoundHealth, client:GetMaxHealth()))
			end
		},
		{sd = "wound_sterilized"}
	}, nil, {
		canPlay = function()
			return IsValid(client) and client:Alive() and not client.ixCampaignDowned and client.ixHEVSuit == suit
				and (treated or client.ixCampaignBleeding == bleeding)
		end
	})
end

function PLUGIN:OnPlayerStoppedBleeding(client)
	local suit = client.ixHEVSuit
	if (IsValid(suit)) then suit:SetNW2Bool("BM_HEV_Bleeding", false) end
end

function PLUGIN:OnPlayerDowned(client, state)
	local suit = client.ixHEVSuit
	if (not IsValid(suit) or not suit.QueueHEVVoice) then return end

	state.hevMedicalSuit = suit
	if (suit.ixHEVItem.brokenMarkIII) then
		local line = BrokenVoice("_die", math.random(1, brokenDeathVoiceCount))
		if (file.Exists("sound/" .. line, "GAME")) then suit:PlayBrokenVoice(line) end
		ShowStimDepleted(client, state, suit)
		return
	end

	client:SetLocalVar("hevMedicalStatus", "engaging")

	suit:QueueHEVVoice({{sd = "05_automedic_on"}}, {
		count = 3, cd = 0.5, btype = "boop.wav"
	}, {
		afterWarnings = true,
		canPlay = function() return IsDownedSuitActive(client, state, suit) end,
		onFinish = function()
			if (self:GetSelfReviveDose(client)) then
				client:SetLocalVar("hevMedicalStatus", "ready")
			else
				ShowStimDepleted(client, state, suit)
			end
		end
	})

	self:OnPlayerBleedoutResumed(client, state)
end

function PLUGIN:OnPlayerBleedoutResumed(client, state)
	local suit = state.hevMedicalSuit
	if (not IsDownedSuitActive(client, state, suit) or suit.ixHEVItem.brokenMarkIII) then return end

	-- Give the player time to administer the dose before the suit takes over.
	timer.Create("ixHEVAutomaticSelfRevive" .. client:EntIndex(),
		math.max(0, state.deadline - CurTime() - automaticSelfReviveLead), 1, function()
		if (IsDownedSuitActive(client, state, suit)) then self:TrySelfRevive(client, true) end
	end)
end

function PLUGIN:TrySelfRevive(client, automatic)
	local state = client.ixCampaignDowned
	local suit = client.ixHEVSuit
	local revive = ix.plugin.Get("revive")
	if (not state or not revive or revive:GetReviveAttempt(state) or revive:GetBleedoutTimeLeft(state) <= selfReviveDelay
		or not IsDownedSuitActive(client, state, suit)
		or suit.ixHEVItem.brokenMarkIII
		or (not automatic and client:GetLocalVar("hevMedicalStatus") ~= "ready")) then return false end

	local dose, inventory = self:GetSelfReviveDose(client)
	if (not dose) then
		if (not automatic) then ShowStimDepleted(client, state, suit) end
		return false
	end
	if (ix.item.instances[dose.id] ~= dose) then return false end

	state.hevSelfRevivePending = true
	revive:UpdateBleedoutPause(client, state)
	timer.Simple(selfReviveDelay, function()
		if (not IsValid(client) or client.ixCampaignDowned ~= state) then return end
		local suitActive = IsDownedSuitActive(client, state, suit)
		local currentDose = suitActive and self:GetSelfReviveDose(client)
		if (currentDose == dose and ix.item.instances[dose.id] == dose and revive:Revive(client, 0.25)) then
			inventory:Remove(dose.id)
			suit:QueueHEVVoice({
				{sd = "hiss"},
				{sd = "antidote_shot"}
			})
			return
		end

		state.hevSelfRevivePending = nil
		revive:UpdateBleedoutPause(client, state)
		if (suitActive and not currentDose) then ShowStimDepleted(client, state, suit) end
	end)
	return true
end

function PLUGIN:UnloadSuitSlots(client, suit)
	local character = client:GetCharacter()
	local inventory = character and character:GetInventory()
	if (not inventory) then return end

	for _, item in pairs(self:GetInstalledItems(inventory:GetItems(true), suit)) do
		if (item.uniqueID == "stim") then
			item:Unequip(client)
		else
			self:RemoveLongJumpModule(client, item)
			item:SetData("equip", false)
		end
	end
end

local markIIIMoveSpeed = 160
local markIVRunSpeed = 320

local function UpdateSuitSpeed(client, stateKey, getSpeed, setSpeed, configKey, suitSpeed)
	local previous = client[stateKey]
	local current = getSpeed(client)
	if (suitSpeed) then
		if (current ~= suitSpeed) then
			if (previous and current == previous.applied) then
				previous.applied = suitSpeed
			else
				client[stateKey] = {speed = current, configured = ix.config.Get(configKey), applied = suitSpeed}
			end
			setSpeed(client, suitSpeed)
		end
		return
	end

	if (not previous) then return end
	client[stateKey] = nil

	if (current == (previous.applied or markIVRunSpeed)) then
		local configured = ix.config.Get(configKey)
		setSpeed(client, configured == previous.configured and previous.speed or configured)
	end
end

local function UpdateSuitMovement(client)
	local suit = client.ixHEVSuit
	local mark = IsValid(suit) and suit.SuitType
	local blocksSprint = mark == "III"
	if (client:GetNWBool("ixHEVBlocksSprint") ~= blocksSprint) then
		-- Prediction can read the player's flag before the suit entity arrives.
		client:SetNWBool("ixHEVBlocksSprint", blocksSprint)
	end

	local walkSpeed = blocksSprint and not suit.ixHEVItem.brokenMarkIII and markIIIMoveSpeed
	UpdateSuitSpeed(client, "ixHEVPreviousWalkSpeed", client.GetWalkSpeed, client.SetWalkSpeed, "walkSpeed", walkSpeed)

	local runSpeed = blocksSprint and client:GetWalkSpeed() or (mark == "IV" and markIVRunSpeed)
	UpdateSuitSpeed(client, "ixHEVPreviousRunSpeed", client.GetRunSpeed, client.SetRunSpeed, "runSpeed", runSpeed)
end

function PLUGIN:StartCommand(client)
	-- Helix can reapply configured movement speeds while the suit is equipped.
	UpdateSuitMovement(client)
end

local function GetSuitForRecharge(client)
	if (not client:Alive() or client.ixCampaignDowned) then return end

	local suit = client:GetNW2Entity("BMBS_GUARD_VEST")
	if (IsValid(suit) and suit.IsHEVIV) then return suit end
end

function PLUGIN:PlayerUse(client, entity)
	local class = entity:GetClass()
	if ((class == "item_suitcharger" or class == "func_recharge") and not GetSuitForRecharge(client)) then
		return false
	end
end

function PLUGIN:PlayerCanPickupItem(client, battery)
	if (battery:GetClass() ~= "item_battery") then return end

	local suit = GetSuitForRecharge(client)
	if (not suit or suit.ixHEVOverchargeStart) then return false end
	if (not suit.StartOvercharge) then return end

	local batteryCharge = GetConVar("sk_battery")
	local maxArmor = client:GetMaxArmor()
	local power = client:Armor() + (batteryCharge and batteryCharge:GetInt() or 15)
	if (power <= maxArmor) then return end

	-- Native pickups clamp battery power before the suit can detect the overflow.
	battery:Remove()
	client:SetArmor(maxArmor)
	client:EmitSound("ItemBattery.Touch")
	suit:StartOvercharge(power, CurTime())
	return false
end

local function ReleaseSuit(client, suit)
	local downed = client.ixCampaignDowned
	if (downed and downed.hevMedicalSuit == suit) then
		downed.hevMedicalSuit = nil
		client:SetLocalVar("hevMedicalStatus", nil)
	end
	client.ixHEVSuit = nil
	UpdateSuitMovement(client)
	if (suit.StopBrokenVoice) then suit:StopBrokenVoice() end
	suit:RestoreHelixAppearance(client)
	if (suit.ixHEVPreviousMaxArmor) then client:SetMaxArmor(suit.ixHEVPreviousMaxArmor) end
	local equipped = client:GetNW2Entity("BMBS_GUARD_VEST")
	if (not IsValid(equipped) or equipped == suit) then
		client:SetNW2Entity("BMBS_GUARD_VEST", NULL)
		client:SetArmor(client:Alive() and suit.ixHEVPreviousArmor or 0)
	end
end

function PLUGIN:EquipSuit(client, item, restoring)
	if (IsValid(client:GetNW2Entity("BMBS_GUARD_HELMET")) or IsValid(client:GetNW2Entity("BMBS_GUARD_MASK"))) then
		return false, "Remove your helmet and mask before equipping an HEV suit."
	end

	local equipped = client:GetNW2Entity("BMBS_GUARD_VEST")
	if (IsValid(equipped)) then
		return equipped.ixHEVItem == item, "Remove your current suit or vest first."
	end

	local suit = ents.Create(item.hevClass)
	if (not IsValid(suit)) then
		return false, "Black Mesa Suits is required to equip this item."
	end

	if (not suit.AttachHelixSuit or not suit.RestoreHelixAppearance) then
		suit:Remove()
		return false, "The updated Black Mesa Suits addon is required."
	end

	local model, reason = GetSuitPlayerModel(suit.SuitType, item)
	if (not model) then
		suit:Remove()
		return false, reason
	end

	local inventory = client:GetCharacter():GetInventory()
	if (restoring) then ClearReservedSlots(client, item) end

	suit.ixHEVItem = item
	-- The boot weapon checks this flag before starting its screen fade.
	suit.ixHEVEquipFadePlayed = true
	suit.ixHEVPreviousArmor = client:Armor()
	if (suit.SuitType == "III") then
		suit.ixHEVPreviousMaxArmor = client:GetMaxArmor()
		client:SetMaxArmor(100)
	end
	suit:SetPos(client:GetPos())
	suit:Spawn()
	suit:SetNWInt("ixBMArmorItemID", item.id)
	suit:AttachHelixSuit(client, model, math.Clamp(item:GetData("charge", 0), 0, client:GetMaxArmor()), restoring)
	suit:SetTransmitWithParent(true)
	client.ixHEVSuit = suit
	if (client.ixCampaignBleeding) then self:OnPlayerStartedBleeding(client, client.ixCampaignBleeding) end
	UpdateSuitMovement(client)

	for _, installed in pairs(self:GetInstalledItems(inventory:GetItems(true), item)) do
		if (installed.uniqueID == "long_jump_module") then self:InstallLongJumpModule(client, installed) end
	end

	suit:CallOnRemove("ixHEVEquipment", function(removed)
		if (IsValid(client) and client.ixHEVSuit == removed) then
			item:SetData("charge", removed.ixHEVDetonating and 0 or client:Armor())
			self:UnloadSuitSlots(client, item)
			ReleaseSuit(client, removed)
			item:SetData("equip", false)
		end
	end)

	return true
end

function PLUGIN:RemoveSuit(client, item, discardCharge)
	local suit = client.ixHEVSuit
	if (IsValid(suit) and item and suit.ixHEVItem ~= item) then return end
	if (item and item:GetData("equip", false)) then self:UnloadSuitSlots(client, item) end
	self:RemoveLongJumpModule(client)
	if (not IsValid(suit)) then return end

	if (not discardCharge) then
		suit.ixHEVItem:SetData("charge", suit.ixHEVDetonating and 0 or client:Armor())
	end

	ReleaseSuit(client, suit)
	suit:Remove()
	if (not item or discardCharge) then return end

	if (not item.brokenMarkIII) then
		client:EmitSound(suitShutdownSound)
		return
	end

	client:EmitSound(brokenShutdownSound)
	local character = client:GetCharacter()
	timer.Simple(SoundDuration(brokenShutdownSound), function()
		if (IsValid(client) and client:Alive() and client:GetCharacter() == character and not IsValid(client.ixHEVSuit)) then
			client:EmitSound(suitShutdownSound)
		end
	end)
end

function PLUGIN:PlayerLoadout(client)
	client.ixHEVPlayedFlatline = nil
	if (not client.ixSkipLoadout) then
		self:RemoveArmorLoadout(client)
		self:RemoveSuit(client)
	end
end

function PLUGIN:PostPlayerLoadout(client)
	local character = client:GetCharacter()
	if (not character) then return end

	-- Wait for the schema loadout and its deferred character appearance setup.
	timer.Simple(engine.TickInterval(), function()
		if (not IsValid(client) or not client:Alive() or client:GetCharacter() ~= character) then return end

		local inventory = character:GetInventory()
		if (not istable(inventory)) then return end

		local items = inventory:GetItems(true)
		for _, item in pairs(items) do
			if (item.hevClass and item:GetData("equip", false)) then
				if (self:EquipSuit(client, item, true)) then
					inventory:Sync(client)
					return
				end
				break
			end
		end

		local restoredArmor = false
		for _, item in pairs(items) do
			if (item.armorClass and item:GetData("equip", false)) then
				-- Older loadouts could have the ballistic mask and a face garment equipped together.
				if (Schema:GetEquipmentSlot(item) == "face" and #Schema:GetDisplacedEquipment(inventory, item) > 0) then
					item:SetData("equip", false)
				elseif (self:EquipArmor(client, item, true)) then
					restoredArmor = true
				end
			end
		end
		if (restoredArmor) then inventory:Sync(client) end
	end)
end

function PLUGIN:PrePlayerLoadedCharacter(client)
	self:RemoveArmorLoadout(client)
	self:RemoveSuit(client)
end

function PLUGIN:OnCharacterDisconnect(client)
	self:RemoveArmorLoadout(client)
	self:RemoveSuit(client)
end

function PLUGIN:PlayerDeath(client)
	local suit = client.ixHEVSuit
	local flatline = IsValid(suit) and flatlineSounds[suit.SuitType]
	if (flatline and suit.ixHEVItem.brokenMarkIII) then
		flatline = BrokenVoice("_die", math.random(1, brokenDeathVoiceCount))
	end
	client.ixHEVPlayedFlatline = flatline and file.Exists("sound/" .. flatline, "GAME")
	self:RemoveArmorLoadout(client)
	self:RemoveSuit(client)
	if (client.ixHEVPlayedFlatline) then client:EmitSound(flatline) end
end

function PLUGIN:GetPlayerDeathSound(client)
	if (client.ixHEVPlayedFlatline) then return false end
end
