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
	{ name = "animate dead rune", id = 3203, buy = 375 },
	{ name = "arrow", id = 3447, buy = 2 },
	{ name = "blue quiver", id = 35848, buy = 400 },
	{ name = "bolt", id = 3446, buy = 4 },
	{ name = "bow", id = 3350, buy = 400, sell = 100 },
	{ name = "bowl of terror sweat", id = 20204, sell = 500 },
	{ name = "broken visor", id = 20184, sell = 1900 },
	{ name = "crossbow", id = 3349, buy = 500, sell = 120 },
	{ name = "crystalline arrow", id = 15793, buy = 20 },
	{ name = "dead weight", id = 20202, sell = 450 },
	{ name = "desintegrate rune", id = 3197, buy = 26 },
	{ name = "diamond arrow", id = 35901, buy = 100 },
	{ name = "drill bolt", id = 16142, buy = 12 },
	{ name = "earth arrow", id = 774, buy = 5 },
	{ name = "empty potion flask", id = 283, sell = 5 },
	{ name = "empty potion flask", id = 284, sell = 5 },
	{ name = "empty potion flask", id = 285, sell = 5 },
	{ name = "energy bomb rune", id = 3149, buy = 203 },
	{ name = "envenomed arrow", id = 16143, buy = 12 },
	{ name = "fireball rune", id = 3189, buy = 30 },
	{ name = "flaming arrow", id = 763, buy = 5 },
	{ name = "flash arrow", id = 761, buy = 5 },
	{ name = "frazzle skin", id = 20199, sell = 400 },
	{ name = "frazzle tongue", id = 20198, sell = 700 },
	{ name = "goosebump leather", id = 20205, sell = 650 },
	{ name = "great health potion", id = 239, buy = 225 },
	{ name = "great mana potion", id = 238, buy = 144 },
	{ name = "great spirit potion", id = 7642, buy = 228 },
	{ name = "health potion", id = 266, buy = 50 },
	{ name = "hemp rope", id = 20206, sell = 350 },
	{ name = "holy missile rune", id = 3182, buy = 16 },
	{ name = "icicle rune", id = 3158, buy = 30 },
	{ name = "magic wall rune", id = 3180, buy = 116 },
	{ name = "mana potion", id = 268, buy = 56 },
	{ name = "onyx arrow", id = 7365, buy = 7 },
	{ name = "paralyze rune", id = 3165, buy = 700 },
	{ name = "piercing bolt", id = 7363, buy = 5 },
	{ name = "poison bomb rune", id = 3173, buy = 85 },
	{ name = "pool of chitinous glue", id = 20207, sell = 430 },
	{ name = "power bolt", id = 3450, buy = 7 },
	{ name = "prismatic bolt", id = 16141, buy = 20 },
	{ name = "quiver", id = 35562, buy = 400 },
	{ name = "red quiver", id = 35849, buy = 400 },
	{ name = "royal spear", id = 7378, buy = 15 },
	{ name = "shiver arrow", id = 762, buy = 5 },
	{ name = "sight of surrenders eye", id = 20183, sell = 3000 },
	{ name = "silencer claws", id = 20200, sell = 390 },
	{ name = "silencer resonating chamber", id = 20201, sell = 600 },
	{ name = "sniper arrow", id = 7364, buy = 5 },
	{ name = "soulfire rune", id = 3195, buy = 46 },
	{ name = "spear", id = 3277, buy = 9, sell = 3 },
	{ name = "spectral bolt", id = 35902, buy = 70 },
	{ name = "stone shower rune", id = 3175, buy = 37 },
	{ name = "strong health potion", id = 236, buy = 115 },
	{ name = "strong mana potion", id = 237, buy = 93 },
	{ name = "supreme health potion", id = 23375, buy = 625 },
	{ name = "tarsal arrow", id = 14251, buy = 6 },
	{ name = "throwing star", id = 3287, buy = 42 },
	{ name = "thunderstorm rune", id = 3202, buy = 47 },
	{ name = "trapped bad dream monster", id = 20203, sell = 900 },
	{ name = "ultimate health potion", id = 7643, buy = 379 },
	{ name = "ultimate mana potion", id = 23373, buy = 438 },
	{ name = "ultimate spirit potion", id = 23374, buy = 438 },
	{ name = "vial", id = 2874, sell = 5 },
	{ name = "vortex bolt", id = 14252, buy = 6 },
	{ name = "wild growth rune", id = 3156, buy = 160 },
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

local function onBuy(cid, item, subType, amount, ignoreCap, inBackpacks)
	local player = Player(cid)
	local items = setNewTradeTable(getTable(player))
	if not ignoreCap and player:getFreeCapacity() < ItemType(items[item].itemId):getWeight(amount) then
		return player:sendTextMessage(MESSAGE_INFO_DESCR, 'You don\'t have enough cap.')
	end
	if not player:removeMoneyNpc(items[item].buyPrice * amount) then
		selfSay("You don't have enough money.", cid)
	else
		player:addItem(items[item].itemId, amount)
		return player:sendTextMessage(MESSAGE_INFO_DESCR, 'Bought '..amount..'x '..items[item].realName..' for '..items[item].buyPrice * amount..' gold coins.')
	end
	return true
end

local function onSell(cid, item, subType, amount, ignoreCap, inBackpacks)
	local player = Player(cid)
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
		npcHandler:say("Of course, just browse through my offers.", cid)
	end
	return true
end

npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, creatureSayCallback)
npcHandler:addModule(FocusModule:new())
