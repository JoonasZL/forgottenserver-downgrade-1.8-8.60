local TIME_AFTER_KILL = 15 -- Em segundos

local config = {
	[1] = {
		teleportPosition = { x = 317, y = 170, z = 6 },
		bossName = "Jaul",
		timeToFightAgain = 5, -- In hour
		timeToDefeat = 10, -- In minutes
		destination = Position(56, 211, 7),
		bossPosition = Position(56, 220, 7),
		specPos = {
			from = Position(43, 207, 7),
			to = Position(65, 225, 7),
		},
		exitPosition = Position(59, 210, 7),
		exitDestination = Position(318, 170, 6),
	},
	[2] = {
		teleportPosition = { x = 317, y = 175, z = 6 },
		bossName = "Obujos",
		timeToFightAgain = 5, -- In hour
		timeToDefeat = 10, -- In minutes
		destination = Position(111, 211, 7),
		bossPosition = Position(112, 221, 7),
		specPos = {
			from = Position(101, 207, 7),
			to = Position(122, 225, 7),
		},
		exitPosition = Position(115, 211, 7),
		exitDestination = Position(318, 175, 6),
	},
	[3] = {
		
		teleportPosition = { x = 317, y = 170, z = 5 },
		bossName = "Michael the Stalwart",
		timeToFightAgain = 2, -- In hour
		timeToDefeat = 10, -- In minutes
		destination = Position(417, 279, 6),
		bossPosition = Position(416, 266, 6),
		specPos = {
			from = Position(407, 260, 6),
			to = Position(426, 280, 6),
		},
		exitPosition = Position(417, 281, 6),
		exitDestination = Position(318, 170, 5),
	},
	
	[4] = {
	
		teleportPosition = { x = 317, y = 175, z = 5 },
		bossName = "Adlerauge",
		timeToFightAgain = 2, -- In hour
		timeToDefeat = 10, -- In minutes
		destination = Position(457, 279, 6),
		bossPosition = Position(457, 266, 6),
		specPos = {
			from = Position(447, 259, 6),
			to = Position(466, 279, 6),
		},
		exitPosition = Position(457, 281, 6),
		exitDestination = Position(318, 175, 5),
	},
	[5] = {
	
		teleportPosition = { x = 331, y = 164, z = 6 },
		bossName = "Ahau",
		timeToFightAgain = 2, -- In hour
		timeToDefeat = 10, -- In minutes
		destination = Position(424, 319, 6),
		bossPosition = Position(424, 305, 6),
		specPos = {
			from = Position(413, 301, 6),
			to = Position(433, 320, 6),
		},
		exitPosition = Position(424, 321, 6),
		exitDestination = Position(329, 164, 6),
	},
	
	
	
	[6] = {
		teleportPosition = { x = 317, y = 180, z = 6 },
		bossName = "Tanjis",
		timeToFightAgain = 5, -- In hour
		timeToDefeat = 10, -- In minutes
		destination = Position(168, 213, 7),
		bossPosition = Position(168, 223, 7),
		specPos = {
			from = Position(155, 209, 7),
			to = Position(177, 227, 7),
		},
		exitPosition = Position(171, 213, 7),
		exitDestination = Position(318, 180, 6),
	},
	
	[7] = {
		teleportPosition = { x = 331, y = 180, z = 6 },
		bossName = "Preceptor Lazare",
		timeToFightAgain = 3, -- In hour
		timeToDefeat = 10, -- In minutes
		destination = Position(33374, 31341, 3),
		bossPosition = Position(33375, 31337, 3),
		specPos = {
			from = Position(33371, 31335, 3),
			to = Position(33378, 31341, 3),
		},
		exitPosition = Position(33373, 31341, 3),
		exitDestination = Position(330, 180, 6),
	},
	
	[8] = {
		teleportPosition = { x = 331, y = 169, z = 6 },
		bossName = "Brokul",
		timeToFightAgain = 5, -- In hour
		timeToDefeat = 10, -- In minutes
		destination = Position(222, 213, 7),
		bossPosition = Position(223, 223, 7),
		specPos = {
			from = Position(210, 209, 7),
			to = Position(233, 228, 7),
		},
		exitPosition = Position(226, 213, 7),
		exitDestination = Position(329, 169, 6),
	},
	
	
	[9] = {
		teleportPosition = { x = 320, y = 161, z = 6 },
		bossName = "Sugar Daddy",
		timeToFightAgain = 3, -- In hour
		timeToDefeat = 10, -- In minutes
		destination = Position(224, 324, 6),
		bossPosition = Position(224, 305, 6),
		specPos = {
			from = Position(213, 301, 6),
			to = Position(233, 321, 6),
		},
		exitPosition = Position(224, 327, 6),
		exitDestination = Position(320, 162, 6),
	},
	
	[10] = {
		teleportPosition = { x = 317, y = 165, z = 5 },
		bossName = "Essence of Malice",
		timeToFightAgain = 3, -- In hour
		timeToDefeat = 10, -- In minutes
		destination = Position(459, 193, 6),
		bossPosition = Position(463, 186, 6),
		specPos = {
			from = Position(454, 181, 6),
			to = Position(470, 197, 6),
		},
		exitPosition = Position(457, 193, 6),
		exitDestination = Position(318, 165, 5),
	},
	
	[11] = {
		teleportPosition = { x = 327, y = 161, z = 6 },
		bossName = "Sugar Mommy",
		timeToFightAgain = 3, -- In hour
		timeToDefeat = 10, -- In minutes
		destination = Position(294, 326, 6),
		bossPosition = Position(294, 308, 6),
		specPos = {
			from = Position(281, 300, 6),
			to = Position(303, 332, 6),
		},
		exitPosition = Position(294, 329, 6),
		exitDestination = Position(327, 162, 6),
	},
	
[12] = {
		teleportPosition = { x = 255, y = 172, z = 6 },
		bossName = "Ghulosh",
		timeToFightAgain = 3, -- In hour
		timeToDefeat = 10, -- In minutes
		destination = Position(516, 278, 6),
		bossPosition = Position(516, 285, 6),
		specPos = {
			from = Position(506, 272, 6),
			to = Position(523, 288, 6),
		},
		exitPosition = Position(516, 276, 6),
		exitDestination = Position(255, 173, 6),
	},	

[13] = {
		teleportPosition = { x = 260, y = 172, z = 6 },
		bossName = "Gorzindel",
		timeToFightAgain = 3, -- In hour
		timeToDefeat = 10, -- In minutes
		destination = Position(517, 300, 6),
		bossPosition = Position(517, 307, 6),
		specPos = {
			from = Position(508, 294, 6),
			to = Position(523, 309, 6),
		},
		exitPosition = Position(516, 298, 6),
		exitDestination = Position(260, 174, 6),
	},	

[14] = {
		teleportPosition = { x = 265, y = 172, z = 6 },
		bossName = "Lokathmor",
		timeToFightAgain = 3, -- In hour
		timeToDefeat = 10, -- In minutes
		destination = Position(518, 322, 6),
		bossPosition = Position(518, 329, 6),
		specPos = {
			from = Position(509, 316, 6),
			to = Position(525, 331, 6),
		},
		exitPosition = Position(518, 320, 6),
		exitDestination = Position(265, 174, 6),
	},	
}

