-- Rotten Blood diaria. Horarios em Brasilia (UTC-3), independentes do fuso da VPS.
-- A janela controla somente a entrada: jogadores ja dentro nao sao expulsos.
RottenBloodDaily = RottenBloodDaily or {}

local PORTAL_POSITION = Position(167, 50, 7)
local ENTRANCE_POSITION = Position(34070, 31975, 14)
local TEMPLE_POSITION = Position(155, 55, 7)
local BRAZIL_OFFSET_SECONDS = 3 * 60 * 60
local ROOM_FROM = Position(33034, 32389, 15)
local ROOM_TO = Position(33053, 32410, 15)
local ROOM_CENTER = Position(33043, 32399, 15)
local STAGES = {
	[1] = { name = "Murcion", position = Position(33842, 31651, 13) },
	[2] = { name = "Vemiath", position = Position(34119, 31877, 14) },
	[3] = { name = "Chagorz", position = Position(33809, 31816, 13) },
	[4] = { name = "Ichgahal", position = Position(34099, 31679, 13) },
	[5] = { name = "Bakragore", position = Position(33010, 32392, 15) },
}
local STAGE_BY_BOSS = { murcion = 1, vemiath = 2, chagorz = 3, ichgahal = 4, bakragore = 5 }
function RottenBloodDaily.today(now)
	return Game.getRottenBloodDate(now)
end

function RottenBloodDaily.nextOpening(now)
	local current = now or os.time()
	local seconds = (current - BRAZIL_OFFSET_SECONDS) % 86400
	local midnight = current - seconds
	if seconds < 10 * 3600 then return midnight + 10 * 3600 end
	if seconds < 19 * 3600 then return midnight + 19 * 3600 end
	return midnight + 86400 + 10 * 3600
end

function RottenBloodDaily.nextMidnight(now)
	local current = now or os.time()
	return (math.floor((current - BRAZIL_OFFSET_SECONDS) / 86400) + 1) * 86400
		+ BRAZIL_OFFSET_SECONDS
end

function RottenBloodDaily.isEntryOpen()
	return Game.isDailyRottenBloodOpen()
end

function RottenBloodDaily.getStage(player)
	return player:getRottenBloodStage()
end

function RottenBloodDaily.canFight(player, bossName)
	if RottenBloodDaily.defeatedToday(player, bossName) or
		player:getStorageValue(PlayerStorageKeys.rottenDailyRewardDate) == RottenBloodDaily.today() then
		return false
	end
	local requiredStage = STAGE_BY_BOSS[tostring(bossName):lower()]
	return not requiredStage or RottenBloodDaily.getStage(player) == requiredStage
end

function RottenBloodDaily.defeatedToday(player, bossName)
	return player:hasDefeatedRottenBloodBoss(bossName)
end

function RottenBloodDaily.stageBlockMessage(viewer, blockedPlayer, bossName)
	if blockedPlayer:getStorageValue(PlayerStorageKeys.rottenDailyRewardDate) == RottenBloodDaily.today() then
		if viewer:getGuid() == blockedPlayer:getGuid() then
			return RottenBloodLocale.text(viewer, "entryCompleted")
		end
		return RottenBloodLocale.text(viewer, "bossMemberCompleted", blockedPlayer:getName())
	end
	if RottenBloodDaily.defeatedToday(blockedPlayer, bossName) then
		if viewer:getGuid() == blockedPlayer:getGuid() then
			return RottenBloodLocale.text(viewer, "bossAlreadyDefeated", bossName)
		end
		return RottenBloodLocale.text(viewer, "bossMemberAlreadyDefeated", blockedPlayer:getName(), bossName)
	end
	local stage = RottenBloodDaily.getStage(blockedPlayer)
	return RottenBloodLocale.text(viewer, "stageLocked", stage, STAGES[stage].name, bossName)
end

function RottenBloodDaily.advance(player, bossName)
	local nextStage = player:advanceRottenBloodStage(bossName)
	if nextStage == 0 then return false end
	local checkpoint = STAGES[nextStage].position
	player:teleportTo(checkpoint, true)
	checkpoint:sendMagicEffect(CONST_ME_TELEPORT)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE,
		RottenBloodLocale.text(player, "stageAdvanced", bossName, nextStage, STAGES[nextStage].name))
	return true
end

function RottenBloodDaily.openManually(minutes)
	if type(minutes) ~= "number" or minutes < 1 or minutes > 240 or minutes % 1 ~= 0 then
		return false
	end
	return Game.setDailyRottenBloodOpening(minutes)
end

function RottenBloodDaily.closeManualOpening()
	Game.setDailyRottenBloodOpening(0)
end

