-- Castle24: one persistent owner, with bonuses evaluated at the time of each
-- experience gain / loot roll. Assign the action IDs below in the map editor.
local CONFIG = {
	leverActionId = 61530,
	invasionEntranceActionId = 61531,
	exclusiveEntranceActionId = 61532,
	interiorGuardActionId = 61533,
	exclusiveDoorActionId = 61534,
	areaFrom = { x = 223, y = 90, z = 7 },
	areaTo = { x = 241, y = 112, z = 7 },
	exitPosition = Position(155, 55, 7),
	experienceBonusPercent = 30,
	lootBonusPercent = 10,
	cosmeticTokenStorage = 921500,
	firstConquestCosmeticTokens = 5,
	firstConquestRewardStorage = 921520,
	astraXpOpcode = 223,
	invasionBroadcastCooldownSeconds = 60,
}

local dominantGuildId = 0
local lastInvasionBroadcast = {}
local lastSentXpBonus = {}
local exclusiveEntryAttempts = {}
local tablesReady = false

CastleMountBenefits = CastleMountBenefits or {}
local function findMountIdByName(name)
	for _, mount in ipairs(Game.getMounts() or {}) do
		if mount.name == name then return mount.id end
	end
	return 0
end

function CastleMountBenefits.grant(player, guildId, mountName, storageKey)
	local guild = player and player:getGuild()
	if not player or guildId <= 0 or not guild or guild:getId() ~= guildId then return end
	local mountId = findMountIdByName(mountName)
	if mountId <= 0 or player:getStorageValue(storageKey) > 0 then return end
	if player:ownsMount(mountId) then
		player:setStorageValue(storageKey, 2)
	elseif player:addMount(mountId) then
		player:setStorageValue(storageKey, 1)
	end
end

function CastleMountBenefits.revoke(player, storageKey)
	if not player then return end
	local state = player:getStorageValue(storageKey)
	if state == 1 then
		local mountName = storageKey == 921521 and "Jousting Eagle" or "Cerberus Champion"
		local mountId = findMountIdByName(mountName)
		if mountId > 0 then player:removeMount(mountId) end
	end
	if state > 0 then player:setStorageValue(storageKey, 0) end
end

function CastleMountBenefits.syncPlayer(player, guild24, guildArena)
	if not player then return end
	local guild = player:getGuild()
	local guildId = guild and guild:getId() or 0
	if guild24 and guild24 > 0 and guildId == guild24 then
		CastleMountBenefits.grant(player, guild24, "Jousting Eagle", 921521)
	else
		CastleMountBenefits.revoke(player, 921521)
	end
	if guildArena and guildArena > 0 and guildId == guildArena then
		CastleMountBenefits.grant(player, guildArena, "Cerberus Champion", 921522)
	else
		CastleMountBenefits.revoke(player, 921522)
	end
end

local function ensureTables()
	if tablesReady then return true end
	if db.query([[
		CREATE TABLE IF NOT EXISTS `castle24_state` (
			`id` TINYINT UNSIGNED NOT NULL PRIMARY KEY,
			`guild_id` INT NOT NULL DEFAULT 0,
			`captured_at` BIGINT UNSIGNED NOT NULL DEFAULT 0
		) ENGINE=InnoDB DEFAULT CHARSET=utf8;
	]]) == false then return false end
	-- Preserve the owner from the previous Castle 24h implementation on the
	-- first startup after the migration to castle24_state.
	local previousState = db.storeQuery("SELECT `id` FROM `castle24_state` WHERE `id` = 1 LIMIT 1")
	local hasPreviousState = previousState ~= false
	if hasPreviousState then result.free(previousState) end
	if db.query([[
		CREATE TABLE IF NOT EXISTS `castle24_guild_conquests` (
			`guild_id` INT NOT NULL PRIMARY KEY,
			`captures` INT UNSIGNED NOT NULL DEFAULT 0
		) ENGINE=InnoDB DEFAULT CHARSET=utf8;
	]]) == false then return false end
	if db.query("INSERT IGNORE INTO `castle24_state` (`id`, `guild_id`, `captured_at`) VALUES (1, 0, 0)") == false then
		return false
	end
	if not hasPreviousState then
		local legacy = db.storeQuery("SELECT `value` FROM `global_storage` WHERE `key` = 123123 LIMIT 1")
		if legacy ~= false then
			local legacyGuildId = math.max(0, tonumber(result.getDataInt(legacy, "value")) or 0)
			result.free(legacy)
			if legacyGuildId > 0 then
				db.query(string.format("UPDATE `castle24_state` SET `guild_id` = %d, `captured_at` = %d WHERE `id` = 1", legacyGuildId, os.time()))
			end
		end
	end
	tablesReady = true
	return true
