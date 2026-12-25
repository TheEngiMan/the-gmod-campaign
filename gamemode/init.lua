
AddCSLuaFile("cl_init.lua")
DeriveGamemode("helix")

function GM:HandlePlayerArmorReduction(client, damage)
	if (not client.ixBMArmor) then
		return self.BaseClass.HandlePlayerArmorReduction(self, client, damage)
	end

	local resistanceScale, coveredDamage = hook.Run("BlackMesaApplyArmorResistance", client, damage)
	local incoming = damage:GetDamage()
	self.BaseClass.HandlePlayerArmorReduction(self, client, damage)
	hook.Run("BlackMesaApplyVestPlates", client, damage, incoming, resistanceScale, coveredDamage)
end

function GM:PlayerHurt(client, attacker, health, damage)
	local nextPain = client.ixNextPain
	self.BaseClass.PlayerHurt(self, client, attacker, health, damage)

	if (client.ixNextPain ~= nextPain) then
		client.ixNextPain = CurTime() + 5
	end
end
