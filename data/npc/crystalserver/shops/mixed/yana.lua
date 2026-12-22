-- Yana concentra as trocas de Gold/Silver Tokens. Aurico permanece independente.
local npcType = Game.createNpcType("Yana")
local npcConfig = {
    name = "Yana",
    description = "Yana",
    health = 100,
    maxHealth = 100,
    walkInterval = 2000,
    walkRadius = 2,
    outfit = {lookType = 471, lookHead = 0, lookBody = 57, lookLegs = 0, lookFeet = 68, lookAddons = 2},
    flags = {floorchange = false},
    currency = 22721,
    voices = {interval = 15000, chance = 50, {text = "Gold ou Silver Tokens? Tenho ofertas para os dois."}},
}

local GOLD_TOKEN, SILVER_TOKEN = 22721, 22516
local RIFT_FEMALE, RIFT_MALE = 845, 846
local ROYAL_FEMALE, ROYAL_MALE = 1456, 1457

local goldShop = {
    {id = 27451, name = "axe of destruction", buy = 50},
    {id = 27449, name = "blade of destruction", buy = 50},
    {id = 27455, name = "bow of destruction", buy = 50},
    {id = 27452, name = "chopper of destruction", buy = 50},
    {id = 27456, name = "crossbow of destruction", buy = 50},
    {id = 27454, name = "hammer of destruction", buy = 50},
    {id = 27453, name = "mace of destruction", buy = 50},
    {id = 27458, name = "rod of destruction", buy = 50},
    {id = 27450, name = "slayer of destruction", buy = 50},
    {id = 27457, name = "wand of destruction", buy = 50},
}

-- Silver e negociado por dialogo para nao mostrar o icone Gold na janela de shop.
local silverShop = {
    {id = 22521, name = "earthheart cuirass", buy = 100},
    {id = 22522, name = "earthheart hauberk", buy = 100},
    {id = 22523, name = "earthheart platemail", buy = 100},
    {id = 22535, name = "earthmind raiment", buy = 100},
    {id = 22531, name = "earthsoul tabard", buy = 100},
    {id = 22518, name = "fireheart cuirass", buy = 100},
    {id = 22519, name = "fireheart hauberk", buy = 100},
    {id = 22520, name = "fireheart platemail", buy = 100},
    {id = 22534, name = "firemind raiment", buy = 100},
    {id = 22530, name = "firesoul tabard", buy = 100},
    {id = 22527, name = "frostheart cuirass", buy = 100},
    {id = 22528, name = "frostheart hauberk", buy = 100},
    {id = 22529, name = "frostheart platemail", buy = 100},
    {id = 22537, name = "frostmind raiment", buy = 100},
    {id = 22533, name = "frostsoul tabard", buy = 100},
    {id = 22524, name = "thunderheart cuirass", buy = 100},
    {id = 22525, name = "thunderheart hauberk", buy = 100},
    {id = 22526, name = "thunderheart platemail", buy = 100},
    {id = 22536, name = "thundermind raiment", buy = 100},
    {id = 22532, name = "thundersoul tabard", buy = 100},
    {id = 35563, name = "magic shield potion", buy = 1},
}

local silverPrices = {}
local silverByName = {}
for _, offer in ipairs(silverShop) do
    silverPrices[offer.id] = offer.buy
    silverByName[offer.name] = offer
end
local goldPrices = {}
for _, offer in ipairs(goldShop) do
    goldPrices[offer.id] = offer.buy
end

local function buyFromShop(player, itemId, amount, tokenId, prices, tokenName)
    local price = prices[itemId]
    if not price or amount ~= 1 then
        player:sendTextMessage(MESSAGE_INFO_DESCR, "Compre um item por vez nesta vitrine.")
        return
    end
    local itemType = ItemType(itemId)
    if not itemType or itemType:getId() == 0 or player:getFreeCapacity() < itemType:getWeight() then
        player:sendTextMessage(MESSAGE_INFO_DESCR, "Você não tem capacidade para receber este item.")
        return
    end
    if player:getItemCount(tokenId) < price or not player:removeItem(tokenId, price) then
        player:sendTextMessage(MESSAGE_INFO_DESCR, tokenName .. " insuficientes.")
        return
    end
    if not player:addItem(itemId, 1, false) then
        player:addItem(tokenId, price, false)
        player:sendTextMessage(MESSAGE_INFO_DESCR, "Sem espaco para o item; tokens devolvidos.")
        return
    end
    player:sendTextMessage(MESSAGE_INFO_DESCR, "Compra concluida por " .. price .. " " .. tokenName .. ".")
