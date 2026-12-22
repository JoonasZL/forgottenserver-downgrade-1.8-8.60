local portalMegalomaniaExit = MoveEvent()
function portalMegalomaniaExit.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if not player then
		return true
	end
	
	if SOUL_WAR_LIB.hasMegalomaniaOnRoom() then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You failed to kill the final boss and you lost 2 taints.")
		SOUL_WAR_LIB.decreasePlayerTaint(player, 2)
	end
	
	player:teleportTo(Position(33621, 31428, 10))
	return true
end

portalMegalomaniaExit:type("stepin")
portalMegalomaniaExit:position(Position(33713, 31642, 14))
portalMegalomaniaExit:register()