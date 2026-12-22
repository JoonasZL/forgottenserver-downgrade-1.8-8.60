
-- Function to get item ID from client ID
local function getItemIdTypeByClientId(clientId)
    local itemType = Game.getItemTypeByClientId(clientId)
    return itemType and itemType:getId() or nil
end
-- 33773, 31634, 14
local bossRoomId = nil
local SpiteForceIncreaseCount = 0

local config = {
	boss = "Goshnar's Spite",
	timeToKill = 20, -- minutes
	delayToDoAgain = 20, -- hours
	requiredlevel = 250,
	centerPosition = Position(33742, 31632, 14),
	roomPlayerPosition = Position(33742, 31639, 14),
	bossPosition = Position(33743, 31632, 14),
	kickPosition = Position(33621, 31427, 10),
	storage = Storage.U12_40.SoulWar.GoshnarSpiteTimer,
	range = {x = 12, y = 12},
	leverPositions = {
		Position(33774, 31634, 14),
		Position(33775, 31634, 14),
		Position(33776, 31634, 14),
		Position(33777, 31634, 14),
		Position(33778, 31634, 14)
	},
}

local function sendScreenAnimText(txt_msg, p)
	local specs = Game.getSpectators(config.centerPosition, false, true, 8, 8, 8, 8)
	for _, spec in pairs(specs) do
		spec:say(txt_msg, TALKTYPE_MONSTER_SAY, false, spec, p)
	end
end

local function getBossRoomCreature()
	if not bossRoomId then return nil end
	local tmpCreature = Creature(bossRoomId)
	if not tmpCreature then return nil end
	return tmpCreature
end

local function kickPlayers(toKick)
	local range = config.range
	local specs = Game.getSpectators(config.centerPosition, false, false, range.x, range.x, range.y, range.y)
	for _, spec in pairs(specs) do
		if spec:isPlayer() then
			if table.contains(toKick, spec:getId()) then
				spec:teleportTo(config.kickPosition)
			end
		end
	end
end

local function cleanRoomMonsters()
	local range = config.range
	local specs = Game.getSpectators(config.centerPosition, false, false, range.x, range.x, range.y, range.y)
	for _, spec in pairs(specs) do
		if not spec:isPlayer() then
			spec:remove()
		end
	end
end

local function roomIsOcuped()
	local range = config.range
	local specs = Game.getSpectators(config.centerPosition, false, false, range.x, range.x, range.y, range.y)
	for _, spec in pairs(specs) do
		if spec:isPlayer() then
			return true
		end
	end
	return false
end

local searingFirePos = {
	Position(33735, 31632, 14),
	Position(33742, 31626, 14),
	Position(33735, 31632, 14),
	Position(33742, 31637, 14),
}

local function cleanSearingFire()
	for _, pos in pairs(searingFirePos) do
		local tile = Tile(pos)
		if tile then
			local searingFire = tile:getItemById(7473)
			if searingFire then
				searingFire:remove()
			end
		end
	end
end

local function removeSearingFire(pos)
	local boss = getBossRoomCreature()
	if not boss then
		return
	end
	
	local tile = Tile(pos)
	if tile then
		local item = tile:getItemById(7473)
		if item then
			item:remove()
			local increaseIndex = SpiteForceIncreaseCount
			if increaseIndex < 5 then
				SpiteForceIncreaseCount = increaseIndex + 1
			end
			boss:getPosition():sendMagicEffect(2)
			boss:say("Strength increased!", TALKTYPE_MONSTER_SAY)
		end
	end
end

