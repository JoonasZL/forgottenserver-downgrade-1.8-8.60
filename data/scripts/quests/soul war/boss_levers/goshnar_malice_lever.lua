local config = {
	boss = "Goshnar's Malice",
	requiredLevel = 250,
	timeToFightAgain = 20, -- In hour
	timeToDefeatBoss = 20, -- In minutes
	leverPositions = {
		Position(33679, 31599, 14),
		Position(33680, 31599, 14),
		Position(33681, 31599, 14),
		Position(33682, 31599, 14),
		Position(33683, 31599, 14),
	},
	room_players_position = Position(33710, 31605, 14),
	boss_position = Position(33710, 31599, 14),
	exit_position = Position(33621, 31427, 10),
	
	zone = {
		center = Position(33709, 31599, 14),
		range = {x = 11, y = 11},
	},
	
	storage = Storage.U12_40.SoulWar.GoshnarMaliceTimer,
}

--[[ ======== common functions ======== ]]
local room_events = {}
local function stopRoomEvents()
	for _, eventid in pairs(room_events) do
		stopEvent(eventid)
	end
	room_events = {}
end
local function addRoomEvent(eventId)
	if type(eventId) == "number" then
		table.insert(room_events, eventId)
	end
end
local room_boss_id = nil
local function getRoomBoss()
	if room_boss_id then
		local boss = Monster(room_boss_id)
		if boss and (boss:getName():lower() == config.boss:lower() or boss:getName() == config.bossTransformed:lower()) then
			return boss
		end
	end
	return nil
end
local function getRoomSpectators(onlyPlayers)
	if type(onlyPlayers) ~= "boolean" then
		onlyPlayers = false
	end
	return Game.getSpectators(config.zone.center, false, onlyPlayers, config.zone.range.x, config.zone.range.x, config.zone.range.y, config.zone.range.y)
end
local function getRoomAllPositions()
	local zone = config.zone
	local from = Position(zone.center.x - zone.range.x, zone.center.y - zone.range.y, zone.center.z)
	local to = Position(zone.center.x + zone.range.x, zone.center.y + zone.range.y, zone.center.z)
	local positions = {}
	for x=from.x, to.x do
		for y=from.y, to.y do
			table.insert(positions, Position(x, y, from.z))
		end
	end
	return positions
end
local function cleanRoomMonsters()
	local specs = getRoomSpectators(false)
	for _, spec in pairs(specs) do
		if spec:isMonster() and not (spec:getMaster() and not spec:getMaster():getPlayer()) then
			spec:remove()
		end
	end
end
local function kickPlayers(toKick)
	local specs = getRoomSpectators(true)
	for _, spec in pairs(specs) do
		if spec:isPlayer() then
			if table.contains(toKick, spec:getId()) then
				spec:teleportTo(config.exit_position)
			end
		end
	end
end
local function roomIsBusy()
	return #getRoomSpectators(true) > 0
end
local function finalizeRoomMechanics()
	stopRoomEvents()
	cleanRoomMonsters()
end
local function checkRoomMechanics()
	if not roomIsBusy() then
		finalizeRoomMechanics()
		return
	end
	addRoomEvent(addEvent(checkRoomMechanics, 30 * 1000))
end

--[[ ======== mechanics functions ======== ]]
local soulCageInteval = 0
local soul_cage_spawn_eventid = nil
local malice_stats = {
	dealt = 100,
	received = 100,
}

local room_soul_cage_id = nil
local function getRoomSoulCage()
	if room_soul_cage_id then
		local monster = Monster(room_soul_cage_id)
		if monster and monster:getName():lower() == "soul cage" then
			return monster
		end
	end
	return nil
end
local function spawnSoulCage()
	soulCageInteval = 0
	local monster = Game.createMonster("soul cage", Position(33709, 31594, 14), true, true)
	if monster then
		monster:registerEvent("GoshnarsMaliceMechanicsThink")
		monster:registerEvent("GoshnarsMaliceMechanicsDeath")
		room_soul_cage_id = monster:getId()
	end
end
local function doSoulCageHeal()
	local soul_cage = getRoomSoulCage()
	if not soul_cage then
		return
	end
	local boss = getRoomBoss()
	if not boss then
		return
	end
	if soul_cage:getPosition():getDistance(boss:getPosition()) <= 3 then
		boss:addHealth(15000)
	end
	
	local summons = boss:getSummons()
	if summons then
		for _, summon in pairs(summons) do
			if soul_cage:getPosition():getDistance(summon:getPosition()) <= 3 then
				summon:addHealth(15000)
			end
		end
	end
