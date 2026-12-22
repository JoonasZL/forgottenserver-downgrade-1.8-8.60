local event = CreatureEvent("ImbuingModalWindow")

function event.onModalWindow(player, modalWindowId, buttonId, choiceId)
	if not ImbuingModal or not ImbuingModal.onModalWindow then
		return true
	end
	return ImbuingModal.onModalWindow(player, modalWindowId, buttonId, choiceId)
end

event:register()
