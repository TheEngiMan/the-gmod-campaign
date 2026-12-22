function Schema:LoadData()
	self:LoadRationDispensers()
	self:LoadVendingMachines()
	self:LoadCombineLocks()
	self:LoadForceFields()

	Schema.CombineObjectives = ix.data.Get("combineObjectives", {}, false, true)
end

function Schema:SaveData()
	self:SaveRationDispensers()
	self:SaveVendingMachines()
	self:SaveCombineLocks()
	self:SaveForceFields()
end

local itemPickupRange = 96
local itemPickupFacingDot = math.cos(math.rad(45))

function Schema:FindUseEntity(client, defaultEntity)
	if (IsValid(defaultEntity) or not client:Alive() or not client:GetCharacter() or client:KeyDown(IN_WALK)) then
		return
	end

	local origin = client:GetShootPos()
	local aim = client:GetAimVector()
	local rangeSquared = itemPickupRange ^ 2
	local aimedEntity = util.TraceLine({
		start = origin,
		endpos = origin + aim * itemPickupRange,
		filter = client
	}).Entity

	if (IsValid(aimedEntity)) then
		if (aimedEntity:GetClass() == "ix_item" and origin:DistToSqr(aimedEntity:GetPos()) <= rangeSquared) then
			return aimedEntity
		end

		if (aimedEntity:IsPlayer() or aimedEntity:IsDoor() or isfunction(aimedEntity.GetEntityMenu)) then
			return
		end
	end

	-- Use yaw for the pickup cone so nearby items on the floor are reachable at eye level.
	local facing = Angle(0, client:EyeAngles().y, 0):Forward()
	local bestEntity, bestAlignment, bestDistance = nil, 0, math.huge

	for _, entity in ipairs(ents.FindInSphere(origin, itemPickupRange)) do
		if (entity:GetClass() ~= "ix_item") then continue end

		local distance = origin:DistToSqr(entity:GetPos())
		if (distance > rangeSquared) then continue end

		local center = entity:WorldSpaceCenter()
		local offset = center - origin
		local horizontal = Vector(offset.x, offset.y, 0)
		if (horizontal:Dot(facing) < horizontal:Length() * itemPickupFacingDot) then continue end

		local alignment = offset:GetNormalized():Dot(aim)
		if (alignment < bestAlignment or (alignment == bestAlignment and distance >= bestDistance)) then continue end

		local trace = util.TraceLine({start = origin, endpos = center, filter = client})
		if (not trace.Hit or trace.Entity == entity) then
			bestEntity, bestAlignment, bestDistance = entity, alignment, distance
		end
	end

	return bestEntity
end

function Schema:PlayerUse(client, entity)
	if (IsValid(client.ixScanner)) then
		return false
	end

	-- Walk + Use leaves the item in the world for its context menu.
	if (entity:GetClass() == "ix_item" and client:KeyDown(IN_WALK)) then
		return false
	end

	if (client:IsCombine() and entity:IsDoor() and IsValid(entity.ixLock) and ( client:KeyDown( IN_SPEED ) or client:KeyDown( IN_WALK ) ) ) then
		entity.ixLock:Toggle(client)
		return false
	end

	if (!client:IsRestricted() and entity:IsPlayer() and entity:IsRestricted() and !entity:GetNetVar("untying")) then
		entity:SetAction("@beingUntied", 5)
		entity:SetNetVar("untying", true)

		client:SetAction("@unTying", 5)

		client:DoStaredAction(entity, function()
			entity:SetRestricted(false)
			entity:SetNetVar("untying")
		end, 5, function()
			if (IsValid(entity)) then
				entity:SetNetVar("untying")
				entity:SetAction()
			end

			if (IsValid(client)) then
				client:SetAction()
			end
		end)
	end
end

util.AddNetworkString("ixRequestAllCharacterData")

net.Receive("ixRequestAllCharacterData", function(_, client)
	print("--==[ Sending existing character data to "..client:Nick().." ]==--")

	for _, ply in ipairs(player.GetAll()) do
		local char = ply:GetCharacter()
		if not char then continue end
		if char:GetPlayer() == client then continue end
		print("- Sending: "..char:GetName().." to "..client:Nick())
		if char then
			char:Sync(client)
		end
	end

	client:SyncVars()
end)

function Schema:PlayerLoadout(client)
	client:SetNetVar("restricted")
	if (not client.ixSkipLoadout) then self:RemoveModelOutfit(client) end
end

