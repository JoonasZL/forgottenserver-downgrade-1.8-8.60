local THE_SOURCE_OF_CORRUPTION_STORAGE = 470903

local config = {
	bossName = "The Source of Corruption",
	requiredLevel = 400,
	timeToFightAgain = 20, -- Em horas
	timeToDefeatBoss = 10, -- Em minutos
	timeAfterKill = 15, -- Em segundos
	playerPositions = {
		{ pos = Position(627, 335, 7), teleport = Position(589, 374, 6), effect = CONST_ME_TELEPORT },
		{ pos = Position(627, 336, 7), teleport = Position(589, 374, 6), effect = CONST_ME_TELEPORT },
		{ pos = Position(627, 337, 7), teleport = Position(589, 374, 6), effect = CONST_ME_TELEPORT },
		{ pos = Position(627, 338, 7), teleport = Position(589, 374, 6), effect = CONST_ME_TELEPORT },
		{ pos = Position(626, 336, 7), teleport = Position(590, 374, 6), effect = CONST_ME_TELEPORT },
	    { pos = Position(626, 337, 7), teleport = Position(590, 374, 6), effect = CONST_ME_TELEPORT },
	    { pos = Position(626, 338, 7), teleport = Position(590, 374, 6), effect = CONST_ME_TELEPORT },
	    { pos = Position(628, 336, 7), teleport = Position(591, 374, 6), effect = CONST_ME_TELEPORT },
	    { pos = Position(628, 337, 7), teleport = Position(591, 374, 6), effect = CONST_ME_TELEPORT },
	    { pos = Position(628, 338, 7), teleport = Position(591, 374, 6), effect = CONST_ME_TELEPORT },

	
	},
	bossPosition = Position(589, 362, 6),
	room = {
		from = Position(577, 358, 6),
		to = Position(603, 379, 6),
	},
	exit = Position(402, 143, 6),
	storage = THE_SOURCE_OF_CORRUPTION_STORAGE,
}

local fightToken = 0
local timeoutEvent = nil
local postKillEvent = nil
local activeBossId = nil

local function isInsideRoom(position)
	return position.z == config.room.from.z
		and position.x >= config.room.from.x
		and position.x <= config.room.to.x
		and position.y >= config.room.from.y
		and position.y <= config.room.to.y
end

