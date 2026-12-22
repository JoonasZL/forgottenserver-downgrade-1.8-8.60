local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)
NpcSystem.parseParameters(npcHandler)

function onCreatureAppear(cid) npcHandler:onCreatureAppear(cid) end
function onCreatureDisappear(cid) npcHandler:onCreatureDisappear(cid) end
function onCreatureSay(creature, type, message) npcHandler:onCreatureSay(creature, type, message) end
function onThink() npcHandler:onThink() end

local function creatureSayCallback(creature, type, message)
	local player = Player(creature)
	local playerId = player:getId()
	
	if not npcHandler:checkInteraction(creature) then
		return false
	end
	
	if MsgContains(message, "stamina scroll") then
		npcHandler:say("The {stamina scroll} would cost about {3kk}, are you willing to pay it? just say {yes}.", creature)
		npcHandler:setTopic(playerId, 1)
	elseif MsgContains(message, "yes") and npcHandler:getTopic(playerId) == 1 then
		if not player:removeMoneyNpc(3000000) then
			npcHandler:say("Sorry, you don't have enough gold.", creature)
			npcHandler:setTopic(playerId, 0)
			return true
		end
		npcHandler:setTopic(playerId, 0)
		npcHandler:say("Here is your stamina scroll, with the scroll on top you will be able to pass the portal.", creature)
		player:addItem(347, 1)
	elseif MsgContains(message, "no") and npcHandler:getTopic(playerId) == 1 then
		npcHandler:setTopic(playerId, 0)
		npcHandler:say("Ok then not.", creature)
	end

	return true
end

keywordHandler:addKeyword({'help'}, StdModule.say, {npcHandler = npcHandler, text = 'This is a scroll that gives you access to enter the portal, when you enter the portal you meet some trainers who recover 2 minutes of stamina every 5 minutes. You also have access for 8 hours.'})

npcHandler:setMessage(MESSAGE_GREET, "Hello dear |PLAYERNAME|, are you looking for a {stamina scroll}? Of course I can sell it to you. If you have questions, just say {help} to explain how it works.")
npcHandler:setMessage(MESSAGE_WALKAWAY, "Bye.")
npcHandler:setMessage(MESSAGE_FAREWELL, "Bye, |PLAYERNAME|.")

npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, creatureSayCallback)
npcHandler:addModule(FocusModule:new())
