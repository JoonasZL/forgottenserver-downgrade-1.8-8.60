local event = Event()
event.onStepTile = function(self, fromPosition, toPosition)
	if BattlePassSystem and BattlePassSystem.onStep then
		BattlePassSystem.onStep(self)
	end
	-- Exercise weapons
	local playerId = self:getId()
	if onExerciseTraining[playerId] then
		LeaveTraining(playerId)
		self:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You can't move while you train, the training has stopped.")
		return true
	end

	if CustomForge and CustomForge.isOpen(self) then
		CustomForge.close(self)
	end
	if CipImbuingWindow then
		CipImbuingWindow.onStepTile(self)
	end
	if ImbuingWindow and ImbuingWindow.onStepTile then
		ImbuingWindow.onStepTile(self)
	end
	return true
end

event:register()