end
local function updateMaliceCondition()
	local boss = getRoomBoss()
	if not boss then
		return
	end
	
	boss:removeCondition(CONDITION_ATTRIBUTES)
	local condition = Condition(CONDITION_ATTRIBUTES)
	condition:setParameter(CONDITION_PARAM_TICKS, -1)
	condition:setParameter(CONDITION_PARAM_BUFF_DAMAGEDEALT, malice_stats.dealt)
	condition:setParameter(CONDITION_PARAM_BUFF_DAMAGERECEIVED, malice_stats.received)
	boss:addCondition(condition)
end
local function doDecreaseMaliceStrength()
	malice_stats.dealt = math.min(200, math.ceil(malice_stats.dealt * 0.9))
	malice_stats.received = math.max(5, math.ceil(malice_stats.received * 1.05))
end
local function doIncreaseMaliceStrength()
	malice_stats.dealt = math.min(200, math.ceil(malice_stats.dealt * 1.1))
	malice_stats.received = math.max(5, math.ceil(malice_stats.received * 0.95))
end
local function mechanicsSoulCageThink()
	local boss = getRoomBoss()
	if not boss then
		return
	end
	local soul_cage = getRoomSoulCage()
	if not soul_cage then
		return
	end
	
	soulCageInteval = soulCageInteval + 1000
	if (soulCageInteval % 2000) == 0 then
		doSoulCageHeal()
	end
	if soulCageInteval >= 20000 then
		doIncreaseMaliceStrength()
		updateMaliceCondition()
		soul_cage:remove()
		soul_cage_spawn_eventid = addEvent(spawnSoulCage, 10 * 1000)
		addRoomEvent(soul_cage_spawn_eventid)
		soulCageInteval = 0
	end
end

local whiteTileSets = {
	[1] = {
		Position(33707, 31599, 14),
		Position(33707, 31600, 14),
		Position(33707, 31598, 14),
		Position(33709, 31597, 14),
		Position(33708, 31597, 14),
		Position(33710, 31597, 14),
		Position(33711, 31598, 14),
		Position(33711, 31599, 14),
		Position(33711, 31600, 14),
		Position(33710, 31601, 14),
		Position(33709, 31601, 14),
		Position(33708, 31601, 14),
	},
	[2] = {
		Position(33704, 31597, 14),
		Position(33704, 31598, 14),
		Position(33704, 31599, 14),
		Position(33704, 31600, 14),
		Position(33704, 31601, 14),
		Position(33705, 31601, 14),
		Position(33705, 31600, 14),
		Position(33705, 31599, 14),
		Position(33705, 31598, 14),
		Position(33705, 31597, 14),
		Position(33706, 31597, 14),
		Position(33706, 31598, 14),
		Position(33706, 31599, 14),
		Position(33706, 31600, 14),
		Position(33706, 31601, 14),
	},
	[3] = {
		Position(33705, 31603, 14),
		Position(33706, 31603, 14),
		Position(33705, 31597, 14),
		Position(33706, 31597, 14),
		Position(33710, 31596, 14),
		Position(33711, 31596, 14),
		Position(33713, 31601, 14),
		Position(33713, 31602, 14),
		Position(33709, 31600, 14),
		Position(33708, 31600, 14),
	},
}

local black_marble_id = 410 -- /lua player:sendCancelMessage(tostring(Game.getItemIdByClientId(410):getId()))
local white_marble_id = 409 -- /lua player:sendCancelMessage(tostring(Game.getItemIdByClientId(409):getId()))

local last_tile_set_index = 1
local function getWhiteTilePositions()
	last_tile_set_index = last_tile_set_index + 1
	if last_tile_set_index < 1 or last_tile_set_index > #whiteTileSets then
		last_tile_set_index = 1
	end
	return whiteTileSets[last_tile_set_index]
end
local function revertAllTileSets()
	for _, tile_set in pairs(whiteTileSets) do
		for _, pos in pairs(tile_set) do
			local tile = Tile(pos)
			if tile then
			local ground = tile:getGround()
				if ground and ground:getId() == white_marble_id then
					ground:transform(black_marble_id)
				end
			end
		end
	end
end
local function hasPosInTileSet(pos, tile_set)
	for _, p in pairs(tile_set) do
		if p:compare(pos) then
			return true
		end
	end
	return false
end
local function doTileMechanicsMagicEffect(tile_set)
	for _, pos in pairs(getRoomAllPositions()) do
		local tile = Tile(pos)
		if tile and tile:isWalkable(false, false, false, true, true) then
			if not hasPosInTileSet(pos, tile_set) then
				pos:sendMagicEffect(CONST_ME_REDSMOKE)
			end
		end
	end
end
local function doWhiteTileMechanicDamage(tile_set)
	doTileMechanicsMagicEffect(tile_set)
	for _, spec in pairs(getRoomSpectators(false)) do
		if spec:isPlayer() or (spec:getMaster() and spec:getMaster():isPlayer()) then
			if not hasPosInTileSet(spec:getPosition(), tile_set) then
				spec:addHealth(-math.random(6000, 7000))
			end
		end
	end
