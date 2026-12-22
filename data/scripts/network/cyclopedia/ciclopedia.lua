-- Custom Cyclopedia PacketHandler
-- Astra uses 0x39, 0x3A, 0x3B, 0x3E and 0x3F. CIP negotiates CYC1 and uses framed 0x59.

local function isBestiaryEnabled()
	return configManager and configManager.getBoolean and configKeys
		and configManager.getBoolean(configKeys.BESTIARY_SYSTEM_ENABLED)
end

if not isBestiaryEnabled() or not CustomBestiary then
	return
end

local OPCODE_CYCLOPEDIA_INFO = 0x39
local OPCODE_CYCLOPEDIA_CATEGORY = 0x3A
local OPCODE_CYCLOPEDIA_MONSTER = 0x3B
local OPCODE_CYCLOPEDIA_CHARM = 0x3E
local OPCODE_CYCLOPEDIA_TRACKER = 0x3F
local OPCODE_CYCLOPEDIA_SEND = 0x39
local CIP_CYCLOPEDIA_OPCODE = 0x59
local CIP_CYCLOPEDIA_MARKER = 0x31435943 -- CYC1
local CIP_PAYLOAD_LIMIT = 8192

local RESP_MESSAGE = 0x00
local RESP_BESTIARY_DATA = 0x01
local RESP_BESTIARY_OVERVIEW = 0x02
local RESP_BESTIARY_MONSTER = 0x03
local RESP_TRACKER = 0x05
local RESP_BESTIARY_PROGRESS = 0x06
local RESP_ANIMUS_MASTERY_LEGACY = 27
local RESP_ANIMUS_MASTERY = 28
local RESP_SOULSEALS = 29

local MAX_TRACKER_SLOTS = 5
local BESTIARY_SEARCH_PREFIX = "__search__:"
local MAX_CYCLOPEDIA_CLASS_LENGTH = 80

local killCache = {}
local charmCache = {}
local trackerCache = {}
local earnedPointsCache = {}
local charmByRaceCache = {}
local finishedCache = {}
local charmPointsCache = {}
local minorResourcesCache = {}
local rebuildEarnedPoints

local cipSessions = {}
local animusSessions = {}
local soulsealClients = {}

local function isCipClient(player)
	local client = player and player:getClient()
	return client ~= nil and client.os == CLIENTOS_CUSTOM_DLL and client.version == 860
end

local function supportsCustomNetwork(player)
	return player and ((player.isUsingOtClient and player:isUsingOtClient()) or
		(isCipClient(player) and cipSessions[player:getId()] == true))
end

