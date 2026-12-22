-- I apologise for the amount of loops in all of this lol, also for the lack of comments, i tend to change my code a lot.
local PLUGIN = PLUGIN
PLUGIN.TempStored = PLUGIN.TempStored or {}

-- if no separator then just seperate at spaces
local function GetVoiceCommands(text, class, separator)
	local strings = string.Explode(separator or " ", text)
	local finaltable = {}
	local usedkeys = {}

	for k, v in ipairs(strings) do
		if usedkeys[k] then continue end

		v = string.Trim(v)

		local info = Schema.voices.Get(class, v)

		if !info then
			if !separator then
				local combiner
				local temp = {}

				for i = k, #strings do
					combiner = combiner and combiner .. " " .. strings[i] or strings[i]

					info = Schema.voices.Get(class, combiner)

					temp[i] = true

					if info then
						usedkeys = temp
						break
					end
				end
			end
		end
		table.insert(finaltable, !info and {text = v} or table.Copy(info))
	end
	return finaltable
end

local function ExperimentalFormatting(stringtabl)
	local carry
	-- carry like in mathematical equations :)
	-- the point of the carry is to move question marks or exclamation marks to the end of the text
	for k, v in ipairs(stringtabl) do
		local before, after = stringtabl[k - 1] and k - 1, stringtabl[k + 1] and k + 1

		-- if we are not a voice command, check if we have someone before us, cuz if we do and they are a voice command than only they can have the carry symbol set
		if !v.sound then
			if before and carry and stringtabl[before].sound and string.sub(stringtabl[before].text, #stringtabl[before].text, #stringtabl[before].text) != "," then
				local text = stringtabl[before].text
				stringtabl[before].text = string.SetChar(text, #text, carry)
				carry = nil
			end
			-- we only want voice commands to be corrected
			continue
		end

		-- if there is a string before us adjust the casing of our first letter according to the before's symbol
		if before then
			local sub = string.sub(stringtabl[before].text, #stringtabl[before].text, #stringtabl[before].text)
			local case = string.lower(string.sub(v.text, 1, 1))

			if sub == "!" or sub == "." or sub == "?" then
				case = string.upper(string.sub(v.text, 1, 1))
			end

			v.text = string.SetChar(v.text, 1, case)
		end

		-- if there is a string after us adjust our symbol to their casing. if they are a vc always adjust to comma, if they are not, check if the message starts with a lower casing letter, indicating a conntinuation of the sentence
		if after then
			local firstletterafter = string.sub(stringtabl[after].text, 1, 1)
			local endsub = string.sub(v.text, #v.text, #v.text)

			if stringtabl[after].sound or string.match(firstletterafter, "%l") then
				if endsub == "!" or endsub == "." or endsub == "?" then
					v.text = string.SetChar(v.text, #v.text, ",")
					if stringtabl[after].sound and endsub != "." then
						carry = carry == nil and endsub or carry
					end
				end
			end
		end

		-- we are a vc so we can also set the carry to us
		if carry then
			if !after then
				v.text = string.SetChar(v.text, #v.text, carry) 
				carry = nil
				continue
			end
		end
	end
	return stringtabl
end

function Schema:PlayerMessageSend(speaker, chatType, text, anonymous, receivers, rawText)
	if not speaker then return end
	if not speaker:GetCharacter() then return end

	local separator = ix.config.Get("separatorVC", "") ~= "" and ix.config.Get("separatorVC") or nil
	local classList = self.voices.GetClass(speaker)

	local snd = speaker:GetRoleData("radioOff","NPC_MetroPolice.Radio.Off")

	if chatType == "ic" or chatType == "w" or chatType == "y" or chatType == "dispatch" or (ix.config.Get("radioVCAllow", true) and chatType == "radio") then
		for _, className in ipairs(classList) do
			-- Simple single-command VC
			local info = self.voices.Get(className, rawText)
			if info then
				local volume = (chatType == "w" and 60) or (chatType == "y" and 150) or 80

				if info.sound then
					local sounds = {info.sound}

					if speaker:IsCombine() and not info.global then
						speaker.bTypingBeep = nil
						table.insert(sounds, snd)
					end

					if info.global then
						netstream.Start(nil, "PlaySound", info.sound)
					else
						ix.util.EmitQueuedSounds(speaker, sounds, nil, nil, volume)
					end
				end

				if speaker:IsCombine() and chatType ~= "radio" then
					return "<:: " .. info.text .. " ::>"
				else
					return info.text
				end
			end

			-- Multi-line VC
			local texts = GetVoiceCommands(rawText, className, separator)
			if ix.config.Get("experimentalModeVC", false) == true then
				texts = ExperimentalFormatting(texts)
			end

			local completetext = nil
			local sounds = {}
			local isGlobal = false

			for k, entry in ipairs(texts) do
				if entry.sound then
					table.insert(sounds, entry.sound)
					if entry.global then isGlobal = true end
				end
				completetext = completetext and completetext .. " " .. entry.text or entry.text
			end

			if not table.IsEmpty(sounds) then
				local volume = (chatType == "w" and 60) or (chatType == "y" and 150) or 80

				if speaker:IsCombine() and not isGlobal then
					speaker.bTypingBeep = nil
					table.insert(sounds, snd)
				end

				if isGlobal then
					netstream.Start(nil, "PlayQueuedSound", nil, sounds, nil, nil, volume)
				else
					ix.util.EmitQueuedSounds(speaker, sounds, nil, 0.1, volume) -- reduced delay
				end

				if chatType == "radio" then
					local radioVol = ix.config.Get("radioVCVolume", 60)
					if ix.config.Get("radioVCClientOnly", false) then
						netstream.Start(receivers, "PlayQueuedSound", nil, sounds, nil, nil, radioVol)
					else
						for _, v in ipairs(receivers) do
							if v ~= speaker then
								ix.util.EmitQueuedSounds(v, sounds, nil, 0.1, radioVol)
							end
						end
					end
				end

				text = completetext
				PLUGIN.TempStored[CurTime()] = text

				if speaker:IsCombine() and chatType ~= "radio" then
					return "<:: " .. text .. " ::>"
				end

				return text
			end
		end

		-- Combine with no match but fallback needed
		if speaker:IsCombine() and chatType ~= "radio" then
			return "<:: " .. text .. " ::>"
		end
	end

	if chatType == "radio_eavesdrop" and PLUGIN.TempStored[CurTime()] then
		text = PLUGIN.TempStored[CurTime()]
		PLUGIN.TempStored[CurTime()] = nil
	end

	return text
end

netstream.Hook("PlayerChatTextChanged", function(client, key)
	local snd = client:GetRoleData("radioOn","NPC_MetroPolice.Radio.On")

	if (client:IsCombine() and !client.bTypingBeep
	and (key == "y" or key == "w" or key == "r" or key == "t")) then
		client:EmitSound(snd)

		client.bTypingBeep = true
	end
end)

netstream.Hook("PlayerFinishChat", function(client)
	local snd = client:GetRoleData("radioOff","NPC_MetroPolice.Radio.Off")

	if (client:IsCombine() and client.bTypingBeep) then
		client:EmitSound(snd)

		client.bTypingBeep = nil
	end
end)