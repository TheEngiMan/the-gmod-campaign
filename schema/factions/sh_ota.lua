FACTION.name = "Overwatch Transhuman Arm"
FACTION.description = "Steel and blood, wired together until nothing’s left but protocol. OTA don’t walk--they sweep. Rooms, streets, cities. You don’t fight them. You avoid them. Or you don’t live long enough to try."
FACTION.color = Color(150, 50, 50, 255)
FACTION.weapons = {"ix_stunstick", "rappel_gear"}
FACTION.models = {"models/combine_soldier.mdl"}
FACTION.isDefault = false
FACTION.isGloballyRecognized = true
FACTION.canAddWaypoints = true
FACTION.canRemoveWaypoints = true
FACTION.canUpdateWaypoints = true
FACTION.canSeeWaypoints = true

FACTION.runSounds = {[0] = "NPC_CombineS.RunFootstepLeft", [1] = "NPC_CombineS.RunFootstepRight"}

function FACTION:OnCharacterCreated(client, character)
	local inventory = character:GetInventory()

	inventory:Add("pistol", 1)
	inventory:Add("pistolammo", 2)

	inventory:Add("ar2", 1)
	inventory:Add("ar2ammo", 2)
end

function FACTION:GetDefaultName(client)
	return "OTA:ECHO-OWS." .. Schema:ZeroNumber(math.random(1, 99999), 5), true
end

function FACTION:OnTransferred(character)
	character:SetName(self:GetDefaultName())
	character:SetModel(self.models[1])
end

function FACTION:OnNameChanged(client, oldValue, value)
	local character = client:GetCharacter()
end

FACTION_OTA = FACTION.index
