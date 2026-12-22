local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)
NpcSystem.parseParameters(npcHandler)

local CURRENCY_ITEM = 22516 -- Silver Token
local CURRENCY_NAME = "silver token(s)"

function onCreatureAppear(cid)                npcHandler:onCreatureAppear(cid) end
function onCreatureDisappear(cid)             npcHandler:onCreatureDisappear(cid) end
function onCreatureSay(cid, type, msg)        npcHandler:onCreatureSay(cid, type, msg) end
function onThink()                            npcHandler:onThink() end

local voices = {
    { text = 'Trading tokens! First-class bargains!' },
    { text = 'Bespoke armor for all vocations! For the cost of some tokens only!' },
    { text = 'Tokens! Bring your tokens!' }
}
npcHandler:addModule(VoiceModule:new(voices))

-- DISPLAY (sprite no trade) -> DELIVER (kit real)
-- 37211: octoputz, 37021: dragon plant, 25210: vengothic lamp
local VOUCHER_MAP = {
    [37211] = 51767, -- octopuz decoration kit
    [37021] = 51768, -- dragon plant decoration kit
    [25210] = 51769, -- vengothic lamp decoration kit
}

-- Lista de itens (preço em SILVER TOKENS)
local function getTable(player)
    local itemsList = {}
    local buyList = {
	     -- new items
		{ name = "cave exclusiva pass",     id = 8153, buy = 350 },
        { name = "potion 50% exp bonus",    id = 51604, buy = 100 },
 		{ name = "stamina refil",     id = 51600, buy = 100 },
        { name = "potion 100% exp bonus",              id = 51569, buy = 100 },
		{ name = "addon doll",     id = 8778, buy = 100 },
        { name = "mount doll",              id = 36019, buy = 100 },
        { name = "scroll skull remover",              id = 51471, buy = 100 },		
		
        { name = "earthheart cuirass",     id = 22521, buy = 100 },
        { name = "chameleon",              id = 25215, buy = 100 },

        -- Vouchers (sprite exibida -> kit entregue)
        { name = "octopuz decoration kit",        id = 37211, buy = 100, deliverId = 51767 },
        { name = "dragon plant decoration kit",   id = 37021, buy = 100, deliverId = 51768 },
        { name = "vengothic lamp decoration kit", id = 25210, buy = 100, deliverId = 51769 },

        { name = "folded sky cake carpet", id = 37377, buy = 10 },
        { name = "grass",                  id = 37019, buy = 10 },
        { name = "pile of stone tiles",    id = 26120, buy = 10 },
        { name = "rolled-up verdant carpet", id = 26114, buy = 10 },
        { name = "rolled-up shaggy carpet",  id = 26116, buy = 10 },
        { name = "rolled-up mystic carpet",  id = 26118, buy = 10 },
        { name = "rolled-up white fur carpet", id = 23432, buy = 10 },
        { name = "rolled-up crimson carpet",   id = 23707, buy = 10 },
        { name = "rolled-up azure carpet",     id = 23710, buy = 10 },
        { name = "rolled-up emerald carpet",   id = 23711, buy = 10 },
        { name = "devourer core",         id = 23686, buy = 100 },
        { name = "burnt out devourer core", id = 23687, buy = 100 },
        { name = "Luna",                  id = 36996, buy = 100 },
        { name = "Morshabaal's extract",  id = 37810, buy = 100 },
        { name = "plushie of Tentugly",   id = 35576, buy = 100 },
        { name = "earthheart hauberk",    id = 22522, buy = 100 },
        { name = "earthheart platemail",  id = 22523, buy = 100 },
        { name = "earthmind raiment",     id = 22535, buy = 100 },
        { name = "earthsoul tabard",      id = 22531, buy = 100 },
        { name = "fireheart cuirass",     id = 22518, buy = 100 },
        { name = "fireheart hauberk",     id = 22519, buy = 100 },
        { name = "fireheart platemail",   id = 22520, buy = 100 },
        { name = "firemind raiment",      id = 22534, buy = 100 },
        { name = "firesoul tabard",       id = 22530, buy = 100 },
        { name = "frostheart cuirass",    id = 22527, buy = 100 },
        { name = "frostheart hauberk",    id = 22528, buy = 100 },
        { name = "frostheart platemail",  id = 22529, buy = 100 },
        { name = "frostmind raiment",     id = 22537, buy = 100 },
        { name = "frostsoul tabard",      id = 22533, buy = 100 },
        { name = "thunderheart cuirass",  id = 22524, buy = 100 },
        { name = "thunderheart hauberk",  id = 22525, buy = 100 },
        { name = "thunderheart platemail",id = 22526, buy = 100 },
        { name = "thundermind raiment",   id = 22536, buy = 100 },
        { name = "thundersoul tabard",    id = 22532, buy = 100 },
    }
    for i = 1, #buyList do
        itemsList[#itemsList + 1] = buyList[i]
    end
    return itemsList
end

-- Índices por nome/ID
local function buildNameIndex(tbl)
    local idx = {}
    for i = 1, #tbl do
        idx[tbl[i].name:lower()] = tbl[i]
    end
    return idx
end

local function buildIdIndex(tbl)
    local idx = {}
    for i = 1, #tbl do
        idx[tbl[i].id] = tbl[i]
    end
    return idx
end

-- Tabela para consulta rápida no onBuy
local function setNewTradeTable(tbl)
    local items = {}
    for i = 1, #tbl do
        local e = tbl[i]
        items[e.id] = {
            itemId   = e.id,        -- ID mostrado no TRADE (sprite do display)
            buyPrice = e.buy,
            sellPrice= e.sell,
            subType  = 0,
            realName = e.name,
            deliverId= e.deliverId  -- Se existir, é o ID REAL (kit) a ser entregue
        }
    end
    return items
end

-- Entrega robusta de itens
local function safeGiveItem(player, itemId, amount, subType)
    amount = math.max(1, tonumber(amount) or 1)
    subType = subType or 0

    local itType = ItemType(itemId)
    if not itType or itType:getId() == 0 then
        return false, "Item inválido."
    end

    if not itType:isStackable() then
        for _ = 1, amount do
            local created = Game.createItem(itemId, 1)
            if not created then
                return false, "Falha ao criar o item."
            end
            if subType and subType > 0 then
                pcall(function()
                    created:setAttribute(ITEM_ATTRIBUTE_CHARGES, subType)
                end)
            end
            local ret = player:addItemEx(created, true)
            if ret ~= RETURNVALUE_NOERROR then
                created:remove()
                return false, "Sem espaço para receber o item."
            end
        end
        return true
    end

    local created = Game.createItem(itemId, amount)
    if not created then
        return false, "Falha ao criar o item."
    end
    local ret = player:addItemEx(created, true)
    if ret ~= RETURNVALUE_NOERROR then
        created:remove()
        return false, "Sem espaço para receber o item."
    end
    return true
end

-- Itens que só podem ser comprados 1x por vez (kits)
local FORCE_AMOUNT_ONE = {
    [51767] = true, -- octopuz decoration kit
    [51768] = true, -- dragon plant decoration kit
    [51769] = true, -- vengothic lamp decoration kit
}

-- Compra (usa somente SILVER TOKENS)
local function onBuy(cid, item, subType, amount, ignoreCap, inBackpacks)
    local player = Player(cid)
    local tbl = getTable(player)
    local items = setNewTradeTable(tbl)
    local entry = items[item]
    if not entry then
        return player:sendTextMessage(MESSAGE_INFO_DESCR, "Item desconhecido.")
    end

    -- resolve deliverId via voucher
    local deliverId = entry.deliverId or VOUCHER_MAP[entry.itemId] or entry.itemId

    if FORCE_AMOUNT_ONE[deliverId] then
        amount = 1
    end

    local itType = ItemType(deliverId)
    if not itType then
        return player:sendTextMessage(MESSAGE_INFO_DESCR, "Item inválido.")
    end

    local needCap = itType:getWeight(amount)
    local freeCap = player:getFreeCapacity()
    if not ignoreCap and freeCap < needCap then
        return player:sendTextMessage(MESSAGE_INFO_DESCR, "You don't have enough capacity.")
    end

    local costTokens = (entry.buyPrice or 0) * amount
    if costTokens <= 0 then
        return player:sendTextMessage(MESSAGE_INFO_DESCR, "Preço inválido.")
    end

    local haveTokens = player:getItemCount(CURRENCY_ITEM)
    if haveTokens < costTokens then
        return player:sendTextMessage(MESSAGE_INFO_DESCR, "You don't have enough "..CURRENCY_NAME..".")
    end

    if not player:removeItem(CURRENCY_ITEM, costTokens) then
        return player:sendTextMessage(MESSAGE_INFO_DESCR, "You don't have enough "..CURRENCY_NAME..".")
    end

    local ok, err = safeGiveItem(player, deliverId, amount, subType)
    if not ok then
        player:addItem(CURRENCY_ITEM, costTokens)
        return player:sendTextMessage(MESSAGE_INFO_DESCR, "Couldn't deliver the item: ".. (err or "unknown error") ..".")
    end

    return player:sendTextMessage(MESSAGE_INFO_DESCR,
        string.format("Bought %dx %s for %d %s.", amount, entry.realName, costTokens, CURRENCY_NAME))
end

-- Venda (desabilitada para tokens)
local function onSell(cid, item, subType, amount, ignoreCap, inBackpacks)
    local player = Player(cid)
    player:sendTextMessage(MESSAGE_INFO_DESCR, "I don't buy items for tokens.")
    return false
end

-- Compra por texto (fallback)
local function tryBuyByEntry(player, entry)
    local deliverId = entry.deliverId or VOUCHER_MAP[entry.id] or entry.id
    local amount = FORCE_AMOUNT_ONE[deliverId] and 1 or 1
    local itType = ItemType(deliverId)
    if not itType then
        return false, "Item inválido."
    end

    local needCap = itType:getWeight(amount)
    local freeCap = player:getFreeCapacity()
    if freeCap < needCap then
        return false, "You don't have enough capacity."
    end

    local costTokens = (entry.buy or 0) * amount
    if costTokens <= 0 then
        return false, "Preço inválido."
    end

    if player:getItemCount(CURRENCY_ITEM) < costTokens then
        return false, "You don't have enough "..CURRENCY_NAME.."."
    end

    if not player:removeItem(CURRENCY_ITEM, costTokens) then
        return false, "You don't have enough "..CURRENCY_NAME.."."
    end

    local ok, err = safeGiveItem(player, deliverId, amount, 0)
    if not ok then
        player:addItem(CURRENCY_ITEM, costTokens)
        return false, "Couldn't deliver the item: ".. (err or "unknown error") .."."
    end

    return true, string.format("Bought %dx %s for %d %s.", amount, entry.name, costTokens, CURRENCY_NAME)
end

local function tryBuyByText(player, raw)
    local list = getTable(player)
    local byName = buildNameIndex(list)
    local byId = buildIdIndex(list)

    -- por ID (usa os DISPLAY ids, ex.: 37211/37021/25210)
    local asId = tonumber(raw)
    if asId and byId[asId] then
        return tryBuyByEntry(player, byId[asId])
    end

    -- por nome (exato ou parcial)
    local name = raw:lower()
    if byName[name] then
        return tryBuyByEntry(player, byName[name])
    end
    for k, e in pairs(byName) do
        if k:find(name, 1, true) then
            return tryBuyByEntry(player, e)
        end
    end

    return false, "Item desconhecido."
end

-- ENCHANT por tokens
local charge = nil
local chargePrice = 0

local chargeItem = {
    ['pendulet']           = { noChargeID = 29429, ChargeID = 30344 },
    ['sleep shawl']        = { noChargeID = 29428, ChargeID = 30342 },
    ['blister ring']       = { noChargeID = 31621, ChargeID = 31557 },
    ['theurgic amulet']    = { noChargeID = 30401, ChargeID = 30403 },
    ['ring of souls']      = { noChargeID = 32636, ChargeID = 32621 },
    ['spiritthorn ring']   = { noChargeID = 39179, ChargeID = 39177 },
    ['alicorn ring']       = { noChargeID = 39182, ChargeID = 39180 },
    ['arcanomancer sigil'] = { noChargeID = 39185, ChargeID = 39183 },
    ['arboreal ring']      = { noChargeID = 39188, ChargeID = 39187 },
    ['turtle amulet']      = { noChargeID = 39235, ChargeID = 39233 },
}

function creatureSayCallback(cid, type, msg)
    if not npcHandler:checkInteraction(cid) then
        return false
    end

    local player = Player(cid)
    local m = msg:lower()

    -- abrir janela de trade
    if isInArray({"trade", "offer", "shop", "trad", "tra", "tradde", "tradee", "tade"}, m) then
        local list = getTable(player)
        openShopWindow(cid, list, onBuy, onSell)
        npcHandler:say("Keep in mind you won't find better offers here. Just browse through my wares. (Prices are in silver tokens.)", cid)
        return true
    end

    -- fallback: "buy <texto ou id>"
    local buyCmd = m:match("^buy%s+(.+)$")
    if buyCmd then
        local ok, msgOrErr = tryBuyByText(player, buyCmd)
        npcHandler:say(msgOrErr, cid)
        return true
    end

    if msgcontains(m, 'token') or msgcontains(m, 'tokens') then
        npcHandler:say("If you have any silver tokens with you, let's have a look! Maybe I can offer you something in exchange.", cid)

    elseif msgcontains(m, 'information') then
        npcHandler:say("I trade silver tokens for first-class items. Bring tokens you get from bosses and I'll make you an offer.", cid)

    elseif msgcontains(m, 'silver') then
        npcHandler:say("For 100 silver tokens I offer powerful torso armors. I also sell magic shield potion for 1 token.", cid)

    elseif msgcontains(m, 'enchant') then
        npcHandler:say(
            "The following items can be enchanted: {pendulet}, {sleep shawl}, {blister ring}, {theurgic amulet}, {ring of souls}. " ..
            "For more tokens I also enchant: {spiritthorn ring}, {alicorn ring}, {arcanomancer sigil}, {arboreal ring}, {turtle amulet}. Make your choice!",
            cid
        )
        npcHandler.topic[cid] = 1

    elseif isInArray({'pendulet','sleep shawl','blister ring','theurgic amulet','ring of souls','turtle amulet'}, m) and npcHandler.topic[cid] == 1 then
        npcHandler:say("Should I enchant the item ".. m .." for 2 silver tokens?", cid)
        charge = m
        chargePrice = 2
        npcHandler.topic[cid] = 2

    elseif isInArray({'spiritthorn ring','alicorn ring','arcanomancer sigil','arboreal ring'}, m) and npcHandler.topic[cid] == 1 then
        npcHandler:say("Should I enchant the item ".. m .." for 5 silver tokens?", cid)
        charge = m
        chargePrice = 5
        npcHandler.topic[cid] = 2

    elseif npcHandler.topic[cid] == 2 then
        if msgcontains(m, 'yes') then
            if not charge or not chargeItem[charge] then
                npcHandler:say("Sorry, you don't have an unenchanted ".. (charge or "") ..".", cid)
            else
                if player:getItemCount(CURRENCY_ITEM) >= chargePrice and player:getItemCount(chargeItem[charge].noChargeID) >= 1 then
                    player:removeItem(CURRENCY_ITEM, chargePrice)
                    player:removeItem(chargeItem[charge].noChargeID, 1)
                    local itemAdd = player:addItem(chargeItem[charge].ChargeID, 1)
                    npcHandler:say("Ah, excellent. Here is your ".. (itemAdd and itemAdd:getName():lower() or "enchanted item") ..".", cid)
                else
                    npcHandler:say("Bring enough silver tokens and the unenchanted item, then it's a deal.", cid)
                end
            end
            npcHandler.topic[cid] = 0

        elseif msgcontains(m, 'no') then
            npcHandler:say("Alright, come back if you have changed your mind.", cid)
            npcHandler.topic[cid] = 0
        end
    end

    return true
end

npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, creatureSayCallback)
npcHandler:addModule(FocusModule:new())
