local internalNpcName = "SSA MIGHT Seller"
local npcType = Game.createNpcType(internalNpcName)
local npcConfig = {}

npcConfig.name = internalNpcName
npcConfig.description = internalNpcName
npcConfig.health = 100
npcConfig.maxHealth = 100
npcConfig.walkInterval = 2000
npcConfig.walkRadius = 2
npcConfig.outfit = {
	lookType = 130,
	lookHead = 81,
	lookBody = 21,
	lookLegs = 54,
	lookFeet = 94,
	lookAddons = 0,
}
npcConfig.flags = { floorchange = false }

local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)

npcType.onThink = function(npc, interval) npcHandler:onThink(npc, interval) end
npcType.onAppear = function(npc, creature) npcHandler:onAppear(npc, creature) end
npcType.onDisappear = function(npc, creature) npcHandler:onDisappear(npc, creature) end
npcType.onMove = function(npc, creature, fromPosition, toPosition) npcHandler:onMove(npc, creature, fromPosition, toPosition) end
npcType.onSay = function(npc, creature, type, message) npcHandler:onSay(npc, creature, type, message) end
npcType.onCloseChannel = function(npc, creature) npcHandler:onCloseChannel(npc, creature) end

npcConfig.shop = {
	{ itemName = "stone skin amulet", clientId = 3081, buy = 200000, subType = 5 },
	{ itemName = "might ring", clientId = 3048, buy = 100000, subType = 20 },
}

npcType.onBuyItem = function(npc, player, itemId, subType, amount, ignore, inBackpacks)
	npc:sellItem(player, itemId, amount, subType, 0, ignore, inBackpacks)
end

npcHandler:setMessage(MESSAGE_GREET, "Bem-vindo, |PLAYERNAME|. Diga {trade} para comprar SSA e Might Ring.")
npcHandler:setMessage(MESSAGE_FAREWELL, "Ate logo, |PLAYERNAME|.")
npcHandler:setMessage(MESSAGE_WALKAWAY, "Volte quando precisar se proteger.")
npcHandler:setMessage(MESSAGE_SENDTRADE, "Confira os amuletos e aneis disponiveis.")
npcHandler:addModule(FocusModule:new(), npcConfig.name, true, true, true)
npcType:register(npcConfig)
