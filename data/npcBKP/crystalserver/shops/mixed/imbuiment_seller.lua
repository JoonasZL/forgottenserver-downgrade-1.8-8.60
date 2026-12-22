local internalNpcName = "Imbuiment Seller"
local npcType = Game.createNpcType(internalNpcName)
local npcConfig = {}

npcConfig.name = internalNpcName
npcConfig.description = internalNpcName
npcConfig.health = 100
npcConfig.maxHealth = 100
npcConfig.walkInterval = 2000
npcConfig.walkRadius = 2
npcConfig.outfit = {
	lookType = 1846,
	lookHead = 105,
	lookBody = 50,
	lookLegs = 83,
	lookFeet = 114,
	lookAddons = 3,
}
npcConfig.flags = { floorchange = false }

local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)

npcType.onThink = function(npc, interval) npcHandler:onThink(npc, interval) end
npcType.onAppear = function(npc, creature) npcHandler:onAppear(npc, creature) end
npcType.onDisappear = function(npc, creature) npcHandler:onDisappear(npc, creature) end
npcType.onMove = function(npc, creature, fromPosition, toPosition) npcHandler:onMove(npc, creature, fromPosition, toPosition) end
npcType.onSay = function(npc, creature, type, message) npcHandler:onSay(npc, creature, type, message) end
npcType.onCloseChannel = function(npc, creature) npcHandler:onCloseChannel(npc, creature) end

local shopData = [[
imbuement fire 1|9636;imbuement fire 2|5920;imbuement fire 3|5954;
imbuement earth 1|9686;imbuement earth 2|9640;imbuement earth 3|21194;
imbuement ice 1|9661;imbuement ice 2|21801;imbuement ice 3|9650;
imbuement energy 1|18993;imbuement energy 2|21975;imbuement energy 3|23508;
imbuement death 1|11484;imbuement death 2|9647;imbuement death 3|10420;
imbuement lifeleech 1|9685;imbuement lifeleech 2|9633;imbuement lifeleech 3|9663;
imbuement manaleech 1|11492;imbuement manaleech 2|20200;imbuement manaleech 3|22730;
imbuement critical 1|11444;imbuement critical 2|10311;imbuement critical 3|22728;
reduces death 1|11466;reduces death 2|22007;reduces death 3|9660;
reduces earth 1|17823;reduces earth 2|9694;reduces earth 3|11702;
reduces fire 1|5877;reduces fire 2|16131;reduces fire 3|11658;
reduces ice 1|10295;reduces ice 2|10307;reduces ice 3|14012;
reduces energy 1|9644;reduces energy 2|14079;reduces energy 3|9665;
reduces holy 1|9639;reduces holy 2|9638;reduces holy 3|10304;
speed imbuement 1|17458;speed imbuement 2|10302;speed imbuement 3|14081;
axe imbuement 1|10196;axe imbuement 2|11447;axe imbuement 3|21200;
sword imbuement 1|9691;sword imbuement 2|21202;sword imbuement 3|9654;
club imbuement 1|9657;club imbuement 2|22189;club imbuement 3|10405;
distance imbuement 1|11464;distance imbuement 2|18994;distance imbuement 3|10298;
shield imbuement 1|9641;shield imbuement 2|11703;shield imbuement 3|20199;
magic imbuement 1|9635;magic imbuement 2|11452;magic imbuement 3|10309;
capacity imbuement 1|25694;capacity imbuement 2|25702;capacity imbuement 3|20205
]]

npcConfig.shop = {}
for entry in shopData:gmatch("[^;]+") do
	local itemName, clientId = entry:match("^%s*(.-)%s*|%s*(%d+)%s*$")
	if itemName and clientId then
		npcConfig.shop[#npcConfig.shop + 1] = { itemName = itemName, clientId = tonumber(clientId), buy = 100000 }
	end
end

npcType.onBuyItem = function(npc, player, itemId, subType, amount, ignore, inBackpacks)
	npc:sellItem(player, itemId, amount, subType, 0, ignore, inBackpacks)
end

npcHandler:setMessage(MESSAGE_GREET, "Ola, |PLAYERNAME|. Diga {trade} para ver os itens de imbuement.")
npcHandler:setMessage(MESSAGE_FAREWELL, "Ate logo, |PLAYERNAME|.")
npcHandler:setMessage(MESSAGE_WALKAWAY, "Volte quando precisar de imbuements.")
npcHandler:setMessage(MESSAGE_SENDTRADE, "Escolha os materiais de imbuement que deseja.")
npcHandler:addModule(FocusModule:new(), npcConfig.name, true, true, true)
npcType:register(npcConfig)
