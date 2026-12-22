local PLUGIN = PLUGIN
PLUGIN.pendingIntros = PLUGIN.pendingIntros or {}

util.AddNetworkString("ixCharacterIntroStart")
util.AddNetworkString("ixCharacterIntroFinish")
util.AddNetworkString("ixCharacterIntroResult")

if (file.Exists(PLUGIN.introVideoPath, "GAME")) then
	resource.AddSingleFile(PLUGIN.introVideoPath)
end

local function ClearIntro(client)
	local intro = PLUGIN.pendingIntros[client]
	PLUGIN.pendingIntros[client] = nil

	if (intro) then
		timer.Remove("ixCharacterIntro." .. intro.id)
	end

	return intro
end

local function FinishIntro(client, loadCharacter)
	local intro = ClearIntro(client)
	if (not intro or not IsValid(client)) then
		return
	end

	local loaded = loadCharacter and ix.char.Load(client, intro.id)

	net.Start("ixCharacterIntroResult")
		net.WriteUInt(intro.id, 32)
		net.WriteBool(loaded == true)
	net.Send(client)
end

function PLUGIN:PreCharacterCreationResponse(client, character)
	if (self.pendingIntros[client] or not ix.config.Get("characterIntroEnabled", false)) then
		return
	end

	local url = string.Trim(ix.config.Get("characterIntroURL", "bundled"))
	if (url == "bundled") then
		if (not file.Exists(self.introVideoPath, "GAME")) then
			return
		end
	elseif (#url > 8192 or not url:match("^https?://[^/?#]+") or url:find("[%s%c\\]")) then
		return
	end

	if (hook.Run("CanPlayerUseCharacter", client, character) == false) then
		return
	end

	local id = character:GetID()
	local limit = math.floor(math.Clamp(ix.config.Get("characterIntroMaxSeconds", 300), 1, 1800))
	local intro = {id = id}
	self.pendingIntros[client] = intro

	-- The client normally requests its spawn during the outro. This also releases a stalled client.
	timer.Create("ixCharacterIntro." .. id, self.introLoadTimeout + limit, 1, function()
		if (self.pendingIntros[client] == intro) then
			FinishIntro(client, true)
		end
	end)

	-- Send the offer before Helix acknowledges creation so the client can defer its automatic load.
	net.Start("ixCharacterIntroStart")
		net.WriteUInt(id, 32)
		net.WriteString(url)
		net.WriteUInt(limit, 16)
	net.Send(client)
end

function PLUGIN:CanPlayerUseCharacter(client)
	if (self.pendingIntros[client]) then
		return false, "@characterIntroInProgress"
	end
end

function PLUGIN:CanPlayerCreateCharacter(client)
	if (self.pendingIntros[client]) then
		return false, "characterIntroInProgress"
	end
end

function PLUGIN:PreCharacterDeleted(client, character)
	local intro = self.pendingIntros[client]
	if (intro and intro.id == character:GetID()) then
		FinishIntro(client, false)
	end
end

function PLUGIN:PlayerDisconnected(client)
	ClearIntro(client)
end

function PLUGIN:FinishPendingIntros()
	for client in pairs(self.pendingIntros) do
		FinishIntro(client, true)
	end
end

PLUGIN.OnUnload = PLUGIN.FinishPendingIntros

net.Receive("ixCharacterIntroFinish", function(length, client)
	local intro = PLUGIN.pendingIntros[client]
	if (intro and length == 32 and net.ReadUInt(32) == intro.id) then
		FinishIntro(client, true)
	end
end)
