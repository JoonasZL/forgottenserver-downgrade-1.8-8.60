local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)
NpcSystem.parseParameters(npcHandler)

function onCreatureAppear(cid)
    npcHandler:onCreatureAppear(cid)
end
function onCreatureDisappear(cid)
    npcHandler:onCreatureDisappear(cid)
end
function onCreatureSay(cid, type, msg)
    npcHandler:onCreatureSay(cid, type, msg)
end
function onThink()
    npcHandler:onThink()
end

local voices = { {text = 'Are you interested in a trade?'},{text = 'Dont touch the wings, theyre delicate.'},{text = 'Tralllalalla.'} }
npcHandler:addModule(VoiceModule:new(voices))

local function getTable(player)
local itemsList = {}
	
local buyList = {
}

	for i = 1, #buyList do
		table.insert(itemsList, buyList[i])
	end
	return itemsList
end

local function setNewTradeTable(table)
	local items, item = {}
	for i = 1, #table do
		item = table[i]
		items[item.id] = {itemId = item.id, buyPrice = item.buy, sellPrice = item.sell, subType = 0, realName = item.name}
	end
	return items
end

local function sendToSupplyStash(player, itemId, amount)
    local supply = player:getSupplyStash()
    supply:addItem(itemId, amount)
    player:sendTextMessage(MESSAGE_INFO_DESCR, "Your main backpack is full. We sent the item to your supply stash.")
end

local function onBuy(cid, item, subType, amount, ignoreCap, inBackpacks)
	local player = Player(cid)
    if not checkExhaustShop(player) then
        return false
    end
	local items = setNewTradeTable(getTable(player))
    local totalCost = items[item].buyPrice * amount
    local backpackId = 2854 -- Brown Backpack
    local estimatedBackpacks = 0
    if inBackpacks then
        if ItemType(item):isStackable() then
            estimatedBackpacks = math.ceil(amount / 100) -- Uma backpack por 100 stacks
        else
            estimatedBackpacks = math.ceil(amount / ItemType(backpackId):getCapacity()) -- Capacidade da Brown Backpack
        end
        totalCost = totalCost + (estimatedBackpacks * 20) -- 20gp por backpack
    end
    if not player:removeMoneyNpc(totalCost) then
        player:sendTextMessage(MESSAGE_INFO_DESCR, "You do not have enough money.")
        return false
    end
    local added = false
    if inBackpacks then
        -- Usa doNpcSellItem para criar backpacks com ID 2854
        local a, b = doNpcSellItem(cid, item, amount, subType, ignoreCap, inBackpacks, backpackId)
        if a < amount then
            -- Falha parcial ou total
            local msg = a == 0 and "You do not have enough capacity." or "You do not have enough capacity for all items."
            player:sendTextMessage(MESSAGE_INFO_DESCR, msg)
            if a > 0 then
                -- Cobrar apenas pelos itens adicionados
                player:removeMoneyNpc((a * items[item].buyPrice) + (b * 20))
                player:sendTextMessage(MESSAGE_INFO_DESCR, "You bought " .. a .. "x " .. items[item].realName .. " for " .. (a * items[item].buyPrice + b * 20) .. " gold.")
                return true
            end
            return false
        else
            -- Sucesso total
            added = true
        end
    else
        -- Sem backpacks: tenta adicionar ao inventário ou supply stash
        local backpack = player:getSlotItem(CONST_SLOT_BACKPACK)
        if player:getFreeCapacity() < ItemType(item):getWeight(amount) then
            player:sendTextMessage(MESSAGE_INFO_DESCR, "You do not have enough capacity.")
            return false
        elseif not backpack or backpack:getEmptySlots(false) < 1 then
            sendToSupplyStash(player, item, amount)
            added = true
        else
            local success = player:addItem(item, amount, false, subType)
            if success then
                added = true
            else
                sendToSupplyStash(player, item, amount)
                added = true
            end
        end
    end
    if added then
        player:sendTextMessage(MESSAGE_INFO_DESCR, "You bought " .. amount .. "x " .. items[item].realName .. " for " .. totalCost .. " gold.")
        return true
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
		return player:sendTextMessage(MESSAGE_INFO_DESCR, 'Sold '..amount..'x '..items[item].realName..' for '..items[item].sellPrice * amount..' gold coins.')
	else
		selfSay("You don't have item to sell.", cid)
	end
	return true
end

local function creatureSayCallback(cid, type, msg)
	if not npcHandler:checkInteraction(cid) then
		return false
	end
	
	local player = Player(cid)
	if isInArray({"trade", "offer", "shop", "trad", "tra", "tradde", "tradee", "tade"}, msg:lower()) then
		local items = setNewTradeTable(getTable(player))
		openShopWindow(cid, getTable(player), onBuy, onSell)
		npcHandler:say("Yes, i have some potions and runes if you are interested. Or do you want to buy only potions or only runes?oh if you want sell or buy gems, your may also ask me.", cid)
	end
	return true
end

npcHandler:setMessage(MESSAGE_GREET, "Greatings, mortal beigin.")
npcHandler:setMessage(MESSAGE_SENDTRADE, "Yes, i have some potions and runes if you are interested. Or do you want to buy only potions or only runes?oh if you want sell or buy gems, your may also ask me.")
npcHandler:setMessage(MESSAGE_FAREWELL, "May enlightenment be your path, |PLAYERNAME|.")

npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, creatureSayCallback)
npcHandler:addModule(FocusModule:new())