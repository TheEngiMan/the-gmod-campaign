local PLUGIN = PLUGIN
local masterVolume = GetConVar("volume")
local skipHold = 1
local transitionTime = 1
local spawnSyncTimeout = 2

local playerHTML = [[
<!doctype html>
<html lang="en">
<head>
	<meta charset="utf-8">
	<style>
		html, body { margin: 0; width: 100%; height: 100%; overflow: hidden; background: black; }
		video { display: block; width: 100%; height: 100%; object-fit: contain; }
	</style>
</head>
<body>
	<video id="introVideo" playsinline></video>
	<script>
		var video = document.getElementById("introVideo");

		function playIntro(options) {
			video.addEventListener("playing", function () { cutscene.playing(); });
			video.addEventListener("ended", function () { cutscene.ending(); });
			video.addEventListener("error", function () { cutscene.failed(); });
			video.volume = options.volume;
			video.src = options.url;

			var playback = video.play();
			if (playback) {
				playback.catch(function () { cutscene.failed(); });
			}

			function checkEnding() {
				var remaining = video.duration - video.currentTime;
				if (video.currentTime > 0 && isFinite(remaining) && remaining <= options.transitionTime) {
					cutscene.ending();
				} else if (!video.ended && !video.error) {
					requestAnimationFrame(checkEnding);
				}
			}

			requestAnimationFrame(checkEnding);
		}

		function fadeIntroAudio(seconds) {
			var volume = video.volume;
			var startedAt = performance.now();

			function update(now) {
				var progress = Math.max(0, Math.min(1, (now - startedAt) / (seconds * 1000)));
				video.volume = volume * (1 - progress);
				if (progress < 1) {
					requestAnimationFrame(update);
				}
			}

			requestAnimationFrame(update);
		}
	</script>
</body>
</html>
]]

local function SetBackgroundVolume(intro, level)
	for channel, volume in pairs(intro.mutedChannels) do
		if (IsValid(channel)) then
			channel:SetVolume(volume * level)
		end
	end
end

local function RestoreAudio(intro)
	if (not intro.mutedChannels) then
		return
	end

	RunConsoleCommand("soundfade", "0", "0", "0", "0")
	SetBackgroundVolume(intro, 1)
	intro.mutedChannels = nil

	if (IsValid(intro.pausedChannel) and IsValid(intro.menu) and not intro.menu:IsClosing()) then
		intro.pausedChannel:Play()
	end
end

local function RemoveIntro(intro)
	if (PLUGIN.activeIntro == intro) then
		PLUGIN.activeIntro = nil
	end

	RestoreAudio(intro)
	if (IsValid(intro.panel)) then
		intro.panel:Remove()
	end
end

local function MuteChannel(intro, channel)
	if (IsValid(channel) and intro.mutedChannels[channel] == nil) then
		intro.mutedChannels[channel] = channel:GetVolume()
		channel:SetVolume(0)
	end
end

local function MuteBackgroundAudio(intro)
	local menu = intro.menu
	if (IsValid(menu) and IsValid(menu.channel) and intro.pausedChannel ~= menu.channel) then
		intro.pausedChannel = menu.channel
		menu.channel:Pause()
	end

	local client = LocalPlayer()
	if (IsValid(client)) then
		MuteChannel(intro, client.ambientMusicChannel)
		if (client.radioStations) then
			for _, channel in pairs(client.radioStations) do
				MuteChannel(intro, channel)
			end
		end
	end

	local globalMusic = ix.plugin.Get("globalmusic")
	if (globalMusic) then
		MuteChannel(intro, globalMusic.musicChannel)
	end
end

local function BeginOutro(intro, now)
	if (intro.outroAt) then return end

	if (intro.playbackDeadline and IsValid(intro.video)) then
		intro.outroAt = now
		intro.video:RunJavascript("fadeIntroAudio(" .. transitionTime .. ");")
	else
		intro.outroAt = now - transitionTime
	end
end

local function RequestSpawn(intro, message)
	if (PLUGIN.activeIntro ~= intro or intro.finishSent or intro.spawnedAt) then
		return
	end

	BeginOutro(intro, RealTime())
	if (message) then
		chat.AddText(Color(235, 155, 90), "[Cutscene] " .. message)
	end

	intro.finishSent = true
	net.Start("ixCharacterIntroFinish")
		net.WriteUInt(intro.id, 32)
	net.SendToServer()
end

local function RevealWorld(intro, now)
	intro.revealAt = now
	RunConsoleCommand("soundfade", "100", "0", "0", tostring(transitionTime))
	if (IsValid(intro.menu)) then
		intro.menu:Remove()
	end

	intro.panel:SetMouseInputEnabled(false)
	intro.panel:SetKeyboardInputEnabled(false)
end

