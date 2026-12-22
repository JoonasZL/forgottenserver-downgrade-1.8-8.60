local internalNpcName = "Rashid"
local npcType = Game.createNpcType(internalNpcName)
local npcConfig = {}

npcConfig.name = internalNpcName
npcConfig.description = "um comerciante de equipamentos"

npcConfig.health = 100
npcConfig.maxHealth = npcConfig.health
npcConfig.walkInterval = 2000
npcConfig.walkRadius = 3

npcConfig.outfit = {
	lookType = 146,
	lookHead = 100,
	lookBody = 100,
	lookLegs = 119,
	lookFeet = 115,
	lookAddons = 2,
}

npcConfig.flags = {
	floorchange = false,
}

local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)

npcType.onThink = function(npc, interval) npcHandler:onThink(npc, interval) end
npcType.onAppear = function(npc, creature) npcHandler:onAppear(npc, creature) end
npcType.onDisappear = function(npc, creature) npcHandler:onDisappear(npc, creature) end
npcType.onMove = function(npc, creature, fromPosition, toPosition) npcHandler:onMove(npc, creature, fromPosition, toPosition) end
npcType.onSay = function(npc, creature, type, message) npcHandler:onSay(npc, creature, type, message) end
npcType.onCloseChannel = function(npc, creature) npcHandler:onCloseChannel(npc, creature) end

keywordHandler:addKeyword({ "job", "trabalho" }, StdModule.say, { npcHandler = npcHandler, text = "Sou um comerciante de armas, armaduras e equipamentos. Diga {trade} para negociar comigo." })
keywordHandler:addKeyword({ "name", "nome" }, StdModule.say, { npcHandler = npcHandler, text = "Meu nome é Rashid. Sempre pago um preço justo pelos seus equipamentos." })
keywordHandler:addKeyword({ "offers", "ofertas", "itens" }, StdModule.say, { npcHandler = npcHandler, text = "Compro armas, escudos, capacetes, armaduras, calças, botas e outros equipamentos. Diga {trade} para conferir." })
keywordHandler:addKeyword({ "mission", "missao" }, StdModule.say, { npcHandler = npcHandler, text = "Não trabalho mais com missões. Qualquer aventureiro pode negociar comigo livremente." })
keywordHandler:addKeyword({ "buy", "sell", "comprar", "vender" }, StdModule.say, { npcHandler = npcHandler, text = "Abra minha lista dizendo {trade}. Não é necessário completar nenhuma missão." })

npcHandler:setMessage(MESSAGE_GREET, "Bem-vindo, |PLAYERNAME|! Compro armas e equipamentos. Diga {trade} para abrir o comercio.")
npcHandler:setMessage(MESSAGE_FAREWELL, "Até logo, |PLAYERNAME|. Volte quando tiver mais equipamentos para vender.")
npcHandler:setMessage(MESSAGE_WALKAWAY, "Boa viagem! Estarei aqui quando quiser negociar.")
npcHandler:setMessage(MESSAGE_SENDTRADE, "Confira os itens com calma. Não há missão ou restrição para negociar.")

npcHandler:addModule(FocusModule:new(), npcConfig.name, true, true, true)

