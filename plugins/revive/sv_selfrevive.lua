local PLUGIN = PLUGIN

util.AddNetworkString("ixHEVSelfRevive")

net.Receive("ixHEVSelfRevive", function(length, client)
	if (length ~= 0 or (client.ixNextSelfRevive or 0) > CurTime()) then return end
	client.ixNextSelfRevive = CurTime() + 0.25
	if (not PLUGIN:IsDowned(client)) then return end

	local hev = ix.plugin.Get("black_mesa_hev")
	if (hev and hev.TrySelfRevive) then
		hev:TrySelfRevive(client)
	end
end)