local function OpenIntro(intro)
	local panel = vgui.Create("EditablePanel")
	intro.panel = panel
	intro.menu = ix.gui.characterMenu
	intro.mutedChannels = {}
	-- Fade the Source mixer without changing the user's volume or the browser's audio.
	RunConsoleCommand("soundfade", "100", tostring(PLUGIN.introLoadTimeout + intro.limit + 12), "0", "0")
	MuteBackgroundAudio(intro)

	panel:SetSize(ScrW(), ScrH())
	panel:SetPos(0, 0)
	panel:MakePopup()
	panel:SetCursor("blank")
	panel:SetDrawOnTop(true)
	panel.Paint = function(_, width, height)
		if (intro.revealAt) then
			return
		end

		surface.SetDrawColor(0, 0, 0, 255)
		surface.DrawRect(0, 0, width, height)
	end

	function panel:OnKeyCodePressed()
		intro.showSkipHint = true
	end
	panel.OnMousePressed = panel.OnKeyCodePressed

	function panel:PaintOver(width, height)
		if (intro.outroAt) then
			local now = RealTime()
			local opacity = intro.revealAt and (1 - (now - intro.revealAt) / transitionTime)
				or (now - intro.outroAt) / transitionTime
			surface.SetDrawColor(0, 0, 0, 255 * math.Clamp(opacity, 0, 1))
			surface.DrawRect(0, 0, width, height)
			return
		end

		if (not intro.showSkipHint and not intro.holdStarted) then
			return
		end

		local margin = math.max(24, ScreenScale(12))
		local x, y = width - margin, height - margin
		local size = math.max(28, ScreenScale(17))
		local progress = intro.holdStarted and (RealTime() - intro.holdStarted) / skipHold
		ix.util.DrawActionRing(x - size, y - size, size, progress)
		draw.SimpleTextOutlined(L("characterIntroSkip"), "ixSmallFont", x - size - 8, y - size / 2,
			color_white, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER, 1, color_black)
	end

	function panel:OnRemove()
		if (PLUGIN.activeIntro == intro) then
			PLUGIN.activeIntro = nil
			RestoreAudio(intro)
		end
	end

	local video = panel:Add("DHTML")
	intro.video = video
	video:Dock(FILL)
	video:SetAllowLua(false)
	video:SetMouseInputEnabled(false)
	video:SetKeyboardInputEnabled(false)

	local loadDeadline = RealTime() + PLUGIN.introLoadTimeout
	local responseDeadline = loadDeadline + intro.limit + 10

	function video:OnDocumentReady()
		if (intro.documentReady or intro.finishSent or intro.spawnedAt or PLUGIN.activeIntro ~= intro) then
			return
		end

		intro.documentReady = true
		self:AddFunction("cutscene", "playing", function()
			intro.playbackDeadline = intro.playbackDeadline or (RealTime() + intro.limit)
		end)
		self:AddFunction("cutscene", "ending", function()
			RequestSpawn(intro)
		end)
		self:AddFunction("cutscene", "failed", function()
			RequestSpawn(intro, "The intro could not be played.")
		end)

		local url = intro.url
		if (url == "bundled") then
			local data = file.Read(PLUGIN.introVideoPath, "GAME")
			if (not data or data == "") then
				RequestSpawn(intro, "The bundled intro video is missing on this client.")
				return
			end

			-- Pass the WebM bytes to Chromium with the media type intact.
			url = "data:video/webm;base64," .. util.Base64Encode(data, true)
		end

		local volume = masterVolume and math.Clamp(masterVolume:GetFloat(), 0, 1) or 1
		self:RunJavascript("playIntro(" .. util.TableToJSON({
			url = url, volume = volume, transitionTime = transitionTime
		}) .. ");")
	end

	function panel:Think()
		MuteBackgroundAudio(intro)

		local now = RealTime()
		local isBlack = intro.outroAt and now >= intro.outroAt + transitionTime
		if (isBlack and IsValid(video)) then
			video:Remove()
		end

		if (intro.revealAt) then
			local progress = math.Clamp((now - intro.revealAt) / transitionTime, 0, 1)
			SetBackgroundVolume(intro, progress)
			if (progress >= 1) then
				RemoveIntro(intro)
			end
		elseif (intro.spawnedAt) then
			BeginOutro(intro, now)
			if (not isBlack) then return end

			local client = LocalPlayer()
			local character = IsValid(client) and client:GetCharacter()
			-- The server confirms the spawn before the client's player state necessarily updates.
			if (now >= intro.spawnedAt + spawnSyncTimeout
				or (character and character:GetID() == intro.id and client:Alive())) then
				RevealWorld(intro, now)
			end
		elseif (now >= responseDeadline) then
			RemoveIntro(intro)
		elseif (intro.finishSent) then
			return
		elseif (intro.playbackDeadline and now >= intro.playbackDeadline - transitionTime) then
			RequestSpawn(intro)
		elseif (not intro.playbackDeadline and now >= loadDeadline) then
			RequestSpawn(intro, "The intro took too long to load.")
		elseif (ix.util.UpdateEnterHold(intro, now, skipHold)) then
			RequestSpawn(intro)
		end
	end

	video:SetHTML(playerHTML)
end

net.Receive("ixCharacterIntroStart", function()
	PLUGIN.introOffer = {
		id = net.ReadUInt(32),
		url = net.ReadString(),
		limit = net.ReadUInt(16)
	}
end)

function PLUGIN:ShouldDeferNewCharacterLoad(id)
	local intro = self.introOffer
	if (not intro or intro.id ~= id) then
		return
	end

	self.introOffer = nil
	if (self.activeIntro) then
		RemoveIntro(self.activeIntro)
	end

	self.activeIntro = intro
	OpenIntro(intro)
	return true
end

net.Receive("ixCharacterIntroResult", function()
	local id = net.ReadUInt(32)
	local loaded = net.ReadBool()

	if (PLUGIN.introOffer and PLUGIN.introOffer.id == id) then
		PLUGIN.introOffer = nil
	end

	local intro = PLUGIN.activeIntro
	if (not intro or intro.id ~= id) then
		return
	end

	if (not loaded or not IsValid(intro.panel)) then
		RemoveIntro(intro)
		return
	end

	intro.spawnedAt = RealTime()
end)

function PLUGIN:CanPlayAmbientMusic()
	if (self.activeIntro and self.activeIntro.mutedChannels) then
		return false
	end
end

function PLUGIN:OnScreenSizeChanged()
	local intro = self.activeIntro
	if (intro and IsValid(intro.panel)) then
		intro.panel:SetSize(ScrW(), ScrH())
	end
end

function PLUGIN:OnUnload()
	self.introOffer = nil
	if (self.activeIntro) then
		RemoveIntro(self.activeIntro)
	end
end