end
local function goldBuy(player, itemId, subType, amount)
    buyFromShop(player, itemId, amount, GOLD_TOKEN, goldPrices, "Gold Tokens")
end

local recharge = {
    ["pendulet"] = {old = 29429, new = 30344, price = 2},
    ["sleep shawl"] = {old = 29428, new = 30342, price = 2},
    ["blister ring"] = {old = 31621, new = 31557, price = 2},
    ["theurgic amulet"] = {old = 30401, new = 30403, price = 2},
    ["ring of souls"] = {old = 32636, new = 32621, price = 2},
    ["turtle amulet"] = {old = 39235, new = 39233, price = 2},
    ["spiritthorn ring"] = {old = 39179, new = 39177, price = 5},
    ["alicorn ring"] = {old = 39182, new = 39180, price = 5},
    ["arcanomancer sigil"] = {old = 39185, new = 39183, price = 5},
    ["arboreal ring"] = {old = 39188, new = 39187, price = 5},
}

local pending = {}
local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)

npcType.onThink = function(npc, interval) npcHandler:onThink(npc, interval) end
npcType.onAppear = function(npc, creature) npcHandler:onAppear(npc, creature) end
npcType.onDisappear = function(npc, creature)
    pending[creature:getId()] = nil
    npcHandler:onDisappear(npc, creature)
end
npcType.onMove = function(npc, creature, fromPosition, toPosition)
    npcHandler:onMove(npc, creature, fromPosition, toPosition)
end
npcType.onSay = function(npc, creature, type, message) npcHandler:onSay(npc, creature, type, message) end
npcType.onCloseChannel = function(npc, creature) npcHandler:onCloseChannel(npc, creature) end

npcType.onBuyItem = function(npc, player, itemId, subType, amount, ignore, inBackpacks, totalCost)
    npc:sellItem(player, itemId, amount, subType, 0, ignore, inBackpacks)
end
npcType.onSellItem = function(npc, player)
    player:sendTextMessage(MESSAGE_INFO_DESCR, "Yana não compra itens.")
end
npcType.onCheckItem = function(npc, player, clientId, subType) end

local function hasEitherOutfit(player, female, male, addon)
    return player:hasOutfit(female, addon) or player:hasOutfit(male, addon)
end

local function takeTokens(player, silver, gold)
    if player:getItemCount(SILVER_TOKEN) < silver or player:getItemCount(GOLD_TOKEN) < gold then
        return false
    end
    if silver > 0 and not player:removeItem(SILVER_TOKEN, silver) then return false end
    if gold > 0 and not player:removeItem(GOLD_TOKEN, gold) then
        if silver > 0 then player:addItem(SILVER_TOKEN, silver, false) end
        return false
    end
    return true
end

local function returnTokens(player, silver, gold)
    if silver > 0 then player:addItem(SILVER_TOKEN, silver, false) end
    if gold > 0 then player:addItem(GOLD_TOKEN, gold, false) end
end

local function grantRift(player, addon)
    if addon == 0 then
        if hasEitherOutfit(player, RIFT_FEMALE, RIFT_MALE, 0) then return "Você já possui o Rift Warrior." end
        player:addOutfit(RIFT_FEMALE)
        player:addOutfit(RIFT_MALE)
        if not hasEitherOutfit(player, RIFT_FEMALE, RIFT_MALE, 0) then
            return "Não consegui liberar o Rift Warrior. Tente novamente."
        end
        return "Rift Warrior liberado! A base e gratuita aqui; cada addon custa 100 Silver Tokens."
    end
    if not hasEitherOutfit(player, RIFT_FEMALE, RIFT_MALE, 0) then
        return "Diga {rift warrior} primeiro para liberar a base do outfit."
    end
    if hasEitherOutfit(player, RIFT_FEMALE, RIFT_MALE, addon) then
        return "Você já possui esse addon do Rift Warrior."
    end
    if not takeTokens(player, 100, 0) then return "Você precisa de 100 Silver Tokens." end
    player:addOutfitAddon(RIFT_FEMALE, addon)
    player:addOutfitAddon(RIFT_MALE, addon)
    if not hasEitherOutfit(player, RIFT_FEMALE, RIFT_MALE, addon) then
        returnTokens(player, 100, 0)
        return "Não consegui liberar o addon. Seus tokens foram devolvidos."
    end
    if hasEitherOutfit(player, RIFT_FEMALE, RIFT_MALE, 1)
        and hasEitherOutfit(player, RIFT_FEMALE, RIFT_MALE, 2) then
        player:addAchievement("Rift Warrior")
    end
    return "Addon " .. addon .. " do Rift Warrior liberado por 100 Silver Tokens."
