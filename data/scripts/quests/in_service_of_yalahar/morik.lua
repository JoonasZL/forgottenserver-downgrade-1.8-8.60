local morik = MoveEvent()

function morik.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if not player then
		return true
	end

	if player:getStorageValue(Storage.InServiceofYalahar.Questline) == 51 then
		-- StorageValue for Questlog 'Mission 10: The Final Battle'
		player:setStorageValue(Storage.InServiceofYalahar.Mission10, 4)
		player:setStorageValue(Storage.InServiceofYalahar.Questline, 53)
		player:setStorageValue(Storage.InServiceofYalahar.DoorToReward, 1)
		player:addOutfit(324, 0)
		player:addOutfit(325, 0)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Missão concluída! Você derrotou Azerus, recebeu o Yalaharian Outfit e agora possui acesso à sala de recompensas.")
		local destination = Position(32778, 31206, 7)
		player:teleportTo(destination)
		destination:sendMagicEffect(CONST_ME_TELEPORT)
	end
	return true
end

morik:type("stepin")
morik:uid(3087)
morik:register()
