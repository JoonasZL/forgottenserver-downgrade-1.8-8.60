local internalNpcName = "Promotion"
local npcType = Game.createNpcType(internalNpcName)
local npcConfig = {}

npcConfig.name = internalNpcName
npcConfig.description = "o mestre das vocacoes"
npcConfig.health = 100
npcConfig.maxHealth = npcConfig.health
npcConfig.walkInterval = 2000
npcConfig.walkRadius = 2

npcConfig.outfit = {
	lookType = 130,
	lookHead = 78,
	lookBody = 94,
	lookLegs = 77,
	lookFeet = 115,
	lookAddons = 3,
}

npcConfig.flags = {
	floorchange = false,
}

npcConfig.voices = {
	interval = 15000,
	chance = 35,
	{ text = "Poder nao e recebido... e conquistado. Pergunte-me sobre sua promocao." },
	{ text = "Dez milhoes separam um aventureiro de uma verdadeira lenda." },
	{ text = "Uma vocacao promovida recupera suas forcas com muito mais velocidade." },
}

local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)

local config = {
	cost = 10000000,
	promotions = {
		[1] = 5,  -- Sorcerer -> Master Sorcerer
		[2] = 6,  -- Druid -> Elder Druid
		[3] = 7,  -- Paladin -> Royal Paladin
		[4] = 8,  -- Knight -> Elite Knight
		[9] = 10, -- Monk -> Exalted Monk
	},
	advantages = {
		[1] = "Como Master Sorcerer, sua regeneracao por food dobra e os pulsos de vida e mana ficam mais rapidos. Seu soul aumenta para 200 e passa a se recuperar muito mais depressa.",
		[2] = "Como Elder Druid, sua regeneracao por food dobra e os pulsos de vida e mana ficam mais rapidos. Seu soul aumenta para 200 e passa a se recuperar muito mais depressa.",
		[3] = "Como Royal Paladin, a regeneracao de vida e mana por food dobra e acontece em intervalos menores. Seu soul aumenta para 200 e se recupera muito mais depressa.",
		[4] = "Como Elite Knight, a regeneracao de vida por food torna-se extremamente mais eficiente e a mana tambem dobra por pulso. Seu soul aumenta para 200 e se recupera muito mais depressa.",
		[9] = "Como Exalted Monk, sua regeneracao de vida e mana por food dobra e passa a ocorrer mais rapidamente, preparando voce para desafios muito maiores.",
	},
}

npcType.onThink = function(npc, interval)
	npcHandler:onThink(npc, interval)
end

npcType.onAppear = function(npc, creature)
	npcHandler:onAppear(npc, creature)
end

npcType.onDisappear = function(npc, creature)
	npcHandler:onDisappear(npc, creature)
end

npcType.onMove = function(npc, creature, fromPosition, toPosition)
	npcHandler:onMove(npc, creature, fromPosition, toPosition)
end

npcType.onSay = function(npc, creature, type, message)
	npcHandler:onSay(npc, creature, type, message)
end

npcType.onCloseChannel = function(npc, creature)
	npcHandler:onCloseChannel(npc, creature)
end

local function formatMoney(value)
	return string.format("%d.%03d.%03d", math.floor(value / 1000000), math.floor(value / 1000) % 1000, value % 1000)
end

local function explainPromotion(npc, player)
	local vocationId = player:getVocation():getId()
	local advantage = config.advantages[vocationId]
	if not advantage then
		if vocationId == 5 or vocationId == 6 or vocationId == 7 or vocationId == 8 or vocationId == 10 then
			npcHandler:say("Voce ja possui a primeira promocao. O proximo passo de sua jornada sera conquistar a promocao Black.", npc, player)
		else
			npcHandler:say("Sua vocacao atual nao possui uma primeira promocao disponivel comigo.", npc, player)
		end
		return false
	end

	npcHandler:say(advantage .. " Alem disso, essa promocao abre o caminho para sua futura vocacao Black. O ritual custa {" .. formatMoney(config.cost) .. " gold}. Deseja ser {promovido}?", npc, player)
	return true
