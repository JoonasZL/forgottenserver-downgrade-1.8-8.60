local teleportStep = MoveEvent()
function teleportStep.onStepIn(creature, item, position)
	local player = creature:getPlayer()
	if player then
		Game.handleRottenBloodBossTeleport(player, item, position)
	end
	return true
end
teleportStep:aid(50001)
teleportStep:register()
