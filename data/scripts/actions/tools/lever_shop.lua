local config = {
	debug = false,
	cooldownSeconds = 5,
	cooldownStorage = 100001,
	exerciseModalId = 53100,
	exerciseModalEvent = "LeverShopExerciseModal",
	exerciseChoices = {
		[1] = { charges = 500, price = 347222 },
		[2] = { charges = 1800, price = 1250000 },
		[3] = { charges = 14400, price = 10000000 },
		[4] = { charges = 20000, price = 13888889 },
	},
	offers = {
		[53001] = { itemId = 22724, price = 150000000, name = "runa de critical" },
		[53002] = { itemId = 22723, price = 150000000, name = "runa de dodge" },
		[53003] = { itemId = 51600, price = 50000000, name = "Stamina Refill" },
		[53004] = { itemId = 8153, price = 500000000, name = "Cave Exclusiva" },
		[53005] = { itemId = 51569, price = 100000000, name = "Potion 100% EXP" },
		[53006] = { containerId = 2854, contentId = 3081, contentSubtype = 5, slots = 20, price = 50000000, name = "backpack com 20 Stone Skin Amulets" },
		[53007] = { containerId = 2854, contentId = 3048, contentSubtype = 20, slots = 20, price = 50000000, name = "backpack com 20 Might Rings" },
		[53008] = { exerciseId = 28552, name = "Exercise Sword" },
		[53009] = { exerciseId = 28553, name = "Exercise Axe" },
		[53010] = { exerciseId = 28554, name = "Exercise Club" },
		[53011] = { exerciseId = 28555, name = "Exercise Bow" },
		[53012] = { exerciseId = 28556, name = "Exercise Rod" },
		[53013] = { exerciseId = 28557, name = "Exercise Wand" },
		[53014] = { exerciseId = 44065, name = "Exercise Shield" },

		[60001] = { itemId = 36736, price = 100000000, name = "Fire Amplification" },
		[60002] = { itemId = 36737, price = 100000000, name = "Ice Amplification" },
		[60003] = { itemId = 36738, price = 100000000, name = "Earth Amplification" },
		[60004] = { itemId = 36739, price = 100000000, name = "Energy Amplification" },
		[60005] = { itemId = 36740, price = 100000000, name = "Holy Amplification" },
		[60006] = { itemId = 36741, price = 100000000, name = "Death Amplification" },
		[60007] = { itemId = 36742, price = 100000000, name = "Physical Amplification" },
		[60008] = { itemId = 36729, price = 100000000, name = "Fire Resilience" },
		[60009] = { itemId = 36730, price = 100000000, name = "Ice Resilience" },
		[60010] = { itemId = 36731, price = 100000000, name = "Earth Resilience" },
		[60011] = { itemId = 36732, price = 100000000, name = "Energy Resilience" },
		[60012] = { itemId = 36733, price = 100000000, name = "Holy Resilience" },
		[60013] = { itemId = 36734, price = 100000000, name = "Death Resilience" },
		[60014] = { itemId = 36735, price = 100000000, name = "Physical Resilience" },
	}
}

local pendingExercise = {}

local function formatPrice(value)
	local text = tostring(value)
	local position = #text % 3
	if position == 0 then
		position = 3
	end

	return text:sub(1, position) .. text:sub(position + 1):gsub("(%d%d%d)", ".%1")
end

local function createReward(offer)
	if offer.containerId then
		local container = Game.createItem(offer.containerId, 1)
		if not container or not container:isContainer() then
			return nil
		end

		for _ = 1, offer.slots do
			local content = Game.createItem(offer.contentId, offer.contentSubtype or 1)
			if not content or container:addItemEx(content) ~= RETURNVALUE_NOERROR then
				container:remove()
				return nil
			end
		end

		return container
	end

	local reward = Game.createItem(offer.exerciseId or offer.itemId, offer.count or 1)
	if reward and offer.charges then
		reward:setAttribute(ITEM_ATTRIBUTE_CHARGES, offer.charges)
	end
	return reward
end

local function deliverPurchase(player, offer)
	if not player:hasTotalMoney(offer.price) then
		player:sendTextMessage(MESSAGE_STATUS_DEFAULT,
			"Você precisa de " .. formatPrice(offer.price) .. " moedas de ouro na mochila ou no banco para comprar " .. offer.name .. ".")
		player:getPosition():sendMagicEffect(CONST_ME_POFF)
		return false
	end

	local reward = createReward(offer)
	if not reward then
		player:sendTextMessage(MESSAGE_STATUS_DEFAULT, "Não foi possível preparar esta compra. Avise a administração.")
		player:getPosition():sendMagicEffect(CONST_ME_POFF)
		return false
	end

	if player:addItemEx(reward) ~= RETURNVALUE_NOERROR then
		reward:remove()
		player:sendTextMessage(MESSAGE_STATUS_DEFAULT, "Você não possui espaço ou capacidade para receber esta compra.")
		player:getPosition():sendMagicEffect(CONST_ME_POFF)
		return false
	end

	if not player:removeTotalMoney(offer.price) then
		reward:remove()
		player:sendTextMessage(MESSAGE_STATUS_DEFAULT, "Não foi possível cobrar esta compra. Nenhum item foi entregue.")
		return false
	end
	if BattlePassSystem and BattlePassSystem.addProgress then
		BattlePassSystem.addProgress(player, "gold_spent", offer.price)
		if offer.exerciseId then
			BattlePassSystem.addProgress(player, "exercise_purchase", 1, { target = offer.name })
		end
	end
	player:setStorageValue(config.cooldownStorage, os.time())
	player:sendTextMessage(MESSAGE_STATUS_DEFAULT,
		"Compra realizada: " .. offer.name .. " por " .. formatPrice(offer.price) .. " gold coins.")
	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
	return true
