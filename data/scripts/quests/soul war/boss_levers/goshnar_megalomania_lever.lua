
function getItemIdTypeByClientId(clientId)
    local t = ItemType(clientId)
    if not t then
        error("getItemIdTypeByClientId: clientId inválido: " .. tostring(clientId))
    end
    return t:getId()
end
-- 33675, 31634, 14

local megalomaniaImortal = 1
local aspectOfPowerKillCount = 0
local bossRoomId = nil
local roomAspectOfPowerId = nil
local whiteFloorData = nil

local config = {
	boss = "Goshnar's Megalomania",
	timeToKill = 20, -- minutes
	delayToDoAgain = 20, -- hours
	requiredlevel = 400,
	centerPosition = Position(33710, 31634, 14),
	roomPlayerPosition = Position(33710, 31639, 14),
	bossPosition = Position(33710, 31634, 14),
	kickPosition = Position(33621, 31427, 10),
	storage = Storage.U12_40.SoulWar.GoshnarMegalomaniaTimer,
	range = {x = 12, y = 12},
	leverPositions = {
		Position(33676, 31634, 14),
		Position(33677, 31634, 14),
		Position(33678, 31634, 14),
		Position(33679, 31634, 14),
		Position(33680, 31634, 14)
	},
	necromanticPositions = {
		Position(33704, 31635, 14),
		Position(33716, 31634, 14)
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

local function getRoomAspectOfPower()
	if not roomAspectOfPowerId then return nil end
	local tmpCreature = Creature(roomAspectOfPowerId)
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

local generating_config = {
	from = Position(33701, 31626, 14),
	to = Position(33719, 31642, 14),
}

local exeptions = {
	Position(33713, 31642, 14),
	Position(33710, 31642, 14)
}

local function checkTileReq(tile)
	if not tile:isWalkable() then return false end
	local ground = tile:getGround()
	if not ground then return false end
	-- if ground:getId() < 32382 or ground:getId() > 32398 then return false end
	local p = tile:getPosition()
	for _, e in pairs(exeptions) do
		if e == p then
			return false
		end
	end
	return true
end

local function getGenerateTiles()
	local r = {}
	local f = generating_config.from
	local t = generating_config.to
	for x=f.x, t.x do
		for y=f.y, t.y do
			local tmpPos = Position(x, y, f.z)
			local tile = Tile(tmpPos)
			if tile then
				if checkTileReq(tile) then
					table.insert(r, tmpPos)
				end
			end
		end
	end
	return r
end

local function getGeneratedDamageFloor()
	local positions = getGenerateTiles()
	local r = {}
	local amount = math.random(5, 50)
	for index = 1, amount do
		local tmp_pos = positions[math.random(#positions)]
		if tmp_pos then
			table.insert(r, tmp_pos)
		end
	end
	return r
end

local function GenerateMegalomaniaFloorsIndex(x)
	local r = {}
	for i=0, x do
		table.insert(r, getGeneratedDamageFloor())
	end
	return r
end


local roomDyn = {
	from = Position(33701, 31626, 14),
	to = Position(33719, 31642, 14),
}

local function doGroundDamageEffect()
	local f, t = roomDyn.from, roomDyn.to
	for a=f.x, t.x do
		for b=f.y, t.y do
			for c=f.z, t.z do
				local pos = Position(a, b, c)
				if pos then
					local tile = Tile(pos)
					if tile and tile:isWalkable(false, false, false, true, true) and not tile:getItemById(37217) then
						local ground = tile:getGround()
						if ground and ground:getId() ~= 409 then
							pos:sendMagicEffect(CONST_ME_REDSMOKE)
						end
					end
				end
			end
		end
	end
end

local function doGroundDamages()
	local range = config.range
	local specs = Game.getSpectators(config.centerPosition, false, true, range.x, range.x, range.y, range.y)
	for _, player in pairs(specs) do
		local pos = player:getPosition()
		local tile = Tile(pos)
		if tile then
			local ground = tile:getGround()
			if ground and ground:getId() ~= 409 then
				player:addHealth(-6000)
				pos:sendMagicEffect(18)
			end
		end
	end
	doGroundDamageEffect()
end

local function revertAllFloor(positions)
	for _, pos in pairs(positions) do
		local tile = Tile(pos)
		if tile then
			local ground = tile:getGround()
			if ground and ground:getId() == 409 then
				ground:transform(math.random(32393, 32394))
			end
		end
	end
end

local function transformToWhiteTiles()
	local itemId = 409
	local data = whiteFloorData[math.random(#whiteFloorData)]
	if not data then return false end
	
	for _, pos in pairs(data) do
		local tile = Tile(pos)
		if tile then
			local ground = tile:getGround()
			if ground then
				ground:transform(itemId)
			end
		end
	end
	
	addEvent(revertAllFloor, 5000, data)
	addEvent(doGroundDamages, 5000)
end

local function megalomaniaGroundEvent()
	if not getBossRoomCreature() then
		return
	end
	transformToWhiteTiles()
	addEvent(megalomaniaGroundEvent, 30000)
end

local function megalomaniaChange(imortal)
	local txt_msg = (imortal) and "GOSHNAR REGAINED ENOUGH POWER TO TURN INVULNERABLE AGAIN!" or "THE DEATH OF ASPECTS DIMINISHES GOSHNAR'S POWER AND HE TURNS VULNERABLE!"
	local megalomania = getBossRoomCreature()
	if megalomania then
		sendScreenAnimText(txt_msg, megalomania:getPosition())
	end
end

local function aspectOfPowerEvent()
	if not getBossRoomCreature() then
		return
	end
	
	if not getRoomAspectOfPower() then
		local aspectOfPower = Game.createMonster("Aspect Of Power", config.bossPosition)
		if aspectOfPower then
			roomAspectOfPowerId = aspectOfPower:getId()
			aspectOfPower:registerEvent("aspectOfPowerOnDeath")
		end
	end
	
	addEvent(aspectOfPowerEvent, 5000)
end

local function init_mechanics()
	local monsterBoss = Game.createMonster(config.boss, config.bossPosition)
	if not monsterBoss then
		Spdlog.warn("Failed to init "..config.boss.." Mechanic")
		return false
	end
	bossRoomId = monsterBoss:getId()
	monsterBoss:registerEvent("megalomaniaOnChangeHealth")
	monsterBoss:registerEvent("megalomaniaOnDeath")
	-- monsterBoss:registerEvent("soulwar_bosses_ondeath")
	addEvent(aspectOfPowerEvent, 5000)
	addEvent(megalomaniaGroundEvent, 30000)
	megalomaniaImortal = 1
	aspectOfPowerKillCount = 0
	
	for _, nec_pos in pairs(config.necromanticPositions) do
		local necromantic = Game.createMonster("Necromantic Focus", nec_pos)
		if necromantic then
			necromantic:registerEvent("megalomaniaNecromanticDeath")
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
	
	if not whiteFloorData then
		whiteFloorData = GenerateMegalomaniaFloorsIndex(4)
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
	if not init_mechanics() then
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
DefaultBossLever:aid(45116)
DefaultBossLever:register()

local aspectOfPowerOnDeath = CreatureEvent("aspectOfPowerOnDeath")
function aspectOfPowerOnDeath.onDeath(creature)
	local aspectKillCount = aspectOfPowerKillCount
	if aspectKillCount == 4 then
		megalomaniaImortal = 0
		megalomaniaChange(false)
		addEvent(function() 
			megalomaniaImortal = 1
			aspectOfPowerKillCount = 0
			megalomaniaChange(true)
		end, 30000)
	else
		aspectOfPowerKillCount = aspectOfPowerKillCount + 1
	end
	return true
end
aspectOfPowerOnDeath:register()

local megalomaniaOnChangeHealth = CreatureEvent("megalomaniaOnChangeHealth")
function megalomaniaOnChangeHealth.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType)
	if creature:getName() ~= "Goshnar's Megalomania" then
		return primaryDamage, primaryType, secondaryDamage, secondaryType
	end
	if megalomaniaImortal >= 1 then
		return false
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
megalomaniaOnChangeHealth:register()

local megalomaniaOnDeath = CreatureEvent("megalomaniaOnDeath")
function megalomaniaOnDeath.onDeath(creature)
	cleanRoomMonsters()
	return true
end
megalomaniaOnDeath:register()

local megalomaniaNecromanticDeath = CreatureEvent("megalomaniaNecromanticDeath")
function megalomaniaNecromanticDeath.onDeath(creature)
	local pos = creature:getPosition()
	addEvent(function() 
		local necromantic = Game.createMonster("Necromantic Focus", pos)
		if necromantic then
			necromantic:registerEvent("megalomaniaNecromanticDeath")
		end
	end, 5000)
	return true
end
megalomaniaNecromanticDeath:register()