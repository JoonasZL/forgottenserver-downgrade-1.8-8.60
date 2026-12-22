local EVENT_NAME = "DllModalWindowTest"
local MODAL_ID = 86001

local choices = {
	[1] = "Red",
	[2] = "Orange",
	[3] = "Yellow",
	[4] = "Green",
	[5] = "Blue",
	[6] = "Purple",
	[7] = "White",
}

local modalEvent = CreatureEvent(EVENT_NAME)

function modalEvent.onModalWindow(player, modalWindowId, buttonId, choiceId)
	if modalWindowId ~= MODAL_ID then
		return true
	end

	local choiceName = choices[choiceId] or "None"
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format(
		"ModalWindow ID: %d, button: %d, choice: %d (%s).",
		modalWindowId, buttonId, choiceId, choiceName))
	return true
end

modalEvent:register()

local modalTest = TalkAction("!modaltest", "!testmodal")

function modalTest.onSay(player, words, param)
	player:registerEvent(EVENT_NAME)

	local window = ModalWindow(
		MODAL_ID,
		"Pick your favorite color!",
		"You get a free tapestry in the color of your choice!")

	window:addButton(100, "Confirm")
	window:addButton(101, "Cancel")
	for choiceId = 1, #choices do
		window:addChoice(choiceId, choices[choiceId])
	end
	window:setDefaultEnterButton(100)
	window:setDefaultEscapeButton(101)
	window:setPriority(false)
	window:sendToPlayer(player)
	return false
end

modalTest:separator(" ")
modalTest:register()
