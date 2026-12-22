local rewardBags = {
	[BAG_YOU_DESIRE] = {
		{ id = 34082, name = "soulcutter", chance = 100 },
		{ id = 34083, name = "soulshredder", chance = 100 },
		{ id = 34084, name = "soulbiter", chance = 100 },
		{ id = 34085, name = "souleater", chance = 100 },
		{ id = 34086, name = "soulcrusher", chance = 100 },
		{ id = 34087, name = "soulmaimer", chance = 100 },
		{ id = 34097, name = "pair of soulwalkers", chance = 100 },
		{ id = 34099, name = "soulbastion", chance = 100 },
		{ id = 34088, name = "soulbleeder", chance = 100 },
		{ id = 34089, name = "soulpiercer", chance = 100 },
		{ id = 34094, name = "soulshell", chance = 100 },
		{ id = 34098, name = "pair of soulstalkers", chance = 100 },
		{ id = 34090, name = "soultainter", chance = 100 },
		{ id = 34092, name = "soulshanks", chance = 100 },
		{ id = 34095, name = "soulmantle", chance = 100 },
		{ id = 34091, name = "soulhexer", chance = 100 },
		{ id = 34093, name = "soulstrider", chance = 100 },
		{ id = 34096, name = "soulshroud", chance = 100 },
		{ id = 50254, name = "soulgarb", chance = 100 },
		{ id = 50240, name = "soulsoles", chance = 100 },
		{ id = 50159, name = "soulkamas", chance = 100 },
	},

	[PRIMAL_BAG] = {
		{ id = 39147, name = "spiritthorn armor", chance = 100 },
		{ id = 39148, name = "spiritthorn helmet", chance = 100 },
		{ id = 39177, name = "charged spiritthorn ring", chance = 100 },
		{ id = 39149, name = "alicorn headguard", chance = 100 },
		{ id = 39150, name = "alicorn quiver", chance = 100 },
		{ id = 39180, name = "charged alicorn ring", chance = 100 },
		{ id = 39151, name = "arcanomancer regalia", chance = 100 },
		{ id = 39152, name = "arcanomancer folio", chance = 100 },
		{ id = 39183, name = "charged arcanomancer sigil", chance = 100 },
		{ id = 39153, name = "arboreal crown", chance = 100 },
		{ id = 39154, name = "arboreal tome", chance = 100 },
		{ id = 39186, name = "charged arboreal ring", chance = 100 },
		{ id = 50149, name = "charged ethereal ring", chance = 100 },
		{ id = 50188, name = "ethereal coned hat", chance = 100 },
	},

	[BAG_YOU_COVET] = {
		{ id = 43864, name = "sanguine blade", chance = 100 },
		{ id = 43866, name = "sanguine cudgel", chance = 100 },
		{ id = 43868, name = "sanguine hatchet", chance = 100 },
		{ id = 43870, name = "sanguine razor", chance = 100 },
		{ id = 43872, name = "sanguine bludgeon", chance = 100 },
		{ id = 43874, name = "sanguine battleaxe", chance = 100 },
		{ id = 43876, name = "sanguine legs", chance = 100 },
		{ id = 43877, name = "sanguine bow", chance = 100 },
		{ id = 43879, name = "sanguine crossbow", chance = 100 },
		{ id = 43881, name = "sanguine greaves", chance = 100 },
		{ id = 43882, name = "sanguine coil", chance = 100 },
		{ id = 43884, name = "sanguine boots", chance = 100 },
		{ id = 43885, name = "sanguine rod", chance = 100 },
		{ id = 43887, name = "sanguine galoshes", chance = 100 },
		{ id = 43865, name = "grand sanguine blade", chance = 100 },
		{ id = 43867, name = "grand sanguine cudgel", chance = 100 },
		{ id = 43869, name = "grand sanguine hatchet", chance = 100 },
		{ id = 43871, name = "grand sanguine razor", chance = 100 },
		{ id = 43873, name = "grand sanguine bludgeon", chance = 100 },
		{ id = 43875, name = "grand sanguine battleaxe", chance = 100 },
		{ id = 43878, name = "grand sanguine bow", chance = 100 },
		{ id = 43880, name = "grand sanguine crossbow", chance = 100 },
		{ id = 43883, name = "grand sanguine coil", chance = 100 },
		{ id = 43886, name = "grand sanguine rod", chance = 100 },
		{ id = 50146, name = "sanguine trousers", chance = 100 },
		{ id = 50157, name = "sanguine claws", chance = 100 },
	},
}

local randomItems = Action()

local transformationDuration = 5 * 1000
local fireEffectInterval = 500

local function selectRewardByChance(rewards)
	local totalChance = 0
	for _, reward in ipairs(rewards) do
		totalChance = totalChance + math.max(0, reward.chance or 0)
	end

	if totalChance <= 0 then
		return nil
	end

	local roll = math.random(1, totalChance)
	for _, reward in ipairs(rewards) do
		roll = roll - math.max(0, reward.chance or 0)
		if roll <= 0 then
			return reward
		end
	end

	return rewards[#rewards]
end

local function sendTransformationFire(playerId, repetitions)
	local player = Player(playerId)
	if not player then
		return
	end

	player:getPosition():sendMagicEffect(CONST_ME_FIREAREA, player:getInstanceId())
	if repetitions > 1 then
		addEvent(sendTransformationFire, fireEffectInterval, playerId, repetitions - 1)
	end
end

local function showRewardTransformation(player, rewardItemId)
	local outfitCondition = Condition(CONDITION_OUTFIT)
	outfitCondition:setParameter(CONDITION_PARAM_TICKS, transformationDuration)
	outfitCondition:setOutfit({ lookTypeEx = rewardItemId })
	player:addCondition(outfitCondition)

	local repetitions = math.floor(transformationDuration / fireEffectInterval)
	sendTransformationFire(player:getId(), repetitions)
end

function randomItems.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	local rewardBag = rewardBags[item.itemid]
	if not rewardBag then
		return false
	end

	local rewardItem = selectRewardByChance(rewardBag)
	if not rewardItem then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Este saco não contém recompensas com probabilidade válida.")
		return true
	end

	local rewardBagName = item:getName()
	local addedItem = player:addItem(rewardItem.id, 1)
	if not addedItem then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Não foi possível entregar a recompensa. Verifique o espaço e a capacidade do seu inventário.")
		return true
	end

	-- Consome a bag antes das notificacoes externas para impedir reutilizacao
	-- caso webhook, broadcast ou qualquer integracao opcional apresente erro.
	if not item:remove(1) then
		addedItem:remove(1)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Não foi possível consumir o saco. A recompensa foi cancelada.")
		return true
	end

	showRewardTransformation(player, rewardItem.id)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You received a " .. rewardItem.name .. ".")

	local text = player:getName() .. " received a " .. rewardItem.name .. " from a " .. rewardBagName .. "."
	if type(Webhook) == "table" and type(Webhook.sendMessage) == "function" then
		pcall(Webhook.sendMessage, ":game_die: **" .. player:getName() .. "** received a **" .. rewardItem.name .. "** from a _" .. rewardBagName .. "_.")
	end

	if type(Broadcast) == "function" then
		pcall(Broadcast, text, function(targetPlayer)
			return targetPlayer ~= player
		end)
	end

	return true
end

for itemId, info in pairs(rewardBags) do
	randomItems:id(tonumber(itemId))
end

randomItems:register()
