local opcode, marker = 0x55, 0x31545351 -- QST1
local maxPayload, headerSize, maxEntries = 4096, 16, 2048

local function send(player, action, serial, quest, page, last, entries)
	local payload = string.pack("<I4BI4I2I2BI2", marker, action, serial, quest, page, last and 1 or 0, #entries)
		.. table.concat(entries)
	local msg <close> = NetworkMessage()
	local frame = string.pack("<BI2", opcode, #payload) .. payload
	if msg.addBytes then
		if not msg:addBytes(frame) then return false end
	else
		for i = 1, #frame do msg:addByte(frame:byte(i)) end
	end
	msg:sendToPlayer(player)
	return true
end

local function text(value, limit)
	return tostring(value or ""):gsub("%z", ""):sub(1, limit)
end

local handler = PacketHandler(opcode)
function handler.onReceive(player, msg)
	local client = player:getClient()
	if not client or client.os ~= CLIENTOS_CUSTOM_DLL or client.version ~= 860
		or NetworkGuard.remaining(msg) ~= 11 or msg:getU32() ~= marker then
		return
	end
	local action, serial, questId = msg:getByte(), msg:getU32(), msg:getU16()
	if serial == 0 or (action ~= 0 and action ~= 1) or ((action == 1) ~= (questId ~= 0)) then
		return
	end
	if not NetworkGuard.cooldown(player, action == 0 and "dll-quest-log" or "dll-quest-line", action == 0 and 400 or 100) then
		return
	end

	local source = {}
	if action == 0 then
		source = player:getQuests()
	else
		local quest = Game.getQuestById(questId)
		if quest and quest:isStarted(player) then
			source = quest:getMissions(player)
		end
	end
	table.sort(source, function(a, b) return a.id < b.id end)
	local entries, bytes, page = {}, headerSize, 0
	for i = 1, math.min(#source, maxEntries) do
		local entry = source[i]
		if entry.id >= 1 and entry.id <= 0xffff then
			local name = text(entry.name, 128)
			if name ~= "" then
				local row = string.pack("<I2Bs2", entry.id, entry:isCompleted(player) and 1 or 0, name)
				if action == 1 then
					row = row .. string.pack("<s2", text(entry:getDescription(player), 1600))
				end
				if bytes + #row > maxPayload or #entries >= 256 then
					if not send(player, action, serial, questId, page, false, entries) then
						return
					end
					entries, bytes, page = {}, headerSize, page + 1
				end
				entries[#entries + 1], bytes = row, bytes + #row
			end
		end
	end
	send(player, action, serial, questId, page, true, entries)
end
handler:register()
