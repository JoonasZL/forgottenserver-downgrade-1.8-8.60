 local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)
NpcSystem.parseParameters(npcHandler)

function onCreatureAppear(cid)			npcHandler:onCreatureAppear(cid)			end
function onCreatureDisappear(cid)		npcHandler:onCreatureDisappear(cid)			end
function onCreatureSay(cid, type, msg)		npcHandler:onCreatureSay(cid, type, msg)		end
function onThink()		npcHandler:onThink()		end

dream     = 23042

local newaddon = 'Aqui está! Aproveite seu novo complemento de outfit!'
local noitems = 'Você não possui todos os itens necessários.'
local already = 'Parece que você já tem este complemento. Não tente me enganar!'

local action = {}
local weapon = {}
local weapon_sub = {}
local outfitPrompt = {}

local Config = {
	Create = {
		Clusters = 20,
		DreamMatter = 1,
		Chance = 70 --70%
	},
	Improve = {
		Clusters = 75,
		Chance = 55, --55%
		BreakChance = 50 --50% of chance that when failing the improvement, the weapons is destroyed but you keep the clusters. Else, you keep the weapon and lose the clusters
	},
	Transform = {
		Clusters = 150,
		Chance = 45, --45%
		BreakChance = 50 --50% of chance that when failing the transforming, the weapon is destroyed but you keep all the clusters. Else, the weapon is downgraded to crude piece and you lose half of clusters.
	}
}

local function containsMessage(message, ...)
	for _, keyword in ipairs({ ... }) do
		if msgcontains(message, keyword) then
			return true
		end
	end
	return false
end

local IDS = {
	DREAM_MATTER = 22397,
	CLUSTER_OF_SOLACE = 22396,

	--weapons
	CRUDE_UMBRAL_BLADE = 22398,
	UMBRAL_BLADE = 22399,
	UMBRAL_MASTER_BLADE = 22400,

	CRUDE_UMBRAL_SLAYER = 22401,
	UMBRAL_SLAYER = 22402,
	UMBRAL_MASTER_SLAYER = 22403,

	CRUDE_UMBRAL_AXE = 22404,
	UMBRAL_AXE = 22405,
	UMBRAL_MASTER_AXE = 22406,

	CRUDE_UMBRAL_CHOPPER = 22407,
	UMBRAL_CHOPPER = 22408,
	UMBRAL_MASTER_CHOPPER = 22409,

	CRUDE_UMBRAL_MACE = 22410,
	UMBRAL_MACE = 22411,
	UMBRAL_MASTER_MACE = 22412,

	CRUDE_UMBRAL_HAMMER = 22413,
	UMBRAL_HAMMER = 22414,
	UMBRAL_MASTER_HAMMER = 22415,

	CRUDE_UMBRAL_BOW = 22416,
	UMBRAL_BOW = 22417,
	UMBRAL_MASTER_BOW = 22418,

	CRUDE_UMBRAL_CROSSBOW = 22419,
	UMBRAL_CROSSBOW = 22420,
	UMBRAL_MASTER_CROSSBOW = 22421,

	CRUDE_UMBRAL_SPELLBOOK = 22422,
	UMBRAL_SPELLBOOK = 22423,
	UMBRAL_MASTER_SPELLBOOK = 22424
}

local TYPES = {
	SWORD = 1,
	AXE = 2,
	CLUB = 3,
	BOW = 4,
	CROSSBOW = 5,
	SPELLBOOK = 6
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
	SPELLBOOK = 9
}

local ACTION = {
	CREATE = 1,
	IMPROVE = 2,
	TRANSFORM = 3
}

	 -- dream START --


function dreamFirst(cid, message, keywords, parameters, node)

    if(not npcHandler:checkInteraction(cid)) then
        return false
    end

    if isPremium(cid) then
    addon = getPlayerStorageValue(cid,dream)
    if addon == -1 then
        if getPlayerItemCount(cid,22610) >= 1 then
        if doPlayerRemoveItem(cid,22610,1) then
            selfSay(newaddon, cid)

            doSendMagicEffect(getCreaturePosition(cid), 13)
            doPlayerAddOutfit(cid, 577, 1)
            doPlayerAddOutfit(cid, 578, 1)
            setPlayerStorageValue(cid,dream,1)
        end
        else
            selfSay(noitems, cid)
        end
    else
        selfSay(already, cid)
    end
    end

