local PLUGIN = PLUGIN
PLUGIN.name = "Helix Anims more fixable"
PLUGIN.author = "Umbree"
PLUGIN.description = "Just gives easy access to setting up player model anims paths."

PLUGIN.license = [[ --== No copyright. Made for one server. But for all.==--]]

PLUGIN.defaultAnimClasses = { -- This is for your referencing and viewing. Choose one of these OR if you know a secret ix.anim I don't know thats good too.
	"citizen_male",
	"citizen_female",
	"metrocop",
	"overwatch",
	"vortigaunt",
	"player",
	"zombie",
	"fastZombie"
}

PLUGIN.modelClassMap = {
	-- Format: ["model_path"] = "anim_class" -- Look above for options.
	["models/willardnetworks/citizens/male_01.mdl"] = "citizen_male",
	["models/willardnetworks/citizens/male_02.mdl"] = "citizen_male",
	["models/willardnetworks/citizens/male_03.mdl"] = "citizen_male",
	["models/willardnetworks/citizens/male_04.mdl"] = "citizen_male",
	["models/willardnetworks/citizens/male_05.mdl"] = "citizen_male",
	["models/willardnetworks/citizens/male_06.mdl"] = "citizen_male",
	["models/willardnetworks/citizens/male_07.mdl"] = "citizen_male",
	["models/willardnetworks/citizens/male_08.mdl"] = "citizen_male",
	["models/willardnetworks/citizens/male_09.mdl"] = "citizen_male",
	["models/willardnetworks/citizens/male_10.mdl"] = "citizen_male",

	["models/hlvr/characters/hazmat_worker/npc/hazmat_worker_citizen.mdl"] = "citizen_male",
	["models/hlvr/characters/worker/npc/worker_citizen.mdl"] = "citizen_male",
	["models/industrial_uniforms/industrial_uniform.mdl"] = "citizen_male",
	["models/industrial_uniforms/industrial_uniform2.mdl"] = "citizen_male",
	["models/wn/sectorial.mdl"] = "citizen_male",

	["models/willardnetworks/citizens/female_05.mdl"] = "citizen_female",
	["models/willardnetworks/citizens/female_04.mdl"] = "citizen_female",
	["models/willardnetworks/citizens/female_02.mdl"] = "citizen_female",
	["models/willardnetworks/citizens/female_03.mdl"] = "citizen_female",
	["models/willardnetworks/citizens/female_01.mdl"] = "citizen_female",
	["models/willardnetworks/citizens/female_06.mdl"] = "citizen_female",

	["models/cfe_ragdoll/cfe_female_ragdoll/cfe_female_01_ragdoll.mdl"] = "citizen_female", -- Model is on Alyx anims. Can I do that?! -- Answer: Noo? Kinda? 
	-- Todo: replace with actual metro police anims. The fucking stunbaton is twerking.

	["models/skipp/snipers/combine_urban_sniper.mdl"] = "player", -- Todo: decompile and recompile with overwatch anims
	["models/skipp/snipers/combine_urban_sniper_cloakless.mdl"] = "player", -- This one too.
	["models/hecu_warrior77_pm.mdl"] = "player",

	["models/cfe_ragdoll/cfe_male_ragdoll/cfe_male_01_ragdoll.mdl"] = "metrocop",
	["models/plummy_sh_civ_pro/plummy_pilot_cp.mdl"] = "metrocop",
	["models/conceptbine_policeforce/conceptpolice_nemez.mdl"] = "metrocop",
	["models/conceptbine_policeforce/conceptpolice_nemez_pose.mdl"] = "metrocop",
	["models/conceptbine_policeforce/conceptpolice_wst.mdl"] = "metrocop",
	["models/conceptbine_policeforce/conceptpolice_wst_pose.mdl"] = "metrocop",
	["models/police.mdl"] = "metrocop",

	["models/wn7new/metropolice_c24/female_01.mdl"] = "citizen_female",
	["models/wn7new/metropolice_c24/female_02.mdl"] = "citizen_female",
	["models/wn7new/metropolice_c24/female_03.mdl"] = "citizen_female",
	["models/wn7new/metropolice_c24/female_04.mdl"] = "citizen_female",
	["models/wn7new/metropolice_c24/female_05.mdl"] = "citizen_female",
	["models/wn7new/metropolice_c24/female_06.mdl"] = "citizen_female",
	["models/wn7new/metropolice_c24/male_01.mdl"] = "metrocop",
	["models/wn7new/metropolice_c24/male_02.mdl"] = "metrocop",
	["models/wn7new/metropolice_c24/male_03.mdl"] = "metrocop",
	["models/wn7new/metropolice_c24/male_04.mdl"] = "metrocop",
	["models/wn7new/metropolice_c24/male_05.mdl"] = "metrocop",
	["models/wn7new/metropolice_c24/male_06.mdl"] = "metrocop",
	["models/wn7new/metropolice_c24/male_07.mdl"] = "metrocop",
	["models/wn7new/metropolice_c24/male_08.mdl"] = "metrocop",
	["models/wn7new/metropolice_c24/male_09.mdl"] = "metrocop",
	["models/wn7new/metropolice_c24/male_10.mdl"] = "metrocop",

	["models/willardnetworks/combine/antibody.mdl"] = "overwatch",
	["models/wn/ordinal.mdl"] = "overwatch",
	["models/wn/ota_commander.mdl"] = "overwatch",
	["models/wn/ota_elite.mdl"] = "overwatch",
	["models/wn/ota_elite_summit.mdl"] = "overwatch",
	["models/wn/ota_shotgunner.mdl"] = "overwatch",
	["models/wn/ota_skylegion.mdl"] = "overwatch",
	["models/wn/ota_soldier.mdl"] = "overwatch",
	["models/wn/soldier.mdl"] = "overwatch",
	["models/wn/suppressor.mdl"] = "overwatch",
	["models/wn/wallhammer.mdl"] = "overwatch",
}
-- Format: ["model_path"] = {name = "unique Name", arms = {model = "arms_model_path", skin = 0, body = 0}}
-- The bodygroup thing is a little bit of a mess to setup. -- Check https://gmodwiki.com/Entity:SetBodyGroups for more info.
PLUGIN.modelArmsMap = {
	["models/wn7new/metropolice_c24/female_01.mdl"] = {
		name = "Metro Female 01",
		arms = {
			model = "models/conceptbine_policeforce/conceptpolice_arms1.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/wn7new/metropolice_c24/female_02.mdl"] = {
		name = "Metro Female 02",
		arms = {
			model = "models/conceptbine_policeforce/conceptpolice_arms1.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/wn7new/metropolice_c24/female_03.mdl"] = {
		name = "Metro Female 03",
		arms = {
			model = "models/conceptbine_policeforce/conceptpolice_arms1.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/wn7new/metropolice_c24/female_04.mdl"] = {
		name = "Metro Female 04",
		arms = {
			model = "models/conceptbine_policeforce/conceptpolice_arms1.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/wn7new/metropolice_c24/female_05.mdl"] = {
		name = "Metro Female 05",
		arms = {
			model = "models/conceptbine_policeforce/conceptpolice_arms1.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/wn7new/metropolice_c24/female_06.mdl"] = {
		name = "Metro Female 06",
		arms = {
			model = "models/conceptbine_policeforce/conceptpolice_arms1.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/wn7new/metropolice_c24/male_01.mdl"] = {
		name = "Metro Male 01",
		arms = {
			model = "models/conceptbine_policeforce/conceptpolice_arms1.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/police.mdl"] = {
		name = "Metropolice",
		arms = {
			model = "models/conceptbine_policeforce/conceptpolice_arms1.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/wn7new/metropolice_c24/male_02.mdl"] = {
		name = "Metro Male 02",
		arms = {
			model = "models/conceptbine_policeforce/conceptpolice_arms1.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/wn7new/metropolice_c24/male_03.mdl"] = {
		name = "Metro Male 03",
		arms = {
			model = "models/conceptbine_policeforce/conceptpolice_arms1.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/wn7new/metropolice_c24/male_04.mdl"] = {
		name = "Metro Male 04",
		arms = {
			model = "models/conceptbine_policeforce/conceptpolice_arms1.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/wn7new/metropolice_c24/male_05.mdl"] = {
		name = "Metro Male 05",
		arms = {
			model = "models/conceptbine_policeforce/conceptpolice_arms1.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/wn7new/metropolice_c24/male_06.mdl"] = {
		name = "Metro Male 06",
		arms = {
			model = "models/conceptbine_policeforce/conceptpolice_arms1.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/wn7new/metropolice_c24/male_07.mdl"] = {
		name = "Metro Male 07",
		arms = {
			model = "models/conceptbine_policeforce/conceptpolice_arms1.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/wn7new/metropolice_c24/male_08.mdl"] = {
		name = "Metro Male 08",
		arms = {
			model = "models/conceptbine_policeforce/conceptpolice_arms1.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/wn7new/metropolice_c24/male_09.mdl"] = {
		name = "Metro Male 09",
		arms = {
			model = "models/conceptbine_policeforce/conceptpolice_arms1.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/wn7new/metropolice_c24/male_10.mdl"] = {
		name = "Metro Male 10",
		arms = {
			model = "models/conceptbine_policeforce/conceptpolice_arms1.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/plummy_sh_civ_pro/plummy_pilot_cp.mdl"] = {
		name = "metrocop pilot",
		arms = {
			model = "models/weapons/c_arms_pilot.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/skipp/snipers/combine_urban_sniper.mdl"] = {
		name = "combine urban sniper",
		arms = {
			model = "models/weapons/c_arms_combine.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/conceptbine_policeforce/conceptpolice_nemez.mdl"] = {
		name = "conceptbine nemez",
		arms = {
			model = "models/conceptbine_policeforce/conceptpolice_arms1.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/conceptbine_policeforce/conceptpolice_nemez_pose.mdl"] = {
		name = "conceptbine nemez pose",
		arms = {
			model = "models/conceptbine_policeforce/conceptpolice_arms1.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/conceptbine_policeforce/conceptpolice_wst.mdl"] = {
		name = "conceptbine wst",
		arms = {
			model = "models/conceptbine_policeforce/conceptpolice_arms1.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/conceptbine_policeforce/conceptpolice_wst_pose.mdl"] = {
		name = "conceptbine wst pose",
		arms = {
			model = "models/conceptbine_policeforce/conceptpolice_arms1.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/cfe_ragdoll/cfe_female_ragdoll/cfe_female_01_ragdoll.mdl"] = {
		name = "cfe female 01",
		arms = {
			model = "models/cfe_pm/cfe_hands/cfe_hands.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/cfe_ragdoll/cfe_male_ragdoll/cfe_male_01_ragdoll.mdl"] = {
		name = "cfe male 01",
		arms = {
			model = "models/cfe_pm/cfe_hands/cfe_hands.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/skipp/snipers/combine_urban_sniper_cloakless.mdl"] = {
		name = "combine urban sniper cloakless",
		arms = {
			model = "models/weapons/c_arms_combine.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/willardnetworks/combine/antibody.mdl"] = {
		name = "Willard antibody",
		arms = {
			model = "models/weapons/c_arms_combine.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/wn/ordinal.mdl"] = {
		name = "Willard ordinal",
		arms = {
			model = "models/weapons/c_arms_combine.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/wn/ota_commander.mdl"] = {
		name = "Willard ota commander",
		arms = {
			model = "models/weapons/c_arms_combine.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/wn/ota_elite.mdl"] = {
		name = "Willard ota elite",
		arms = {
			model = "models/weapons/c_arms_combine.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/wn/ota_elite_summit.mdl"] = {
		name = "Willard ota elite summit",
		arms = {
			model = "models/weapons/c_arms_combine.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/wn/ota_shotgunner.mdl"] = {
		name = "Willard ota shotgunner",
		arms = {
			model = "models/weapons/c_arms_combine.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/wn/ota_skylegion.mdl"] = {
		name = "Willard ota skylegion",
		arms = {
			model = "models/weapons/c_arms_combine.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/wn/ota_soldier.mdl"] = {
		name = "Willard ota soldier",
		arms = {
			model = "models/weapons/c_arms_combine.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/wn/soldier.mdl"] = {
		name = "Willard soldier",
		arms = {
			model = "models/weapons/c_arms_combine.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/wn/suppressor.mdl"] = {
		name = "Willard suppressor",
		arms = {
			model = "models/weapons/c_arms_combine.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/wn/wallhammer.mdl"] = {
		name = "Willard wallhammer",
		arms = {
			model = "models/weapons/c_arms_combine.mdl",
			skin = 0,
			body = "00000000"
		}
	},
	["models/hecu_warrior77_pm.mdl"] = {
		name = "cultist",
		arms = {
			model = "models/hand_cultist_1.mdl",
			skin = 0,
			body = "0"
		}
	}
}

local function RegisterHands(name, model, arms)
	player_manager.AddValidModel(name, model)
	player_manager.AddValidHands(name, arms.model, arms.skin or 0, arms.body or "00000000")
end

function PLUGIN:RegisterModels()
	for model, animClass in pairs(self.modelClassMap) do
		ix.anim.SetModelClass(model, animClass)

		local citizen = model:match("^models/willardnetworks/citizens/(.+)%.mdl$")
		local metro = model:match("^models/wn7new/metropolice_c24/(.+)$")

		if citizen then
			local playerModel = "models/wnpm_citizens/" .. citizen .. ".mdl"
			ix.anim.SetModelClass(playerModel, "player")
			RegisterHands("Willard Citizen " .. citizen, playerModel, {model = "models/weapons/c_arms_citizen.mdl"})
		elseif metro then
			ix.anim.SetModelClass("models/wn7new/metropolice_rebel_c24/" .. metro, animClass)
		end
	end

	for model, data in pairs(self.modelArmsMap) do
		RegisterHands(data.name, model, data.arms)

		local metro = model:match("^models/wn7new/metropolice_c24/(.+)$")
		if metro then
			RegisterHands("Rebel " .. data.name, "models/wn7new/metropolice_rebel_c24/" .. metro, data.arms)
		end
	end

	for _, client in ipairs(player.GetAll()) do
		local model = client:GetModel()
		if isstring(model) and client.ixAnimModelClass ~= ix.anim.GetModelClass(model) then
			hook.Run("PlayerModelChanged", client, model, model)
		end
	end
end

function PLUGIN:OnLoaded()
	self:RegisterModels()
end

if SERVER then
	util.AddNetworkString("ixRunModelLoadData")
else
	net.Receive("ixRunModelLoadData", function()
		PLUGIN:RegisterModels()
	end)
end
ix.command.Add("ReloadAnims", {
	description = "Reload animation classes and c_arms.",
	superAdminOnly = true,
	OnRun = function(self, client)
		PLUGIN:RegisterModels()

		if SERVER then
			net.Start("ixRunModelLoadData")
			net.Broadcast()
		end

		client:ChatPrint("Reloaded animation data on both server and clients.")
	end,
	OnCheckAccess = function(self, client)
		if client:IsAdmin() then return true else return false end
	end
})
