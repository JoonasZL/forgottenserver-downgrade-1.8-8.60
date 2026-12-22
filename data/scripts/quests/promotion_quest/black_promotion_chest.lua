local config = {
	actionId = 65050,
	storage = 90730,
	outfitLookType = 1973,
	mountId = 253, -- client/looktype 1975 em data/XML/mounts.xml
	promotedVocations = { [5] = true, [6] = true, [7] = true, [8] = true, [10] = true },
}

local promotionQuestChest = Action()

function promotionQuestChest.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	if player:getStorageValue(config.storage) == 1 then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Você já recebeu a recompensa da Promotion Quest.")
		return true
	end

	if not config.promotedVocations[player:getVocation():getId()] then
		player:sendCancelMessage("Você precisa possuir uma vocação promovida para concluir esta quest.")
		return true
	end

	player:setStorageValue(config.storage, 1)
	player:addOutfit(config.outfitLookType)
	player:addMount(config.mountId)
	player:addLevel(1)

	player:getPosition():sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE,
		"Promotion Quest concluída! Você recebeu o traje, a montaria e 1 nível.")
	Game.broadcastMessage(
		string.format("[PROMOTION QUEST] %s completou a Promotion Quest!", player:getName()),
		MESSAGE_EVENT_ADVANCE
	)
	return true
end

promotionQuestChest:aid(config.actionId)
promotionQuestChest:register()
