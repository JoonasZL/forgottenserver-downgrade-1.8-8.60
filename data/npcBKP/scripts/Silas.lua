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
	{ name = "arrow", id = 3447, buy = 3 },
	{ name = "blue quiver", id = 35848, buy = 400 },
	{ name = "bolt", id = 3446, buy = 4 },
	{ name = "bow", id = 3350, buy = 400, sell = 100 },
	{ name = "crossbow", id = 3349, sell = 120 },
	{ name = "crystalline arrow", id = 15793, buy = 20 },
	{ name = "diamond arrow", id = 35901, buy = 100 },
	{ name = "drill bolt", id = 16142, buy = 12 },
	{ name = "earth arrow", id = 774, buy = 5 },
	{ name = "envenomed arrow", id = 16143, buy = 12 },
	{ name = "flaming arrow", id = 763, buy = 5 },
	{ name = "flash arrow", id = 761, buy = 5 },
	{ name = "onyx arrow", id = 7365, buy = 7 },
	{ name = "piercing bolt", id = 7363, buy = 5 },
	{ name = "power bolt", id = 3450, buy = 7 },
	{ name = "prismatic bolt", id = 16141, buy = 20 },
	{ name = "quiver", id = 35562, buy = 400 },
	{ name = "red quiver", id = 35849, buy = 400 },
	{ name = "shiver arrow", id = 762, buy = 5 },
	{ name = "sniper arrow", id = 7364, buy = 5 },
	{ name = "spear", id = 3277, buy = 9, sell = 3 },
	{ name = "spectral bolt", id = 35902, buy = 70 },
	{ name = "tarsal arrow", id = 14251, buy = 6 },
	{ name = "throwing star", id = 3287, buy = 42 },
	{ name = "vortex bolt", id = 14252, buy = 6 }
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
		npcHandler:say("I sell what you need, {arrows} right? or {bow}?", cid)
	end
	return true
end

npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, creatureSayCallback)
npcHandler:addModule(FocusModule:new())