end

function dreamSecond(cid, message, keywords, parameters, node)

    if(not npcHandler:checkInteraction(cid)) then
        return false
    end

    if isPremium(cid) then
    addon = getPlayerStorageValue(cid,dream+1)
    if addon == -1 then
        if getPlayerItemCount(cid,22609) >= 1 then
        if doPlayerRemoveItem(cid,22609,1) then
            selfSay(newaddon, cid)

            doSendMagicEffect(getCreaturePosition(cid), 13)
           doPlayerAddOutfit(cid, 577, 2)
            doPlayerAddOutfit(cid, 578, 2)
            setPlayerStorageValue(cid,dream+1,1)
        end
        else
            selfSay(noitems, cid)
        end
    else
        selfSay(already, cid)
    end
    end

end
-- dream END --

local function greetCallback(cid)
	local player = Player(cid)
	if player:getStorageValue(Storage.EruaranGreeting) > 0 then
		npcHandler:setMessage(MESSAGE_GREET, "Ashari, |PLAYERNAME|! Eu cuido de armas Umbral: posso {criar}, {melhorar} ou {transformar}. Também cuido do {outfit}. Quer um resumo? Diga {ajuda}.")
	else
		npcHandler:setMessage(MESSAGE_GREET, 'Bem-vindo, |PLAYERNAME|! Sou Eruaran, especialista em armas Umbral. Posso {criar}, {melhorar} ou {transformar} armas; também cuido do {outfit}. Diga {ajuda} para ver custos e riscos. Minha magia é forte; meu humor, nem tanto.')
		player:setStorageValue(Storage.EruaranGreeting, 1)
	end
	return true
end

local helpJokes = {
	"Se a arma explodir, pelo menos a conversa termina em grande estilo.",
	"Não aceito reclamações depois da tentativa. Só elogios... e mais Clusters.",
	"Minha garantia cobre danos emocionais. Para a arma, consulte os riscos.",
}

