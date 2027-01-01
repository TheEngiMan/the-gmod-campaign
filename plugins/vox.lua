PLUGIN.name = "VOX Announcements"
PLUGIN.description = "Plays a sign-in tone and VOX word clips for everyone on the server."

local messageName = "ixVoxAnnouncement"
local missingWordDelay = 0.25
local wordOverlap = 0.3
local playAnnouncement

if (SERVER) then
	util.AddNetworkString(messageName)

	local wordClips = {}
	local toneClips = {}
	local formats = {wav = true, mp3 = true, ogg = true}
	local durations = {}
	local queuedUntil = 0

	local function IndexClips(folder, clips, pattern)
		-- The Campaign content pack supplies these files to the server and clients.
		for _, fileName in ipairs(file.Find(folder .. "*", "GAME") or {}) do
			local name, extension = fileName:lower():match("^%s*(.-)%s*%.(%w+)$")
			if (formats[extension] and name:match(pattern) and not clips[name]) then
				clips[name] = folder .. fileName
			end
		end
	end

	IndexClips("sound/vox/", wordClips, ".+")
	IndexClips("sound/signins/", toneClips, "^tone%d%-%d$")

	function playAnnouncement(tone, message)
		if (not tone:match("^%d%d$") or not message:find("%S")) then
			return "Usage: /vox <tone> <message>"
		end

		local toneName = "tone" .. tone:sub(1, 1) .. "-" .. tone:sub(2)
		local tonePath = toneClips[toneName] or wordClips[toneName]
		if (not tonePath) then
			return "VOX tone " .. tone .. " is unavailable."
		end

		if (message:utf8len() > ix.config.Get("chatMax", 256)) then
			return "This VOX message exceeds the chat length limit."
		end

		local now = RealTime()
		if (queuedUntil - now >= 15) then
			return "The VOX queue is full. Try again shortly."
		end

		local clips = {tonePath}
		local hasMatchingWord = false
		for word in message:lower():gmatch("%S+") do
			local normalized = word:match("^%p*(.-)%p*$")
			local clip = wordClips[word] or wordClips[normalized]
			if (clip) then
				clips[#clips + 1] = clip
				hasMatchingWord = true
			elseif (normalized ~= "") then
				-- An empty clip path represents one missing word.
				clips[#clips + 1] = ""
			end
		end

		-- Keep the latest finish time since a short word can end before an earlier one.
		local duration, nextStart = 0, 0
		for index, path in ipairs(clips) do
			if (path == "") then
				duration = duration + missingWordDelay
				nextStart = duration
			else
				if (not durations[path]) then
					local length = SoundDuration(path:sub(7))
					durations[path] = length > 0 and length or 2
				end

				local length = durations[path]
				local overlap = index == 1 and 0 or wordOverlap
				duration = math.max(duration, nextStart + length + 0.05)
				nextStart = nextStart + math.max(0, length - overlap) + 0.05
			end
		end
		queuedUntil = math.max(queuedUntil, now) + duration

		net.Start(messageName)
		net.WriteString(message)
		net.WriteUInt(#clips, 16)
		for _, path in ipairs(clips) do
			net.WriteString(path)
		end
		net.Broadcast()

		if (not hasMatchingWord) then
			return "No matching VOX words were found."
		end
	end
else
	local chatType = "voxannouncement"

	ix.chat.Register(chatType, {
		color = Color(255, 150, 0),
		font = "ixCampaignChatRadio",
		OnChatAdd = function(self, speaker, text)
			chat.AddText(self.color, text)
		end
	})

	local queue = {}
	local first, last = 1, 0
	local activeChannels = {}
	local previousChannel, previousIsTone, nextChannel, nextIsTone
	local loading = false
	local pendingPause, resumeAt = 0, 0

	local function CanStartNext(now)
		if (not IsValid(nextChannel) or pendingPause > 0 or now < resumeAt) then return false end
		if (not next(activeChannels)) then return true end
		if (nextIsTone or previousIsTone) then return false end
		if (not activeChannels[previousChannel]) then return true end

		local length = previousChannel:GetLength()
		return length > 0 and length - previousChannel:GetTime() <= wordOverlap
	end

	local function AdvancePlayback()
		local now = RealTime()
		for channel in pairs(activeChannels) do
			if (not IsValid(channel) or channel:GetState() == GMOD_CHANNEL_STOPPED) then
				activeChannels[channel] = nil
			end
		end

		if (not next(activeChannels) and pendingPause > 0) then
			resumeAt = math.max(resumeAt, now) + pendingPause
			pendingPause = 0
		end

		if (CanStartNext(now)) then
			previousChannel, previousIsTone = nextChannel, nextIsTone
			activeChannels[previousChannel] = true
			nextChannel = nil
			previousChannel:Play()
		end

		if (loading or IsValid(nextChannel)) then return end

		while (queue[first] and queue[first].path == "") do
			pendingPause = pendingPause + missingWordDelay
			queue[first] = nil
			first = first + 1
		end

		local clip = queue[first]
		if (not clip) then
			if (not next(activeChannels) and pendingPause == 0 and now >= resumeAt) then
				first, last = 1, 0
				previousChannel = nil
				hook.Remove("Think", messageName)
			end
			return
		end

		-- Preload one clip while the current one plays to keep the gap short.
		queue[first] = nil
		first = first + 1
		loading = true
		nextIsTone = clip.isTone
		sound.PlayFile(clip.path, "noplay", function(channel)
			nextChannel = channel
			loading = false
		end)
	end

	net.Receive(messageName, function()
		local message = net.ReadString()
		for i = 1, net.ReadUInt(16) do
			last = last + 1
			queue[last] = {path = net.ReadString(), isTone = i == 1}
		end
		hook.Add("Think", messageName, AdvancePlayback)
		ix.chat.Send(nil, chatType, message)
	end)
end

ix.command.Add("Vox", {
	description = "Play a VOX tone and announcement for everyone on the server.",
	arguments = {ix.type.string, ix.type.text},
	OnRun = function(self, client, tone, message)
		if (SERVER) then
			return playAnnouncement(tone, message)
		end
	end
})
