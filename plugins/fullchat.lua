PLUGIN.name = "Full Chat"
PLUGIN.description = "Lets admins view player chat from anywhere on the map."

local messageName = "ixHL2RPFullChat"

ix.command.Add("SeeFullChat", {
	description = "Toggle the server-wide player chat feed for yourself.",
	OnCheckAccess = function(self, client)
		return client:IsAdmin()
	end,
	OnRun = function(self, client)
		client.ixSeeFullChat = not client.ixSeeFullChat
		return client.ixSeeFullChat and "Full chat enabled." or "Full chat disabled."
	end
})

if (SERVER) then
	util.AddNetworkString(messageName)

	function PLUGIN:PlayerMessageAccepted(speaker, chatType, text)
		-- Radio and request commands already send a separate copy to nearby listeners.
		if (chatType == "roll" or chatType == "request_eavesdrop" or string.StartWith(chatType, "radio_eavesdrop")) then
			return
		end

		local viewers

		for _, client in player.Iterator() do
			if (client.ixSeeFullChat and client:IsAdmin()) then
				viewers = viewers or {}
				viewers[#viewers + 1] = client
			end
		end

		if (viewers) then
			net.Start(messageName)
			net.WriteString(speaker:Name())
			net.WriteString(text:utf8sub(1, ix.config.Get("chatMax")))
			net.Send(viewers)
		end
	end
else
	local color = Color(180, 205, 255)

	net.Receive(messageName, function()
		local name = net.ReadString()
		local text = net.ReadString()
		chat.AddText(color, "[Full Chat] ", name, color_white, ": ", text)
	end)
end
