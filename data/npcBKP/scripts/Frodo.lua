local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)
NpcSystem.parseParameters(npcHandler)

function onCreatureAppear(cid)			npcHandler:onCreatureAppear(cid)			end
function onCreatureDisappear(cid)		npcHandler:onCreatureDisappear(cid)			end
function onCreatureSay(cid, type, msg)		npcHandler:onCreatureSay(cid, type, msg)		end
function onThink()				npcHandler:onThink()					end

local voices = { {text = 'Come into my tavern and share some stories!'} }
npcHandler:addModule(VoiceModule:new(voices))

local function getTable(player)
local itemsList = {}
	
local buyList = {
	{ name = "bread", id = 3600, buy = 4, sell = 1 },
	{ name = "cheese", id = 3607, buy = 6, sell = 2 },
	{ name = "ham", id = 3582, buy = 8, sell = 3 },
	{ name = "meat", id = 3577, buy = 5, sell = 2 }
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
		npcHandler:say("Here’s my selection of food. Just browse through my wares.", cid)
	end
	return true
end

-- Basic
keywordHandler:addKeyword({'hut'}, StdModule.say, {npcHandler = npcHandler, text = "I hope you like it. Would you like some {food}?"})
keywordHandler:addKeyword({'job'}, StdModule.say, {npcHandler = npcHandler, text = "I am the owner of this saloon. I call it Frodo's Hut. I am also {selling} food."})
keywordHandler:addAliasKeyword({'saloon'})
keywordHandler:addKeyword({'food'}, StdModule.say, {npcHandler = npcHandler, text = "I can offer you bread, cheese, ham, or meat. If you'd like to see my offers, ask me for a trade."})
keywordHandler:addKeyword({'news'}, StdModule.say, {npcHandler = npcHandler, text = "Some travelers from Edron told about a great treasure guarded by cruel demons in the dungeons there."})
keywordHandler:addKeyword({'king'}, StdModule.say, {npcHandler = npcHandler, text = "Oh, our beloved king! Thanks to him, alcohol is so cheap."})
keywordHandler:addAliasKeyword({'tibianus'})
keywordHandler:addKeyword({'general'}, StdModule.say, {npcHandler = npcHandler, text = "Harkath Bloodblade is the royal general."})
keywordHandler:addKeyword({'army'}, StdModule.say, {npcHandler = npcHandler, text = "Hehe. Great customers."})
keywordHandler:addKeyword({'name'}, StdModule.say, {npcHandler = npcHandler, text = "Just call me Frodo."})
keywordHandler:addKeyword({'time'}, StdModule.say, {npcHandler = npcHandler, text = "It is exactly |TIME|."})
keywordHandler:addKeyword({'dungeons'}, StdModule.say, {npcHandler = npcHandler, text = "Ah yes, the graveyard dungeon. All I know is this riddle: His Grave to the south, the tree above, his soul in the shade. No idea what that means, though!"})
keywordHandler:addAliasKeyword({'graveyard'})
keywordHandler:addKeyword({'riddle'}, StdModule.say, {npcHandler = npcHandler, text = " I heard it when I was a child."})
keywordHandler:addKeyword({'one eyed stranger'}, StdModule.say, {npcHandler = npcHandler, text = "Yes, I remember him. His name was Berfasmur."})
keywordHandler:addKeyword({'berfasmur'}, StdModule.say, {npcHandler = npcHandler, text = "Sorry, he spoke only very little. I know nothing more about him."})
keywordHandler:addKeyword({'tibia'}, StdModule.say, {npcHandler = npcHandler, text = "Come on! You know that our world is called Tibia."})
keywordHandler:addKeyword({'excalibug'}, StdModule.say, {npcHandler = npcHandler, text = "Nothing more than a tale for warriors."})
keywordHandler:addKeyword({'ferumbras'}, StdModule.say, {npcHandler = npcHandler, text = "Uhm, do not mention him. It may scare customers away."})
keywordHandler:addKeyword({'cropwell'}, StdModule.say, {npcHandler = npcHandler, text = "No idea who that is, but maybe you'll find something in the Royal Archives..."})
keywordHandler:addKeyword({'royal archives'}, StdModule.say, {npcHandler = npcHandler, text = "Oh, the Royal Archives are in Rain Castle!"})
keywordHandler:addKeyword({'rain castle'}, StdModule.say, {npcHandler = npcHandler, text = "The king's residence has been renovated lately."})
keywordHandler:addKeyword({'carlin'}, StdModule.say, {npcHandler = npcHandler, text = "Many travellers tell funny stories about all the emancipated women in this northern town."})
keywordHandler:addKeyword({'thais'}, StdModule.say, {npcHandler = npcHandler, text = "Here in Thais is the center of Tibia."})
keywordHandler:addKeyword({'donald'}, StdModule.say, {npcHandler = npcHandler, text = "He is a little shy. In his youth he dreamed to become a druid."})
keywordHandler:addKeyword({'baxter'}, StdModule.say, {npcHandler = npcHandler, text = "He's able to drink a bottle or two."})
keywordHandler:addKeyword({'bozo'}, StdModule.say, {npcHandler = npcHandler, text = "I am trying to hire him for an evening or two."})
keywordHandler:addKeyword({'eclesius'}, StdModule.say, {npcHandler = npcHandler, text = "Oh, that old guy! He's a good customer, that's for sure."})
keywordHandler:addKeyword({'elane'}, StdModule.say, {npcHandler = npcHandler, text = "Can you believe that she actually told her guildfellows that alcohol is a bad thing?"})
keywordHandler:addKeyword({'galuna'}, StdModule.say, {npcHandler = npcHandler, text = "She makes excellent arrows and bows."})
keywordHandler:addKeyword({'gorn'}, StdModule.say, {npcHandler = npcHandler, text = "Many of his customers visit my Hut, too."})
keywordHandler:addKeyword({'gregor'}, StdModule.say, {npcHandler = npcHandler, text = "The knights have sometimes parties here after some arena fights."})
keywordHandler:addKeyword({'harkath bloodblade'}, StdModule.say, {npcHandler = npcHandler, text = "Too disciplined to enjoy life."})
keywordHandler:addKeyword({'hugo'}, StdModule.say, {npcHandler = npcHandler, text = "I think some time ago a stranger from Fibula with that name stayed here for some nights."})
keywordHandler:addKeyword({'lugri'}, StdModule.say, {npcHandler = npcHandler, text = "I overheard some conversations about his evilness. That's enough to hope, that I never ever meet him."})
keywordHandler:addKeyword({'lungelen'}, StdModule.say, {npcHandler = npcHandler, text = "A sorceress, you can find her in their guild sitting befor a book - always!"})
keywordHandler:addKeyword({'lynda'}, StdModule.say, {npcHandler = npcHandler, text = "Just between you and me: What a babe!"})
keywordHandler:addKeyword({'marvik'}, StdModule.say, {npcHandler = npcHandler, text = "Marvik seldom leaves his guildhall at all."})
keywordHandler:addKeyword({'mcronald'}, StdModule.say, {npcHandler = npcHandler, text = "The McRonalds are a nice couple. Donald is a dear friend of mine."})
keywordHandler:addAliasKeyword({'sherry'})
keywordHandler:addKeyword({'muriel'}, StdModule.say, {npcHandler = npcHandler, text = "Muriel has never visited this place."})
keywordHandler:addKeyword({'oswald'}, StdModule.say, {npcHandler = npcHandler, text = "I hate him. Each of his visits here ends with a bar brawl."})
keywordHandler:addKeyword({'quentin'}, StdModule.say, {npcHandler = npcHandler, text = "He hardly visits my humble tavern."})
keywordHandler:addKeyword({'samuel'}, StdModule.say, {npcHandler = npcHandler, text = "A loud neighbour, I get a lot of complaints about him."})
keywordHandler:addKeyword({'todd'}, StdModule.say, {npcHandler = npcHandler, text = "That fellow is filthy rich. He rented a room upstairs for months in advance and always orders the best beer and wine i serve."})
keywordHandler:addKeyword({'xodet'}, StdModule.say, {npcHandler = npcHandler, text = "I don't know where he gets these fluids. If I could sell them here, the hut would be crowded."})

npcHandler:setMessage(MESSAGE_GREET, "Welcome to Frodo's Hut. You heard about the {news}?")
npcHandler:setMessage(MESSAGE_FAREWELL, "Please come back from time to time.")
npcHandler:setMessage(MESSAGE_WALKAWAY, "Please come back from time to time.")

npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, creatureSayCallback)
npcHandler:addModule(FocusModule:new())