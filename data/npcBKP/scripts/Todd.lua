local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)
NpcSystem.parseParameters(npcHandler)

function onCreatureAppear(cid) npcHandler:onCreatureAppear(cid) end
function onCreatureDisappear(cid) npcHandler:onCreatureDisappear(cid) end
function onCreatureSay(cid, type, msg) npcHandler:onCreatureSay(cid, type, msg) end
function onThink() npcHandler:onThink() end

local function getTable(player)
local itemsList = {}
	
local buyList = {
	{ name = "scroll of heroic deeds", id = 11510, buy = 230 },
	{ name = "small notebook", id = 11450, buy = 480 }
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
		selfSay("You do not have that item.", cid)
	end
	return true
end

local function creatureSayCallback(cid, type, msg)
	if not npcHandler:checkInteraction(cid) then
		return false
	end
	
	if msgcontains(msg, "interesting") then
		npcHandler:say({
			"I'd really like to rebuild my reputation someday and maybe find a nice girl. If you come across scrolls of heroic deeds or addresses of lovely maidens... let me know! ...",
			"Oh no, it doesn't matter what name is on the scrolls. I'm, uhm... flexible! And money - yes, I can pay. My, erm... uncle died recently and left me a pretty sum. Yes."
		}, cid)
	end

	if isInArray({"trade", "offer", "shop", "trad", "tra", "tradde", "tradee", "tade"}, msg:lower()) then
		local player = Player(cid)
		local items = setNewTradeTable(getTable(player))
		openShopWindow(cid, getTable(player), onBuy, onSell)
		npcHandler:say("Alright, take a look at what I have.", cid)
	end
	return true
end

keywordHandler:addKeyword({'job'}, StdModule.say, {npcHandler = npcHandler, text = "I am... a traveler. Just leave me alone if you have nothing {interesting} to talk about."})
keywordHandler:addKeyword({'want'}, StdModule.say, {npcHandler = npcHandler, text = "I am... a traveler. Just leave me alone if you have nothing {interesting} to talk about."})
keywordHandler:addKeyword({'head'}, StdModule.say, {npcHandler = npcHandler, text = "Uhhh ohhhh one of the beers yesterday must have been bad."})
keywordHandler:addKeyword({'name'}, StdModule.say, {npcHandler = npcHandler, text = "My Name? I am To... ahm... hum... My name is {Hugo}."})
keywordHandler:addKeyword({'hugo'}, StdModule.say, {npcHandler = npcHandler, text = "Yes, that's my name of course."})
keywordHandler:addKeyword({'todd'}, StdModule.say, {npcHandler = npcHandler, text = "Uh .. I... I met a Todd on the road. He told me he was traveling to Venore, look there for your Todd."})
keywordHandler:addKeyword({'thais'}, StdModule.say, {npcHandler = npcHandler, text = "I love that city."})
keywordHandler:addKeyword({'carlin'}, StdModule.say, {npcHandler = npcHandler, text = "I never was there. Now leave me alone."})
keywordHandler:addKeyword({'resistance'}, StdModule.say, {npcHandler = npcHandler, text = "Resistance is futile... uhm... I wonder where I picked that saying up. Oh my head..."})
keywordHandler:addKeyword({'money'}, StdModule.say, {npcHandler = npcHandler, text = "I don't know anything about money, missing or not."})
keywordHandler:addKeyword({'eclesius'}, StdModule.say, {npcHandler = npcHandler, text = "He often comes here. But his constant confusion gives me a worse headache than Frodo's beer. I rather avoid him."})
keywordHandler:addKeyword({'karl'}, StdModule.say, {npcHandler = npcHandler, text = "Uhm, never heard about him... and you can't prove otherwise."})
keywordHandler:addKeyword({'william'}, StdModule.say, {npcHandler = npcHandler, text = "Thats a common name, perhaps I met a William, not sure about that."})

npcHandler:setMessage(MESSAGE_GREET, "Uhm oh hello |PLAYERNAME|... not so loud please... my {head}... What ... do you {want}?")
npcHandler:setMessage(MESSAGE_FAREWELL, "Yes, goodbye |PLAYERNAME|, just leave me alone.")
npcHandler:setMessage(MESSAGE_WALKAWAY, "Silence at last.")

npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, creatureSayCallback)
npcHandler:addModule(FocusModule:new())