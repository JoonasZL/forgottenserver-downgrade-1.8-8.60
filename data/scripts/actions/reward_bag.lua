local rewardBagItemId = 5954
local logoutEventName = "RewardBagLogoutCleanup"

local config = {
	modalWindow = {
		id = 1001,
		title = "Reward Bag",
		message = "Choose a reward from the list!",
		eventText = "ModalWindow_Reward_Bag",
		buttons = {
			{text = "Choose", defaultEnterButton = true},
			{text = "Cancel", defaultEscapeButton = true},
		}
	},
	rewards = {
		{itemId = 2160, amount = 1},
		{itemId = 2160, amount = 3},
		{itemId = 2160, amount = 10},
	}
}

local usedItems = {}

local function getRewardName(reward)
	return ItemType(reward.itemId):getNameDescription(reward.amount, true)
end

local function sendFailure(player, message)
	player:sendTextMessage(MESSAGE_STATUS_SMALL, message)
	player:getPosition():sendMagicEffect(CONST_ME_POFF)
end

local function createRewardBagWindow(player)
	player:unregisterEvent(config.modalWindow.eventText)
	player:registerEvent(config.modalWindow.eventText)

	local modalWindow = ModalWindow(
		config.modalWindow.id,
		config.modalWindow.title,
		config.modalWindow.message
	)

	for id, button in ipairs(config.modalWindow.buttons) do
		modalWindow:addButton(id, button.text)
		if button.defaultEscapeButton then
			modalWindow:setDefaultEscapeButton(id)
		elseif button.defaultEnterButton then
			modalWindow:setDefaultEnterButton(id)
		end
	end

	for id, reward in ipairs(config.rewards) do
		modalWindow:addChoice(id, getRewardName(reward))
	end

	modalWindow:setPriority(true)
	modalWindow:sendToPlayer(player)
end

local creatureEvent = CreatureEvent(config.modalWindow.eventText)

function creatureEvent.onModalWindow(player, modalWindowId, buttonId, choiceId)
	if modalWindowId ~= config.modalWindow.id then
		return true
	end

	player:unregisterEvent(config.modalWindow.eventText)
	player:unregisterEvent(logoutEventName)

	local playerId = player:getId()
	local usedItem = usedItems[playerId]
	usedItems[playerId] = nil

	if buttonId ~= 1 then
		return true
	end

	local reward = config.rewards[choiceId]
	if not reward then
		sendFailure(player, "Choose a valid reward.")
		return true
	end

	if not usedItem then
		sendFailure(player, "Reward bag no longer exists.")
		return true
	end

	if usedItem:getTopParent() ~= player then
		sendFailure(player, "Reward bag must be in your inventory to be used.")
		return true
	end

	local addedItem = player:addItem(reward.itemId, reward.amount, true)
	if not addedItem then
		sendFailure(player, "The selected reward could not be delivered.")
		return true
	end

	player:say("You received " .. getRewardName(reward), TALKTYPE_MONSTER_SAY, nil, player)
	player:getPosition():sendMagicEffect(CONST_ME_HEARTS)
	usedItem:remove(1)
	return true
end

creatureEvent:register()

local logoutEvent = CreatureEvent(logoutEventName)

function logoutEvent.onLogout(player)
	usedItems[player:getId()] = nil
	return true
end

logoutEvent:register()

local action = Action()

function action.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	if item:getTopParent() ~= player then
		sendFailure(player, "Reward bag must be in your inventory to be used.")
		return true
	end

	usedItems[player:getId()] = item
	player:unregisterEvent(logoutEventName)
	player:registerEvent(logoutEventName)
	createRewardBagWindow(player)
	return true
end

action:id(rewardBagItemId)
action:register()
