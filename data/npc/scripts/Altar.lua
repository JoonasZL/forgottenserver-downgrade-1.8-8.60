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
	
	if MsgContains(message, "kneel") then
		npcHandler:say("Prepare your offer and cling to the sanctitity of this place.", creature)
		npcHandler:setTopic(playerId, 1)
	elseif MsgContains(message, "offer") and npcHandler:getTopic(playerId) == 1 then
		npcHandler:say("Five tainted hearts and five darklight hearts drowned in a worldly wealth of 50000000 gold pieces for the righteous. Are you prepared?", creature)
		npcHandler:setTopic(playerId, 2)
	elseif MsgContains(message, "yes") and npcHandler:getTopic(playerId) == 2 then
		npcHandler:setTopic(playerId, 0)
		if player:getItemCount(43855) < 5 or player:getItemCount(43854) < 5 then
			npcHandler:say("Sorry, you don't have all items.", creature)
			return true
		end

		if not player:removeMoneyNpc(50000000) then
			npcHandler:say("Sorry, you don't have enough gold.", creature)
			return true
		end

		if player:removeItem(43855, 5) and player:removeItem(43854, 5) then
			player:addItem(BAG_YOU_COVET, 1)
			npcHandler:say("Your sacrifice has been accepted, mortal. Embrace your reward!", creature)
		end
	elseif MsgContains(message, "no") and npcHandler:getTopic(playerId) == 1 then
		npcHandler:setTopic(playerId, 0)
		npcHandler:say("Ok then not.", creature)
	end

	return true
end

npcHandler:setMessage(MESSAGE_GREET, "Kneel before the all-devouring power of blooded decay.")
npcHandler:setMessage(MESSAGE_WALKAWAY, "Bye.")
npcHandler:setMessage(MESSAGE_FAREWELL, "Bye, |PLAYERNAME|.")

npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, creatureSayCallback)
npcHandler:addModule(FocusModule:new())
