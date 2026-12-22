function hasImbuements(item)
	return ForgeRules.hasImbuements(item)
end

function adjustMoneyForTransfer(player, tier)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Use the forge transfer confirmation window.")
	return false
end

function transferForge(playerId)
	local player = Player(playerId)
	if not player or not ModalForge or not ModalForge.sessions then
		return false
	end

	local session = ModalForge.sessions[player:getGuid()]
	if not session then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Forge session expired. Use the Astral Glyph again.")
		return false
	end

	local pos = Position(session.chestPosition.x, session.chestPosition.y, session.chestPosition.z)
	local tile = Tile(pos)
	local container = tile and tile:getItemById(ForgeRules.itemId.exaltationChestID)
	if not container or not container:isContainer() then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "The Exaltation Chest is not present.")
		return false
	end

	return ForgeRules.performTransfer(player, container, false)
end
