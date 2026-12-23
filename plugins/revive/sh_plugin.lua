local PLUGIN = PLUGIN

PLUGIN.name = "Revive"
PLUGIN.description = "Lets players revive downed characters before they bleed out."
PLUGIN.giveUpHoldTime = 3

ix.command.Add("Revive", {
	description = "Divine blessing of God",
	adminOnly = true,
	arguments = ix.type.text,
	OnRun = function(self, client, name)
		local target = client
		if (name ~= "") then
			target = ix.command.FindPlayer(client, name)
			if (not IsValid(target)) then return end
		end
		if (PLUGIN:IsDowned(client) and target ~= client) then
			return "While downed, you can only revive yourself."
		end
		return PLUGIN:StartDivineRevive(target)
	end
})

ix.config.Add("reviveEnabled", true,
	"Enable downing, bleeding and revives. Turning this off ends active downings with a normal death.", function(_, enabled)
		if (SERVER and not enabled) then
			for _, client in player.Iterator() do
				PLUGIN:StopReviveAction(client)
				PLUGIN:ClearBleeding(client)
				PLUGIN:BleedOut(client)
			end
		end
	end, {category = "Revive"})

ix.config.Add("bleedingEnabled", true, "Allow bullet damage to cause bleeding. Turning this off stops active bleeding.",
	function(_, enabled)
		if (SERVER and not enabled) then
			for _, client in player.Iterator() do
				PLUGIN:ClearBleeding(client)
			end
		end
	end, {category = "Revive"})

ix.config.Add("bleedingChance", 30, "Percent chance that an eligible bullet hit causes bleeding.", nil, {
	data = {min = 0, max = 100},
	category = "Revive"
})

ix.config.Add("reviveTime", 180, "Seconds a downed character can be revived before they bleed out.", nil, {
	data = {min = 1, max = 3600},
	category = "Revive"
})

ix.util.Include("sv_hooks.lua")
ix.util.Include("sv_bleeding.lua")
ix.util.Include("sv_selfrevive.lua")
ix.util.Include("cl_hooks.lua")
