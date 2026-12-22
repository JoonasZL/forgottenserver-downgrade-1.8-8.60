local TELEPORT_EVENT_NAME = "MonsterTeleportSpawner"
local TELEPORT_LOGIN_EVENT_NAME = "RegisterMonsterTeleport"
local TELEPORT_ITEM_ID = 1949

local monsterTeleports = {
	["fireboss"] = {
		createPos = Position(3183, 2010, 7),
		toPos = Position(3183, 2003, 7),
		duration = 50,
	},
	["iceboss"] = {
		createPos = Position(2425, 2011, 5),
		toPos = Position(2441, 2011, 5),
		duration = 50,
	},
	["forest boss"] = {
		createPos = Position(2711, 1499, 5),
		toPos = Position(2715, 1551, 4),
		duration = 50,
	},
	["scarab boss"] = {
		createPos = Position(2646, 1588, 5),
		toPos = Position(2698, 1457, 5),
		duration = 50,
	},
	["aenanome"] = {
		createPos = Position(2928, 2206, 5),
		toPos = Position(2926, 2171, 5),
		duration = 50,
	},
	["desert dijin"] = {
		createPos = Position(2674, 2019, 5),
		toPos = Position(2674, 2015, 5),
		duration = 50,
	
	},
	["mutated zalamon"] = {
		createPos = Position(33169, 31234, 11),
		toPos = Position(33079, 31172, 8),
		duration = 50,
	
	},

	["death boss"] = {
		createPos = Position(2674, 2019, 5),
		toPos = Position(2674, 2015, 5),
		duration = 50,
	
	
	},
}

local function formatPosition(pos)
	return string.format("{x=%d, y=%d, z=%d}", pos.x, pos.y, pos.z)
end

local function normalizeName(name)
	return name:lower():gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")
end

local function removeTeleport(pos)
	local tile = Tile(pos)
	if not tile then
		return
	end

	local teleport = tile:getItemById(TELEPORT_ITEM_ID)
	if teleport then
		teleport:remove()
		pos:sendMagicEffect(CONST_ME_POFF)
	end
end

local function createBossTeleport(monsterName, config)
	if not Tile(config.createPos) then
		print(string.format("[MonsterTeleportSpawner] Tile de criacao nao existe para %s em %s.", monsterName, formatPosition(config.createPos)))
		return
	end

	if not Tile(config.toPos) then
		print(string.format("[MonsterTeleportSpawner] Tile de destino nao existe para %s em %s.", monsterName, formatPosition(config.toPos)))
		return
	end

	removeTeleport(config.createPos)

	local teleport = Game.createItem(TELEPORT_ITEM_ID, 1, config.createPos)
	if not teleport then
		print(string.format("[MonsterTeleportSpawner] Falha ao criar teleport para %s em %s.", monsterName, formatPosition(config.createPos)))
		return
	end

	teleport:setDestination(config.toPos)
	config.createPos:sendMagicEffect(CONST_ME_TELEPORT)
	addEvent(removeTeleport, config.duration * 1000, config.createPos)
end

local killEvent = CreatureEvent(TELEPORT_EVENT_NAME)

function killEvent.onKill(creature, target)
	if not target or not target:isMonster() then
		return true
	end

	local monsterName = normalizeName(target:getName())
	local config = monsterTeleports[monsterName]
	if not config then
		return true
	end

	createBossTeleport(monsterName, config)
	return true
end

killEvent:register()

local loginEvent = CreatureEvent(TELEPORT_LOGIN_EVENT_NAME)

function loginEvent.onLogin(player)
	player:registerEvent(TELEPORT_EVENT_NAME)
	return true
end

loginEvent:register()

addEvent(function()
	for _, player in ipairs(Game.getPlayers()) do
		player:registerEvent(TELEPORT_EVENT_NAME)
	end
end, 1000)