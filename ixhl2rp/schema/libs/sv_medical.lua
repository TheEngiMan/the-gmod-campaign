local function SpendDose(weapon, dose)
	if (not dose) then return end
	weapon.ixSpentMedicalDose = dose
	dose:SetData("medicalDoseSpent", true)
end

function Schema:GetMedicalReviveTarget(healer, body)
	local revive = ix.plugin.Get("revive")
	if (not revive) then return end
	local target, state = revive:GetReviveTarget(healer, body)
	if (state and not revive:GetReviveAttempt(state)) then return target, state end
end

function Schema:CanUseMedicalWeapon(weapon, treatment)
	local healer, target = treatment.healer, treatment.target
	local character = healer:GetCharacter()
	if (not character or healer:IsRestricted() or IsValid(healer.ixRagdoll)
		or (treatment.healerCharacter and treatment.healerCharacter ~= character)) then return false end

	if (weapon.ixMedicalDoseManaged) then
		local dose = weapon.ixItem
		if (not dose or ix.item.instances[dose.id] ~= dose
			or (treatment.dose and treatment.dose ~= dose)
			or (weapon.ixSpentMedicalDose ~= dose and not dose:IsEquippedMedicalDose())) then return false end
	end

	local revive = ix.plugin.Get("revive")
	if (revive and revive:IsDowned(healer)) then return false end
	if (treatment.body) then
		if (not revive or weapon.ReviveDelay == nil) then return false end
		local patient, state = revive:GetReviveTarget(healer, treatment.body)
		if (not state or patient ~= target or state ~= treatment.downedState) then return false end
		local attempt = revive:GetReviveAttempt(state)
		if (attempt and attempt ~= treatment) then return false end
	elseif (target:IsPlayer() and ((treatment.targetCharacter and target:GetCharacter() ~= treatment.targetCharacter)
		or (revive and revive:IsDowned(target)))) then
		return false
	end
end

function Schema:OnMedicalTreatmentStarted(weapon, treatment)
	local healer, target = treatment.healer, treatment.target
	treatment.healerCharacter = healer:GetCharacter()
	treatment.targetCharacter = target:IsPlayer() and target:GetCharacter()
	treatment.dose = weapon.ixMedicalDoseManaged and weapon.ixItem
	local state = treatment.downedState

	if (state) then
		state.medicalTreatment = treatment
		local revive = ix.plugin.Get("revive")
		revive:UpdateBleedoutPause(target, state)
		revive:StopReviveAction(healer)
	else
		SpendDose(weapon, treatment.dose)
	end
end

function Schema:ApplyMedicalRevive(weapon, treatment)
	local revive = ix.plugin.Get("revive")
	local target, state = treatment.target, treatment.downedState
	if (not revive or target.ixCampaignDowned ~= state or state.medicalTreatment ~= treatment) then return false end
	local delay, healthFraction = weapon.ReviveDelay, weapon.HealFraction

	if (delay > 0) then
		-- Recovery continues after the dose is applied, even if the weapon is removed.
		timer.Simple(delay, function()
			if (IsValid(target) and target.ixCampaignDowned == state) then
				revive:Revive(target, healthFraction)
			end
		end)
	elseif (not revive:Revive(target, healthFraction)) then
		return false
	end

	SpendDose(weapon, treatment.dose)
	return true
end

function Schema:OnMedicalTreatmentApplied(weapon, treatment)
	local target = treatment.target
	local class = weapon:GetClass()
	if ((class ~= "weapon_medicalrag" and class ~= "weapon_stimdose") or not target:IsPlayer()) then return end

	local revive = ix.plugin.Get("revive")
	if (revive) then revive:ClearBleeding(target) end
end

function Schema:OnMedicalTreatmentEnded(treatment)
	local state = treatment.downedState
	if (state and state.medicalTreatment == treatment and not treatment.completed) then
		state.medicalTreatment = nil
		local revive = ix.plugin.Get("revive")
		if (revive) then revive:UpdateBleedoutPause(treatment.target, state) end
	end
end