-- Usa uma area de busca arredondada para cima e confirma cada coordenada
-- individualmente. Isso inclui corretamente todos os SQMs das bordas da sala.
local function getRoomCreatures()
	local centerX = math.floor((config.room.from.x + config.room.to.x) / 2)
	local centerY = math.floor((config.room.from.y + config.room.to.y) / 2)
	local center = Position(centerX, centerY, config.room.from.z)
	local rangeX = math.max(centerX - config.room.from.x, config.room.to.x - centerX)
	local rangeY = math.max(centerY - config.room.from.y, config.room.to.y - centerY)
	local spectators = Game.getSpectators(center, false, false, rangeX, rangeX, rangeY, rangeY) or {}
	local creatures = {}

	for _, creature in pairs(spectators) do
		if creature and isInsideRoom(creature:getPosition()) then
			creatures[#creatures + 1] = creature
		end
	end
	return creatures
end

local function getRoomPlayers()
	local players = {}
	for _, creature in pairs(getRoomCreatures()) do
		if creature:isPlayer() then
			players[#players + 1] = creature
		end
	end
	return players
end

local function removeRoomMonsters()
	for _, creature in pairs(getRoomCreatures()) do
		if creature:isMonster() then
			creature:remove()
		end
	end
	activeBossId = nil
end

local function removeRoomPlayers(message)
	for _, roomPlayer in pairs(getRoomPlayers()) do
		if message then
			roomPlayer:sendTextMessage(MESSAGE_EVENT_ADVANCE, message)
		end
		roomPlayer:teleportTo(config.exit)
		config.exit:sendMagicEffect(CONST_ME_TELEPORT)
	end
end

local function formatRemainingTime(seconds)
	seconds = math.max(0, math.ceil(seconds))
	local hours = math.floor(seconds / 3600)
	local minutes = math.floor((seconds % 3600) / 60)
	local remainingSeconds = seconds % 60
	local parts = {}

	if hours > 0 then
		parts[#parts + 1] = hours .. (hours == 1 and " hora" or " horas")
	end
	if minutes > 0 then
		parts[#parts + 1] = minutes .. (minutes == 1 and " minuto" or " minutos")
	end
	parts[#parts + 1] = remainingSeconds .. (remainingSeconds == 1 and " segundo" or " segundos")
	return table.concat(parts, ", ")
end

local bossDeath = CreatureEvent("TheSourceofCorruptionLeverDeath")

function bossDeath.onDeath(creature)
	if not creature or creature:getId() ~= activeBossId then
		return true
	end

	if timeoutEvent then
		stopEvent(timeoutEvent)
		timeoutEvent = nil
	end

	local token = fightToken
	activeBossId = nil
	for _, roomPlayer in pairs(getRoomPlayers()) do
		roomPlayer:sendTextMessage(MESSAGE_EVENT_ADVANCE, "The Source of Corruption foi derrotado! Você tem 15 segundos para sair da sala.")
	end

	postKillEvent = addEvent(function(expectedToken)
		if fightToken ~= expectedToken then
			return
		end
		removeRoomPlayers("O prazo para sair da sala terminou. Você foi retirado automaticamente.")
		postKillEvent = nil
	end, config.timeAfterKill * 1000, token)
	return true
end

bossDeath:register()

local courtWarlockLever = Action()

function courtWarlockLever.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	if config.playerPositions[1].pos ~= player:getPosition() then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Somente o líder posicionado em frente à alavanca pode acioná-la.")
		return true
	end

	if #getRoomPlayers() > 0 then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Já há jogadores enfrentando " .. config.bossName .. ".")
		return true
	end

	-- Sem jogadores na sala, qualquer monstro restante da tentativa anterior
	-- e removido antes de iniciar uma nova batalha.
	removeRoomMonsters()

	local lever = Lever()
	lever:setPositions(config.playerPositions)
	lever:setCondition(function(creature)
		-- Posicoes vazias sao permitidas, possibilitando equipes de 1 a 5 jogadores.
		if not creature then
			return true
		end
		if not creature:isPlayer() then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Existe uma criatura inválida em uma das posições da equipe.")
			return false
		end

		if creature:getLevel() < config.requiredLevel then
			creature:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Todos os jogadores precisam ter nível " .. config.requiredLevel .. " ou superior.")
			return false
		end

		local cooldown = creature:getStorageValue(config.storage)
		if cooldown > os.time() then
			local remaining = formatRemainingTime(cooldown - os.time())
			creature:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Você poderá enfrentar " .. config.bossName .. " novamente em " .. remaining .. ".")
			if creature:getId() ~= player:getId() then
				player:sendTextMessage(MESSAGE_EVENT_ADVANCE, creature:getName() .. " podera enfrentar " .. config.bossName .. " novamente em " .. remaining .. ".")
			end
			creature:getPosition():sendMagicEffect(CONST_ME_POFF)
			return false
		end
		return true
	end)

	lever:checkPositions()
	if not lever:checkConditions() then
		return true
	end

	local monster = Game.createMonster(config.bossName, config.bossPosition, true, true)
	if not monster then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Não foi possível iniciar o confronto com o chefe. Tente novamente em alguns instantes.")
		return true
	end

	fightToken = fightToken + 1
	local token = fightToken
	activeBossId = monster:getId()
	monster:registerEvent("TheSourceofCorruptionDeath")

	lever:teleportPlayers()
	lever:setStorageAllPlayers(config.storage, os.time() + config.timeToFightAgain * 3600)
	for _, roomPlayer in pairs(getRoomPlayers()) do
		roomPlayer:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Você tem 10 minutos para derrotar " .. config.bossName .. ".")
	end

	timeoutEvent = addEvent(function(expectedToken)
		if fightToken ~= expectedToken then
			return
		end
		activeBossId = nil
		removeRoomPlayers("O prazo de 10 minutos terminou. Você foi retirado da sala.")
		removeRoomMonsters()
		timeoutEvent = nil
	end, config.timeToDefeatBoss * 60 * 1000, token)

	return true
end

courtWarlockLever:aid(50405)
courtWarlockLever:register()