end

local function creatureSayCallback(npc, creature, type, message)
	local player = Player(creature)
	if not player or not npcHandler:checkInteraction(npc, creature) then
		return false
	end

	local playerId = player:getId()
	local messageLower = message:lower()

	if MsgContains(messageLower, "promocao") or MsgContains(messageLower, "promoção")
		or MsgContains(messageLower, "promotion") or MsgContains(messageLower, "promovido")
		or MsgContains(messageLower, "promote") then
		if explainPromotion(npc, player) then
			npcHandler:setTopic(playerId, 1)
		else
			npcHandler:setTopic(playerId, 0)
		end
	elseif MsgContains(messageLower, "vantagem") or MsgContains(messageLower, "beneficio") or MsgContains(messageLower, "benefício") then
		explainPromotion(npc, player)
		npcHandler:setTopic(playerId, 0)
	elseif MsgContains(messageLower, "preco") or MsgContains(messageLower, "preço") or MsgContains(messageLower, "valor") then
		npcHandler:say("A primeira promocao custa {" .. formatMoney(config.cost) .. " gold}. Posso retirar o valor de sua backpack e de seu banco.", npc, player)
		npcHandler:setTopic(playerId, 0)
	elseif MsgContains(messageLower, "yes") and npcHandler:getTopic(playerId) == 1 then
		npcHandler:setTopic(playerId, 0)

		local vocationId = player:getVocation():getId()
		local promotedVocationId = config.promotions[vocationId]
		if not promotedVocationId then
			npcHandler:say("O ritual nao reconhece sua vocacao. Talvez voce ja tenha sido promovido.", npc, player)
			return true
		end

		local promotedVocation = Vocation(promotedVocationId)
		if not promotedVocation then
			npcHandler:say("O ritual encontrou uma falha na vocacao. Avise a administracao.", npc, player)
			return true
		end

		if not player:removeMoneyBank(config.cost) then
			npcHandler:say("Grandes destinos exigem grandes sacrificios. Voce ainda nao possui {" .. formatMoney(config.cost) .. " gold} entre sua backpack e o banco.", npc, player)
			return true
		end

		if not player:setVocation(promotedVocation) then
			player:addMoneyNpc(config.cost)
			npcHandler:say("O ritual falhou e todo o seu dinheiro foi devolvido. Avise a administracao.", npc, player)
			return true
		end

		player:setStorageValue(PlayerStorageKeys.promotion, 1)
		if BattlePassSystem and BattlePassSystem.addProgress then
			BattlePassSystem.addProgress(player, "first_promotion", 1)
		end
		player:getPosition():sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
		npcHandler:say("Erga-se, {" .. promotedVocation:getName() .. "}! Sua antiga vocacao ficou para tras. Que sua nova forca seja digna do nome que agora carrega.", npc, player)
	elseif MsgContains(messageLower, "no") and npcHandler:getTopic(playerId) == 1 then
		npcHandler:setTopic(playerId, 0)
		npcHandler:say("Sabedoria tambem esta em reconhecer quando ainda nao chegou a hora. Retorne quando estiver preparado.", npc, player)
	end

	return true
end

npcHandler:setMessage(MESSAGE_GREET, "Bem-vindo, |PLAYERNAME|. Vejo potencial em seus olhos, mas potencial sem evolucao e apenas uma promessa vazia. Pergunte-me sobre sua {promocao}.")
npcHandler:setMessage(MESSAGE_FAREWELL, "Siga seu caminho, |PLAYERNAME|. Quando desejar ultrapassar seus limites, eu estarei aqui.")
npcHandler:setMessage(MESSAGE_WALKAWAY, "Nem todos estao preparados para conhecer o verdadeiro poder...")

npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, creatureSayCallback)
npcHandler:addModule(FocusModule:new(), npcConfig.name, true, true, true)

npcType:register(npcConfig)