function Schema:PostPlayerLoadout(client)
	self:RestoreModelOutfitLoadout(client)
	if (client:IsCombine()) then
		if (client:Team() == FACTION_OTA) then
			client:SetMaxHealth(150)
			client:SetHealth(150)
			client:SetArmor(150)
		elseif (client:IsScanner()) then
			if (client.ixScanner:GetClass() == "npc_clawscanner") then
				client:SetHealth(200)
				client:SetMaxHealth(200)
			end

			client.ixScanner:SetHealth(client:Health())
			client.ixScanner:SetMaxHealth(client:GetMaxHealth())
			client:StripWeapons()
		else
			client:SetArmor(self:IsCombineRank(client:Name(), "RCT") and 50 or 100)
		end

		if (client:GetCharacter():GetClass() == "4") then
			client:SetMaxHealth(200)
			client:SetHealth(200)
			client:SetArmor(200)
		end

		local factionTable = ix.faction.Get(client:Team())

		if (factionTable.OnNameChanged) then
			factionTable:OnNameChanged(client, "", client:GetCharacter():GetName())
		end
	end
	local weapon = client:GetWeapon("ix_hands")
	local a = "ix_hands"
	if (IsValid(weapon)) then
		client:StripWeapon("ix_hands")
	end

	local vortHands = client:GetWeapon("ix_vorthands")
	if (IsValid(vortHands)) then
		client:StripWeapon("ix_vorthands")
	end
	if FACTION_VORT then
		if (client:Team() == FACTION_VORT) then
			client:Give("ix_vorthands")
			client:Give("ix_vortessence")
			a = "ix_vorthands"
		else
			client:Give("ix_hands")
		end
	else
		client:Give("ix_hands")
	end
	client:SelectWeapon(a)
end

function Schema:PrePlayerLoadedCharacter(client, character, oldCharacter)
	self:RemoveModelOutfit(client)
	if (IsValid(client.ixScanner)) then
		client.ixScanner:Remove()
	end
end

function Schema:PlayerLoadedCharacter(client, character, oldCharacter)
	local faction = character:GetFaction()

	if (faction == FACTION_CITIZEN or faction == FACTION_CIC or faction == FACTION_CMU or faction == FACTION_CMUDIRECTOR or faction == FACTION_CWU or faction == FACTION_CWUDIRECTOR or faction == FACTION_ULM) then
		self:AddCombineDisplayMessage("Overwatch :: Downloading and patching updated citizen manifest to unit HUD", Color(255, 100, 255, 255))
	elseif (client:IsCombine()) then
		client:AddCombineDisplayMessage("LOCAL :: Downloading and pushing blufor signal to HUD")
	end
end

function Schema:CharacterVarChanged(character, key, oldValue, value)
	local client = character:GetPlayer()
	if (key == "name") then
		local factionTable = ix.faction.Get(client:Team())

		if (factionTable.OnNameChanged) then
			factionTable:OnNameChanged(client, oldValue, value)
		end
	end
end

function Schema:PlayerFootstep(client, position, foot, soundName, volume)
	local factionTable = ix.faction.Get(client:Team())

	if (factionTable.runSounds and client:IsRunning()) then
		client:EmitSound(factionTable.runSounds[foot])
		return true
	end

	client:EmitSound(soundName)
	return true
end

function Schema:PlayerSpawn(client)
	client:SetCanZoom(client:IsCombine())
end