npcConfig.shop = {
	{ itemName = "blue robe", clientId = 3567, sell = 10000 },
	{ itemName = "bonebreaker", clientId = 7428, sell = 10000 },
	{ itemName = "crystal coin", clientId = 3043, sell = 10000 },
	{ itemName = "drakinata", clientId = 10388, sell = 10000 },
	{ itemName = "ferumbras' hat", clientId = 5903, sell = 10000 },
	{ itemName = "greater spiritualist gem", clientId = 49373, sell = 10000 },
	{ itemName = "modified crossbow", clientId = 8021, sell = 10000 },
	{ itemName = "necromantic core", clientId = 52705, sell = 10000 },
	{ itemName = "night harpy beak", clientId = 52632, sell = 10000 },
	{ itemName = "noble axe", clientId = 7456, sell = 10000 },
	{ itemName = "shadow sceptre", clientId = 7451, sell = 10000 },
	{ itemName = "alloy legs", clientId = 21168, sell = 11000 },
	{ itemName = "glacier kilt", clientId = 823, sell = 11000 },
	{ itemName = "glacier robe", clientId = 824, sell = 11000 },
	{ itemName = "guardian halberd", clientId = 3315, sell = 11000 },
	{ itemName = "lightning legs", clientId = 822, sell = 11000 },
	{ itemName = "lightning robe", clientId = 825, sell = 11000 },
	{ itemName = "magma coat", clientId = 826, sell = 11000 },
	{ itemName = "magma legs", clientId = 821, sell = 11000 },
	{ itemName = "terra legs", clientId = 812, sell = 11000 },
	{ itemName = "terra mantle", clientId = 811, sell = 11000 },
	{ itemName = "warrior's axe", clientId = 14040, sell = 11000 },
	{ itemName = "crown armor", clientId = 3381, sell = 12000 },
	{ itemName = "crown legs", clientId = 3382, sell = 12000 },
	{ itemName = "crystal mace", clientId = 3333, sell = 12000 },
	{ itemName = "execowtioner axe", clientId = 21176, sell = 12000 },
	{ itemName = "mercenary sword", clientId = 7386, sell = 12000 },
	{ itemName = "ornate crossbow", clientId = 14247, sell = 12000 },
	{ itemName = "orshabaal's brain", clientId = 5808, sell = 12000 },
	{ itemName = "silkweaver bow", clientId = 8029, sell = 12000 },
	{ itemName = "spellweaver's robe", clientId = 10438, sell = 12000 },
	{ itemName = "war axe", clientId = 3342, sell = 12000 },
	{ itemName = "zaoan robe", clientId = 10439, sell = 12000 },
	{ itemName = "brooch of embracement", clientId = 34023, sell = 14000 },
	{ itemName = "moohtant cudgel", clientId = 21173, sell = 14000 },
	{ itemName = "werepanther trophy", clientId = 43917, sell = 14000 },
	{ itemName = "zaoan armor", clientId = 10384, sell = 14000 },
	{ itemName = "zaoan legs", clientId = 10387, sell = 14000 },
	{ itemName = "calopteryx cape", clientId = 14086, sell = 15000 },
	{ itemName = "djinn blade", clientId = 3339, sell = 15000 },
	{ itemName = "dragon slayer", clientId = 7402, sell = 15000 },
	{ itemName = "dreaded cleaver", clientId = 7419, sell = 15000 },
	{ itemName = "grasshopper legs", clientId = 14087, sell = 15000 },
	{ itemName = "morgaroth's heart", clientId = 5943, sell = 15000 },
	{ itemName = "paladin armor", clientId = 8063, sell = 15000 },
	{ itemName = "vampire shield", clientId = 3434, sell = 15000 },
	{ itemName = "werecrocodile trophy", clientId = 43916, sell = 15000 },
	{ itemName = "weretiger trophy", clientId = 43915, sell = 15000 },
	{ itemName = "crystalline armor", clientId = 8050, sell = 16000 },
	{ itemName = "lavos armor", clientId = 8049, sell = 16000 },
	{ itemName = "phoenix shield", clientId = 3439, sell = 16000 },
	{ itemName = "swamplair armor", clientId = 8052, sell = 16000 },
	{ itemName = "thaian sword", clientId = 7391, sell = 16000 },
	{ itemName = "giant sword", clientId = 3281, sell = 17000 },
	{ itemName = "hive scythe", clientId = 14089, sell = 17000 },
	{ itemName = "butcher's axe", clientId = 7412, sell = 18000 },
	{ itemName = "skullcracker armor", clientId = 8061, sell = 18000 },
	{ itemName = "sun brooch", clientId = 43737, sell = 18000 },
	{ itemName = "abyss hammer", clientId = 7414, sell = 20000 },
	{ itemName = "assassin dagger", clientId = 7404, sell = 20000 },
	{ itemName = "golden armor", clientId = 3360, sell = 20000 },
	{ itemName = "ornamented axe", clientId = 7411, sell = 20000 },
	{ itemName = "queen's sceptre", clientId = 7410, sell = 20000 },
	{ itemName = "onyx flail", clientId = 7421, sell = 22000 },
	{ itemName = "pharaoh sword", clientId = 3334, sell = 23000 },
	{ itemName = "composite hornbow", clientId = 8027, sell = 25000 },
	{ itemName = "jade hammer", clientId = 7422, sell = 25000 },
	{ itemName = "relic sword", clientId = 7383, sell = 25000 },
	{ itemName = "hive bow", clientId = 14246, sell = 28000 },
	{ itemName = "twiceslicer", clientId = 11657, sell = 28000 },
	{ itemName = "bloody edge", clientId = 7416, sell = 30000 },
	{ itemName = "demon shield", clientId = 3420, sell = 30000 },
	{ itemName = "golden legs", clientId = 3364, sell = 30000 },
	{ itemName = "hammer of wrath", clientId = 3332, sell = 30000 },
	{ itemName = "rift lance", clientId = 22727, sell = 30000 },
	{ itemName = "royal helmet", clientId = 3392, sell = 30000 },
	{ itemName = "vile axe", clientId = 7388, sell = 30000 },
	{ itemName = "zaoan sword", clientId = 10390, sell = 30000 },
	{ itemName = "carapace shield", clientId = 14088, sell = 32000 },
	{ itemName = "demonbone amulet", clientId = 3019, sell = 32000 },
	{ itemName = "crystal crossbow", clientId = 16163, sell = 35000 },
	{ itemName = "mycological bow", clientId = 16164, sell = 35000 },
	{ itemName = "nightmare blade", clientId = 7418, sell = 35000 },
	{ itemName = "tempest shield", clientId = 3442, sell = 35000 },
	{ itemName = "demonrage sword", clientId = 7382, sell = 36000 },
	{ itemName = "depth scutum", clientId = 13998, sell = 36000 },
	{ itemName = "berserker", clientId = 7403, sell = 40000 },
	{ itemName = "chain bolter", clientId = 8022, sell = 40000 },
	{ itemName = "deepling axe", clientId = 13991, sell = 40000 },
	{ itemName = "demon helmet", clientId = 3387, sell = 40000 },
	{ itemName = "dragon scale mail", clientId = 3386, sell = 40000 },
	{ itemName = "ornate legs", clientId = 13999, sell = 40000 },
	{ itemName = "skull helmet", clientId = 5741, sell = 40000 },
	{ itemName = "arbalest", clientId = 5803, sell = 42000 },
	{ itemName = "arcane staff", clientId = 3341, sell = 42000 },
	{ itemName = "ornate mace", clientId = 14001, sell = 42000 },
	{ itemName = "ornate shield", clientId = 14000, sell = 42000 },
	{ itemName = "amulet of loss", clientId = 3057, sell = 45000 },
	{ itemName = "rift bow", clientId = 22866, sell = 45000 },
	{ itemName = "rift crossbow", clientId = 22867, sell = 45000 },
	{ itemName = "runed sword", clientId = 7417, sell = 45000 },
	{ itemName = "ruthless axe", clientId = 6553, sell = 45000 },
	{ itemName = "zaoan helmet", clientId = 10385, sell = 45000 },
	{ itemName = "cobra crown", clientId = 11674, sell = 50000 },
	{ itemName = "dragon robe", clientId = 8039, sell = 50000 },
	{ itemName = "elite draken mail", clientId = 11651, sell = 50000 },
	{ itemName = "greenwood coat", clientId = 8041, sell = 50000 },
	{ itemName = "heavy mace", clientId = 3340, sell = 50000 },
	{ itemName = "ironworker", clientId = 8025, sell = 50000 },
	{ itemName = "mastermind shield", clientId = 3414, sell = 50000 },
	{ itemName = "rift shield", clientId = 22726, sell = 50000 },
	{ itemName = "divine plate", clientId = 8057, sell = 55000 },
	{ itemName = "executioner", clientId = 7453, sell = 55000 },
	{ itemName = "blade of corruption", clientId = 11693, sell = 60000 },
	{ itemName = "ornate chestplate", clientId = 13993, sell = 60000 },
	{ itemName = "magic plate armor", clientId = 3366, sell = 90000 },
	{ itemName = "colourful quill", clientId = 51421, sell = 110000 },
	{ itemName = "blood crown", clientId = 51483, sell = 116000 },
	{ itemName = "twisted marionette", clientId = 52746, sell = 125000 },
	{ itemName = "blood sceptre", clientId = 51481, sell = 178000 },
	{ itemName = "golden claw", clientId = 52711, sell = 250000 },
	{ itemName = "icy horns", clientId = 52727, sell = 250000 },
	{ itemName = "icy scales", clientId = 52726, sell = 250000 },
	{ itemName = "shrunken head", clientId = 52712, sell = 250000 },
	{ itemName = "soul trap", clientId = 52714, sell = 250000 },
	{ itemName = "worn guide book", clientId = 52710, sell = 250000 },
	{ itemName = "ancient scales", clientId = 52713, sell = 400000 },
	{ itemName = "noble amulet", clientId = 31595, sell = 430000 },
	{ itemName = "frozen crapace", clientId = 52728, sell = 500000 },
	{ itemName = "skull tendril", clientId = 52715, sell = 650000 },
	{ itemName = "frozen claw", clientId = 30279, sell = 900000 },
	{ itemName = "podium of vigour", clientId = 38707, sell = 1000000 },
	{ itemName = "broken staff of mind control", clientId = 52747, sell = 1250000 },
	{ itemName = "bone spikes", clientId = 52717, sell = 1500000 },
	{ itemName = "ancient eye stalk", clientId = 52716, sell = 3500000 },
}

npcType.onBuyItem = function(npc, player, itemId, subType, amount, ignore, inBackpacks, totalCost)
	npc:sellItem(player, itemId, amount, subType, 0, ignore, inBackpacks)
end

npcType.onSellItem = function(npc, player, itemId, subtype, amount, ignore, name, totalCost)
	player:sendTextMessage(MESSAGE_INFO_DESCR, BaiakNpcLocale.forPlayer(string.format("Vendido: %ix %s por %i gold.", amount, name, totalCost), player, npc))
end

npcType.onCheckItem = function(npc, player, clientId, subType) end

npcType:register(npcConfig)
