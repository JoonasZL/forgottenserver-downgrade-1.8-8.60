local legacyBossRoomDeath = CreatureEvent("LegacyBossRoomDeath")

function legacyBossRoomDeath.onDeath(creature)
	local bossId = creature:getId()
	local roomKey = LegacyBossRoom.bossToRoom[bossId]
	local room = roomKey and LegacyBossRoom.rooms[roomKey]
	LegacyBossRoom.bossToRoom[bossId] = nil
	if not room then
		return true
	end

	room.bosses[bossId] = nil
	-- Na sala dupla, o prazo só começa depois que os dois bosses morrerem.
	if next(room.bosses) then
		return true
	end

	if room.timeoutEvent then
		stopEvent(room.timeoutEvent)
		room.timeoutEvent = nil
	end

	for _, player in ipairs(LegacyBossRoom.getCreatures(room.specPos, true, false)) do
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "O boss foi derrotado. Você tem 1 minuto para sair da sala.")
	end

	local token = room.token
	addEvent(function(key, expectedToken)
		LegacyBossRoom.clear(key, expectedToken, true)
	end, LegacyBossRoom.exitAfterKillSeconds * 1000, roomKey, token)
	return true
end

legacyBossRoomDeath:register()