local function isInBakragoreRoom(position)
	return position.z == ROOM_FROM.z and
		position.x >= ROOM_FROM.x and position.x <= ROOM_TO.x and
		position.y >= ROOM_FROM.y and position.y <= ROOM_TO.y
end

local function sendToTemple(guid)
	local player = Player(guid)
	if not player or player:getHealth() <= 0 or not isInBakragoreRoom(player:getPosition()) then
		return
	end
	player:teleportTo(TEMPLE_POSITION, true)
	TEMPLE_POSITION:sendMagicEffect(CONST_ME_TELEPORT)
end

local portalArrival = MoveEvent()
function portalArrival.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if not player then return true end
	if player:getStorageValue(PlayerStorageKeys.rottenDailyRewardDate) == RottenBloodDaily.today() then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, RottenBloodLocale.text(player, "entryCompleted"))
		player:teleportTo(TEMPLE_POSITION, true)
		TEMPLE_POSITION:sendMagicEffect(CONST_ME_POFF)
		return false
	end
	return true
end
portalArrival:type("stepin")
portalArrival:position(ENTRANCE_POSITION)
portalArrival:register()

local portalStepIn = MoveEvent()
function portalStepIn.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if not player or player:getPosition() ~= PORTAL_POSITION then
		return true
	end
	if not Game.ownsDailyRottenBloodPortal() then
		return true
	end
	if not RottenBloodDaily.isEntryOpen() then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, RottenBloodLocale.text(player, "entryClosed"))
		player:teleportTo(fromPosition, true)
		return false
	end
	if player:getStorageValue(PlayerStorageKeys.rottenDailyRewardDate) == RottenBloodDaily.today() then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, RottenBloodLocale.text(player, "entryCompleted"))
		player:teleportTo(fromPosition, true)
		return false
	end
	player:teleportTo(ENTRANCE_POSITION, true)
	ENTRANCE_POSITION:sendMagicEffect(CONST_ME_TELEPORT)
	return true
end
portalStepIn:type("stepin")
portalStepIn:position(PORTAL_POSITION)
portalStepIn:register()

local stageEntrance = MoveEvent()
function stageEntrance.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if not player then return true end
	if player:getStorageValue(PlayerStorageKeys.rottenDailyRewardDate) == RottenBloodDaily.today() then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, RottenBloodLocale.text(player, "entryCompleted"))
		player:teleportTo(TEMPLE_POSITION, true)
		return false
	end
	local stage = RottenBloodDaily.getStage(player)
	local checkpoint = STAGES[stage].position
	player:teleportTo(checkpoint, true)
	checkpoint:sendMagicEffect(CONST_ME_TELEPORT)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE,
		RottenBloodLocale.text(player, "stageResume", stage, STAGES[stage].name))
	return true
end
stageEntrance:type("stepin")
stageEntrance:position(Position(34070, 32017, 14))
stageEntrance:register()

local reward = CreatureEvent("RottenBloodDailyBakragoreReward")
function reward.onDeath(creature)
	if not creature or creature:getName():lower() ~= "bakragore" then return true end
	local today = RottenBloodDaily.today()
	local spectators = Game.getSpectators(ROOM_CENTER, false, true, 10, 10, 11, 11)
	local winners = {}
	for _, player in ipairs(spectators) do
		if player:isPlayer() and not player:isServerControlled() and player:getHealth() > 0 and
			isInBakragoreRoom(player:getPosition()) then
			winners[#winners + 1] = player
			local lastRewardDate = player:getStorageValue(PlayerStorageKeys.rottenDailyRewardDate)
			if lastRewardDate ~= today then
				local completions = math.max(0, player:getStorageValue(PlayerStorageKeys.rottenDailyCompletions)) + 1
				player:setStorageValue(PlayerStorageKeys.rottenDailyCompletions, completions)
				player:setStorageValue(PlayerStorageKeys.rottenDailyRewardDate, today)
				player:sendTextMessage(MESSAGE_EVENT_ADVANCE,
					RottenBloodLocale.text(player, "dailyWon", completions * 0.1))
			else
				player:sendTextMessage(MESSAGE_EVENT_ADVANCE, RottenBloodLocale.text(player, "dailyAlready"))
			end
			addEvent(sendToTemple, 500, player:getGuid())
		end
	end
	if BossDifficulty and creature:hasBossDifficulty() and #winners > 0 then
		BossDifficulty.recordVictory(winners, creature:getBossDifficultyRaceId(), creature:getBossDifficulty())
	end
	return true
end
reward:register()

local startup = GlobalEvent("RottenBloodDailyStartup")
function startup.onStartup()
	Game.startDailyRottenBloodPortal()
	return true
end
startup:register()