local function getExitDestination(value)
	if value.exitDestination then
		return value.exitDestination
	end

	return Position(value.teleportPosition.x + 1, value.teleportPosition.y, value.teleportPosition.z)
end

local function isSamePosition(position, otherPosition)
	if not position or not otherPosition then
		return false
	end

	return position.x == otherPosition.x and position.y == otherPosition.y and position.z == otherPosition.z
end

local function isInsideRoom(position, room)
	return position.z == room.from.z
		and position.x >= room.from.x
		and position.x <= room.to.x
		and position.y >= room.from.y
		and position.y <= room.to.y
end

-- Busca uma area ligeiramente maior e confirma cada coordenada. Dessa forma,
-- todos os SQMs entre from e to, inclusive as bordas, sao reconhecidos.
local function getRoomCreatures(room)
	local centerX = math.floor((room.from.x + room.to.x) / 2)
	local centerY = math.floor((room.from.y + room.to.y) / 2)
	local center = Position(centerX, centerY, room.from.z)
	local rangeX = math.max(centerX - room.from.x, room.to.x - centerX)
	local rangeY = math.max(centerY - room.from.y, room.to.y - centerY)
	local spectators = Game.getSpectators(center, false, false, rangeX, rangeX, rangeY, rangeY) or {}
	local creatures = {}

	for _, roomCreature in pairs(spectators) do
		if roomCreature and isInsideRoom(roomCreature:getPosition(), room) then
			creatures[#creatures + 1] = roomCreature
		end
	end
	return creatures
end

local function getRoomPlayers(room)
	local players = {}
	for _, roomCreature in pairs(getRoomCreatures(room)) do
		if roomCreature:isPlayer() then
			players[#players + 1] = roomCreature
		end
	end
	return players
end

local function removeRoomMonsters(room)
	for _, roomCreature in pairs(getRoomCreatures(room)) do
		if roomCreature:isMonster() then
			roomCreature:remove()
		end
	end
end

local function removeRoomPlayers(room, destination, message)
	for _, roomPlayer in pairs(getRoomPlayers(room)) do
		if message then
			roomPlayer:sendTextMessage(MESSAGE_EVENT_ADVANCE, message)
		end
		roomPlayer:teleportTo(destination)
		destination:sendMagicEffect(CONST_ME_TELEPORT)
	end
end

local function sendRoomMessage(room, message)
	for _, roomPlayer in pairs(getRoomPlayers(room)) do
		roomPlayer:sendTextMessage(MESSAGE_EVENT_ADVANCE, message)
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

local bossesByName = {}
for _, value in pairs(config) do
	bossesByName[value.bossName:lower()] = value
end

local bossDeath = CreatureEvent("CustomBossRoomDeath")

function bossDeath.onDeath(creature)
	if not creature then
		return true
	end

	local bossName = creature:getName()
	local value = bossName and bossesByName[bossName:lower()]
	if not value or creature:getId() ~= value.activeBossId then
		return true
	end

	if value.timeoutEvent then
		stopEvent(value.timeoutEvent)
		value.timeoutEvent = nil
	end

	value.activeBossId = nil
	local token = value.fightToken
	sendRoomMessage(value.specPos, "O " .. value.bossName .. " foi derrotado! Você tem " .. TIME_AFTER_KILL .. " segundos para sair da sala.")

	value.postKillEvent = addEvent(function()
		if value.fightToken ~= token then
			return
		end
		removeRoomPlayers(value.specPos, getExitDestination(value), "O prazo para sair da sala terminou. Você foi retirado automaticamente.")
		removeRoomMonsters(value.specPos)
		value.postKillEvent = nil
	end, TIME_AFTER_KILL * 1000)
	return true
end

bossDeath:register()

local teleportBoss = MoveEvent()
function teleportBoss.onStepIn(creature, item, position, fromPosition)
	if not creature or not creature:isPlayer() then
		return false
	end
	for index, value in pairs(config) do
		if value.enabled == false then
			goto continue
		end

		if isSamePosition(position, value.exitPosition) then
			local exitDestination = getExitDestination(value)
			creature:teleportTo(exitDestination, true)
			creature:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
			return true
		end

		if isSamePosition(position, value.teleportPosition) then
			if not value.specPos then
				creature:teleportTo(getExitDestination(value))
				creature:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
				return true
			end
			if #getRoomPlayers(value.specPos) > 0 then
				creature:teleportTo(fromPosition, true)
				creature:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
				creature:say("Já há jogadores enfrentando " .. value.bossName .. ".", TALKTYPE_MONSTER_SAY)
				return true
			end
			if not creature:canFightBoss(value.bossName) then
				local cooldown = tonumber(creature:getBossCooldown(value.bossName)) or 0
				local remaining = formatRemainingTime(cooldown - os.time())
				creature:teleportTo(fromPosition, true)
				creature:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
				creature:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Você poderá enfrentar " .. value.bossName .. " novamente em " .. remaining .. ".")
				return true
			end
			-- A sala esta sem jogadores: remove qualquer monstro restante da
			-- tentativa anterior antes de criar o novo boss.
			removeRoomMonsters(value.specPos)
			local monster = Game.createMonster(value.bossName, value.bossPosition, true, true)
			if not monster then
				creature:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Não foi possível iniciar o confronto com o chefe. Tente novamente em alguns instantes.")
				return true
			end

			value.fightToken = (value.fightToken or 0) + 1
			local token = value.fightToken
			value.activeBossId = monster:getId()
			monster:registerEvent("CustomBossRoomDeath")

			creature:teleportTo(value.destination)
			creature:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
			creature:setBossCooldown(value.bossName, os.time() + value.timeToFightAgain * 3600)
			if creature.sendBosstiaryCooldownTimer then
				creature:sendBosstiaryCooldownTimer()
			end

			value.timeoutEvent = addEvent(function()
				-- Impede que o temporizador de uma tentativa antiga remova os
				-- jogadores de uma nova batalha na mesma sala.
				if value.fightToken ~= token then
					return
				end
				value.activeBossId = nil
				removeRoomPlayers(value.specPos, getExitDestination(value), "O prazo para derrotar o chefe terminou. Você foi retirado da sala.")
				removeRoomMonsters(value.specPos)
				value.timeoutEvent = nil
			end, value.timeToDefeat * 60 * 1000)
		end

		::continue::
	end
end

for index, value in pairs(config) do
	if value.enabled == false then
		goto continue
	end

	teleportBoss:position(value.teleportPosition)
	if value.exitPosition then
		teleportBoss:position(value.exitPosition)
	end

	::continue::
end

teleportBoss:type("stepin")
teleportBoss:register()
