local internalNpcName = "Tasker"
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
	lookHead = 19,
	lookBody = 86,
	lookLegs = 87,
	lookFeet = 95,
	lookAddons = 3,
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

local pendingTaskStorage = 9999
local tasks = {
	{ name = "Demon Vip", monsterName = "demon vip", rewardExp = 30000000, storage = 9004, killStorage = 9005, timesStorage = 9105, claimStorage = 9205 },
	{ name = "Ferumbras Vip", monsterName = "ferumbras vip", rewardExp = 30000000, storage = 9006, killStorage = 9007, timesStorage = 9107, claimStorage = 9207 },
	{ name = "Frost Dragon Vip", monsterName = "frost dragon vip", rewardExp = 30000000, storage = 9008, killStorage = 9009, timesStorage = 9109, claimStorage = 9209 },
	{ name = "Grim Reaper Vip", monsterName = "grim reaper vip", rewardExp = 30000000, storage = 9010, killStorage = 9011, timesStorage = 9111, claimStorage = 9211 },
	{ name = "Hydra Vip", monsterName = "hydra vip", rewardExp = 30000000, storage = 9012, killStorage = 9013, timesStorage = 9113, claimStorage = 9213 },
	{ name = "Medusa Vip", monsterName = "medusa vip", rewardExp = 30000000, storage = 9014, killStorage = 9015, timesStorage = 9115, claimStorage = 9215 },
	{ name = "Warlock Vip", monsterName = "warlock vip", rewardExp = 30000000, storage = 9016, killStorage = 9017, timesStorage = 9117, claimStorage = 9217 },
}

local function taskListText()
	local names = {}
	for _, task in ipairs(tasks) do
		names[#names + 1] = "{" .. task.monsterName .. "}"
	end
	return table.concat(names, ", ")
end

local function greetCallback(npc, creature)
	npcHandler:say("Ola, |PLAYERNAME|! Quer pegar uma {task} ou fazer um {report}?", npc, creature)
	npcHandler:setInteraction(npc, creature)
	return true
end

local function creatureSayCallback(npc, creature, type, message)
	if not npcHandler:checkInteraction(npc, creature) then
		return false
	end

	local player = Player(creature)
	if not player then
		return false
	end

	local playerId = player:getId()
	local text = message:lower()

	if MsgContains(text, "task") then
		npcHandler:say("Posso oferecer: " .. taskListText() .. ". Qual deseja?", npc, creature)
		npcHandler:setTopic(playerId, 1)
		return true
	end

	if npcHandler:getTopic(playerId) == 1 then
		for taskId, task in ipairs(tasks) do
			if MsgContains(text, task.name:lower()) or MsgContains(text, task.monsterName) then
				if player:getStorageValue(task.storage) == 0 then
					npcHandler:say("Você já iniciou a tarefa de " .. task.name .. ". Continue cacando!", npc, creature)
					npcHandler:setTopic(playerId, 0)
				else
					npcHandler:say("Deseja iniciar a task de " .. task.name .. "?", npc, creature)
					player:setStorageValue(pendingTaskStorage, taskId)
					npcHandler:setTopic(playerId, 2)
				end
				return true
			end
		end
		npcHandler:say("Não reconheci essa tarefa. Diga o nome do monstro que aparece entre chaves.", npc, creature)
		return true
	end

	if npcHandler:getTopic(playerId) == 2 then
		if MsgContains(text, "yes") then
			local taskId = player:getStorageValue(pendingTaskStorage)
			local task = tasks[taskId]
			if task then
				player:setStorageValue(task.storage, 0)
				player:setStorageValue(task.killStorage, 0)
				npcHandler:say("Task de " .. task.name .. " iniciada! Boa caca!", npc, creature)
			end
			player:setStorageValue(pendingTaskStorage, -1)
			npcHandler:setTopic(playerId, 0)
		elseif MsgContains(text, "no") then
			player:setStorageValue(pendingTaskStorage, -1)
			npcHandler:setTopic(playerId, 0)
			npcHandler:say("Tudo bem. Escolha outra task quando quiser.", npc, creature)
		end
		return true
	end

	if MsgContains(text, "report") then
		for _, task in ipairs(tasks) do
			local timesDone = math.max(0, player:getStorageValue(task.timesStorage))
			local claimed = math.max(0, player:getStorageValue(task.claimStorage))
			if player:getStorageValue(task.storage) == 0 and timesDone > claimed then
				player:addExperience(task.rewardExp, true)
				player:setStorageValue(task.claimStorage, timesDone)
				npcHandler:say(string.format("Excelente! Tarefa de %s concluída. Você ganhou %d de experiência!", task.name, task.rewardExp), npc, creature)
				return true
			end
		end
		npcHandler:say("Sem conclusao pendente. Continue cacando e volte depois.", npc, creature)
		return true
	end

	return true
end

npcHandler:setCallback(CALLBACK_GREET, greetCallback)
npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, creatureSayCallback)
npcHandler:setMessage(MESSAGE_FAREWELL, "Ate logo, |PLAYERNAME|.")
npcHandler:setMessage(MESSAGE_WALKAWAY, "Volte quando concluir sua task.")
npcHandler:addModule(FocusModule:new(), npcConfig.name, true, true, true)
npcType:register(npcConfig)
