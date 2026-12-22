local npcType = Game.createNpcType("Bloodshade Sacrifice")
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
	if access > 2 then
		npcHandler:say(RottenBloodLocale.text(player, "alreadyAccess"), npc, creature)
		npcHandler:setTopic(playerId, 0)
		return true
	end

	message = message:lower()
	if MsgContains(message, "quest") or MsgContains(message, "missao") or MsgContains(message, "mision") then
		npcHandler:say({
			RottenBloodLocale.text(player, "npcSacrifice1"),
			RottenBloodLocale.text(player, "npcSacrifice2"),
			RottenBloodLocale.text(player, "npcSacrifice3"),
		}, npc, creature)
		npcHandler:setTopic(playerId, 1)
	elseif (MsgContains(message, "detour") or MsgContains(message, "atalho") or MsgContains(message, "atajo")) and npcHandler:getTopic(playerId) == 1 then
		npcHandler:say({
			RottenBloodLocale.text(player, "npcDetour1"),
			RottenBloodLocale.text(player, "npcDetour2"),
		}, npc, creature)
		npcHandler:setTopic(playerId, 2)
	elseif (MsgContains(message, "yes") or MsgContains(message, "sim") or MsgContains(message, "si")) and npcHandler:getTopic(playerId) == 2 then
		npcHandler:say(RottenBloodLocale.text(player, "npcConfirmPay"), npc, creature)
		npcHandler:setTopic(playerId, 3)
	elseif (MsgContains(message, "yes") or MsgContains(message, "sim") or MsgContains(message, "si")) and npcHandler:getTopic(playerId) == 3 then
		if not player:removeMoneyBank(5000000) then
			npcHandler:say(RottenBloodLocale.text(player, "npcNoGold"), npc, creature)
			npcHandler:setTopic(playerId, 0)
			return true
		end
		npcHandler:say(RottenBloodLocale.text(player, "npcPaid"), npc, creature)
		npcHandler:setTopic(playerId, 0)
		player:kv():scoped("rotten-blood-quest"):set("access", 4)
	elseif (MsgContains(message, "no") or MsgContains(message, "nao")) and npcHandler:getTopic(playerId) == 1 then
		npcHandler:setTopic(playerId, 0)
		npcHandler:say(RottenBloodLocale.text(player, "npcNo"), npc, creature)
	end

	return true
end

npcHandler:setMessage(MESSAGE_GREET, RottenBloodLocale.text(nil, "npcGreet"))
npcHandler:setMessage(MESSAGE_WALKAWAY, RottenBloodLocale.text(nil, "npcBye"))
npcHandler:setMessage(MESSAGE_FAREWELL, RottenBloodLocale.text(nil, "npcByeName"))

npcHandler:setCallback(CALLBACK_GREET, function(cid)
	npcHandler:setMessage(MESSAGE_GREET, RottenBloodLocale.text(Player(cid), "npcGreet"))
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