function Schema:PlayerDeath(client, inflicter, attacker)
	if client:GetCharacter() then else return end
	if (client:IsCombine()) then
		local location = client:GetArea() or "unknown location"

		self:AddCombineDisplayMessage("@cLostBiosignal")
		self:AddCombineDisplayMessage("@cLostBiosignalLocation", Color(255, 0, 0, 255), location)

		if (IsValid(client.ixScanner) and client.ixScanner:Health() > 0) then
			client.ixScanner:TakeDamage(999)
		end

		local sounds = {
			"npc/overwatch/radiovoice/on1.wav",
			"npc/overwatch/radiovoice/lostbiosignalforunit.wav"
		}

		local digitVoices = {
			["0"] = "zero.wav",
			["1"] = "one.wav",
			["2"] = "two.wav",
			["3"] = "three.wav",
			["4"] = "four.wav",
			["5"] = "five.wav",
			["6"] = "six.wav",
			["7"] = "seven.wav",
			["8"] = "eight.wav",
			["9"] = "nine.wav"
		}

		local validDesignations = {
			["union"] = true,
			["jury"] = true,
			["pressure"] = true
		}

		local char = client:GetCharacter()
		if char then
			local name = char:GetName()

			-- Extract designation between second and third dots
			local designation = string.match(name, "^[^%.]+%.[^%.]+%.([^%.]+)")
			designation = designation and designation:lower() or nil

			if not validDesignations[designation] then
				designation = "defender"
			end

			sounds[#sounds + 1] = "npc/overwatch/radiovoice/" .. designation .. ".wav"

			-- Get last 5 digits from name
			local digits = string.match(name, "(%d%d%d%d%d)$")
			if digits then
				for i = 1, #digits do
					local digit = digits:sub(i, i)
					local voice = digitVoices[digit]
					if voice then
						sounds[#sounds + 1] = "npc/overwatch/radiovoice/" .. voice
					end
				end
			end
		end

		local chance = math.random(1, 7)
		if (chance == 2) then
			sounds[#sounds + 1] = "npc/overwatch/radiovoice/remainingunitscontain.wav"
		elseif (chance == 3) then
			sounds[#sounds + 1] = "npc/overwatch/radiovoice/reinforcementteamscode3.wav"
		end

		sounds[#sounds + 1] = "npc/overwatch/radiovoice/off4.wav"

		print("--Start--")
		PrintTable(sounds)
		for _, v in ipairs(player.GetAll()) do
			if (v:IsCombine()) then
				ix.util.EmitQueuedSounds(v, sounds, 2, 0.8, v == client and 100 or 80)
			end
		end
	end
end

function Schema:PlayerNoClip(client)
	if (IsValid(client.ixScanner)) then
		return false
	end
end

function Schema:EntityTakeDamage(entity, dmgInfo)
	if (entity:IsPlayer()) then
		if (self:ApplyOutfitFireResistance(entity, dmgInfo)) then return true end
		hook.Run("BlackMesaApplyDirectArmorDamage", entity, dmgInfo)
	end

	if (IsValid(entity.ixPlayer) and entity.ixPlayer:IsScanner()) then
		entity.ixPlayer:SetHealth( math.max(entity:Health(), 0) )

		hook.Run("PlayerHurt", entity.ixPlayer, dmgInfo:GetAttacker(), entity.ixPlayer:Health(), dmgInfo:GetDamage())
	end
end

function Schema:PlayerHurt(client, attacker, health, damage)
	if (health <= 0) then
		return
	end

	if (client:IsCombine() and (client.ixTraumaCooldown or 0) < CurTime()) then
		local text = "External"

		if (damage > 50) then
			text = "Severe"
		end

		client:AddCombineDisplayMessage("LOCAL :: Warning damage detected", Color(255, 0, 0, 255), text)

		if (health < 25) then
			client:AddCombineDisplayMessage("LOCAL :: Caution extreme damage detected", Color(255, 0, 0, 255))
		end

		client.ixTraumaCooldown = CurTime() + 15
	end
end

function Schema:PlayerStaminaLost(client)
	client:AddCombineDisplayMessage("LOCAL :: Excessive user exertion injecting stimulant", Color(255, 255, 0, 255))
end

function Schema:PlayerStaminaGained(client)
	client:AddCombineDisplayMessage("LOCAL :: Stimulant implanted", Color(0, 255, 0, 255))
end

function Schema:GetPlayerPainSound(client)
	local sound = client:GetRoleData( "painSND","NPC_MetroPolice.Pain")
	if (client:IsCombine()) then
		if (Schema:IsCombineRank(client:Name(), "SCN")) then
			sound = "NPC_CScanner.Pain"
		elseif (Schema:IsCombineRank(client:Name(), "SHIELD")) then
			sound = "NPC_SScanner.Pain"
		end
	end
	if client:IsCombine() then
		return sound
	end
end

function Schema:GetPlayerDeathSound(client)
	local sound = client:GetRoleData( "dieSND", "NPC_MetroPolice.Die")
	if (client:IsCombine()) then
		if (Schema:IsCombineRank(client:Name(), "SCN")) then
			sound = "NPC_CScanner.Die"
		elseif (Schema:IsCombineRank(client:Name(), "SHIELD")) then
			sound = "NPC_SScanner.Die"
		end
	end
	if (client:IsCombine()) then
		for k, v in ipairs(player.GetAll()) do
			if (v:IsCombine()) then
				v:EmitSound(sound)
			end
		end
		return sound
	end
end

function Schema:OnNPCKilled(npc, attacker, inflictor)
	if (IsValid(npc.ixPlayer)) then
		hook.Run("PlayerDeath", npc.ixPlayer, inflictor, attacker)
	end
end

function Schema:PlayerMessageSend(speaker, chatType, text, anonymous, receivers, rawText)
	local snd = speaker:GetRoleData("radioOff", "NPC_MetroPolice.Radio.Off")
	if (chatType == "ic" or chatType == "w" or chatType == "y" or chatType == "dispatch") then
		local class = self.voices.GetClass(speaker)

		for k, v in ipairs(class) do
			local info = self.voices.Get(v, rawText)

			if (info) then
				local volume = 80

				if (chatType == "w") then
					volume = 60
				elseif (chatType == "y") then
					volume = 150
				end

				if (info.sound) then
					if (info.global) then
						netstream.Start(nil, "PlaySound", info.sound)
					else
						local sounds = {info.sound}

						if (speaker:IsCombine()) then
							speaker.bTypingBeep = nil
							sounds[#sounds + 1] = snd
						end

						ix.util.EmitQueuedSounds(speaker, sounds, nil, nil, volume)
					end
				end

				if (speaker:IsCombine()) then
					return string.format("<:: %s ::>", info.text)
				else
					return info.text
				end
			end
		end

		if (speaker:IsCombine()) then
			return string.format("<:: %s ::>", text)
		end
	end
end

function Schema:CanPlayerJoinClass(client, class, info)
	if (client:IsRestricted()) then
		client:Notify("You cannot change classes when you are restrained!")

		return false
	end
end

local SCANNER_SOUNDS = {
	"npc/scanner/scanner_blip1.wav",
	"npc/scanner/scanner_scan1.wav",
	"npc/scanner/scanner_scan2.wav",
	"npc/scanner/scanner_scan4.wav",
	"npc/scanner/scanner_scan5.wav",
	"npc/scanner/combat_scan1.wav",
	"npc/scanner/combat_scan2.wav",
	"npc/scanner/combat_scan3.wav",
	"npc/scanner/combat_scan4.wav",
	"npc/scanner/combat_scan5.wav",
	"npc/scanner/cbot_servoscared.wav",
	"npc/scanner/cbot_servochatter.wav"
}

function Schema:KeyPress(client, key)
	if (IsValid(client.ixScanner) and (client.ixScannerDelay or 0) < CurTime()) then
		local source

		if (key == IN_USE) then
			source = SCANNER_SOUNDS[math.random(1, #SCANNER_SOUNDS)]
			client.ixScannerDelay = CurTime() + 1.75
		elseif (key == IN_RELOAD) then
			source = "npc/scanner/scanner_talk"..math.random(1, 2)..".wav"
			client.ixScannerDelay = CurTime() + 10
		elseif (key == IN_WALK) then
			if (client:GetViewEntity() == client.ixScanner) then
				client:SetViewEntity(NULL)
			else
				client:SetViewEntity(client.ixScanner)
			end
		end

		if (source) then
			client.ixScanner:EmitSound(source)
		end
	end
end

function Schema:PlayerSpawnObject(client)
	if (client:IsRestricted() or IsValid(client.ixScanner)) then
		return false
	end
end

function Schema:PlayerSpray(client)
	return true
end

netstream.Hook("PlayerChatTextChanged", function(client, key)
	local snd = client:GetRoleData("radioOn", "NPC_MetroPolice.Radio.On")
	--print("snd "..snd)
	if (client:IsCombine() and !client.bTypingBeep
	and (key == "y" or key == "w" or key == "r" or key == "t")) then
		client:EmitSound(snd) -- Schema here isn't used and is overwritten.
		client.bTypingBeep = true
	end
end)

netstream.Hook("PlayerFinishChat", function(client)
	local snd = client:GetRoleData("radioOff", "NPC_MetroPolice.Radio.Off")
	--print("snd "..snd)
	if (client:IsCombine() and client.bTypingBeep) then
		client:EmitSound(snd)
		client.bTypingBeep = nil
	end
end)

netstream.Hook("ViewDataUpdate", function(client, target, text)
	if (IsValid(target) and hook.Run("CanPlayerEditData", client, target) and client:GetCharacter() and target:GetCharacter()) then
		local data = {
			text = string.Trim(text:sub(1, 1000)),
			editor = client:GetCharacter():GetName()
		}

		target:GetCharacter():SetData("combineData", data)
		Schema:AddCombineDisplayMessage("@cViewDataFiller", nil, client)
	end
end)

netstream.Hook("ViewObjectivesUpdate", function(client, text)
	if (client:GetCharacter() and hook.Run("CanPlayerEditObjectives", client)) then
		local date = ix.date.Get()
		local data = {
			text = text:sub(1, 1000),
			lastEditPlayer = client:GetCharacter():GetName(),
			lastEditDate = ix.date.GetSerialized(date)
		}

		ix.data.Set("combineObjectives", data, false, true)
		Schema.CombineObjectives = data
		Schema:AddCombineDisplayMessage("@cViewObjectivesFiller", nil, client, date:spanseconds())
	end
end)