end

local function grantRoyal(player, stage)
    local addon = stage - 1
    local silver = stage == 1 and 15000 or 7500
    local gold = stage == 1 and 12500 or 6250
    local currentStage = player:getStorageValue(Storage.OutfitQuest.RoyalCostumeOutfit)
    if hasEitherOutfit(player, ROYAL_FEMALE, ROYAL_MALE, 3) then
        return "Você já possui o Royal Costume completo."
    end
    if stage == 1 and currentStage >= 1 then
        return "Você já possui o Royal Costume."
    end
    if stage > 1 and currentStage < 1 then
        return "Primeiro obtenha a armadura do Royal Costume."
    end
    if stage == 3 and currentStage < 2 then
        return "Primeiro obtenha o escudo do Royal Costume."
    end
    if stage > 1 and currentStage >= stage then
        return "Você já possui essa parte do Royal Costume."
    end
    if not takeTokens(player, silver, gold) then
        return "Você precisa de " .. silver .. " Silver Tokens e " .. gold .. " Gold Tokens."
    end
    if stage == 1 then
        player:addOutfit(ROYAL_FEMALE)
        player:addOutfit(ROYAL_MALE)
    else
        player:addOutfitAddon(ROYAL_FEMALE, addon)
        player:addOutfitAddon(ROYAL_MALE, addon)
    end
    if not hasEitherOutfit(player, ROYAL_FEMALE, ROYAL_MALE, addon) then
        returnTokens(player, silver, gold)
        return "Não consegui liberar o Royal Costume. Seus tokens foram devolvidos."
    end
    player:setStorageValue(Storage.OutfitQuest.RoyalCostumeOutfit, stage)
    return "Royal Costume liberado por " .. silver .. " Silver e " .. gold .. " Gold Tokens."
end

local function rechargeItem(player, entry)
    if player:getItemCount(entry.old) < 1 or player:getItemCount(SILVER_TOKEN) < entry.price then
        return "Traga o acessorio descarregado e " .. entry.price .. " Silver Tokens."
    end
    if player:getFreeCapacity() < ItemType(entry.new):getWeight() then
        return "Você não tem capacidade para receber o acessorio recarregado."
    end
    if not takeTokens(player, entry.price, 0) then return "Silver Tokens insuficientes." end
    if not player:removeItem(entry.old, 1) then
        returnTokens(player, entry.price, 0)
        return "Não encontrei o acessorio descarregado. Tokens devolvidos."
    end
    if not player:addItem(entry.new, 1, false) then
        player:addItem(entry.old, 1, false)
        returnTokens(player, entry.price, 0)
        return "Sem espaco para o acessorio; itens devolvidos."
    end
    return "Acessorio recarregado por " .. entry.price .. " Silver Tokens."
end

local function greetCallback(npc, creature)
    pending[creature:getId()] = nil
    return true
end