local function latin1(text)
	local encoded = {}
	for _, codepoint in utf8.codes(text, true) do
		if codepoint > 255 then
			return ""
		end
		encoded[#encoded + 1] = string.char(codepoint)
	end
	return table.concat(encoded)
end

local CipResponse = {}
CipResponse.__index = CipResponse

function CipResponse:addByte(value) self.parts[#self.parts + 1] = string.pack("<I1", value) end
function CipResponse:addU16(value) self.parts[#self.parts + 1] = string.pack("<I2", value) end
function CipResponse:addU32(value) self.parts[#self.parts + 1] = string.pack("<I4", value) end
function CipResponse:addU64(value) self.parts[#self.parts + 1] = string.pack("<I8", value) end
function CipResponse:addString(text)
	local encoded = latin1(text)
	if #encoded > 2048 then encoded = "" end
	self.parts[#self.parts + 1] = string.pack("<s2", encoded)
end

function CipResponse:sendToPlayer(player)
	local payload = table.concat(self.parts)
	if #payload > CIP_PAYLOAD_LIMIT then
		payload = string.char(RESP_MESSAGE) .. string.pack("<s2", "This Cyclopedia response is too large. Narrow your search.")
	end
	local out = NetworkMessage(player)
	out:addByte(CIP_CYCLOPEDIA_OPCODE)
	out:addU16(#payload)
	if out.addBytes then
		if not out:addBytes(payload) then return false end
	else
		for i = 1, #payload do out:addByte(payload:byte(i)) end
	end
	return out:sendToPlayer(player)
end

local function newCipResponse(_, response)
	return setmetatable({ parts = {string.char(response)} }, CipResponse)
end

local function newResponse(player, response)
	if cipSessions[player:getId()] and isCipClient(player) then
		return newCipResponse(player, response)
	end
	local out = NetworkMessage(player)
	out:addByte(OPCODE_CYCLOPEDIA_SEND)
	out:addByte(response)
	return out
end

CipCyclopedia = {
	active = function(player) return isCipClient(player) and cipSessions[player:getId()] == true end,
	response = newResponse,
	payloadLimit = CIP_PAYLOAD_LIMIT,
	soulsealsClient = function(player) return isCipClient(player) and soulsealClients[player:getId()] == true end,
}
local catalog = dofile("data/lib/core/cip_cyclopedia_catalog.lua")

function CustomBestiary.sendAnimusMastery(player)
	if not SoulPit or not CipCyclopedia.active(player) or not animusSessions[player:getId()] then return false end
	local unlocked = {}
	for raceId in pairs(CustomBestiary.monstersByRaceId) do
		if raceId <= 0xFFFF and SoulPit.hasMastery(player, raceId) then
			unlocked[#unlocked + 1] = raceId
		end
	end
	if 15 + 2 * #unlocked > CIP_PAYLOAD_LIMIT then return false end
	table.sort(unlocked)
	local initial, increment, _, maximum = SoulPit.getMasterySettings()
	local response = soulsealClients[player:getId()] and RESP_ANIMUS_MASTERY or RESP_ANIMUS_MASTERY_LEGACY
	local out = newResponse(player, response)
	out:addU16(SoulPit.getMasteryRate(player))
	out:addU16(math.min(SoulPit.getMasteryCount(player), 65535))
	out:addU16(initial)
	out:addU16(increment)
	out:addU16(1)
	out:addU16(maximum)
	out:addU16(#unlocked)
	for _, raceId in ipairs(unlocked) do out:addU16(raceId) end
	return out:sendToPlayer(player)
end


-- Send a bounded catalog only when the player interacts with the obelisk.
function CipCyclopedia.sendSoulseals(player, entries, serial)
	local total = #entries
	local perPart = 80
	if total == 0 or total > 2048 then return false end
	for first = 1, total, perPart do
		local last = math.min(first + perPart - 1, total)
		local out = newCipResponse(player, RESP_SOULSEALS)
		out:addU32(serial)
		out:addU32(math.min(player:getSoulsealsPoints(), 0xFFFFFFFF))
		out:addU16(total)
		out:addU16(first - 1)
		out:addByte(last - first + 1)
		for i = first, last do
			local entry = entries[i]
			local look = entry.outfit or {}
			local name = entry.name
			if #name > 69 then name = name:sub(1, 69) end
			out:addU16(entry.raceId)
			out:addU16(entry.cost)
			out:addByte(entry.stars)
			out:addByte(entry.mastered and 1 or 0)
			out:addString(name)
			out:addU16(look.type or look.lookType or 0)
			out:addByte(look.head or look.lookHead or 0)
			out:addByte(look.body or look.lookBody or 0)
			out:addByte(look.legs or look.lookLegs or 0)
			out:addByte(look.feet or look.lookFeet or 0)
			out:addByte(look.addons or look.lookAddons or 0)
		end
		out:sendToPlayer(player)
	end
	return true
end

local function logError(message)
	if logger and logger.error then
		logger.error(message)
	else
		print(message)
	end
end

local function clamp(value, minValue, maxValue)
	value = tonumber(value) or minValue
	if value < minValue then
		return minValue
	end
	if value > maxValue then
		return maxValue
	end
	return value
end

local function trimText(text)
	return tostring(text or ""):gsub("^%s*(.-)%s*$", "%1")
end

-- Compatibility fallback: the authoritative table definitions are now in
-- schema.sql and migration 64. This function is kept for installations that
-- have not yet run the migration. All statements use CREATE TABLE IF NOT
-- EXISTS and are harmless when the tables already exist.
local function ensureTables()
	if not isBestiaryEnabled() then
		return false
	end

	if not db.query([[
		CREATE TABLE IF NOT EXISTS `player_bestiary_kills` (
			`player_id` INT NOT NULL,
			`raceid` SMALLINT UNSIGNED NOT NULL,
			`kills` INT UNSIGNED NOT NULL DEFAULT 0,
			PRIMARY KEY (`player_id`, `raceid`),
			CONSTRAINT `fk_player_bestiary_kills_player`
				FOREIGN KEY (`player_id`) REFERENCES `players` (`id`) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8mb4
	]]) then
		return false
	end

	if not db.query([[
		CREATE TABLE IF NOT EXISTS `player_bestiary_charms` (
			`player_id` INT NOT NULL,
			`charm_id` TINYINT UNSIGNED NOT NULL,
			`unlocked` TINYINT UNSIGNED NOT NULL DEFAULT 0,
			`raceid` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
			PRIMARY KEY (`player_id`, `charm_id`),
			KEY `idx_player_bestiary_charms_race` (`player_id`, `raceid`),
			CONSTRAINT `fk_player_bestiary_charms_player`
				FOREIGN KEY (`player_id`) REFERENCES `players` (`id`) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8mb4
	]]) then
		return false
	end

	if not db.query([[
		CREATE TABLE IF NOT EXISTS `player_bestiary_resources` (
			`player_id` INT NOT NULL,
			`minor_charm_echoes` INT UNSIGNED NOT NULL DEFAULT 0,
			`max_minor_charm_echoes` INT UNSIGNED NOT NULL DEFAULT 0,
			PRIMARY KEY (`player_id`),
			CONSTRAINT `fk_player_bestiary_resources_player`
				FOREIGN KEY (`player_id`) REFERENCES `players` (`id`) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8mb4
	]]) then
		return false
	end

	if not db.query([[
		CREATE TABLE IF NOT EXISTS `player_bestiary_tracker` (
			`player_id` INT NOT NULL,
			`raceid` SMALLINT UNSIGNED NOT NULL,
			`slot` TINYINT UNSIGNED NOT NULL DEFAULT 0,
			PRIMARY KEY (`player_id`, `raceid`),
			KEY `idx_player_bestiary_tracker_slot` (`player_id`, `slot`),
			CONSTRAINT `fk_player_bestiary_tracker_player`
				FOREIGN KEY (`player_id`) REFERENCES `players` (`id`) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8mb4
	]]) then
		return false
	end
	return true
end

local schemaReady = ensureTables()
if not schemaReady then
	logError("[CustomBestiary] Database schema is not ready; Cyclopedia handlers are disabled.")
	return
end

local function getPlayerGuid(player)
	return player:getGuid()
end

local function getPlayerCharmPoints(playerGuid)
	if not isBestiaryEnabled() then
		return 0
	end

	if Game.getBestiaryCharmPoints then
		return Game.getBestiaryCharmPoints(playerGuid)
	end

	if charmPointsCache[playerGuid] ~= nil then
		return charmPointsCache[playerGuid]
	end

	local resultId = db.storeQuery("SELECT `charmpoints` FROM `players` WHERE `id` = " .. playerGuid)
	if resultId == false then
		charmPointsCache[playerGuid] = 0
		return 0
	end

	local points = math.max(0, result.getDataInt(resultId, "charmpoints"))
	result.free(resultId)
	charmPointsCache[playerGuid] = points
	return points
end

local function setPlayerCharmPoints(playerGuid, points)
	if not isBestiaryEnabled() then
		return 0
	end

	points = math.max(0, tonumber(points) or 0)
	charmPointsCache[playerGuid] = points
	if Game.setBestiaryCharmPoints then
		Game.setBestiaryCharmPoints(playerGuid, points)
	else
		db.query("UPDATE `players` SET `charmpoints` = " .. points .. " WHERE `id` = " .. playerGuid)
	end
	return points
end

local function getPlayerMinorCharmEchoes(playerGuid)
	if not isBestiaryEnabled() then
		return 0, 0
	end

	local cached = minorResourcesCache[playerGuid]
	if cached then
		return cached.echoes, cached.maxEchoes
	end

	local resultId = db.storeQuery("SELECT `minor_charm_echoes`, `max_minor_charm_echoes` FROM `player_bestiary_resources` WHERE `player_id` = " .. playerGuid)
	if resultId == false then
		minorResourcesCache[playerGuid] = {echoes = 0, maxEchoes = 0}
		return 0, 0
	end

	local echoes = math.max(0, result.getDataInt(resultId, "minor_charm_echoes"))
	local maxEchoes = math.max(0, result.getDataInt(resultId, "max_minor_charm_echoes"))
	result.free(resultId)
	minorResourcesCache[playerGuid] = {echoes = echoes, maxEchoes = maxEchoes}
	return echoes, maxEchoes
end

local function setPlayerMinorCharmEchoes(playerGuid, echoes, maxEchoes)
	if not isBestiaryEnabled() then
		return 0, 0
	end

	echoes = math.max(0, tonumber(echoes) or 0)
	maxEchoes = math.max(echoes, tonumber(maxEchoes) or 0)
	minorResourcesCache[playerGuid] = {echoes = echoes, maxEchoes = maxEchoes}
	db.query("INSERT INTO `player_bestiary_resources` (`player_id`, `minor_charm_echoes`, `max_minor_charm_echoes`) VALUES (" ..
		playerGuid .. ", " .. echoes .. ", " .. maxEchoes .. ") ON DUPLICATE KEY UPDATE `minor_charm_echoes` = " ..
		echoes .. ", `max_minor_charm_echoes` = " .. maxEchoes)
	return echoes, maxEchoes
end

local function invalidatePlayer(playerGuid)
	killCache[playerGuid] = nil
	charmCache[playerGuid] = nil
	trackerCache[playerGuid] = nil
	earnedPointsCache[playerGuid] = nil
	charmByRaceCache[playerGuid] = nil
	finishedCache[playerGuid] = nil
	charmPointsCache[playerGuid] = nil
	minorResourcesCache[playerGuid] = nil
end

if CustomBestiary then
	CustomBestiary.invalidatePlayer = invalidatePlayer
end

local function loadKillMap(playerGuid)
	if not isBestiaryEnabled() then
		return {}
	end

	if Game.getBestiaryKills then
		return Game.getBestiaryKills(playerGuid)
	end

	local cached = killCache[playerGuid]
	if cached then
		return cached
	end

	local kills = {}
	local resultId = db.storeQuery("SELECT `raceid`, `kills` FROM `player_bestiary_kills` WHERE `player_id` = " .. playerGuid)
	if resultId == false then
		-- No rows and query failures share this result. Leave both uncached so
		-- a transient database error cannot pin kill progress at zero.
		return kills
	end
	repeat
		kills[result.getDataInt(resultId, "raceid")] = result.getDataInt(resultId, "kills")
	until not result.next(resultId)
	result.free(resultId)

	killCache[playerGuid] = kills
	rebuildEarnedPoints(playerGuid, kills)
	return kills
end

local function loadCharmMap(playerGuid)
	if not isBestiaryEnabled() then
		return {}
	end

	local cached = charmCache[playerGuid]
	if cached then
		return cached
	end

	local charms = {}
	local resultId = db.storeQuery("SELECT `charm_id`, `unlocked`, `raceid` FROM `player_bestiary_charms` WHERE `player_id` = " .. playerGuid)
	if resultId ~= false then
		repeat
			local charmId = result.getDataInt(resultId, "charm_id")
			local tier = clamp(result.getDataInt(resultId, "unlocked"), 0, 3)
			charms[charmId] = {
				tier = tier,
				unlocked = tier > 0,
				raceId = result.getDataInt(resultId, "raceid")
			}
		until not result.next(resultId)
		result.free(resultId)
	end

	charmCache[playerGuid] = charms
	charmByRaceCache[playerGuid] = {}
	for charmId, state in pairs(charms) do
		if state.unlocked and state.raceId > 0 then
			local charm = CustomBestiary.charmById[charmId]
			if charm then
				charmByRaceCache[playerGuid][state.raceId] = charmByRaceCache[playerGuid][state.raceId] or {}
				charmByRaceCache[playerGuid][state.raceId][charm.category or "major"] = charmId
			end
		end
	end
	return charms
end

local function loadTrackerList(playerGuid)
	if not isBestiaryEnabled() then
		return {}
	end

	local cached = trackerCache[playerGuid]
	if cached then
		return cached
	end

	local tracker = {}
	local resultId = db.storeQuery("SELECT `raceid` FROM `player_bestiary_tracker` WHERE `player_id` = " .. playerGuid .. " ORDER BY `slot` ASC, `raceid` ASC")
	if resultId ~= false then
		repeat
			tracker[#tracker + 1] = result.getDataInt(resultId, "raceid")
		until not result.next(resultId)
		result.free(resultId)
	end

	trackerCache[playerGuid] = tracker
	return tracker
end

local function getEarnedCharmPoints(kills)
	local earned = 0
	for raceId, entry in pairs(CustomBestiary.monstersByRaceId) do
		if (kills[raceId] or 0) >= entry.toKill then
			earned = earned + entry.charmPoints
		end
	end
	return earned
end

rebuildEarnedPoints = function(playerGuid, kills)
	earnedPointsCache[playerGuid] = getEarnedCharmPoints(kills)

	local finished = {}
	for raceId, entry in pairs(CustomBestiary.monstersByRaceId) do
		if (kills[raceId] or 0) >= entry.secondUnlock then
			finished[#finished + 1] = raceId
		end
	end
	table.sort(finished)
	finishedCache[playerGuid] = finished
end

local function updateKillCache(playerGuid, raceId, amount, oldKills, newKills)
	if not isBestiaryEnabled() then
		return false
	end

	playerGuid = tonumber(playerGuid) or 0
	raceId = tonumber(raceId) or 0
	amount = tonumber(amount) or 0
	if playerGuid <= 0 or raceId <= 0 or amount == 0 then
		return false
	end
	-- The C++ Player map is authoritative and was already incremented by
	-- Game.addBestiaryKill. Only maintain already-built derived caches here.
	if Game.getBestiaryKills then
		oldKills = math.max(0, tonumber(oldKills) or 0)
		newKills = math.max(oldKills, tonumber(newKills) or (oldKills + amount))
		local entry = CustomBestiary.monstersByRaceId[raceId]
		if entry and earnedPointsCache[playerGuid] and oldKills < entry.toKill and newKills >= entry.toKill then
			earnedPointsCache[playerGuid] = earnedPointsCache[playerGuid] + entry.charmPoints
		end
		if entry and finishedCache[playerGuid] and oldKills < entry.secondUnlock and newKills >= entry.secondUnlock then
			finishedCache[playerGuid][#finishedCache[playerGuid] + 1] = raceId
			table.sort(finishedCache[playerGuid])
		end
		return true
	end

	local kills = killCache[playerGuid]
	if not kills then
		earnedPointsCache[playerGuid] = nil
		finishedCache[playerGuid] = nil
		return false
	end

	kills[raceId] = math.max(0, (kills[raceId] or 0) + amount)
	rebuildEarnedPoints(playerGuid, kills)
	return true
end

local function getKillCount(playerGuid, raceId)
	if not isBestiaryEnabled() then
		return 0
	end

	playerGuid = tonumber(playerGuid) or 0
	raceId = tonumber(raceId) or 0
	if playerGuid <= 0 or raceId <= 0 then
		return 0
	end
	if Game.getBestiaryKillCount then
		return Game.getBestiaryKillCount(playerGuid, raceId)
	end

	local kills = loadKillMap(playerGuid)
	return kills[raceId] or 0
end

local function preloadPlayer(playerGuid)
	if not isBestiaryEnabled() then
		return false
	end

	playerGuid = tonumber(playerGuid) or 0
	if playerGuid <= 0 then
		return false
	end

	if not Game.getBestiaryKills then
		loadKillMap(playerGuid)
	end
	loadCharmMap(playerGuid)
	loadTrackerList(playerGuid)
	getPlayerCharmPoints(playerGuid)
	getPlayerMinorCharmEchoes(playerGuid)
	return true
end

if CustomBestiary then
	CustomBestiary.updateKillCache = updateKillCache
	CustomBestiary.getKillCount = getKillCount
	CustomBestiary.preloadPlayer = preloadPlayer
	CustomBestiary.updateCharmPointCache = function(playerGuid, amount)
		if not isBestiaryEnabled() then
			return false
		end

		playerGuid = tonumber(playerGuid) or 0
		amount = tonumber(amount) or 0
		if playerGuid <= 0 or amount == 0 then
			return false
		end
		charmPointsCache[playerGuid] = math.max(0, getPlayerCharmPoints(playerGuid) + amount)
		return true
	end
end

local function getSpentCharmPoints(charms)
	local spent = 0
	for charmId, state in pairs(charms) do
		local charm = CustomBestiary.charmById[charmId]
		local tier = clamp(state.tier or (state.unlocked and 1 or 0), 0, 3)
		if charm and charm.category == "major" and tier > 0 then
			for index = 1, tier do
				spent = spent + ((charm.prices and charm.prices[index]) or charm.price or 0)
			end
		end
	end
	return spent
end

local function getNextCharmPrice(charm, tier)
	tier = clamp(tier, 0, 3)
	if tier >= 3 then
		return 0
	end
	return (charm.prices and charm.prices[tier + 1]) or charm.price or 0
end

local function getMinorEchoRewardForTier(tier)
	tier = clamp(tier, 0, 2)
	return 25 * tier * tier + 25 * tier + 50
end

local function getCharmSpentByCategory(charms, category)
	local spent = 0
	for charmId, state in pairs(charms) do
		local charm = CustomBestiary.charmById[charmId]
		local tier = clamp(state.tier or (state.unlocked and 1 or 0), 0, 3)
		if charm and charm.category == category and tier > 0 then
			for index = 1, tier do
				spent = spent + ((charm.prices and charm.prices[index]) or charm.price or 0)
			end
		end
	end
	return spent
end

local function getCharmBalance(playerGuid, kills, charms)
	if not earnedPointsCache[playerGuid] then
		rebuildEarnedPoints(playerGuid, kills)
	end
	return math.max(0, (earnedPointsCache[playerGuid] or 0) - getSpentCharmPoints(charms))
end

local function getStoredCharmBalance(playerGuid, kills, charms)
	local points = getPlayerCharmPoints(playerGuid)
	if points > 0 then
		return points
	end

	local legacyBalance = getCharmBalance(playerGuid, kills, charms)
	if legacyBalance > 0 then
		return setPlayerCharmPoints(playerGuid, legacyBalance)
	end
	return 0
end

local function getMaxCharmBalance(playerGuid, charmBalance, charms)
	return math.max(charmBalance, charmBalance + getCharmSpentByCategory(charms, "major"))
end

local function getGoldBalance(player)
	return player:getTotalMoney()
end

local function getCharmResetCost(player)
	local level = math.max(0, tonumber(player:getLevel()) or 0)
	return 100000 + (level > 100 and level * 11000 or 0)
end

local function getEmptyCharmSlots(player, charms)
	local assigned = 0
	for charmId, state in pairs(charms) do
		if CustomBestiary.charmById[charmId] and state.unlocked and (state.raceId or 0) > 0 then
			assigned = assigned + 1
		end
	end

	local maxSlots = player:isPremium() and 6 or 2
	return math.max(0, maxSlots - assigned)
end

local function getCharmRemoveCost(player)
	local level = math.max(0, tonumber(player:getLevel()) or 0)
	return level * 100
end

local function getAssignableCharmCreatureIds(playerGuid, kills, charms)
	if not finishedCache[playerGuid] then
		rebuildEarnedPoints(playerGuid, kills)
	end

	local assignedByRace = {}
	for charmId, state in pairs(charms) do
		local charm = CustomBestiary.charmById[charmId]
		local raceId = state.raceId or 0
		local tier = clamp(state.tier or (state.unlocked and 1 or 0), 0, 3)
		if charm and raceId > 0 and tier > 0 then
			assignedByRace[raceId] = assignedByRace[raceId] or {}
			assignedByRace[raceId][charm.category or "major"] = true
		end
	end

	local creatures = {}
	for _, raceId in ipairs(finishedCache[playerGuid] or {}) do
		local assigned = assignedByRace[raceId]
		if not assigned or not (assigned.major and assigned.minor) then
			creatures[#creatures + 1] = raceId
		end
	end
	return creatures
end

local function writeCharmResources(out, player, playerGuid, kills, charms)
	local charmBalance = clamp(getStoredCharmBalance(playerGuid, kills, charms), 0, 0xFFFFFFFF)
	local minorEchoes, maxMinorEchoes = getPlayerMinorCharmEchoes(playerGuid)
	out:addU32(charmBalance)
	out:addU32(clamp(minorEchoes, 0, 0xFFFFFFFF))
	out:addU32(clamp(getMaxCharmBalance(playerGuid, charmBalance, charms), 0, 0xFFFFFFFF))
	out:addU32(clamp(maxMinorEchoes, 0, 0xFFFFFFFF))
	out:addU64(getGoldBalance(player))
end

local function removePlayerGold(player, amount)
	return amount == 0 or player:removeTotalMoney(amount)
end

local function sendMessage(player, message)
	if not supportsCustomNetwork(player) then
		return false
	end

	local out = newResponse(player, RESP_MESSAGE)
	out:addString(message)
	return out:sendToPlayer(player)
end

local function writeCreatureInfo(out, entry)
	local outfit = entry and entry.outfit or {}
	out:addString(entry and entry.name or "?")
	out:addU16(clamp(outfit.type or 0, 0, 0xFFFF))
	out:addByte(clamp(outfit.head or 0, 0, 0xFF))
	out:addByte(clamp(outfit.body or 0, 0, 0xFF))
	out:addByte(clamp(outfit.legs or 0, 0, 0xFF))
	out:addByte(clamp(outfit.feet or 0, 0, 0xFF))
	out:addByte(clamp(outfit.addons or 0, 0, 0xFF))
end

local function writeCharms(out, player, kills, charms)
	local playerGuid = getPlayerGuid(player)
	writeCharmResources(out, player, playerGuid, kills, charms)
	out:addByte(math.min(#CustomBestiary.charmRunes, 0xFF))

	for _, charm in ipairs(CustomBestiary.charmRunes) do
		local state = charms[charm.id]
		local tier = clamp(state and (state.tier or (state.unlocked and 1 or 0)) or 0, 0, 3)
		local unlocked = tier > 0
		local assignedRaceId = unlocked and state and state.raceId or 0

		out:addByte(charm.id)
		out:addString(charm.name)
		-- Keep display values in sync with the configured combat bonuses.
		local bonus = charm.bonuses and charm.bonuses[math.max(1, tier)]
		local ok, description = pcall(string.format, charm.description, bonus)
		out:addString(ok and description or charm.description)
		out:addByte(charm.category == "minor" and 1 or 0)
		out:addU16(clamp(getNextCharmPrice(charm, tier), 0, 0xFFFF))
		out:addByte(tier)
		if unlocked then
			out:addByte(assignedRaceId > 0 and 1 or 0)
			if assignedRaceId > 0 then
				out:addU16(assignedRaceId)
				out:addU32(clamp(getCharmRemoveCost(player), 0, 0xFFFFFFFF))
				writeCreatureInfo(out, CustomBestiary.getMonster(assignedRaceId))
			end
		else
			out:addByte(0)
		end
	end

	out:addU32(clamp(getCharmResetCost(player), 0, 0xFFFFFFFF))
	out:addByte(clamp(getEmptyCharmSlots(player, charms), 0, 0xFF))

	local finished = getAssignableCharmCreatureIds(playerGuid, kills, charms)

	out:addU16(math.min(#finished, 0xFFFF))
	for i = 1, math.min(#finished, 0xFFFF) do
		out:addU16(finished[i])
		writeCreatureInfo(out, CustomBestiary.getMonster(finished[i]))
	end
end

local function sendBestiaryData(player)
	if not supportsCustomNetwork(player) then
		return false
	end

	local playerGuid = getPlayerGuid(player)
	local kills = loadKillMap(playerGuid)
	local charms = loadCharmMap(playerGuid)
	local classOrder, classes = CustomBestiary.getClasses()

	local out = newResponse(player, RESP_BESTIARY_DATA)
	out:addU16(math.min(#classOrder, 0xFFFF))

	for i = 1, math.min(#classOrder, 0xFFFF) do
		local className = classOrder[i]
		local entries = classes[className]
		local discovered = 0
		for _, entry in ipairs(entries) do
			if (kills[entry.raceId] or 0) > 0 then
				discovered = discovered + 1
			end
		end

		out:addString(className)
		out:addU16(math.min(#entries, 0xFFFF))
		out:addU16(math.min(discovered, 0xFFFF))
	end

	out:addByte(0)
	writeCharms(out, player, kills, charms)
	return out:sendToPlayer(player)
end

local function sendBestiaryOverviewEntries(player, title, entries)
	if not supportsCustomNetwork(player) then
		return false
	end

	local playerGuid = getPlayerGuid(player)
	local kills = loadKillMap(playerGuid)

	local out = newResponse(player, RESP_BESTIARY_OVERVIEW)
	out:addString(title)
	out:addU16(math.min(#entries, 0xFFFF))

	for i = 1, math.min(#entries, 0xFFFF) do
		local entry = entries[i]
		local progress = CustomBestiary.getProgress(entry, kills[entry.raceId] or 0)
		out:addU16(entry.raceId)
		if progress <= 0 then
			-- Astra still paints undiscovered creatures as "?" with the black
			-- outfit shader, but it needs the real creature info cached so a
			-- later unlock/progress event can resolve the race id and reveal it.
			out:addByte(1)
			out:addByte(0)
			writeCreatureInfo(out, entry)
		else
			out:addByte(math.min(progress + 1, 0xFF))
			out:addByte(math.min(progress, 0xFF))
			writeCreatureInfo(out, entry)
		end
	end

	return out:sendToPlayer(player)
end

local function sendBestiaryOverview(player, className)
	return sendBestiaryOverviewEntries(player, className, CustomBestiary.classes[className] or {})
end

local function sendBestiarySearch(player, query)
	if not supportsCustomNetwork(player) then
		return false
	end

	query = trimText(query):lower()
	local entries = {}
	if query ~= "" then
		for _, entry in pairs(CustomBestiary.monstersByRaceId) do
			local name = tostring(entry.name or ""):lower()
			if name:find(query, 1, true) then
				entries[#entries + 1] = entry
			end
		end
	end

	table.sort(entries, function(a, b)
		return tostring(a.name or "") < tostring(b.name or "")
	end)
	return sendBestiaryOverviewEntries(player, "Search", entries)
end

local function sendBestiaryMonster(player, raceId, extended)
	if not supportsCustomNetwork(player) then
		return false
	end

	local entry = CustomBestiary.getMonster(raceId)
	if not entry then
		sendMessage(player, "Creature not found.")
		return false
	end

	local playerGuid = getPlayerGuid(player)
	local kills = loadKillMap(playerGuid)
	loadCharmMap(playerGuid) -- populates charmByRaceCache[playerGuid] as a side effect
	local killCount = kills[entry.raceId] or 0
	local detailLevel = CustomBestiary.getProgress(entry, killCount)
	local cip = CipCyclopedia.active(player)
	if cip and detailLevel == 0 then
		sendMessage(player, "Defeat this creature to unlock its Bestiary entry.")
		return false
	end

	local out = newResponse(player, RESP_BESTIARY_MONSTER)
	out:addU16(entry.raceId)
	out:addString(entry.class)
	writeCreatureInfo(out, entry)
	out:addByte(detailLevel)
	out:addU32(clamp(killCount, 0, 0xFFFFFFFF))
	out:addU16(entry.firstUnlock)
	out:addU16(entry.secondUnlock)
	out:addU16(entry.toKill)
	out:addByte(entry.stars)
	out:addByte(entry.occurrence)

	local lootRows, bytes = {}, 0
	for i = 1, math.min(#entry.loot, 0xFF) do
		local loot = entry.loot[i]
		local tier = CustomBestiary.getLootTier(loot.chance)
		-- The Astra entry reveals loot on discovery. Rarity controls the row only.
		-- A zero ClientID represents an unrevealed slot.
		local known = loot.itemId > 0
		local name = known and loot.name or ""
		if cip and bytes + #name + 7 > 6000 then break end
		bytes = bytes + #name + 7
		lootRows[#lootRows + 1] = {id = known and loot.itemId or 0, tier = tier, name = name, count = known and loot.maxCount or 0}
	end
	out:addByte(#lootRows)
	for _, loot in ipairs(lootRows) do
		out:addU16(loot.id)
		out:addByte(loot.tier)
		out:addByte(0)
		out:addString(loot.name)
		out:addByte(loot.count)
	end

	local showStats = not cip or detailLevel >= 2
	local showElements = not cip or detailLevel >= 3
	out:addU16(showStats and entry.charmPoints or 0)
	out:addByte(extended and showStats and entry.cipAttackMode or 0)
	out:addByte(extended and showStats and entry.cipSpellcaster and 1 or 0)
	out:addU32(showStats and entry.health or 0)
	out:addU32(showStats and entry.experience or 0)
	out:addU16(showStats and entry.baseSpeed or 0)
	out:addU16(showStats and entry.armor or 0)

	local elements = showElements and (extended and entry.cipElements or entry.elements) or {}
	out:addByte(math.min(#elements, 0xFF))
	for i = 1, math.min(#elements, 0xFF) do
		out:addByte(elements[i].id)
		out:addU16(elements[i].percent)
	end

	local locations = showElements and entry.locations or {}
	local locationCount = math.min(#locations, cip and 16 or 0xFFFF)
	out:addU16(locationCount)
	for i = 1, locationCount do
		out:addString(cip and locations[i]:sub(1, 96) or locations[i])
	end

	local assignedCharms = charmByRaceCache[playerGuid] and charmByRaceCache[playerGuid][entry.raceId]
	local assignedCharmId = type(assignedCharms) == "table" and (assignedCharms.major or assignedCharms.minor) or assignedCharms
	out:addByte(assignedCharmId and 1 or 0)
	if assignedCharmId then
		out:addByte(assignedCharmId)
		out:addU32(clamp(getCharmRemoveCost(player), 0, 0xFFFFFFFF))
	else
		out:addByte(0)
	end

	if extended then
		out:addByte(1)
		out:addU16(showStats and (entry.cipMitigation or 0) or 0)
	end

	return out:sendToPlayer(player)
end

local function sendBestiaryProgress(player, raceId, killCount)
	if not supportsCustomNetwork(player) then
		return false
	end

	local entry = CustomBestiary.getMonster(raceId)
	if not entry then
		return false
	end

	local playerGuid = getPlayerGuid(player)
	local kills = loadKillMap(playerGuid)
	local charms = loadCharmMap(playerGuid)
	killCount = tonumber(killCount) or kills[entry.raceId] or 0
	local progress = CustomBestiary.getProgress(entry, killCount)

	local out = newResponse(player, RESP_BESTIARY_PROGRESS)
	out:addU16(entry.raceId)
	out:addByte(clamp(progress, 0, 0xFF))
	out:addU32(clamp(killCount, 0, 0xFFFFFFFF))
	out:addU16(entry.firstUnlock)
	out:addU16(entry.secondUnlock)
	out:addU16(entry.toKill)
	writeCreatureInfo(out, entry)
	writeCharmResources(out, player, playerGuid, kills, charms)
	return out:sendToPlayer(player)
end

local function sendTracker(player)
	if not supportsCustomNetwork(player) then
		return false
	end

	if not CustomBestiary then
		return false
	end

	local playerGuid = getPlayerGuid(player)
	local kills = loadKillMap(playerGuid)
	local tracker = loadTrackerList(playerGuid)

	local out = newResponse(player, RESP_TRACKER)
	out:addByte(math.min(#tracker, 0xFF))
	for i = 1, math.min(#tracker, 0xFF) do
		local raceId = tracker[i]
		local entry = CustomBestiary.getMonster(raceId)
		if entry then
			local killCount = kills[raceId] or 0
			out:addU16(raceId)
			writeCreatureInfo(out, entry)
			out:addU32(clamp(killCount, 0, 0xFFFFFFFF))
			out:addU16(entry.firstUnlock)
			out:addU16(entry.secondUnlock)
			out:addU16(entry.toKill)
			out:addByte(CustomBestiary.getProgress(entry, killCount))
		else
			out:addU16(raceId)
			writeCreatureInfo(out, nil)
			out:addU32(0)
			out:addU16(1)
			out:addU16(1)
			out:addU16(1)
			out:addByte(0)
		end
	end
	return out:sendToPlayer(player)
end

local function sendTrackerIfTracked(player, raceId)
	if not supportsCustomNetwork(player) then
		return false
	end

	raceId = tonumber(raceId) or 0
	if raceId <= 0 then
		return false
	end

	local tracker = loadTrackerList(getPlayerGuid(player))
	for _, trackedRaceId in ipairs(tracker) do
		if trackedRaceId == raceId then
			return sendTracker(player)
		end
	end

	return false
end

CustomBestiary.sendTracker = sendTracker
CustomBestiary.sendTrackerIfTracked = sendTrackerIfTracked
CustomBestiary.sendProgress = sendBestiaryProgress

local function toggleTracker(player, raceId)
	if not isBestiaryEnabled() then
		return
	end

	local playerGuid = getPlayerGuid(player)
	if raceId <= 0 then
		sendTracker(player)
		return
	end

	local entry = CustomBestiary.getMonster(raceId)
	if not entry then
		sendMessage(player, "Creature not found.")
		return
	end

	local tracker = loadTrackerList(playerGuid)
	for slot, trackedRaceId in ipairs(tracker) do
		if trackedRaceId == raceId then
			db.query("DELETE FROM `player_bestiary_tracker` WHERE `player_id` = " .. playerGuid .. " AND `raceid` = " .. raceId)
			trackerCache[playerGuid] = nil
			sendTracker(player)
			return
		end
	end

	if #tracker >= MAX_TRACKER_SLOTS then
		sendMessage(player, "Your bestiary tracker is full.")
		sendTracker(player)
		return
	end

	db.query("INSERT INTO `player_bestiary_tracker` (`player_id`, `raceid`, `slot`) VALUES (" ..
		playerGuid .. ", " .. raceId .. ", " .. (#tracker + 1) .. ") ON DUPLICATE KEY UPDATE `slot` = VALUES(`slot`)")
	trackerCache[playerGuid] = nil
	sendTracker(player)
end

local function handleCharmAction(player, charmId, action, raceId)
	if not isBestiaryEnabled() then
		return
	end

	local playerGuid = getPlayerGuid(player)
	local charm = CustomBestiary.charmById[charmId]
	if not charm then
		sendMessage(player, "Charm not found.")
		return
	end

	if not Game.handleBestiaryCharmAction then
		sendMessage(player, "Bestiary charm actions are unavailable.")
		return
	end

	local success, message = Game.handleBestiaryCharmAction(player, charmId, action, raceId)
	if message and message ~= "" then
		sendMessage(player, message)
	end
	if success then
		invalidatePlayer(playerGuid)
		if CustomBestiary.refreshPlayerCharms then
			CustomBestiary.refreshPlayerCharms(player)
		end
		sendBestiaryData(player)
	end
end

local infoHandler = PacketHandler(OPCODE_CYCLOPEDIA_INFO)
function infoHandler.onReceive(player, msg)
	if not isBestiaryEnabled() or not CustomBestiary then
		logError("[CustomBestiary] CustomBestiary lib was not loaded.")
		return
	end

	sendBestiaryData(player)
	sendTracker(player)
end
infoHandler:register()

local categoryHandler = PacketHandler(OPCODE_CYCLOPEDIA_CATEGORY)
function categoryHandler.onReceive(player, msg)
	if not isBestiaryEnabled() then
		return
	end

	if msg:len() - msg:tell() < 3 then
		return
	end

	if NetworkGuard.readByte(msg) == nil then
		return
	end

	local className = NetworkGuard.readString(msg, MAX_CYCLOPEDIA_CLASS_LENGTH)
	if not className then
		return
	end

	if className:sub(1, #BESTIARY_SEARCH_PREFIX) == BESTIARY_SEARCH_PREFIX then
		sendBestiarySearch(player, className:sub(#BESTIARY_SEARCH_PREFIX + 1))
	else
		sendBestiaryOverview(player, className)
	end
end
categoryHandler:register()

local monsterHandler = PacketHandler(OPCODE_CYCLOPEDIA_MONSTER)
function monsterHandler.onReceive(player, msg)
	if not isBestiaryEnabled() then
		return
	end

	if msg:len() - msg:tell() < 2 then
		return
	end

	local raceId = NetworkGuard.readU16(msg)
	if not raceId then
		return
	end

	sendBestiaryMonster(player, raceId)
end
monsterHandler:register()

local charmHandler = PacketHandler(OPCODE_CYCLOPEDIA_CHARM)
function charmHandler.onReceive(player, msg)
	if not isBestiaryEnabled() then
		return
	end

	if msg:len() - msg:tell() < 4 then
		return
	end

	local charmId = NetworkGuard.readByte(msg)
	local action = NetworkGuard.readByte(msg)
	local raceId = NetworkGuard.readU16(msg)
	if charmId == nil or action == nil or not raceId then
		return
	end

	handleCharmAction(player, charmId, action, raceId)
end
charmHandler:register()

local trackerHandler = PacketHandler(OPCODE_CYCLOPEDIA_TRACKER)
function trackerHandler.onReceive(player, msg)
	if not isBestiaryEnabled() then
		return
	end

	if msg:len() - msg:tell() < 2 then
		return
	end

	local raceId = NetworkGuard.readU16(msg)
	if not raceId then
		return
	end

	toggleTracker(player, raceId)
end
trackerHandler:register()

local cipHandler = PacketHandler(CIP_CYCLOPEDIA_OPCODE)
function cipHandler.onReceive(player, msg)
	if not isBestiaryEnabled() or not isCipClient(player) or not NetworkGuard.canRead(msg, 5)
		or msg:getU32() ~= CIP_CYCLOPEDIA_MARKER then
		return
	end
	local action = msg:getByte()
	local remaining = msg:len() - msg:tell()
	-- Assign Spell can open on the first frame of a game session. This read-only
	-- route recognizes only the archive snapshot and leaves the CYC1 session closed.
	if action == 5 and not cipSessions[player:getId()] then
		if remaining ~= 17 then return end
		local tab, filter, page = msg:getByte(), msg:getByte(), msg:getU16()
		if tab ~= 8 or filter ~= 0x80 or page ~= 0 then return end
		local query = NetworkGuard.readString(msg, 11)
		if query and query:match("^A[12]:%x%x%x%x%x%x%x%x$") and NetworkGuard.remaining(msg) == 0
			and NetworkGuard.cooldown(player, "cip-cyclopedia-action-5", 500) then
			catalog.list(player, newCipResponse, tab, filter, page, query)
		end
		return
	end
	if action == 0 and remaining == 0 and NetworkGuard.cooldown(player, "cip-cyclopedia-open", 500) then
		cipSessions[player:getId()] = true
		infoHandler.onReceive(player, msg)
	elseif action == 13 and remaining == 0 and CipCyclopedia.active(player)
		and NetworkGuard.cooldown(player, "cip-animus-mastery", 500) then
		animusSessions[player:getId()] = true
		CustomBestiary.sendAnimusMastery(player)
	elseif action == 14 and remaining == 0 then
		soulsealClients[player:getId()] = true
	elseif action == 15 and remaining == 6 and soulsealClients[player:getId()]
		and TaskBoardSoulSealHandler and NetworkGuard.cooldown(player, "cip-soulseal-fight", 700) then
		TaskBoardSoulSealHandler.confirmFight(player, msg:getU32(), msg:getU16())
	elseif action == 12 and (remaining == 2 or remaining == 3) then
		local clientId = msg:getU16()
		local extended = remaining == 3
		if (not extended or msg:getByte() == 1) and NetworkGuard.cooldown(player, "cip-cyclopedia-redirect", 160) then
			cipSessions[player:getId()] = true
			catalog.itemRedirect(player, newResponse, clientId, extended)
		end
	elseif action >= 1 and action <= 11 and cipSessions[player:getId()]
		and NetworkGuard.cooldown(player, "cip-cyclopedia-action-" .. action, 160) then
		if action == 1 and remaining >= 3 and remaining <= MAX_CYCLOPEDIA_CLASS_LENGTH + 3 then
			categoryHandler.onReceive(player, msg)
		elseif action == 2 and remaining == 2 then
			monsterHandler.onReceive(player, msg)
		elseif action == 3 and remaining == 4 then
			charmHandler.onReceive(player, msg)
		elseif action == 4 and remaining == 2 then
			trackerHandler.onReceive(player, msg)
		elseif action == 5 and remaining >= 6 and remaining <= 86 then
			local tab, filter = msg:getByte(), msg:getByte()
			local page = msg:getU16()
			local query = NetworkGuard.readString(msg, 80)
			if query and NetworkGuard.remaining(msg) == 0 then
				catalog.list(player, newResponse, tab, filter, page, query)
			end
		elseif action == 6 and remaining == 5 then
			catalog.detail(player, newResponse, msg:getByte(), msg:getU32())
		elseif (action == 7 or action == 8) and CipCyclopediaBoss then
			local ok
			if remaining == 0 then
				ok = CipCyclopediaBoss.open(player)
			elseif remaining == 5 and msg:getByte() == 1 then
				ok = CipCyclopediaBoss.openV1(player, msg:getU32())
			end
			if action == 8 and ok then CipCyclopediaBoss.slots(player) end
		elseif action == 9 and remaining == 5 and CipCyclopediaBoss then
			local slot = msg:getByte()
			local race = msg:getU32()
			CipCyclopediaBoss.select(player, slot, race)
		elseif action == 10 and (remaining == 5 or remaining == 9) and CipCyclopediaBoss then
			local race = msg:getU32()
			local enabled = msg:getByte()
			local serial = remaining == 9 and msg:getU32() or nil
			if enabled <= 1 then CipCyclopediaBoss.track(player, race, enabled == 1, serial) end
		elseif action == 11 and remaining == 2 then
			sendBestiaryMonster(player, msg:getU16(), true)
		end
	end
end
cipHandler:register()

local bestiaryLogout = CreatureEvent("CustomBestiaryLogout")
function bestiaryLogout.onLogout(player)
	if CipCyclopediaBoss then CipCyclopediaBoss.reset(player) end
	cipSessions[player:getId()] = nil
	animusSessions[player:getId()] = nil
	soulsealClients[player:getId()] = nil
	invalidatePlayer(player:getGuid())
	return true
end
bestiaryLogout:register()

local bestiaryLogin = CreatureEvent("CustomBestiaryLogin")
function bestiaryLogin.onLogin(player)
	if CipCyclopediaBoss then CipCyclopediaBoss.reset(player) end
	cipSessions[player:getId()] = nil
	animusSessions[player:getId()] = nil
	soulsealClients[player:getId()] = nil
	if not isBestiaryEnabled() then
		return true
	end

	if CustomBestiary and CustomBestiary.preloadPlayer then
		CustomBestiary.preloadPlayer(player:getGuid())
	end
	player:registerEvent("CustomBestiaryLogout")
	return true
end
bestiaryLogin:register()