end
local function doTileSetTransform(tile_set)
	for _, pos in pairs(tile_set) do
		local tile = Tile(pos)
		if tile then
			local ground = tile:getGround()
			if ground then
				ground:transform(white_marble_id)
			end
		end
	end
end
local function doWhiteTileMechanic()
	local tile_set = getWhiteTilePositions()
	doTileSetTransform(tile_set)
	addRoomEvent(addEvent(doWhiteTileMechanicDamage, 3000, tile_set))
	addRoomEvent(addEvent(revertAllTileSets, 3000))
	
	addRoomEvent(addEvent(doWhiteTileMechanic, 40 * 1000))
end

--[[ ======== lever action ======== ]]
local GoshnarsMaliceMechanicsLever = Action()
function GoshnarsMaliceMechanicsLever.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	if roomIsBusy() then
		player:say("There's someone fighting with " .. config.boss .. ".", TALKTYPE_MONSTER_SAY)
		return true
	end	
	if not player:getPosition():compare(config.leverPositions[1]) then
		player:sendTextMessage(MESSAGE_STATUS_SMALL, "You can\'t start the battle.")
		return true
	end
	local toSetCooldownStorage = {}
	local toKickOnTimout = {}
	
	for _, pos in pairs(config.leverPositions) do
		local tile = Tile(pos)
		if tile then
			local creature = tile:getTopCreature()
			if creature and creature:isPlayer() then
				if creature:getLevel() < config.requiredLevel then
					creature:sendTextMessage(MESSAGE_STATUS_SMALL, "All players must be level "..config.requiredLevel.." or higher")
					return true
				end
				
				if creature:getStorageValue(config.storage) > os.time() then
					player:sendTextMessage(MESSAGE_STATUS_SMALL, "All players must wait for the cooldown.")
					return true
				end
				
				table.insert(toSetCooldownStorage, creature)
				table.insert(toKickOnTimout, creature:getId())
			end
		end
	end
	
	finalizeRoomMechanics()
	revertAllTileSets()
	
	local boss = Game.createMonster(config.boss, config.boss_position)
	if not boss then
		player:sendTextMessage(MESSAGE_STATUS_SMALL, "Unable to spawn the boss, contact an administrator.")
		return false
	end
	
	malice_stats.dealt = 100
	malice_stats.received = 100
	
	room_boss_id = boss:getId()
	boss:registerEvent("GoshnarsMaliceMechanicsDeath")
	addRoomEvent(addEvent(spawnSoulCage, 10 * 1000))
	soul_cage_spawn_eventid = nil
	
	addRoomEvent(addEvent(doWhiteTileMechanic, 40 * 1000))
	
	for _, p in pairs(toSetCooldownStorage) do
		p:sendTextMessage(MESSAGE_STATUS_SMALL, "You have "..config.timeToDefeatBoss.." minutes to defeat the boss.")
		p:teleportTo(config.room_players_position)
		p:setStorageValue(config.storage, os.time() + (config.timeToFightAgain * 60 * 60))
	end
	
	addRoomEvent(addEvent(checkRoomMechanics, 30 * 1000))
	addEvent(kickPlayers, config.timeToDefeatBoss * 60 * 1000, toKickOnTimout)
	return true
end
GoshnarsMaliceMechanicsLever:aid(45111)
-- GoshnarsMaliceMechanicsLever:position(Position(33678, 31599, 14))
GoshnarsMaliceMechanicsLever:register()

--[[ ======== creature scripts ======== ]]
local GoshnarsMaliceMechanicsDeath = CreatureEvent("GoshnarsMaliceMechanicsDeath")
function GoshnarsMaliceMechanicsDeath.onDeath(creature)
	if not creature:isMonster() then
		return true
	end
	
	if creature:getName():lower() == "soul cage" then
		if soul_cage_spawn_eventid then
			stopEvent(soul_cage_spawn_eventid)
			soul_cage_spawn_eventid = nil
		end
		addRoomEvent(addEvent(spawnSoulCage, 10 * 1000))
		return true
	elseif creature:getName():lower() == config.boss:lower() then
		finalizeRoomMechanics()
	end
	return true
end
GoshnarsMaliceMechanicsDeath:register()

local GoshnarsMaliceMechanicsThink = CreatureEvent("GoshnarsMaliceMechanicsThink")
function GoshnarsMaliceMechanicsThink.onThink(creature, interval)
	if not creature:isMonster() then
		return true
	end
	
	if creature:getName():lower() == "soul cage" then
		mechanicsSoulCageThink()
		return true
	end
	return true
end
GoshnarsMaliceMechanicsThink:register()

local testtalk = TalkAction("/tmptest")
function testtalk.onSay(player, words, param)
	for _, pos in pairs(whiteTileSets[math.random(#whiteTileSets)]) do
		pos:sendMagicEffect(50)
	end
	return true
end
testtalk:separator(" ")
testtalk:register()