local playerMeta = FindMetaTable("Player")

function playerMeta:IsCriticallyInjured()
	return self:Health() * 4 <= self:GetMaxHealth()
end

function playerMeta:GetHEVSuitMark()
	local suit = self:GetNW2Entity("BMBS_GUARD_VEST")
	if (IsValid(suit)) then return suit.SuitType end
end

function playerMeta:IsHEVSprintBlocked()
	return self:GetNWBool("ixHEVBlocksSprint") or self:GetHEVSuitMark() == "III"
end

function playerMeta:IsCombine()
	local faction = self:Team()
	return faction == FACTION_MPF or faction == FACTION_OTA
end

-- Compatibility helpers used by schema hooks and voice packs.
function playerMeta:IsConscript()
	return self:Team() == FACTION_CONSCRIPT
end

function playerMeta:IsCitizen()
	local faction = self:Team()

	return faction == FACTION_CITIZEN or faction == FACTION_CONSCRIPT
end

function playerMeta:GetRoleData(key, fallback)
	local character = self:GetCharacter()

	if (!character) then
		if (fallback != nil) then
			return fallback
		end

		return "NIL"
	end

	local factionTable = ix.faction.Get(self:Team())
	local classTable = ix.class.Get(character:GetClass())

	if (classTable and classTable[key] != nil) then
		return classTable[key]
	end

	if (factionTable and factionTable[key] != nil) then
		return factionTable[key]
	end

	if (fallback != nil) then
		return fallback
	end

	return "NIL"
end

function playerMeta:IsFemaleDesc()
	local character = self:GetCharacter()

	if (!character) then
		return false
	end

	local description = character:GetDescription()

	if (isstring(description) and string.find(string.lower(description), "female", 1, true)) then
		return true
	end

	return self.IsFemale and self:IsFemale() or false
end

function playerMeta:IsDispatch()
	local name = self:Name()
	local faction = self:Team()
	local bStatus = faction == FACTION_OTA

	if (!bStatus) then
		for k, v in ipairs({ "SCN", "DvL", "SeC" }) do
			if (Schema:IsCombineRank(name, v)) then
				bStatus = true

				break
			end
		end
	end

	return bStatus
end