end

local function loadDominantGuild()
	if not ensureTables() then
		print("[Castle24] Database tables are unavailable; conquest is disabled.")
		return false
	end
	local query = db.storeQuery("SELECT `guild_id` FROM `castle24_state` WHERE `id` = 1 LIMIT 1")
	if query == false then return false end
	dominantGuildId = math.max(0, tonumber(result.getDataInt(query, "guild_id")) or 0)
	result.free(query)
	return true
end

local function guildIdOf(player)
	local guild = player and player:getGuild()
	return guild and guild:getId() or 0
end

local function isDominantMember(player)
	return dominantGuildId > 0 and guildIdOf(player) == dominantGuildId
end

local function isInsideArea(position)
	return position.z == CONFIG.areaFrom.z
		and position.x >= CONFIG.areaFrom.x and position.x <= CONFIG.areaTo.x
		and position.y >= CONFIG.areaFrom.y and position.y <= CONFIG.areaTo.y
end

local function broadcastServerLog(message)
	-- Use the same global warning channel as /b so every online client shows
	-- the announcement on screen and receives a single Server Log entry.
	Game.broadcastMessage(message, MESSAGE_STATUS_WARNING)
end

local function syncAstraXpBonus(player)
	if not player or not player.isUsingAstraClient or not player:isUsingAstraClient() then return end
	local bonus = isDominantMember(player) and CONFIG.experienceBonusPercent or 0
	local guid = player:getGuid()
	if lastSentXpBonus[guid] == bonus then return end
	player:sendExtendedOpcode(CONFIG.astraXpOpcode, tostring(bonus))
	lastSentXpBonus[guid] = bonus
end

local function ejectIfUnauthorized(player, force)
	if not player or (not force and not isInsideArea(player:getPosition())) then return false end
	if isDominantMember(player) then return false end
	if player:teleportTo(CONFIG.exitPosition, true, CONST_ME_TELEPORT) then
		player:sendTextMessage(MESSAGE_EVENT_ORANGE,
			"[Castle24] Apenas membros da guilda dominante podem permanecer nesta área.")
		return true
	end
	print(string.format("[Castle24] Failed to eject player %d from the exclusive area.", player:getGuid()))
	return false
end

local function ejectUnauthorizedPlayers()
	for _, player in ipairs(Game.getPlayers()) do
		ejectIfUnauthorized(player)
	end
end

local function handleExclusiveEntrance(player, fromPosition)
	if not player then return true end
	local guid = player:getGuid()
	local now = os.time()
	local attempt = exclusiveEntryAttempts[guid]
	if not attempt or now - attempt.startedAt > 10 then
		attempt = { startedAt = now, count = 0 }
		exclusiveEntryAttempts[guid] = attempt
	end
	attempt.count = attempt.count + 1

	if attempt.count >= 3 then
		exclusiveEntryAttempts[guid] = nil
		player:teleportTo(CONFIG.exitPosition, true, CONST_ME_TELEPORT)
		return true
	end

	local returnPosition = fromPosition and Tile(fromPosition) and fromPosition or CONFIG.exitPosition
	player:teleportTo(returnPosition, true, CONST_ME_POFF)
	player:say("[Castle24] Apenas a guilda dominante pode entrar nesta área.", TALKTYPE_SAY)
	return true
end

local function conquestOrdinal(captures)
	local names = { "primeira", "segunda", "terceira", "quarta", "quinta", "sexta", "setima", "oitava", "nona", "decima" }
	return names[captures] or (tostring(captures) .. "a")
end

