FACTION.name = "Citizen"
FACTION.description = "Most keep their heads down. Work the shifts. Eat the rations. Wait for curfew. But not all. Some pass messages under the table. Some dig tunnels behind the walls. Some just listen, waiting for the right time to act. From the looks of it though, you have already made your choice."
FACTION.color = Color(150, 125, 100, 255)
FACTION.models = {
	"models/wnpm_citizens/female_05.mdl",
	"models/wnpm_citizens/female_04.mdl",
	"models/wnpm_citizens/female_02.mdl",
	"models/wnpm_citizens/female_03.mdl",
	"models/wnpm_citizens/female_01.mdl",
	"models/wnpm_citizens/female_06.mdl",
	"models/wnpm_citizens/male_01.mdl",
	"models/wnpm_citizens/male_02.mdl",
	"models/wnpm_citizens/male_03.mdl",
	"models/wnpm_citizens/male_04.mdl",
	"models/wnpm_citizens/male_05.mdl",
	"models/wnpm_citizens/male_06.mdl",
	"models/wnpm_citizens/male_07.mdl",
	"models/wnpm_citizens/male_08.mdl",
	"models/wnpm_citizens/male_09.mdl",
	"models/wnpm_citizens/male_10.mdl"
}
FACTION.isDefault = true

function FACTION:OnCharacterCreated(client, character)
	local id = Schema:ZeroNumber(math.random(1, 99999), 5)
	local inventory = character:GetInventory()

	character:SetData("cid", id)

	inventory:Add("suitcase", 1)
	inventory:Add("citsuniform_rebel1",1)
	inventory:Add("citspants_rebel1",1)
	inventory:Add("citsgloves_fingerless",1)
	inventory:Add("citsshoes_military",1)
	inventory:Add("citshat_beanie",1)
end

FACTION.isGloballyRecognized = true

FACTION_CITIZEN = FACTION.index
