local chests = {
	[19910] = {itemid = 235},
}

local othersSteal = Action()

function othersSteal.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	local chest = chests[item.uid]
	if not chest then
		return true
	end

	if player:getStorageValue(Storage.QuestChests.StealFromThieves) > 1 then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "It's empty.")
		return true
	end

	player:addItem(chest.itemid, 1)
	player:setStorageValue(Storage.QuestChests.StealFromThieves, 2)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You found a bag.")
	return true
end

othersSteal:uid(19910)
othersSteal:register()