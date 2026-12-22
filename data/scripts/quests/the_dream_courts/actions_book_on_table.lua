local questline = Storage.Quest.U12_00.TheDreamCourts.HauntedHouse.Questline
local wordsCount = Storage.Quest.U12_00.TheDreamCourts.BurriedCatedral.WordCount
local facelessTimer = Storage.Quest.U12_00.TheDreamCourts.BurriedCatedralGlobal.FacelessTimer

local bookPosition = Position(33619, 32518, 15)
local entrance = Position(33639, 32560, 13)
local actions_bookOnTable = Action()

function actions_bookOnTable.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	if not player or item:getPosition() ~= bookPosition then
		return false
	end

	if player:getStorageValue(questline) == 2 and player:getStorageValue(wordsCount) >= 4 then
		player:setStorageValue(questline, 3)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "This book tells you about a spell that draws its wielder towards the most energetic being next to him.")
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "It consists of four parts wich have been scratched out of this book. They need to be read in conjunction with chants.")
	elseif player:getStorageValue(questline) >= 4 then
		if player:getStorageValue(facelessTimer) > os.time() then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You have to wait to challange this enemy again!")
			return true
		else
			local previous = player:getPosition()
			if not player:teleportTo(entrance) then
				return true
			end
			player:setDirection(DIRECTION_EAST)
			previous:sendMagicEffect(CONST_ME_TELEPORT)
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "All chants have been sung in the right order, you are deemed worthy. You are transported away...")
			player:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
		end
	end

	return true
end

actions_bookOnTable:id(29954)
actions_bookOnTable:register()