local function captureCastle(player, guild)
	if not ensureTables() then return false, "O banco de dados do Castle24 não está disponível." end
	local guildId = guild:getId()
	if db.query("START TRANSACTION") == false then return false, "Não foi possível iniciar a conquista." end
	local statsSaved = db.query(string.format(
		"INSERT INTO `castle24_guild_conquests` (`guild_id`, `captures`) VALUES (%d, 1) " ..
		"ON DUPLICATE KEY UPDATE `captures` = `captures` + 1", guildId))
	local stateSaved = statsSaved ~= false and db.query(string.format(
		"UPDATE `castle24_state` SET `guild_id` = %d, `captured_at` = %d WHERE `id` = 1",
		guildId, os.time()))
	if not stateSaved or db.query("COMMIT") == false then
		db.query("ROLLBACK")
		return false, "A conquista não foi salva. Tente novamente."
	end

	for _, onlinePlayer in ipairs(Game.getPlayers()) do
		CastleMountBenefits.revoke(onlinePlayer, 921521)
	end
	dominantGuildId = guildId
	lastInvasionBroadcast = {}
	lastSentXpBonus = {}
	local captures = 1
	local query = db.storeQuery(string.format(
		"SELECT `captures` FROM `castle24_guild_conquests` WHERE `guild_id` = %d LIMIT 1", guildId))
	if query ~= false then
		captures = math.max(1, tonumber(result.getDataInt(query, "captures")) or 1)
		result.free(query)
	end
	if player:getStorageValue(CONFIG.firstConquestRewardStorage) < 1 then
		local tokens = math.max(0, player:getStorageValue(CONFIG.cosmeticTokenStorage))
		player:setStorageValue(CONFIG.cosmeticTokenStorage, tokens + CONFIG.firstConquestCosmeticTokens)
		player:setStorageValue(CONFIG.firstConquestRewardStorage, 1)
		player:sendTextMessage(MESSAGE_STATUS_WARNING,
			("[Castle24] Você recebeu %d Cosmetic Tokens pela primeira conquista da sua guilda."):format(CONFIG.firstConquestCosmeticTokens))
	end
	ejectUnauthorizedPlayers()
	for _, onlinePlayer in ipairs(Game.getPlayers()) do
		syncAstraXpBonus(onlinePlayer)
		CastleMountBenefits.grant(onlinePlayer, guildId, "Jousting Eagle", 921521)
	end
	broadcastServerLog(string.format(
		"[Castle24] %s dominou o Castle24 para a guilda %s pela %s vez! (+%d%% XP e +%d%% loot enquanto dominar)",
		player:getName(), guild:getName(), conquestOrdinal(captures),
		CONFIG.experienceBonusPercent, CONFIG.lootBonusPercent))
	return true
end

Castle24 = {
	getDominantGuildId = function() return dominantGuildId end,
	getExperienceBonus = function(player, source)
		if dominantGuildId == 0 or not source or not source:isMonster() then return 0 end
		return isDominantMember(player) and CONFIG.experienceBonusPercent or 0
	end,
	getLootBonus = function(player)
		if dominantGuildId == 0 then return 0 end
		return isDominantMember(player) and CONFIG.lootBonusPercent or 0
	end,
}

loadDominantGuild()

local lever = Action()
function lever.onUse(player)
	local guild = player:getGuild()
	if not guild then
		player:sendTextMessage(MESSAGE_EVENT_ORANGE, "[Castle24] Entre em uma guilda para dominar o castelo.")
		return true
	end
	if guild:getId() == dominantGuildId then
		player:sendTextMessage(MESSAGE_EVENT_ORANGE, "[Castle24] Sua guilda já domina o castelo.")
		return true
	end
	local ok, errorMessage = captureCastle(player, guild)
	if not ok then player:sendTextMessage(MESSAGE_EVENT_ORANGE, "[Castle24] " .. errorMessage) end
	return true
end
lever:aid(CONFIG.leverActionId)
lever:register()

-- Action ID takes precedence over the ordinary door-by-item-ID scripts.
-- Keep the same action ID on the door in both its open and closed states.
local exclusiveDoor = Action()
local function findDoorTransform(item)
	-- Castle24 entrance door: this custom map pair is not present in the
	-- standard door tables, so keep its closed/open IDs explicit.
	if item.itemid == 51517 then return 51518, true end
	if item.itemid == 51518 then return 51517, false end
	if item.itemid == 51515 then return 51516, true end
	if item.itemid == 51516 then return 51515, false end

	-- Explicit base mappings remain authoritative, including irregular door IDs.
	for _, doorTable in ipairs({ CustomDoorTable, KeyDoorTable, QuestDoorTable, LevelDoorTable }) do
		for _, door in ipairs(doorTable) do
			if item.itemid == door.closedDoor then return door.openDoor, true end
			if item.itemid == door.openDoor then return door.closedDoor, false end
		end
	end

	-- Some map doors are valid OTB doors but absent from doors.lua. Only infer
	-- their pair when the adjacent ID is also a door and changes blocking state.
	local currentType = item:getType()
	if not currentType or not currentType:isDoor() then return nil end
	local closed = currentType:isBlocking()
	local candidateId = item.itemid + (closed and 1 or -1)
	local candidateType = ItemType(candidateId)
	if candidateType and candidateType:isDoor()
		and candidateType:isBlocking() ~= closed then
		return candidateId, closed
	end
	return nil
end

