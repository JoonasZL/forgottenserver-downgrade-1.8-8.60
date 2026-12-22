-- 33772, 31601, 14

local bossRoomId = nil
local AshesofBurningHatredId = nil
local hatredForceIncreaseCount = 0

local config = {
	boss = "Goshnar's Hatred",
	timeToKill = 20, -- minutes
	delayToDoAgain = 20, -- hours
	requiredlevel = 250,
	centerPosition = Position(33743, 31599, 14),
	roomPlayerPosition = Position(33743, 31604, 14),
	bossPosition = Position(33744, 31599, 14),
	kickPosition = Position(33621, 31427, 10),
	storage = Storage.U12_40.SoulWar.GoshnarHatredTimer,
	range = {x = 10, y = 10},
	leverPositions = {
		Position(33773, 31601, 14),
		Position(33774, 31601, 14),
		Position(33775, 31601, 14),
		Position(33776, 31601, 14),
		Position(33777, 31601, 14)
	},
}

local function getBossRoomCreature()
	if not bossRoomId then return nil end
	local tmpCreature = Creature(bossRoomId)
	if not tmpCreature then return nil end
	return tmpCreature
end

local function getAshesofBurningCreature()
	if not AshesofBurningHatredId then return nil end
	local tmpCreature = Creature(AshesofBurningHatredId)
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

local function getHatefulSoulCount()
	local range = config.range
	local count = 0
	local specs = Game.getSpectators(config.centerPosition, false, false, range.x, range.x, range.y, range.y)
	for _, spec in pairs(specs) do
		if spec:getName() == "Hateful Soul" then
			count = count + 1
		end
	end
	return count
end

local hatefulPositions = {
	Position(33740, 31596, 14),
	Position(33747, 31598, 14),
	Position(33748, 31603, 14),
	Position(33739, 31602, 14),
	Position(33741, 31599, 14),
}

local function hateFulEvent()
	local hatred = getBossRoomCreature()
	if not hatred then
		return
	end
	
	local hatefulCount = getHatefulSoulCount()
	if hatefulCount < 2 then
		if (math.random(0, 100) <= 50) then
			local randPos = hatefulPositions[math.random(#hatefulPositions)]
			local hatef = Game.createMonster("Hateful Soul", randPos)
			if hatef then
				hatef:registerEvent("hatefulSoulOnDeath")
			end
		end
	end
	addEvent(hateFulEvent, 4000)
end

local function hatredForceEvent()
	local hatred = getBossRoomCreature()
	if not hatred then
		return
	end
	
	local increaseIndex = hatredForceIncreaseCount
	if increaseIndex < 7 then
		hatredForceIncreaseCount = increaseIndex + 1
		hatred:say("Strength increased!", TALKTYPE_MONSTER_SAY)
		hatred:getPosition():sendMagicEffect(CONST_ME_MAGIC_RED)
	end
	
	addEvent(hatredForceEvent, 15000)
end

local function init_hatred_mechanics()
	local monsterBoss = Game.createMonster(config.boss, config.bossPosition)
	if not monsterBoss then
		Spdlog.warn("Failed to init Goshnars "..config.boss.." Mechanic")
		return false
	end
	bossRoomId = monsterBoss:getId()
	monsterBoss:registerEvent("hatredOnChangeHealth")
	-- monsterBoss:registerEvent("soulwar_bosses_ondeath")
	hatredForceIncreaseCount = 0
	hateFulEvent()
	addEvent(hatredForceEvent, 15000)
	
	if not getAshesofBurningCreature() then
		local tmp_m = Game.createMonster("Ashes of Burning Hatred", config.centerPosition)
		if tmp_m then
			AshesofBurningHatredId = tmp_m:getId()
		end
	end
	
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
	if not init_hatred_mechanics() then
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

DefaultBossLever:aid(45112)
DefaultBossLever:register()

local hatredOnChangeHealth = CreatureEvent("hatredOnChangeHealth")
local maliceForceIndex = {
	[1] = 0.9,
	[2] = 0.8,
	[3] = 0.7,
	[4] = 0.6,
	[5] = 0.5,
	[6] = 0.4,
	[7] = 0.3,
}
function hatredOnChangeHealth.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType)
	if creature:getName() ~= "Goshnar's Hatred" then
		return primaryDamage, primaryType, secondaryDamage, secondaryType
	end
	local increaseCount = hatredForceIncreaseCount
	if increaseCount <= 0 then
		return primaryDamage, primaryType, secondaryDamage, secondaryType
	end
	local modifier = maliceForceIndex[increaseCount]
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
hatredOnChangeHealth:register()

local hatefulSoulOnDeath = CreatureEvent("hatefulSoulOnDeath")
function hatefulSoulOnDeath.onDeath(creature)
	local pos = creature:getPosition()
	Game.createItem(33793, 1, pos)
	return true
end
hatefulSoulOnDeath:register()

local sorrow = Action()
function sorrow.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	if type(target) ~= "userdata" then
		return false
	end
	if type(target) == "userdata" and not target:isMonster() then
		return false
	end
	if target:getName() ~= "Ashes of Burning Hatred" then
		return false
	end
	
	local increaseIndex = hatredForceIncreaseCount
	if increaseIndex > 0 then
		hatredForceIncreaseCount = increaseIndex - 1
	end
	
	target:getPosition():sendMagicEffect(2)
	target:say("gouph!!", TALKTYPE_MONSTER_SAY)
	item:remove()
	return true
end
sorrow:id(33793)
sorrow:register()