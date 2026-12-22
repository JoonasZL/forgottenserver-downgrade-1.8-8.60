local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)
NpcSystem.parseParameters(npcHandler)

function onCreatureAppear(cid)			npcHandler:onCreatureAppear(cid)			end
function onCreatureDisappear(cid)		npcHandler:onCreatureDisappear(cid)			end
function onCreatureSay(cid, type, msg)		npcHandler:onCreatureSay(cid, type, msg)		end
function onThink()				npcHandler:onThink()					end

local function getTable(player)
local itemsList = {}
	
local buyList = {
	{ name = "badger boots", id = 22086, sell = 7500 },
	{ name = "basket", id = 2855, buy = 6 },
	{ name = "bottle", id = 2875, buy = 3 },
	{ name = "bucket", id = 2873, buy = 4 },
	{ name = "candelabrum", id = 2911, buy = 8 },
	{ name = "candlestick", id = 2917, buy = 2 },
	{ name = "closed trap", id = 3481, buy = 280, sell = 75 },
	{ name = "crowbar", id = 3304, buy = 260, sell = 50 },
	{ name = "fishing rod", id = 3483, buy = 150, sell = 40 },
	{ name = "fox paw", id = 27462, sell = 100 },
	{ name = "fur armor", id = 22085, sell = 5000 },
	{ name = "hand auger", id = 31334, buy = 25 },
	{ name = "machete", id = 3308, buy = 35, sell = 6 },
	{ name = "net", id = 31489, buy = 50 },
	{ name = "pick", id = 3456, buy = 50, sell = 15 },
	{ name = "present", id = 2856, buy = 10 },
	{ name = "rope", id = 3003, buy = 50, sell = 15 },
	{ name = "scythe", id = 3453, buy = 50, sell = 10 },
	{ name = "shovel", id = 3457, buy = 50, sell = 8 },
	{ name = "torch", id = 2920, buy = 2 },
	{ name = "watch", id = 2906, buy = 20, sell = 6 },
	{ name = "werebadger claws", id = 22051, sell = 160 },
	{ name = "werebadger skull", id = 22055, sell = 185 },
	{ name = "werebear fur", id = 22057, sell = 185 },
	{ name = "werebear skull", id = 22057, sell = 195 },
	{ name = "wereboar hooves", id = 22053, sell = 175 },
	{ name = "wereboar loincloth", id = 22087, sell = 1500 },
	{ name = "wereboar tusk", id = 22054, sell = 165 },
	{ name = "werefox tail", id = 27463, sell = 200 },
	{ name = "werewolf amulet", id = 22060, sell = 3000 },
	{ name = "werewolf fang", id = 22052, sell = 180 },
	{ name = "werewolf fur", id = 10317, sell = 380 },
	{ name = "wooden hammer", id = 3459, sell = 15 },
	{ name = "worm", id = 3492, buy = 1 }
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
	local player = Player(cid)
	if isInArray({"trade", "offer", "shop", "trad", "tra", "tradde", "tradee", "tade"}, msg:lower()) then
		local items = setNewTradeTable(getTable(player))
		openShopWindow(cid, getTable(player), onBuy, onSell)
		npcHandler:say("Keep in mind you won't find better offers here. Just browse through my wares.", cid)
	end
	return true
end

npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, creatureSayCallback)

npcHandler:addModule(FocusModule:new())