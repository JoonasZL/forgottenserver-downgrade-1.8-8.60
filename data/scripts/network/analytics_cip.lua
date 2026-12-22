-- Compact analytics messages negotiated by CIP clients in the game login.
AnalyticsCip = {}

function AnalyticsCip.supported(player)
	local client = player and player:getClient()
	return client and client.analytics and client.version == 860
end

function AnalyticsCip.send(player, kind, data)
	if not AnalyticsCip.supported(player) or #data > 7500 then return false end
	local out <close> = NetworkMessage()
	local frame = string.pack("<BI2I4BB", 0xD1, #data + 6, 0x314C4E41, 1, kind) .. data
	if out.addBytes then
		if not out:addBytes(frame) then return false end
	else
		for i = 1, #frame do out:addByte(frame:byte(i)) end
	end
	return out:sendToPlayer(player)
end
