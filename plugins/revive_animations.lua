PLUGIN.name = "Revive Animations"
PLUGIN.description = "Plays a Black Mesa get-up animation after a successful revive."

if (CLIENT) then return end

local groundSearch = Vector(0, 0, 64)

local function FindGetUpPosition(client)
	local position = client:GetPos()
	local mins, maxs = client:GetHull()
	local ground = util.TraceHull({
		start = position,
		endpos = position - groundSearch,
		mins = mins,
		maxs = maxs,
		filter = client,
		mask = MASK_PLAYERSOLID,
		collisiongroup = COLLISION_GROUP_PLAYER_MOVEMENT
	})
	if (ground.Hit and not ground.StartSolid and ground.HitNormal.z >= 0.7) then
		return ground.HitPos
	end
end

local function StopAnimation(self, client)
	client.ixPendingGetUp = nil
	local animation = client:GetNW2Entity("bm_fp_animation")
	if (IsValid(animation) and animation:GetOwner() == client) then
		animation:Remove()
	end
end

function PLUGIN:OnCharacterFallover(client, ragdoll, fallen)
	-- A hit can start a damage animation just before Helix creates the ragdoll.
	if (fallen) then StopAnimation(self, client) end
end

PLUGIN.PlayerDeath = StopAnimation
PLUGIN.PlayerDisconnected = StopAnimation
PLUGIN.PrePlayerLoadedCharacter = StopAnimation
PLUGIN.PlayerSpawn = StopAnimation

function PLUGIN:PlayReviveGetUp(client, state, onFinished)
	if (not scripted_ents.GetStored("bm_fp_animation")
		or not scripted_ents.GetStored("bm_fp_animation_bonemerge")) then
		return
	end

	-- Let the ragdoll's removal callback finish positioning and equipping the player.
	client.ixPendingGetUp = state
	timer.Simple(engine.TickInterval(), function()
		if (not IsValid(client) or client.ixPendingGetUp ~= state) then return onFinished() end
		client.ixPendingGetUp = nil
		if (not client:Alive() or client:GetCharacter() ~= state.character or client.ixCampaignDowned
			or IsValid(client.ixRagdoll) or client:InVehicle()) then return onFinished() end

		-- The ragdoll's origin can be above the floor when Helix restores the player.
		local position = FindGetUpPosition(client)
		if (not position) then return onFinished() end

		local animation = ents.Create("bm_fp_animation")
		if (not IsValid(animation)) then return onFinished() end

		client:SetPos(position)
		client:SetLocalVelocity(vector_origin)
		animation:SetOwner(client)
		animation:SetPos(position)
		animation:SetAngles(Angle(0, client:EyeAngles().y, 0))
		animation:Spawn()
		animation:Activate()
		-- The numbered get-ups play without the damage animation's item drop.
		animation.AnimType = "fall" .. math.random(1, 3)
		animation.IsRevive = true
		if (not animation:StartIntro(client)) then return onFinished() end
		animation:CallOnRemove("ixReviveWeapon", function()
			timer.Simple(0, onFinished)
		end)
	end)
	return true
end
