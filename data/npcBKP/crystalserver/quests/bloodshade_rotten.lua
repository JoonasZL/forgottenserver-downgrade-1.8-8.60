local npcType = Game.createNpcType("Bloodshade Rotten")
local npcConfig = {}

local npcName = "A Bloodshade"
npcConfig.name = npcName
npcConfig.description = npcName

npcConfig.health = 100
npcConfig.maxHealth = npcConfig.health
npcConfig.walkInterval = 0
npcConfig.walkRadius = 0

npcConfig.outfit = {
	lookType = 1414,
}

npcConfig.flags = {
	floorchange = false,
}

local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)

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

local function creatureSayCallback(npc, creature, type, message)
	local player = Player(creature)
	local playerId = player:getId()

	if not npcHandler:checkInteraction(npc, creature) then
		return false
	end

	local access = player:kv():scoped("rotten-blood-quest"):get("access") or 0
	if access == 5 then
		npcHandler:say(RottenBloodLocale.text(player, "npcAlreadyStarted"), npc, creature)
		npcHandler:setTopic(playerId, 0)
		return true
	end

	message = message:lower()
	if MsgContains(message, "quest") or MsgContains(message, "missao") or MsgContains(message, "mision") then
		npcHandler:say({
			RottenBloodLocale.text(player, "npcRotten1"),
			RottenBloodLocale.text(player, "npcRotten2"),
			RottenBloodLocale.text(player, "npcRotten3"),
		}, npc, creature)
		player:kv():scoped("rotten-blood-quest"):set("access", 5)
	end

	return true
end

npcHandler:setMessage(MESSAGE_GREET, RottenBloodLocale.text(nil, "npcGreet"))
npcHandler:setMessage(MESSAGE_WALKAWAY, RottenBloodLocale.text(nil, "npcBye"))
npcHandler:setMessage(MESSAGE_FAREWELL, RottenBloodLocale.text(nil, "npcByeName"))

npcHandler:setCallback(CALLBACK_GREET, function(cid)
	local player = Player(cid)
	npcHandler:setMessage(MESSAGE_GREET, RottenBloodLocale.text(player, "npcGreet"))
	return true
end)
npcHandler:setCallback(CALLBACK_FAREWELL, function(cid)
	npcHandler:setMessage(MESSAGE_FAREWELL, RottenBloodLocale.text(Player(cid), "npcByeName"))
	return true
end)
npcHandler:setCallback(CALLBACK_CREATURE_DISAPPEAR, function(cid)
	npcHandler:setMessage(MESSAGE_WALKAWAY, RottenBloodLocale.text(Player(cid), "npcBye"))
	return true
end)

npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, creatureSayCallback)
npcHandler:addModule(FocusModule:new(), npcConfig.name, true, true, true)

npcType:register(npcConfig)