end

local function showExerciseModal(player, actionId, offer)
	pendingExercise[player:getId()] = { actionId = actionId, expiresAt = os.time() + 60 }
	player:registerEvent(config.exerciseModalEvent)

	local window = ModalWindow(
		config.exerciseModalId,
		offer.name,
		"Selecione quantas charges deseja comprar. O pagamento usara primeiro a mochila e depois o banco.")
	window:addButton(100, "Comprar")
	window:addButton(101, "Cancelar")
	for choiceId, choice in ipairs(config.exerciseChoices) do
		window:addChoice(choiceId,
			string.format("%s charges - %s gold coins", formatPrice(choice.charges), formatPrice(choice.price)))
	end
	window:setDefaultEnterButton(100)
	window:setDefaultEscapeButton(101)
	window:setPriority(false)
	window:sendToPlayer(player)
end

local exerciseModal = CreatureEvent(config.exerciseModalEvent)

function exerciseModal.onModalWindow(player, modalWindowId, buttonId, choiceId)
	if modalWindowId ~= config.exerciseModalId then
		return true
	end

	local playerId = player:getId()
	local pending = pendingExercise[playerId]
	pendingExercise[playerId] = nil
	if buttonId ~= 100 then
		return true
	end

	if not pending or pending.expiresAt < os.time() then
		player:sendTextMessage(MESSAGE_STATUS_DEFAULT, "Esta oferta expirou. Utilize a alavanca novamente.")
		return true
	end

	local baseOffer = config.offers[pending.actionId]
	local choice = config.exerciseChoices[choiceId]
	if not baseOffer or not baseOffer.exerciseId or not choice then
		player:sendTextMessage(MESSAGE_STATUS_DEFAULT, "A opção selecionada não é válida.")
		return true
	end

	local now = os.time()
	local lastUse = player:getStorageValue(config.cooldownStorage)
	if lastUse >= 0 and now < lastUse + config.cooldownSeconds then
		player:sendTextMessage(MESSAGE_STATUS_DEFAULT,
			"Aguarde " .. (lastUse + config.cooldownSeconds - now) .. " segundo(s) para concluir outra compra.")
		return true
	end

	deliverPurchase(player, {
		exerciseId = baseOffer.exerciseId,
		name = baseOffer.name .. " com " .. formatPrice(choice.charges) .. " charges",
		charges = choice.charges,
		price = choice.price,
	})
	return true
end

exerciseModal:register()

local function animateLever(item)
	local originalId = item:getId()
	if originalId ~= 8911 and originalId ~= 8912 then
		return
	end

	local changedId = originalId == 8911 and 8912 or 8911
	local position = item:getPosition()
	item:transform(changedId)

	addEvent(function(x, y, z, currentId, restoreId)
		local tile = Tile(Position(x, y, z))
		if not tile then
			return
		end

		local lever = tile:getItemById(currentId)
		if lever then
			lever:transform(restoreId)
		end
	end, 1000, position.x, position.y, position.z, changedId, originalId)
end

local leverShop = Action()

function leverShop.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	local actionId = item:getActionId()
	local offer = config.offers[actionId]
	if not offer then
		player:sendTextMessage(MESSAGE_STATUS_DEFAULT, "Esta alavanca não possui uma oferta configurada.")
		return true
	end

	local now = os.time()
	local lastUse = player:getStorageValue(config.cooldownStorage)
	if lastUse >= 0 and now < lastUse + config.cooldownSeconds then
		local remaining = lastUse + config.cooldownSeconds - now
		player:sendTextMessage(MESSAGE_STATUS_DEFAULT, "Aguarde " .. remaining .. " segundo(s) para utilizar outra alavanca.")
		return true
	end

	if offer.exerciseId then
		showExerciseModal(player, actionId, offer)
		animateLever(item)
		return true
	end

	local purchased = deliverPurchase(player, offer)
	if purchased then
		animateLever(item)
	end

	if config.debug then
		print(string.format("[LeverShop] %s comprou %s pelo AID %d.", player:getName(), offer.name, actionId))
	end

	return true
end

for actionId in pairs(config.offers) do
	leverShop:aid(actionId)
end

leverShop:register()