local function creatureSayCallback(npc, creature, type, message)
    if not npcHandler:checkInteraction(npc, creature) then return false end
    local player = Player(creature)
    if not player then return false end
    local id = player:getId()
    local msg = message:lower():match("^%s*(.-)%s*$")
    local buyName = msg:match("^buy%s+(.+)$") or msg:match("^comprar%s+(.+)$")

    if msg == "nao" or msg == "não" or msg == "no" then
        pending[id] = nil
        npcHandler:say("Tudo bem. Ate uma boa troca merece um tempo para pensar.", npc, creature)
        return true
    end
    if msg == "sim" or msg == "yes" then
        local offer = pending[id]
        pending[id] = nil
        if not offer then
            npcHandler:say("Escolha uma oferta antes de confirmar.", npc, creature)
        elseif offer.kind == "rift" then
            npcHandler:say(grantRift(player, offer.addon), npc, creature)
        elseif offer.kind == "royal" then
            npcHandler:say(grantRoyal(player, offer.stage), npc, creature)
        elseif offer.kind == "recharge" then
            npcHandler:say(rechargeItem(player, recharge[offer.name]), npc, creature)
        end
        return true
    end

    if msg == "gold" or msg == "gold tokens" or msg == "armas" then
        pending[id] = nil
        npc:openShopWindow(creature, goldShop, goldBuy, function() end)
        npcHandler:say("Armas de Destruction: 50 Gold Tokens cada. As montarias continuam com o Aurico.", npc, creature)
    elseif msg == "silver" or msg == "silver tokens" or msg == "armaduras" then
        pending[id] = nil
        npcHandler:say("Com Silver Tokens vendo armaduras de {terra}, {fogo}, {gelo} e {trovao} por 100. Magic shield potion custa 1. Diga {buy nome do item} depois de escolher.", npc, creature)
    elseif msg == "terra" or msg == "fogo" or msg == "gelo" or msg == "trovao" then
        local prefixes = {terra = "earth", fogo = "fire", gelo = "frost", trovao = "thunder"}
        local names = {}
        for _, offer in ipairs(silverShop) do
            if offer.name:sub(1, #prefixes[msg]) == prefixes[msg] then
                names[#names + 1] = offer.name
            end
        end
        npcHandler:say(table.concat(names, ", ") .. ". Cada item custa 100 Silver Tokens; diga buy <nome>.", npc, creature)
    elseif buyName then
        local offer = silverByName[buyName]
        if not offer then
            npcHandler:say("Não encontrei esse item no catálogo Silver. Diga {silver} para ver as categorias.", npc, creature)
        else
            buyFromShop(player, offer.id, 1, SILVER_TOKEN, silverPrices, "Silver Tokens")
        end
    elseif msg == "rift warrior" then
        pending[id] = nil
        npcHandler:say(grantRift(player, 0) .. " Diga {first} ou {second} para os addons.", npc, creature)
    elseif msg == "first" or msg == "second" or msg == "primeiro" or msg == "segundo" then
        local addon = (msg == "first" or msg == "primeiro") and 1 or 2
        pending[id] = {kind = "rift", addon = addon}
        npcHandler:say("O addon " .. addon .. " do Rift Warrior custa 100 Silver Tokens. Confirma? {yes}/{no}", npc, creature)
    elseif msg == "royal costume" or msg == "royal" then
        pending[id] = nil
        npcHandler:say("Royal Costume: {armor} por 15.000 Silver + 12.500 Gold; {shield} e {crown} por 7.500 Silver + 6.250 Gold cada.", npc, creature)
    elseif msg == "armor" or msg == "shield" or msg == "crown" or msg == "armadura" or msg == "escudo" or msg == "coroa" then
        local stage = (msg == "armor" or msg == "armadura") and 1 or ((msg == "shield" or msg == "escudo") and 2 or 3)
        pending[id] = {kind = "royal", stage = stage}
        local silver = stage == 1 and 15000 or 7500
        local gold = stage == 1 and 12500 or 6250
        npcHandler:say("Esta parte do Royal Costume custa " .. silver .. " Silver e " .. gold .. " Gold Tokens. Confirma? {yes}/{no}", npc, creature)
    elseif msg == "recarregar" or msg == "enchant" then
        pending[id] = nil
        npcHandler:say("Recarrego por 2 Silver: {pendulet}, {sleep shawl}, {blister ring}, {theurgic amulet}, {ring of souls}, {turtle amulet}. Por 5: {spiritthorn ring}, {alicorn ring}, {arcanomancer sigil}, {arboreal ring}.", npc, creature)
    elseif recharge[msg] then
        pending[id] = {kind = "recharge", name = msg}
        npcHandler:say("Recarregar " .. msg .. " custa " .. recharge[msg].price .. " Silver Tokens e o item descarregado. Confirma? {yes}/{no}", npc, creature)
    elseif msg == "trade" or msg == "tokens" or msg == "ofertas" or msg == "information" then
        pending[id] = nil
        npcHandler:say("Escolha {gold} para armas ou {silver} para armaduras e itens. Também negocio {rift warrior}, {royal costume} e posso {recarregar} acessórios. Pacotes de imbuement não estão à venda.", npc, creature)
    end
    return true
end

npcHandler:setMessage(MESSAGE_GREET, "Ola, |PLAYERNAME|! Eu sou Yana. Diga {ofertas} para conhecer minhas trocas por Gold e Silver Tokens.")
npcHandler:setCallback(CALLBACK_SET_INTERACTION, onAddFocus)
npcHandler:setCallback(CALLBACK_REMOVE_INTERACTION, onReleaseFocus)
npcHandler:setCallback(CALLBACK_GREET, greetCallback)
npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, creatureSayCallback)
npcHandler:addModule(FocusModule:new(), npcConfig.name, true, true, false)
npcType:register(npcConfig)
