ITEM.name = "Handheld Radio"
ITEM.model = Model("models/willardnetworks/skills/handheld_radio.mdl")
ITEM.description = "A properly made handheld radio supporting analog and digital frequencies."

function ITEM:OnInstanced()
	self:SetData("qt", {{}, {}, {}})
	self:UpdateChannel()
end

function ITEM:UpdateChannel()
	local client = self:GetOwner()
	local oldChannel = client and self:GetChannel()

	local zone, channel = self:GetData("zone", 1), self:GetData("ch", 1)
	local qt = self:GetData("qt", {{}, {}, {}})
	self:SetData("channel", "freq_"..zone.."_"..channel.."_"..(qt[zone][channel] or channel))

	if (client and self:GetChannel() != oldChannel) then
		ix.radio:RemoveListenerFromChannel(client, oldChannel)
		ix.radio:AddListenerToChannel(client, self:GetChannel())
	end
end

function ITEM:GetChannel(bForce)
	if (bForce or self:GetData("enabled")) then
		return self:GetData("channel")
	else
		return false
	end
end

ITEM.functions.zone = {
	name = "Set Zone",
	isMulti = true,
	multiOptions = function(item, player)
		local zones = {}
		for i = 1, 3 do
			zones[i] = {name = i, data = {i}}
		end

		return zones
	end,
	OnRun = function(item, data)
		local zone = istable(data) and data[1]
		if not isnumber(zone) or zone < 1 or zone > 3 or zone % 1 ~= 0 then return false end
		item:SetData("zone", zone)
		item:UpdateChannel()

		return false
	end,
	OnCanRun = function(item)
		return !IsValid(item.entity)
	end
}

ITEM.functions.channel = {
	name = "Set Channel",
	isMulti = true,
	multiOptions = function(item, player)
		local channels = {}
		for i = 1, 16 do
			channels[i] = {name = i, data = {i}}
		end

		return channels
	end,
	OnRun = function(item, data)
		local channel = istable(data) and data[1]
		if not isnumber(channel) or channel < 1 or channel > 16 or channel % 1 ~= 0 then return false end
		item:SetData("ch", channel)
		item:UpdateChannel()

		return false
	end,
	OnCanRun = function(item)
		return !IsValid(item.entity)
	end
}

ITEM.functions.qt = {
	name = "Set QT/DQT",
	OnClick = function(item)
		local zone, channel = item:GetData("zone", 1), item:GetData("ch", 1)
		local max = zone == 1 and 16 or 99
		local text = zone == 1 and "QT Tone" or "DQT Code"

		local qt = item:GetData("qt", {{}, {}, {}})
		Derma_StringRequest(text, "What would you like to set the "..text.." to? 1-"..max, qt[zone][channel] or channel,
		function(newQT)
			newQT = tonumber(newQT)
			if (not newQT or newQT < 1 or newQT > max or newQT % 1 ~= 0) then return end

			net.Start("ixInventoryAction")
				net.WriteString("qt")
				net.WriteUInt(item.id, 32)
				net.WriteUInt(item.invID, 32)
				net.WriteTable({newQT})
			net.SendToServer()
		end)
		return false
	end,
	OnRun = function(item, data)
		local zone, channel = item:GetData("zone", 1), item:GetData("ch", 1)
		local max = zone == 1 and 16 or 99
		local tone = istable(data) and tonumber(data[1])
		if not tone or tone < 1 or tone > max or tone % 1 ~= 0 then return false end

		local qt = item:GetData("qt", {{}, {}, {}})
		qt[zone][channel] = tone
		item:SetData("qt", qt)
		item:UpdateChannel()

		return false
	end,
	OnCanRun = function(item)
		return !IsValid(item.entity)
	end
}