function exclusiveDoor.onUse(player, item)
	if not isDominantMember(player) then
		player:sendTextMessage(MESSAGE_EVENT_ORANGE,
			"[Castle24] Apenas membros da guilda dominante podem abrir esta porta.")
		return true
	end
	local nextId, isClosed = findDoorTransform(item)
	if nextId then
		if not isClosed then
			local tile = Tile(item:getPosition())
			if tile and tile:getCreatureCount() > 0 then
				player:sendTextMessage(MESSAGE_EVENT_ORANGE,
					"[Castle24] A porta só pode ser fechada quando a passagem estiver livre.")
				return true
			end
		end
		item:transform(nextId)
		return true
	end
	player:sendTextMessage(MESSAGE_EVENT_ORANGE,
		string.format("[Castle24] Porta ID %d sem par de abertura seguro nas definicoes do servidor.", item.itemid))
	return true
end
exclusiveDoor:aid(CONFIG.exclusiveDoorActionId)
exclusiveDoor:register()

local invasionEntrance = MoveEvent()
function invasionEntrance.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if not player then return true end
	local guild = player:getGuild()
	if not guild then
		local fallback = fromPosition and not isInsideArea(fromPosition) and fromPosition or CONFIG.exitPosition
		player:teleportTo(fallback, true, CONST_ME_POFF)
		player:sendTextMessage(MESSAGE_EVENT_ORANGE, "[Castle24] Você precisa estar em uma guilda para invadir.")
		return true
	end
	if guild:getId() ~= dominantGuildId then
		local now = os.time()
		local guid = player:getGuid()
		if now >= (lastInvasionBroadcast[guid] or 0) then
			lastInvasionBroadcast[guid] = now + CONFIG.invasionBroadcastCooldownSeconds
			broadcastServerLog(string.format("[Castle24] %s esta invadindo o castelo pela guilda %s!",
				player:getName(), guild:getName()))
		end
	end
	return true
end
invasionEntrance:type("stepin")
invasionEntrance:aid(CONFIG.invasionEntranceActionId)
invasionEntrance:register()

local function guardExclusiveArea(creature, force)
	local player = creature:getPlayer()
	if player then ejectIfUnauthorized(player, force) end
	return true
end

for _, actionId in ipairs({ CONFIG.exclusiveEntranceActionId, CONFIG.interiorGuardActionId }) do
	local guard = MoveEvent()
	function guard.onStepIn(creature, item, position, fromPosition)
		local player = creature:getPlayer()
		if actionId == CONFIG.exclusiveEntranceActionId and player and not isDominantMember(player) then
			return handleExclusiveEntrance(player, fromPosition)
		end
		return guardExclusiveArea(creature, actionId ~= CONFIG.interiorGuardActionId)
	end
	guard:type("stepin")
	guard:aid(actionId)
	guard:register()
end

local doorGuard = MoveEvent()
function doorGuard.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if not player or isDominantMember(player) then return true end
	local fallback = fromPosition and not isInsideArea(fromPosition)
		and Tile(fromPosition) and fromPosition or CONFIG.exitPosition
	player:teleportTo(fallback, true, CONST_ME_POFF)
	player:sendTextMessage(MESSAGE_EVENT_ORANGE,
		"[Castle24] Apenas membros da guilda dominante podem passar por esta porta.")
	return true
end
doorGuard:type("stepin")
doorGuard:aid(CONFIG.exclusiveDoorActionId)
doorGuard:register()

local login = CreatureEvent("Castle24Login")
function login.onLogin(player)
	lastSentXpBonus[player:getGuid()] = nil
	addEvent(function(id)
		local current = Player(id)
		if current then
			syncAstraXpBonus(current)
			CastleMountBenefits.syncPlayer(current, dominantGuildId,
				CastleWoe and CastleWoe.getBonusGuildId and CastleWoe.getBonusGuildId() or 0)
		end
	end, 100, player:getId())
	if isInsideArea(player:getPosition()) then
		addEvent(function(id)
			local current = Player(id)
			if current then ejectIfUnauthorized(current) end
		end, 100, player:getId())
	end
	return true
end
login:register()

local logout = CreatureEvent("Castle24Logout")
function logout.onLogout(player)
	lastSentXpBonus[player:getGuid()] = nil
	lastInvasionBroadcast[player:getGuid()] = nil
	return true
end
logout:register()

local sweep = GlobalEvent("Castle24Sweep")
function sweep.onThink()
	ejectUnauthorizedPlayers()
	for _, player in ipairs(Game.getPlayers()) do syncAstraXpBonus(player) end
	return true
end
sweep:interval(10000)
sweep:register()