local function searingFireEvent()
	local boss = getBossRoomCreature()
	if not boss then
		return
	end
	
	local randPos = searingFirePos[math.random(#searingFirePos)]
	local searingFireItem = Game.createItem(7473, 1, randPos)
	if searingFireItem then
		searingFireItem:setActionId(60025)
	end
	
	sendScreenAnimText("fire!!!", randPos)
	
	addEvent(removeSearingFire, 5000, randPos)
	addEvent(searingFireEvent, 15000)
end

local function init_spite_mechanics()
	local monsterBoss = Game.createMonster(config.boss, config.bossPosition)
	if not monsterBoss then
		Spdlog.warn("Failed to init Goshnars "..config.boss.." Mechanic")
		return false
	end
	monsterBoss:registerEvent("spiteOnChangeHealth")
	-- monsterBoss:registerEvent("soulwar_bosses_ondeath")
	bossRoomId = monsterBoss:getId()
	
	cleanSearingFire()
	SpiteForceIncreaseCount = 0
	addEvent(searingFireEvent, 15000)
	return true
end

local DefaultBossLever = Action()
function DefaultBossLever.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	if roomIsOcuped() then
		player:sendTextMessage(MESSAGE_STATUS_SMALL, "A team is already inside the boss room.")
		return true
	end
	
	if player:getPosition() ~= config.leverPositions[1] then
		player:sendTextMessage(MESSAGE_STATUS_SMALL, "You can\'t start the battle.")
		return true
	end
	
	local checked = {}
	local toKick = {}
	
	for _, pos in pairs(config.leverPositions) do
		local tile = Tile(pos)
		if tile then
			local creature = tile:getTopCreature()
			if creature and creature:isPlayer() then
				
				if creature:getLevel() < config.requiredlevel then
					player:sendTextMessage(MESSAGE_STATUS_SMALL, "All players must be level "..config.requiredlevel.." or higher")
					return true
				end
				
				if creature:getStorageValue(config.storage) > os.time() then
					player:sendTextMessage(MESSAGE_STATUS_SMALL, "All players must wait for the cooldown.")
					return true
				end
				
				table.insert(checked, creature)
				table.insert(toKick, creature:getId())
			end
		end
	end
	cleanRoomMonsters()
	
	-- execute here mechanics functions
	if not init_spite_mechanics() then
		player:sendTextMessage(MESSAGE_STATUS_SMALL, "You can\'t start the battle. Contact the administrator.")
		return true
	end	
	
	-- teleport player and set storage
	for _, p in pairs(checked) do
		p:sendTextMessage(MESSAGE_STATUS_SMALL, "You have "..config.timeToKill.." minutes to defeat the boss.")
		p:teleportTo(config.roomPlayerPosition)
		p:setStorageValue(config.storage, os.time() + (config.delayToDoAgain * 3600))
	end
	
	addEvent(kickPlayers, config.timeToKill * 60000, toKick)
	return true
end

DefaultBossLever:aid(45113)
DefaultBossLever:register()

local spiteForceIndex = {
	[1] = 0.9,
	[2] = 0.8,
	[3] = 0.7,
	[4] = 0.6,
	[5] = 0.5,
}
local spiteOnChangeHealth = CreatureEvent("spiteOnChangeHealth")
function spiteOnChangeHealth.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType)
	if creature:getName() ~= "Goshnar's Spite" then
		return primaryDamage, primaryType, secondaryDamage, secondaryType
	end
	local increaseCount = SpiteForceIncreaseCount
	if increaseCount <= 0 then
		return primaryDamage, primaryType, secondaryDamage, secondaryType
	end
	local modifier = spiteForceIndex[increaseCount]
	if not modifier then
		return primaryDamage, primaryType, secondaryDamage, secondaryType
	end
	if attacker then
		if primaryDamage > 0 and primaryType ~= COMBAT_HEALING then
			primaryDamage = math.floor(primaryDamage * modifier)
		end
		if secondaryDamage > 0 and secondaryType ~= COMBAT_HEALING then
			secondaryDamage = math.floor(secondaryDamage * modifier)
		end
	end
	
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
spiteOnChangeHealth:register()

local outfitCondition = Condition(CONDITION_OUTFIT)
outfitCondition:setTicks(15000)
local outfit = {
	lookType = 286,
	lookHead = 0,
	lookBody = 0,
	lookLegs = 0,
	lookFeet = 0,
	lookAddons = 0,
	lookMount = 0
}
outfitCondition:setOutfit(outfit)
local boostDamage = Condition(CONDITION_ATTRIBUTES)
boostDamage:setParameter(CONDITION_PARAM_TICKS, 15000)
boostDamage:setParameter(CONDITION_PARAM_BUFF_DAMAGERECEIVED, 150)
local soulCorpseStepin = MoveEvent()
function soulCorpseStepin.onStepIn(creature, item, position, fromPosition)
	local spite = getBossRoomCreature()
	if not spite then
		return true
	end
	
	if not creature:isPlayer() then
		return true
	end
	
	creature:addCondition(outfitCondition)
	creature:addCondition(boostDamage)
	
	return true
end

soulCorpseStepin:type("stepin")
soulCorpseStepin:aid(60026)
soulCorpseStepin:register()

local searingFire = MoveEvent()
function searingFire.onStepIn(creature, item, position, fromPosition)
	local spite = getBossRoomCreature()
	if not spite then
		return true
	end
	
	if SpiteForceIncreaseCount > 1 then
		SpiteForceIncreaseCount = SpiteForceIncreaseCount - 1
	end
	
	item:getPosition():sendMagicEffect(2)
	spite:say("aahhh!", TALKTYPE_MONSTER_SAY)
	item:remove()
	return true
end

searingFire:type("stepin")
searingFire:aid(60025)
searingFire:register()