local function creatureSayCallback(cid, type, msg)
	if not npcHandler:checkInteraction(cid) then
		return false
	end

	local player = Player(cid)
	if containsMessage(msg, "dream warden mask") then
		outfitPrompt[cid] = "mask"
		npcHandler:say("Para receber o primeiro addon do outfit Dream, preciso de uma Dream Warden Mask. Você trouxe uma? Responda {yes}/{sim} ou {no}/{não}.", cid)
	elseif containsMessage(msg, "dream warden claw") then
		outfitPrompt[cid] = "claw"
		npcHandler:say("Para receber o segundo addon do outfit Dream, preciso de uma Dream Warden Claw. Você trouxe uma? Responda {yes}/{sim} ou {no}/{não}.", cid)
	elseif outfitPrompt[cid] and containsMessage(msg, "no", "não", "nao") then
		outfitPrompt[cid] = nil
		npcHandler:say("Tudo bem. Volte quando estiver com o item.", cid)
	elseif outfitPrompt[cid] and containsMessage(msg, "yes", "sim") then
		local isMask = outfitPrompt[cid] == "mask"
		local itemId = isMask and 22610 or 22609
		local storageKey = isMask and dream or dream + 1
		local addon = isMask and 1 or 2
		outfitPrompt[cid] = nil

		if not player:isPremium() then
			npcHandler:say("Você precisa ser Premium para receber este addon de outfit.", cid)
		elseif player:getStorageValue(storageKey) >= 1 then
			npcHandler:say(already, cid)
		elseif not player:removeItem(itemId, 1) then
			npcHandler:say(noitems, cid)
		else
			npcHandler:say(newaddon, cid)
			player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
			player:addOutfitAddon(577, addon)
			player:addOutfitAddon(578, addon)
			player:setStorageValue(storageKey, 1)
		end
	elseif containsMessage(msg, "outfit") then
		npcHandler:say("Concedo os addons do outfit Dream: diga {dream warden mask} para o primeiro ou {dream warden claw} para o segundo.", cid)
	elseif containsMessage(msg, "ajuda", "informação", "informações", "informacao", "informacoes", "help", "talk", "conversar") then
		npcHandler.topic[cid] = 0
		action[cid] = nil
		npcHandler:say("Resumo rápido: criar um Crude Umbral custa 1 Dream Matter + " .. Config.Create.Clusters .. " Clusters of Solace (chance de " .. Config.Create.Chance .. "%). Melhorar um Crude Umbral custa " .. Config.Improve.Clusters .. " Clusters (chance de " .. Config.Improve.Chance .. "%). Transformar um Umbral em Master custa " .. Config.Transform.Clusters .. " Clusters (chance de " .. Config.Transform.Chance .. "%). Falhas podem consumir materiais ou destruir/rebaixar o item. Para começar, diga {criar}, {melhorar} ou {transformar}. Para outfit, diga {outfit}. " .. helpJokes[math.random(#helpJokes)], cid)
	elseif containsMessage(msg, "criar", "create") then
		npcHandler:say("Posso criar {swords}, {axes}, {clubs}, {bows}, {crossbows} e {spellbooks}. Os nomes oficiais ficam em inglês — até os monstros respeitam a tradição.", cid)
		npcHandler.topic[cid] = 1
		action[cid] = ACTION.CREATE
	elseif containsMessage(msg, "melhorar", "improve") then
		npcHandler:say("Um item Crude ainda é só uma sombra do próprio potencial. Melhorá-lo é arriscado e imprevisível, mas pode aumentar bastante seu poder. Posso melhorar {swords}, {axes}, {clubs}, {bows}, {crossbows} e {spellbooks}.", cid)
		npcHandler.topic[cid] = 1
		action[cid] = ACTION.IMPROVE
	elseif containsMessage(msg, "transformar", "transform") then
		npcHandler:say("Às vezes, o destino sorri para quem arrisca alto e sonha grande! Com os {ingredients} certos, posso dar o refinamento final a {swords}, {axes}, {clubs}, {bows}, {crossbows} e {spellbooks}.", cid)
		npcHandler.topic[cid] = 1
		action[cid] = ACTION.TRANSFORM
	elseif containsMessage(msg, "sword") and npcHandler.topic[cid] == 1 then
		weapon[cid] = TYPES.SWORD
		if action[cid] == ACTION.CREATE then
			npcHandler:say("Qual arma você quer criar: {crude umbral blade} ou {crude umbral slayer}?", cid)
			npcHandler.topic[cid] = 2
		elseif action[cid] == ACTION.IMPROVE then
			npcHandler:say("Qual arma você quer melhorar: {crude umbral blade} ou {crude umbral slayer}?", cid)
			npcHandler.topic[cid] = 2
		elseif action[cid] == ACTION.TRANSFORM then
			npcHandler:say("Qual arma você quer transformar: {umbral blade} ou {umbral slayer}?", cid)
			npcHandler.topic[cid] = 2
		end
	elseif (containsMessage(msg, "blade") or containsMessage(msg, "slayer")) and npcHandler.topic[cid] == 2 then
		weapon_sub[cid] = (containsMessage(msg, "blade") and SUB_TYPES.BLADE or SUB_TYPES.SLAYER)
		local weaponName = weapon_sub[cid] == SUB_TYPES.BLADE and "crude umbral blade" or "crude umbral slayer"
		if action[cid] == ACTION.CREATE then
			npcHandler:say("Quer tentar criar " .. weaponName .. "? Você precisará de " .. Config.Create.DreamMatter .. " Dream Matter e " .. Config.Create.Clusters .. " Clusters of Solace. {Sim} ou {não}?", cid)
			npcHandler.topic[cid] = 3
		elseif action[cid] == ACTION.IMPROVE then
			npcHandler:say("Quer tentar melhorar " .. weaponName .. " usando " .. Config.Improve.Clusters .. " Clusters of Solace? {Sim} ou {não}?", cid)
			npcHandler.topic[cid] = 3
		elseif action[cid] == ACTION.TRANSFORM then
			weaponName = weapon_sub[cid] == SUB_TYPES.BLADE and "umbral blade" or "umbral slayer"
			npcHandler:say("Quer tentar transformar " .. weaponName .. " usando " .. Config.Transform.Clusters .. " Clusters of Solace? {Sim} ou {não}?", cid)
			npcHandler.topic[cid] = 3
		end
	elseif containsMessage(msg, "axe") and npcHandler.topic[cid] == 1 then
		weapon[cid] = TYPES.AXE
		if action[cid] == ACTION.CREATE then
			npcHandler:say("Qual arma você quer criar: {crude umbral axe} ou {crude umbral chopper}?", cid)
			npcHandler.topic[cid] = 2
		elseif action[cid] == ACTION.IMPROVE then
			npcHandler:say("Qual arma você quer melhorar: {crude umbral axe} ou {crude umbral chopper}?", cid)
			npcHandler.topic[cid] = 2
		elseif action[cid] == ACTION.TRANSFORM then
			npcHandler:say("Qual arma você quer transformar: {umbral axe} ou {umbral chopper}?", cid)
			npcHandler.topic[cid] = 2
		end
	elseif (containsMessage(msg, "axe") or containsMessage(msg, "chopper")) and npcHandler.topic[cid] == 2 then
		weapon_sub[cid] = (containsMessage(msg, "axe") and SUB_TYPES.AXE or SUB_TYPES.CHOPPER)
		if action[cid] == ACTION.CREATE then
			local weaponName = weapon_sub[cid] == SUB_TYPES.AXE and "crude umbral axe" or "crude umbral chopper"
			npcHandler:say("Quer tentar criar " .. weaponName .. "? Você precisará de " .. Config.Create.DreamMatter .. " Dream Matter e " .. Config.Create.Clusters .. " Clusters of Solace. {Sim} ou {não}?", cid)
			npcHandler.topic[cid] = 3
		elseif action[cid] == ACTION.IMPROVE then
			local weaponName = weapon_sub[cid] == SUB_TYPES.AXE and "crude umbral axe" or "crude umbral chopper"
			npcHandler:say("Quer tentar melhorar " .. weaponName .. " usando " .. Config.Improve.Clusters .. " Clusters of Solace? {Sim} ou {não}?", cid)
			npcHandler.topic[cid] = 3
		elseif action[cid] == ACTION.TRANSFORM then
			local weaponName = weapon_sub[cid] == SUB_TYPES.AXE and "umbral axe" or "umbral chopper"
			npcHandler:say("Quer tentar transformar " .. weaponName .. " usando " .. Config.Transform.Clusters .. " Clusters of Solace? {Sim} ou {não}?", cid)
			npcHandler.topic[cid] = 3
		end
	elseif containsMessage(msg, "club") and npcHandler.topic[cid] == 1 then
		weapon[cid] = TYPES.CLUB
		if action[cid] == ACTION.CREATE then
			npcHandler:say("Qual arma você quer criar: {crude umbral mace} ou {crude umbral hammer}?", cid)
			npcHandler.topic[cid] = 2
		elseif action[cid] == ACTION.IMPROVE then
			npcHandler:say("Qual arma você quer melhorar: {crude umbral mace} ou {crude umbral hammer}?", cid)
			npcHandler.topic[cid] = 2
		elseif action[cid] == ACTION.TRANSFORM then
			npcHandler:say("Qual arma você quer transformar: {umbral mace} ou {umbral hammer}?", cid)
			npcHandler.topic[cid] = 2
		end
	elseif (containsMessage(msg, "mace") or containsMessage(msg, "hammer")) and npcHandler.topic[cid] == 2 then
		weapon_sub[cid] = (containsMessage(msg, "mace") and SUB_TYPES.MACE or SUB_TYPES.HAMMER)
		if action[cid] == ACTION.CREATE then
			local weaponName = weapon_sub[cid] == SUB_TYPES.MACE and "crude umbral mace" or "crude umbral hammer"
			npcHandler:say("Quer tentar criar " .. weaponName .. "? Você precisará de " .. Config.Create.DreamMatter .. " Dream Matter e " .. Config.Create.Clusters .. " Clusters of Solace. {Sim} ou {não}?", cid)
			npcHandler.topic[cid] = 3
		elseif action[cid] == ACTION.IMPROVE then
			local weaponName = weapon_sub[cid] == SUB_TYPES.MACE and "crude umbral mace" or "crude umbral hammer"
			npcHandler:say("Quer tentar melhorar " .. weaponName .. " usando " .. Config.Improve.Clusters .. " Clusters of Solace? {Sim} ou {não}?", cid)
			npcHandler.topic[cid] = 3
		elseif action[cid] == ACTION.TRANSFORM then
			local weaponName = weapon_sub[cid] == SUB_TYPES.MACE and "umbral mace" or "umbral hammer"
			npcHandler:say("Quer tentar transformar " .. weaponName .. " usando " .. Config.Transform.Clusters .. " Clusters of Solace? {Sim} ou {não}?", cid)
			npcHandler.topic[cid] = 3
		end
	elseif containsMessage(msg, "bow") and npcHandler.topic[cid] == 1 then
		weapon[cid] = TYPES.BOW
		if action[cid] == ACTION.CREATE then
			npcHandler:say("Quer tentar criar crude umbral bow? Você precisará de " .. Config.Create.DreamMatter .. " Dream Matter e " .. Config.Create.Clusters .. " Clusters of Solace. {Sim} ou {não}?", cid)
			npcHandler.topic[cid] = 3
		elseif action[cid] == ACTION.IMPROVE then
			npcHandler:say("Quer tentar melhorar o crude umbral bow usando " .. Config.Improve.Clusters .. " Clusters of Solace? {Sim} ou {não}?", cid)
			npcHandler.topic[cid] = 3
		elseif action[cid] == ACTION.TRANSFORM then
			npcHandler:say("Quer tentar transformar o umbral bow usando " .. Config.Transform.Clusters .. " Clusters of Solace? {Sim} ou {não}?", cid)
			npcHandler.topic[cid] = 3
		end
	elseif containsMessage(msg, "crossbow") and npcHandler.topic[cid] == 1 then
		weapon[cid] = TYPES.CROSSBOW
		if action[cid] == ACTION.CREATE then
			npcHandler:say("Quer tentar criar crude umbral crossbow? Você precisará de " .. Config.Create.DreamMatter .. " Dream Matter e " .. Config.Create.Clusters .. " Clusters of Solace. {Sim} ou {não}?", cid)
			npcHandler.topic[cid] = 3
		elseif action[cid] == ACTION.IMPROVE then
			npcHandler:say("Quer tentar melhorar o crude umbral crossbow usando " .. Config.Improve.Clusters .. " Clusters of Solace? {Sim} ou {não}?", cid)
			npcHandler.topic[cid] = 3
		elseif action[cid] == ACTION.TRANSFORM then
			npcHandler:say("Quer tentar transformar o umbral crossbow usando " .. Config.Transform.Clusters .. " Clusters of Solace? {Sim} ou {não}?", cid)
			npcHandler.topic[cid] = 3
		end
	elseif containsMessage(msg, "spellbook") and npcHandler.topic[cid] == 1 then
		weapon[cid] = TYPES.SPELLBOOK
		if action[cid] == ACTION.CREATE then
			npcHandler:say("Quer tentar criar crude umbral spellbook? Você precisará de " .. Config.Create.DreamMatter .. " Dream Matter e " .. Config.Create.Clusters .. " Clusters of Solace. {Sim} ou {não}?", cid)
			npcHandler.topic[cid] = 3
		elseif action[cid] == ACTION.IMPROVE then
			npcHandler:say("Quer tentar melhorar o crude umbral spellbook usando " .. Config.Improve.Clusters .. " Clusters of Solace? {Sim} ou {não}?", cid)
			npcHandler.topic[cid] = 3
		elseif action[cid] == ACTION.TRANSFORM then
			npcHandler:say("Quer tentar transformar o umbral spellbook usando " .. Config.Transform.Clusters .. " Clusters of Solace? {Sim} ou {não}?", cid)
			npcHandler.topic[cid] = 3
		end
	elseif containsMessage(msg, "não", "nao", "no") and npcHandler.topic[cid] == 3 then
		npcHandler:say("Tudo bem. A tentativa foi cancelada.", cid)
		npcHandler:releaseFocus(cid)
		npcHandler:resetNpc()
	elseif containsMessage(msg, "sim", "yes") and npcHandler.topic[cid] == 3 then

		if action[cid] == ACTION.CREATE then --create
			if player:getItemCount(IDS.DREAM_MATTER) >= 1 and player:getItemCount(IDS.CLUSTER_OF_SOLACE) >= Config.Create.Clusters then
				if math.random(100) <= Config.Create.Chance then
					local newItemId = (weapon[cid] == TYPES.SWORD and (weapon_sub[cid] == SUB_TYPES.BLADE and IDS.CRUDE_UMBRAL_BLADE or IDS.CRUDE_UMBRAL_SLAYER) or weapon[cid] == TYPES.AXE and (weapon_sub[cid] == SUB_TYPES.AXE and IDS.CRUDE_UMBRAL_AXE or IDS.CRUDE_UMBRAL_CHOPPER) or weapon[cid] == TYPES.CLUB and (weapon_sub[cid] == SUB_TYPES.MACE and IDS.CRUDE_UMBRAL_MACE or IDS.CRUDE_UMBRAL_HAMMER) or weapon[cid] == TYPES.BOW and IDS.CRUDE_UMBRAL_BOW or weapon[cid] == TYPES.CROSSBOW and IDS.CRUDE_UMBRAL_CROSSBOW or weapon[cid] == TYPES.SPELLBOOK and IDS.CRUDE_UMBRAL_SPELLBOOK or false)
					if newItemId then
						player:addItem(newItemId)
						player:removeItem(IDS.DREAM_MATTER, Config.Create.DreamMatter)
						player:removeItem(IDS.CLUSTER_OF_SOLACE, Config.Create.Clusters)
						npcHandler:say("Seus sonhos são fortes! A criação foi bem-sucedida. Aqui está: " .. ItemType(newItemId):getName() .. ".", cid)
					else
						npcHandler:say("Algo estranho aconteceu! Avise um membro da equipe do servidor.", cid)
					end
				else
					npcHandler:say("Ah, não! O processo falhou.", cid)
					player:removeItem(IDS.DREAM_MATTER, 1)
				end
			else
				npcHandler:say("Você não possui os ingredientes necessários.", cid)
			end
		elseif action[cid] == ACTION.IMPROVE then --improve
			local oldItemId = (weapon[cid] == TYPES.SWORD and (weapon_sub[cid] == SUB_TYPES.BLADE and IDS.CRUDE_UMBRAL_BLADE or IDS.CRUDE_UMBRAL_SLAYER) or weapon[cid] == TYPES.AXE and (weapon_sub[cid] == SUB_TYPES.AXE and IDS.CRUDE_UMBRAL_AXE or IDS.CRUDE_UMBRAL_CHOPPER) or weapon[cid] == TYPES.CLUB and (weapon_sub[cid] == SUB_TYPES.MACE and IDS.CRUDE_UMBRAL_MACE or IDS.CRUDE_UMBRAL_HAMMER) or weapon[cid] == TYPES.BOW and IDS.CRUDE_UMBRAL_BOW or weapon[cid] == TYPES.CROSSBOW and IDS.CRUDE_UMBRAL_CROSSBOW or weapon[cid] == TYPES.SPELLBOOK and IDS.CRUDE_UMBRAL_SPELLBOOK or false)
			local newItemId = (oldItemId and oldItemId + 1 or false)
			if player:getItemCount(IDS.CLUSTER_OF_SOLACE) >= Config.Improve.Clusters then
				if newItemId and oldItemId then
					if player:getItemCount(oldItemId) > 0 then
						if math.random(100) <= Config.Improve.Chance then
							player:removeItem(oldItemId, 1)
							player:addItem(newItemId)
							player:removeItem(IDS.CLUSTER_OF_SOLACE, Config.Improve.Clusters)
							npcHandler:say("Seus sonhos são fortes! A melhoria foi bem-sucedida. Aqui está: " .. ItemType(newItemId):getName() .. ".", cid)
						else
							npcHandler:say("Ah, não! O processo falhou.", cid)
							local rand = math.random(100)
							player:removeItem((rand <= Config.Improve.BreakChance and oldItemId or IDS.CLUSTER_OF_SOLACE), (rand <= Config.Improve.BreakChance and 1 or Config.Improve.Clusters))
						end
					else
						npcHandler:say("Você não está com " .. ItemType(oldItemId):getArticle() .. " " .. ItemType(oldItemId):getName() .. ".", cid)
					end
				else
					npcHandler:say("Algo estranho aconteceu! Avise um membro da equipe do servidor.", cid)
				end
			end
		elseif action[cid] == ACTION.TRANSFORM then --transform
			local oldItemId = (weapon[cid] == TYPES.SWORD and (weapon_sub[cid] == SUB_TYPES.BLADE and IDS.UMBRAL_BLADE or IDS.UMBRAL_SLAYER) or weapon[cid] == TYPES.AXE and (weapon_sub[cid] == SUB_TYPES.AXE and IDS.UMBRAL_AXE or IDS.UMBRAL_CHOPPER) or weapon[cid] == TYPES.CLUB and (weapon_sub[cid] == SUB_TYPES.MACE and IDS.UMBRAL_MACE or IDS.UMBRAL_HAMMER) or weapon[cid] == TYPES.BOW and IDS.UMBRAL_BOW or weapon[cid] == TYPES.CROSSBOW and IDS.UMBRAL_CROSSBOW or weapon[cid] == TYPES.SPELLBOOK and IDS.UMBRAL_SPELLBOOK or false)
			local newItemId =  (oldItemId and oldItemId + 1 or false)
			if player:getItemCount(IDS.CLUSTER_OF_SOLACE) >= Config.Transform.Clusters then
				if newItemId and oldItemId then
					if player:getItemCount(oldItemId) > 0 then
						if math.random(100) <= Config.Transform.Chance then
							player:removeItem(oldItemId, 1)
							player:addItem(newItemId)
							player:removeItem(IDS.CLUSTER_OF_SOLACE, Config.Transform.Clusters)
							npcHandler:say("Seus sonhos são fortes! A transformação foi bem-sucedida. Aqui está: " .. ItemType(newItemId):getName() .. ".", cid)
						else
							npcHandler:say("Ah, não! O processo falhou.", cid)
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
						npcHandler:say("Você não está com " .. ItemType(oldItemId):getArticle() .. " " .. ItemType(oldItemId):getName() .. ".", cid)
					end
				else
					npcHandler:say("Algo estranho aconteceu! Avise um membro da equipe do servidor.", cid)
				end
			end
		end
		npcHandler:releaseFocus(cid)
		npcHandler:resetNpc()
	end
end

npcHandler:setMessage(MESSAGE_FAREWELL, "Até mais!")

npcHandler:setCallback(CALLBACK_GREET, greetCallback)
npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, creatureSayCallback)

keywordHandler:addKeyword({'outfit'}, StdModule.say, {npcHandler = npcHandler, text = 'Concedo os addons do outfit Dream. Diga {dream warden mask} para o primeiro ou {dream warden claw} para o segundo.'})

keywordHandler:addGreetKeyword({ "hi", "oi" }, { npcHandler = npcHandler, text = "Olá, |PLAYERNAME|! Sou Eruaran: crio, melhoro e transformo armas Umbral, além de conceder o outfit Dream. Diga {criar}, {melhorar}, {transformar}, {outfit} ou {ajuda}. Minha magia é melhor que minhas piadas." })
keywordHandler:addFarewellKeyword({ "tchau", "até mais", "ate mais", "bye", "farewell", "asgha thrazi" }, { npcHandler = npcHandler, text = "Até mais, |PLAYERNAME|." })
