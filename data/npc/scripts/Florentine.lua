local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)
NpcSystem.parseParameters(npcHandler)

function onCreatureAppear(cid) npcHandler:onCreatureAppear(cid) end
function onCreatureDisappear(cid) npcHandler:onCreatureDisappear(cid) end
function onCreatureSay(cid, type, msg) npcHandler:onCreatureSay(cid, type, msg) end
function onThink() npcHandler:onThink() end

local voices = { {text = 'Embellish your home with flowers!'} }
npcHandler:addModule(VoiceModule:new(voices))

local function getTable(player)
    local itemsList = {}
    local buyList = {
        { name = "bowl of evergreen flowers", id = 8763, buy = 150 },
        { name = "flower bowl", id = 2983, buy = 6 },
        { name = "god flowers", id = 2981, buy = 5 },
        { name = "honey flower", id = 2984, buy = 5 },
        { name = "indoor plant kit", id = 2803, buy = 8 },
        { name = "potted flower", id = 2985, buy = 5 }
    }
    for i = 1, #buyList do
        table.insert(itemsList, buyList[i])
    end
    return itemsList
end

local function setNewTradeTable(table)
    local items = {}
    for i = 1, #table do
        local item = table[i]
        items[item.id] = {itemId = item.id, buyPrice = item.buy, sellPrice = item.sell, subType = 0, realName = item.name}
    end
    return items
end

local function onBuy(cid, item, subType, amount, ignoreCap, inBackpacks)
    local player = Player(cid)
    if not checkExhaustShop(player) then
        return false
    end

    local items = setNewTradeTable(getTable(player))
    local itemType = ItemType(items[item].itemId)
    local totalWeight = itemType:getWeight() * amount

    if inBackpacks then
        totalWeight = totalWeight + ItemType(2854):getWeight() * math.ceil(amount / 20)
    end

    if not ignoreCap and player:getFreeCapacity() < totalWeight then
        return player:sendTextMessage(MESSAGE_INFO_DESCR, "You don't have enough capacity.")
    end

    if not player:removeMoneyNpc(items[item].buyPrice * amount) then
        return player:sendTextMessage(MESSAGE_INFO_DESCR, "You don't have enough money.")
    end

    if inBackpacks then
        local backpackId = 2854
        local backpackCount = math.ceil(amount / 20)
        local remainingItems = amount

        for i = 1, backpackCount do
            local itemsToAdd = math.min(remainingItems, 20)
            local backpack = player:addItem(backpackId, 1, false)
            if backpack then
                for j = 1, itemsToAdd do
                    backpack:addItem(items[item].itemId, 1)
                end
                remainingItems = remainingItems - itemsToAdd
            else
                player:sendTextMessage(MESSAGE_INFO_DESCR, "Failed to add backpack.")
                return false
            end
        end
        player:sendTextMessage(MESSAGE_INFO_DESCR, "Bought " .. amount .. "x " .. items[item].realName .. " in backpacks for " .. items[item].buyPrice * amount .. " gold coins.")
    else
        player:addItem(items[item].itemId, amount)
        player:sendTextMessage(MESSAGE_INFO_DESCR, "Bought " .. amount .. "x " .. items[item].realName .. " for " .. items[item].buyPrice * amount .. " gold coins.")
    end

    return true
end

local function onSell(cid, item, subType, amount, ignoreCap, inBackpacks)
    local player = Player(cid)
    if not checkExhaustShop(player) then
        return false
    end

    local items = setNewTradeTable(getTable(player))
    if items[item].sellPrice and player:removeItem(items[item].itemId, amount) then
        player:addMoney(items[item].sellPrice * amount)
        return player:sendTextMessage(MESSAGE_INFO_DESCR, "Sold " .. amount .. "x " .. items[item].realName .. " for " .. items[item].sellPrice * amount .. " gold coins.")
    else
        selfSay("You don't have item to sell.", cid)
    end
    return true
end

local function creatureSayCallback(cid, type, msg)
    if isInArray({"trade", "offer", "shop", "trad", "tra", "tradde", "tradee", "tade"}, msg:lower()) then
        local player = Player(cid)
        local items = setNewTradeTable(getTable(player))
        openShopWindow(cid, getTable(player), onBuy, onSell)
        npcHandler:say("Keep in mind you won't find better offers here. Just browse through my wares.", cid)
    end
    return true
end

npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, creatureSayCallback)
npcHandler:setMessage(MESSAGE_GREET, "Welcome, |PLAYERNAME|. What can I do for you?")
npcHandler:setMessage(MESSAGE_SENDTRADE, "Of course, just browse through my wares.")
npcHandler:addModule(FocusModule:new())