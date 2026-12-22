local internalNpcName = "Eruaran"
local npcType = Game.createNpcType(internalNpcName)
local npcConfig = {}

npcConfig.name = internalNpcName
npcConfig.description = internalNpcName

npcConfig.health = 100
npcConfig.maxHealth = npcConfig.health
npcConfig.walkInterval = 2000
npcConfig.walkRadius = 2

npcConfig.outfit = {
	lookType = 578,
	lookHead = 77,
	lookBody = 70,
	lookLegs = 19,
	lookFeet = 108,
	lookAddons = 3,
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

npcType.onCloseChannel = function(npc, creature)
	npcHandler:onCloseChannel(npc, creature)
end

local storage = Storage.DreamOutfit

local action = {}
local weapon = {}
local weapon_sub = {}
local outfitPrompt = {}

-- Messages
local newAddon = "Aqui está! Aproveite seu novo complemento de outfit!"
local noItems = "Você não possui todos os itens necessários."
local alreadyHaveAddon = "Parece que você já tem este complemento. Não tente me enganar!"

local function containsMessage(message, ...)
	for _, keyword in ipairs({ ... }) do
		if MsgContains(message, keyword) then
			return true
		end
	end
	return false
end

local Config = {
	Create = {
		Clusters = 20,
		DreamMatter = 1,
		Chance = 70, --70%
	},
	Improve = {
		Clusters = 75,
		Chance = 55, --55%
		BreakChance = 50, --50% of chance that when failing the improvement, the weapons is destroyed but you keep the clusters. Else, you keep the weapon and lose the clusters
	},
	Transform = {
		Clusters = 150,
		Chance = 45, --45%
		BreakChance = 50, --50% of chance that when failing the transforming, the weapon is destroyed but you keep all the clusters. Else, the weapon is downgraded to crude piece and you lose half of clusters.
	},
}

local IDS = {
	DREAM_MATTER = 20063,
	CLUSTER_OF_SOLACE = 20062,

	--weapons
	CRUDE_UMBRAL_BLADE = 20064,
	UMBRAL_BLADE = 20065,
	UMBRAL_MASTER_BLADE = 20066,

	CRUDE_UMBRAL_SLAYER = 20067,
	UMBRAL_SLAYER = 20068,
	UMBRAL_MASTER_SLAYER = 20069,

	CRUDE_UMBRAL_AXE = 20070,
	UMBRAL_AXE = 20071,
	UMBRAL_MASTER_AXE = 20072,

	CRUDE_UMBRAL_CHOPPER = 20073,
	UMBRAL_CHOPPER = 20074,
	UMBRAL_MASTER_CHOPPER = 20075,

	CRUDE_UMBRAL_MACE = 20076,
	UMBRAL_MACE = 20077,
	UMBRAL_MASTER_MACE = 20078,

	CRUDE_UMBRAL_HAMMER = 20079,
	UMBRAL_HAMMER = 20080,
	UMBRAL_MASTER_HAMMER = 20081,

	CRUDE_UMBRAL_BOW = 20082,
	UMBRAL_BOW = 20083,
	UMBRAL_MASTER_BOW = 20084,

	CRUDE_UMBRAL_CROSSBOW = 20085,
	UMBRAL_CROSSBOW = 20086,
	UMBRAL_MASTER_CROSSBOW = 20087,

	CRUDE_UMBRAL_SPELLBOOK = 20088,
	UMBRAL_SPELLBOOK = 20089,
	UMBRAL_MASTER_SPELLBOOK = 20090,
}

local TYPES = {
	SWORD = 1,
	AXE = 2,
	CLUB = 3,
	BOW = 4,
	CROSSBOW = 5,
	SPELLBOOK = 6,
}

local SUB_TYPES = {
	BLADE = 1,
	SLAYER = 2,
	AXE = 3,
	CHOPPER = 4,
	MACE = 5,
	HAMMER = 6,
	BOW = 7,
	CROSSBOW = 8,
	SPELLBOOK = 9,
}

local ACTION = {
	CREATE = 1,
	IMPROVE = 2,
	TRANSFORM = 3,
}

local function greetCallback(npc, creature)
	local player = Player(creature)
	if not player then
		return true
	end

	if player:getStorageValue(Storage.EruaranGreeting) > 0 then
		npcHandler:setMessage(MESSAGE_GREET, "Ashari, |PLAYERNAME|! Eu cuido de armas Umbral: posso {criar}, {melhorar} ou {transformar}. Também cuido do {outfit}. Quer um resumo? Diga {ajuda}.")
	else
		npcHandler:setMessage(MESSAGE_GREET, "Bem-vindo, |PLAYERNAME|! Sou Eruaran, especialista em armas Umbral. Posso {criar}, {melhorar} ou {transformar} armas; também cuido do {outfit}. Diga {ajuda} para ver custos e riscos. Minha magia é forte; meu humor, nem tanto.")
		player:setStorageValue(Storage.EruaranGreeting, 1)
	end
	return true
end

npcHandler:setMessage(MESSAGE_GREET, "Bem-vindo, |PLAYERNAME|! Sou Eruaran, especialista em armas Umbral. Posso {criar}, {melhorar} ou {transformar} armas; também cuido do {outfit}. Diga {ajuda} para ver custos e riscos. Minha magia é forte; meu humor, nem tanto.")

local helpJokes = {
	"Se a arma explodir, pelo menos a conversa termina em grande estilo.",
	"Não aceito reclamações depois da tentativa. Só elogios... e mais Clusters.",
	"Minha garantia cobre danos emocionais. Para a arma, consulte os riscos.",
}

local function creatureSayCallback(npc, creature, type, message)
	if not npcHandler:checkInteraction(npc, creature) then
		return false
	end

	local player = Player(creature)
	if not player then
		return true
	end

	local playerId = player:getId()

	if containsMessage(message, "dream warden mask") then
		outfitPrompt[playerId] = "mask"
		npcHandler:say("Para receber o primeiro addon do outfit Dream, preciso de uma Dream Warden Mask. Você trouxe uma? Responda {yes}/{sim} ou {no}/{não}.", npc, creature)
	elseif containsMessage(message, "dream warden claw") then
		outfitPrompt[playerId] = "claw"
		npcHandler:say("Para receber o segundo addon do outfit Dream, preciso de uma Dream Warden Claw. Você trouxe uma? Responda {yes}/{sim} ou {no}/{não}.", npc, creature)
	elseif outfitPrompt[playerId] and containsMessage(message, "no", "não", "nao") then
		outfitPrompt[playerId] = nil
		npcHandler:say("Tudo bem. Volte quando estiver com o item.", npc, creature)
	elseif outfitPrompt[playerId] and containsMessage(message, "yes", "sim") then
		local isMask = outfitPrompt[playerId] == "mask"
		local itemId = isMask and 20276 or 20275
		local storageKey = isMask and storage + 1 or storage
		local addon = isMask and 1 or 2
		outfitPrompt[playerId] = nil

		if not player:isPremium() then
			npcHandler:say("Você precisa ser Premium para receber este addon de outfit.", npc, creature)
		elseif player:getStorageValue(storageKey) >= 1 then
			npcHandler:say(alreadyHaveAddon, npc, creature)
		elseif not player:removeItem(itemId, 1) then
			npcHandler:say(noItems, npc, creature)
		else
			npcHandler:say(newAddon, npc, creature)
			player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
			player:addOutfitAddon(577, addon)
			player:addOutfitAddon(578, addon)
			player:setStorageValue(storageKey, 1)
		end
	elseif containsMessage(message, "outfit") then
		npcHandler:say("Concedo os addons do outfit Dream: diga {dream warden mask} para o primeiro ou {dream warden claw} para o segundo.", npc, creature)
	elseif containsMessage(message, "ajuda", "informação", "informações", "informacao", "informacoes", "help", "talk", "conversar") then
		npcHandler:setTopic(playerId, 0)
		action[playerId] = nil
		npcHandler:say("Resumo rápido: criar um Crude Umbral custa 1 Dream Matter + " .. Config.Create.Clusters .. " Clusters of Solace (chance de " .. Config.Create.Chance .. "%). Melhorar um Crude Umbral custa " .. Config.Improve.Clusters .. " Clusters (chance de " .. Config.Improve.Chance .. "%). Transformar um Umbral em Master custa " .. Config.Transform.Clusters .. " Clusters (chance de " .. Config.Transform.Chance .. "%). Falhas podem consumir materiais ou destruir/rebaixar o item. Para começar, diga {criar}, {melhorar} ou {transformar}. Para outfit, diga {outfit}. " .. helpJokes[math.random(#helpJokes)], npc, creature)
	elseif containsMessage(message, "criar", "create") then
		npcHandler:say("Posso criar {swords}, {axes}, {clubs}, {bows}, {crossbows} e {spellbooks}. Os nomes oficiais ficam em inglês — até os monstros respeitam a tradição.", npc, creature)
		npcHandler:setTopic(playerId, 1)
		action[playerId] = ACTION.CREATE
	elseif containsMessage(message, "melhorar", "improve") then
		npcHandler:say("Um item Crude ainda é só uma sombra do próprio potencial. Melhorá-lo é arriscado e imprevisível, mas pode aumentar bastante seu poder. Posso melhorar {swords}, {axes}, {clubs}, {bows}, {crossbows} e {spellbooks}.", npc, creature)
		npcHandler:setTopic(playerId, 1)
		action[playerId] = ACTION.IMPROVE
	elseif containsMessage(message, "transformar", "transform") then
		npcHandler:say("Às vezes, o destino sorri para quem arrisca alto e sonha grande! Com os {ingredients} certos, posso dar o refinamento final a {swords}, {axes}, {clubs}, {bows}, {crossbows} e {spellbooks}.", npc, creature)
		npcHandler:setTopic(playerId, 1)
		action[playerId] = ACTION.TRANSFORM
	elseif containsMessage(message, "sword") and npcHandler:getTopic(playerId) == 1 then
		weapon[playerId] = TYPES.SWORD
		if action[playerId] == ACTION.CREATE then
			npcHandler:say("Qual arma você quer criar: {crude umbral blade} ou {crude umbral slayer}?", npc, creature)
			npcHandler:setTopic(playerId, 2)
		elseif action[playerId] == ACTION.IMPROVE then
			npcHandler:say("Qual arma você quer melhorar: {crude umbral blade} ou {crude umbral slayer}?", npc, creature)
			npcHandler:setTopic(playerId, 2)
		elseif action[playerId] == ACTION.TRANSFORM then
			npcHandler:say("Qual arma você quer transformar: {umbral blade} ou {umbral slayer}?", npc, creature)
			npcHandler:setTopic(playerId, 2)
		end
	elseif (containsMessage(message, "blade") or containsMessage(message, "slayer")) and npcHandler:getTopic(playerId) == 2 then
		weapon_sub[playerId] = (containsMessage(message, "blade") and SUB_TYPES.BLADE or SUB_TYPES.SLAYER)
		local weaponName = weapon_sub[playerId] == SUB_TYPES.BLADE and "crude umbral blade" or "crude umbral slayer"
		if action[playerId] == ACTION.CREATE then
			npcHandler:say("Quer tentar criar " .. weaponName .. "? Você precisará de " .. Config.Create.DreamMatter .. " Dream Matter e " .. Config.Create.Clusters .. " Clusters of Solace. {Sim} ou {não}?", npc, creature)
			npcHandler:setTopic(playerId, 3)
		elseif action[playerId] == ACTION.IMPROVE then
			npcHandler:say("Quer tentar melhorar " .. weaponName .. " usando " .. Config.Improve.Clusters .. " Clusters of Solace? {Sim} ou {não}?", npc, creature)
			npcHandler:setTopic(playerId, 3)
		elseif action[playerId] == ACTION.TRANSFORM then
			weaponName = weapon_sub[playerId] == SUB_TYPES.BLADE and "umbral blade" or "umbral slayer"
			npcHandler:say("Quer tentar transformar " .. weaponName .. " usando " .. Config.Transform.Clusters .. " Clusters of Solace? {Sim} ou {não}?", npc, creature)
			npcHandler:setTopic(playerId, 3)
		end
	elseif containsMessage(message, "axe") and npcHandler:getTopic(playerId) == 1 then
		weapon[playerId] = TYPES.AXE
		if action[playerId] == ACTION.CREATE then
			npcHandler:say("Qual arma você quer criar: {crude umbral axe} ou {crude umbral chopper}?", npc, creature)
			npcHandler:setTopic(playerId, 2)
		elseif action[playerId] == ACTION.IMPROVE then
			npcHandler:say("Qual arma você quer melhorar: {crude umbral axe} ou {crude umbral chopper}?", npc, creature)
			npcHandler:setTopic(playerId, 2)
		elseif action[playerId] == ACTION.TRANSFORM then
			npcHandler:say("Qual arma você quer transformar: {umbral axe} ou {umbral chopper}?", npc, creature)
			npcHandler:setTopic(playerId, 2)
		end
	elseif (containsMessage(message, "axe") or containsMessage(message, "chopper")) and npcHandler:getTopic(playerId) == 2 then
		weapon_sub[playerId] = (containsMessage(message, "axe") and SUB_TYPES.AXE or SUB_TYPES.CHOPPER)
		if action[playerId] == ACTION.CREATE then
			local weaponName = weapon_sub[playerId] == SUB_TYPES.AXE and "crude umbral axe" or "crude umbral chopper"
			npcHandler:say("Quer tentar criar " .. weaponName .. "? Você precisará de " .. Config.Create.DreamMatter .. " Dream Matter e " .. Config.Create.Clusters .. " Clusters of Solace. {Sim} ou {não}?", npc, creature)
			npcHandler:setTopic(playerId, 3)
		elseif action[playerId] == ACTION.IMPROVE then
			local weaponName = weapon_sub[playerId] == SUB_TYPES.AXE and "crude umbral axe" or "crude umbral chopper"
			npcHandler:say("Quer tentar melhorar " .. weaponName .. " usando " .. Config.Improve.Clusters .. " Clusters of Solace? {Sim} ou {não}?", npc, creature)
			npcHandler:setTopic(playerId, 3)
		elseif action[playerId] == ACTION.TRANSFORM then
			local weaponName = weapon_sub[playerId] == SUB_TYPES.AXE and "umbral axe" or "umbral chopper"
			npcHandler:say("Quer tentar transformar " .. weaponName .. " usando " .. Config.Transform.Clusters .. " Clusters of Solace? {Sim} ou {não}?", npc, creature)
			npcHandler:setTopic(playerId, 3)
		end
	elseif containsMessage(message, "club") and npcHandler:getTopic(playerId) == 1 then
		weapon[playerId] = TYPES.CLUB
		if action[playerId] == ACTION.CREATE then
			npcHandler:say("Qual arma você quer criar: {crude umbral mace} ou {crude umbral hammer}?", npc, creature)
			npcHandler:setTopic(playerId, 2)
		elseif action[playerId] == ACTION.IMPROVE then
			npcHandler:say("Qual arma você quer melhorar: {crude umbral mace} ou {crude umbral hammer}?", npc, creature)
			npcHandler:setTopic(playerId, 2)
		elseif action[playerId] == ACTION.TRANSFORM then
			npcHandler:say("Qual arma você quer transformar: {umbral mace} ou {umbral hammer}?", npc, creature)
			npcHandler:setTopic(playerId, 2)
		end
	elseif (containsMessage(message, "mace") or containsMessage(message, "hammer")) and npcHandler:getTopic(playerId) == 2 then
		weapon_sub[playerId] = (containsMessage(message, "mace") and SUB_TYPES.MACE or SUB_TYPES.HAMMER)
		if action[playerId] == ACTION.CREATE then
			local weaponName = weapon_sub[playerId] == SUB_TYPES.MACE and "crude umbral mace" or "crude umbral hammer"
			npcHandler:say("Quer tentar criar " .. weaponName .. "? Você precisará de " .. Config.Create.DreamMatter .. " Dream Matter e " .. Config.Create.Clusters .. " Clusters of Solace. {Sim} ou {não}?", npc, creature)
			npcHandler:setTopic(playerId, 3)
		elseif action[playerId] == ACTION.IMPROVE then
			local weaponName = weapon_sub[playerId] == SUB_TYPES.MACE and "crude umbral mace" or "crude umbral hammer"
			npcHandler:say("Quer tentar melhorar " .. weaponName .. " usando " .. Config.Improve.Clusters .. " Clusters of Solace? {Sim} ou {não}?", npc, creature)
			npcHandler:setTopic(playerId, 3)
		elseif action[playerId] == ACTION.TRANSFORM then
			local weaponName = weapon_sub[playerId] == SUB_TYPES.MACE and "umbral mace" or "umbral hammer"
			npcHandler:say("Quer tentar transformar " .. weaponName .. " usando " .. Config.Transform.Clusters .. " Clusters of Solace? {Sim} ou {não}?", npc, creature)
			npcHandler:setTopic(playerId, 3)
		end
	elseif containsMessage(message, "bow") and npcHandler:getTopic(playerId) == 1 then
		weapon[playerId] = TYPES.BOW
		if action[playerId] == ACTION.CREATE then
			npcHandler:say("Quer tentar criar crude umbral bow? Você precisará de " .. Config.Create.DreamMatter .. " Dream Matter e " .. Config.Create.Clusters .. " Clusters of Solace. {Sim} ou {não}?", npc, creature)
			npcHandler:setTopic(playerId, 3)
		elseif action[playerId] == ACTION.IMPROVE then
			npcHandler:say("Quer tentar melhorar o crude umbral bow usando " .. Config.Improve.Clusters .. " Clusters of Solace? {Sim} ou {não}?", npc, creature)
			npcHandler:setTopic(playerId, 3)
		elseif action[playerId] == ACTION.TRANSFORM then
			npcHandler:say("Quer tentar transformar o umbral bow usando " .. Config.Transform.Clusters .. " Clusters of Solace? {Sim} ou {não}?", npc, creature)
			npcHandler:setTopic(playerId, 3)
		end
	elseif containsMessage(message, "crossbow") and npcHandler:getTopic(playerId) == 1 then
		weapon[playerId] = TYPES.CROSSBOW
		if action[playerId] == ACTION.CREATE then
			npcHandler:say("Quer tentar criar crude umbral crossbow? Você precisará de " .. Config.Create.DreamMatter .. " Dream Matter e " .. Config.Create.Clusters .. " Clusters of Solace. {Sim} ou {não}?", npc, creature)
			npcHandler:setTopic(playerId, 3)
		elseif action[playerId] == ACTION.IMPROVE then
			npcHandler:say("Quer tentar melhorar o crude umbral crossbow usando " .. Config.Improve.Clusters .. " Clusters of Solace? {Sim} ou {não}?", npc, creature)
			npcHandler:setTopic(playerId, 3)
		elseif action[playerId] == ACTION.TRANSFORM then
			npcHandler:say("Quer tentar transformar o umbral crossbow usando " .. Config.Transform.Clusters .. " Clusters of Solace? {Sim} ou {não}?", npc, creature)
			npcHandler:setTopic(playerId, 3)
		end
	elseif containsMessage(message, "spellbook") and npcHandler:getTopic(playerId) == 1 then
		weapon[playerId] = TYPES.SPELLBOOK
		if action[playerId] == ACTION.CREATE then
			npcHandler:say("Quer tentar criar crude umbral spellbook? Você precisará de " .. Config.Create.DreamMatter .. " Dream Matter e " .. Config.Create.Clusters .. " Clusters of Solace. {Sim} ou {não}?", npc, creature)
			npcHandler:setTopic(playerId, 3)
		elseif action[playerId] == ACTION.IMPROVE then
			npcHandler:say("Quer tentar melhorar o crude umbral spellbook usando " .. Config.Improve.Clusters .. " Clusters of Solace? {Sim} ou {não}?", npc, creature)
			npcHandler:setTopic(playerId, 3)
		elseif action[playerId] == ACTION.TRANSFORM then
			npcHandler:say("Quer tentar transformar o umbral spellbook usando " .. Config.Transform.Clusters .. " Clusters of Solace? {Sim} ou {não}?", npc, creature)
			npcHandler:setTopic(playerId, 3)
		end
	elseif containsMessage(message, "não", "nao", "no") and npcHandler:getTopic(playerId) == 3 then
		npcHandler:say("Tudo bem. A tentativa foi cancelada.", npc, creature)
		npcHandler:removeInteraction(npc, creature)
		npcHandler:resetNpc()
	elseif containsMessage(message, "sim", "yes") and npcHandler:getTopic(playerId) == 3 then
		if action[playerId] == ACTION.CREATE then --create
			if player:getItemCount(IDS.DREAM_MATTER) >= 1 and player:getItemCount(IDS.CLUSTER_OF_SOLACE) >= Config.Create.Clusters then
				if math.random(100) <= Config.Create.Chance then
					local newItemId = (
						weapon[playerId] == TYPES.SWORD and (weapon_sub[playerId] == SUB_TYPES.BLADE and IDS.CRUDE_UMBRAL_BLADE or IDS.CRUDE_UMBRAL_SLAYER)
						or weapon[playerId] == TYPES.AXE and (weapon_sub[playerId] == SUB_TYPES.AXE and IDS.CRUDE_UMBRAL_AXE or IDS.CRUDE_UMBRAL_CHOPPER)
						or weapon[playerId] == TYPES.CLUB and (weapon_sub[playerId] == SUB_TYPES.MACE and IDS.CRUDE_UMBRAL_MACE or IDS.CRUDE_UMBRAL_HAMMER)
						or weapon[playerId] == TYPES.BOW and IDS.CRUDE_UMBRAL_BOW
						or weapon[playerId] == TYPES.CROSSBOW and IDS.CRUDE_UMBRAL_CROSSBOW
						or weapon[playerId] == TYPES.SPELLBOOK and IDS.CRUDE_UMBRAL_SPELLBOOK
						or false
					)
					if newItemId then
						player:addItem(newItemId)
						player:removeItem(IDS.DREAM_MATTER, Config.Create.DreamMatter)
						player:removeItem(IDS.CLUSTER_OF_SOLACE, Config.Create.Clusters)
						npcHandler:say("Seus sonhos são fortes! A criação foi bem-sucedida. Aqui está: " .. ItemType(newItemId):getName() .. ".", npc, creature)
					else
						npcHandler:say("Algo estranho aconteceu! Avise um membro da equipe do servidor.", npc, creature)
					end
				else
					npcHandler:say("Ah, não! O processo falhou.", npc, creature)
					player:removeItem(IDS.DREAM_MATTER, 1)
				end
			else
				npcHandler:say("Você não possui os ingredientes necessários.", npc, creature)
			end
		elseif action[playerId] == ACTION.IMPROVE then --improve
			local oldItemId = (
				weapon[playerId] == TYPES.SWORD and (weapon_sub[playerId] == SUB_TYPES.BLADE and IDS.CRUDE_UMBRAL_BLADE or IDS.CRUDE_UMBRAL_SLAYER)
				or weapon[playerId] == TYPES.AXE and (weapon_sub[playerId] == SUB_TYPES.AXE and IDS.CRUDE_UMBRAL_AXE or IDS.CRUDE_UMBRAL_CHOPPER)
				or weapon[playerId] == TYPES.CLUB and (weapon_sub[playerId] == SUB_TYPES.MACE and IDS.CRUDE_UMBRAL_MACE or IDS.CRUDE_UMBRAL_HAMMER)
				or weapon[playerId] == TYPES.BOW and IDS.CRUDE_UMBRAL_BOW
				or weapon[playerId] == TYPES.CROSSBOW and IDS.CRUDE_UMBRAL_CROSSBOW
				or weapon[playerId] == TYPES.SPELLBOOK and IDS.CRUDE_UMBRAL_SPELLBOOK
				or false
			)
			local newItemId = (oldItemId and oldItemId + 1 or false)
			if player:getItemCount(IDS.CLUSTER_OF_SOLACE) >= Config.Improve.Clusters then
				if newItemId and oldItemId then
					if player:getItemCount(oldItemId) > 0 then
						if math.random(100) <= Config.Improve.Chance then
							player:removeItem(oldItemId, 1)
							player:addItem(newItemId)
							player:removeItem(IDS.CLUSTER_OF_SOLACE, Config.Improve.Clusters)
							npcHandler:say("Seus sonhos são fortes! A melhoria foi bem-sucedida. Aqui está: " .. ItemType(newItemId):getName() .. ".", npc, creature)
						else
							npcHandler:say("Ah, não! O processo falhou.", npc, creature)
							local rand = math.random(100)
							player:removeItem((rand <= Config.Improve.BreakChance and oldItemId or IDS.CLUSTER_OF_SOLACE), (rand <= Config.Improve.BreakChance and 1 or Config.Improve.Clusters))
						end
					else
						npcHandler:say("Você não está com " .. ItemType(oldItemId):getArticle() .. " " .. ItemType(oldItemId):getName() .. ".", npc, creature)
					end
				else
					npcHandler:say("Algo estranho aconteceu! Avise um membro da equipe do servidor.", npc, creature)
				end
			end
		elseif action[playerId] == ACTION.TRANSFORM then --transform
			local oldItemId = (
				weapon[playerId] == TYPES.SWORD and (weapon_sub[playerId] == SUB_TYPES.BLADE and IDS.UMBRAL_BLADE or IDS.UMBRAL_SLAYER)
				or weapon[playerId] == TYPES.AXE and (weapon_sub[playerId] == SUB_TYPES.AXE and IDS.UMBRAL_AXE or IDS.UMBRAL_CHOPPER)
				or weapon[playerId] == TYPES.CLUB and (weapon_sub[playerId] == SUB_TYPES.MACE and IDS.UMBRAL_MACE or IDS.UMBRAL_HAMMER)
				or weapon[playerId] == TYPES.BOW and IDS.UMBRAL_BOW
				or weapon[playerId] == TYPES.CROSSBOW and IDS.UMBRAL_CROSSBOW
				or weapon[playerId] == TYPES.SPELLBOOK and IDS.UMBRAL_SPELLBOOK
				or false
			)
			local newItemId = (oldItemId and oldItemId + 1 or false)
			if player:getItemCount(IDS.CLUSTER_OF_SOLACE) >= Config.Transform.Clusters then
				if newItemId and oldItemId then
					if player:getItemCount(oldItemId) > 0 then
						if math.random(100) <= Config.Transform.Chance then
							player:removeItem(oldItemId, 1)
							player:addItem(newItemId)
							player:removeItem(IDS.CLUSTER_OF_SOLACE, Config.Transform.Clusters)
							npcHandler:say("Seus sonhos são fortes! A transformação foi bem-sucedida. Aqui está: " .. ItemType(newItemId):getName() .. ".", npc, creature)
						else
							npcHandler:say("Ah, não! O processo falhou.", npc, creature)
							local rand = math.random(100)
							if Config.Transform.BreakChance <= rand then
								player:removeItem(oldItemId, 1)
							else
								player:removeItem(oldItemId, 1)
								player:addItem(oldItemId - 1, 1)
								player:removeItem(IDS.CLUSTER_OF_SOLACE, Config.Transform.Clusters / 2)
							end
						end
					else
						npcHandler:say("Você não está com " .. ItemType(oldItemId):getArticle() .. " " .. ItemType(oldItemId):getName() .. ".", npc, creature)
					end
				else
					npcHandler:say("Algo estranho aconteceu! Avise um membro da equipe do servidor.", npc, creature)
				end
			end
		end
		npcHandler:removeInteraction(npc, creature)
		npcHandler:resetNpc()
	end
end

keywordHandler:addKeyword({ "outfit" }, StdModule.say, { npcHandler = npcHandler, text = "Concedo os addons do outfit Dream. Diga {dream warden mask} para o primeiro ou {dream warden claw} para o segundo." })

-- Greeting message
keywordHandler:addGreetKeyword({ "ashari", "oi" }, { npcHandler = npcHandler, text = "Olá, |PLAYERNAME|! Sou Eruaran: crio, melhoro e transformo armas Umbral, além de conceder o outfit Dream. Diga {criar}, {melhorar}, {transformar}, {outfit} ou {ajuda}. Minha magia é melhor que minhas piadas." })
--Farewell message
keywordHandler:addFarewellKeyword({ "asgha thrazi", "tchau" }, { npcHandler = npcHandler, text = "Até mais, |PLAYERNAME|." })

npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, creatureSayCallback)
npcHandler:setCallback(CALLBACK_GREET, greetCallback)

npcHandler:setMessage(MESSAGE_FAREWELL, "Até mais!")

npcHandler:addModule(FocusModule:new(), npcConfig.name, true, true, true)

-- npcType registering the npcConfig table
npcType:register(npcConfig)
