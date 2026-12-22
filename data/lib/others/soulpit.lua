-- Soulpit System: Arena configuration, soul core fusion, monster variations.
-- Ported from Crystal Server. Uses native code — no JSON, no extended opcodes.

-- A biblioteca e soulpit_fight.lua precisam ser distribuídos juntos.
SoulPit = SoulPit or {}
local config = dofile("data/soulpit_config.lua")
assert(Game.configureSoulPit(config), "Invalid native Soul Pit configuration.")
SoulPit.config = config

SoulPit.soulCoreMinId = 47381
SoulPit.soulCoreMaxId = 51721

-- ============================================
-- SOUL CORES CONFIGURATION
-- ============================================

SoulPit.SoulCoresConfiguration = {
	chanceToGetSameMonsterSoulCore = config.drops.sameMonster,
	chanceToDropSoulCore = config.drops.soulCore,
	chanceToGetOminousSoulCore = config.drops.ominous,
	chanceToDropSoulPrism = config.drops.soulPrism,
	monsterVariationsSoulCore = {
		["horse"] = "horse soul core (taupe)",
		["brown horse"] = "horse soul core (brown)",
		["grey horse"] = "horse soul core (gray)",
		["nomad"] = "nomad soul core (basic)",
		["nomad blue"] = "nomad soul core (blue)",
		["nomad female"] = "nomad soul core (female)",
		["purple butterfly"] = "butterfly soul core (purple)",
		["butterfly"] = "butterfly soul core (blue)",
		["blue butterfly"] = "butterfly soul core (blue)",
		["red butterfly"] = "butterfly soul core (red)",
	},
	monstersDifficulties = {
		["Harmless"] = 1,
		["Trivial"] = 2,
		["Easy"] = 3,
		["Medium"] = 4,
		["Hard"] = 5,
		["Challenge"] = 6,
	},
}

-- ============================================
-- WAVES CONFIGURATION
-- ============================================

SoulPit.waves = config.waves
SoulPit.effects = config.effects

function SoulPit.getMonsterStack(monster)
	if not monster or not monster:isMonster() or not monster:soulPit() then
		return 0
	end
	return monster:getSoulPitStack()
end

SoulPit.timeToSpawnMonsters = config.timeToSpawnMonsters
SoulPit.checkMonstersDelay = config.checkMonstersDelay
SoulPit.timeToKick = config.timeToKick
SoulPit.zoneArea = config.zoneArea
SoulPit.obeliskPos = config.obeliskPos
SoulPit.obeliskInactiveId = config.itemIds.largeObeliskInactive
SoulPit.obeliskActiveId = config.itemIds.largeObeliskActive
SoulPit.entrancePos = config.entrancePos
SoulPit.exitPos = config.lobbyExit
SoulPit.exitDestination = config.emergencyExit
SoulPit.playerPositions = config.playerPositions
SoulPit.playerExitDestination = config.playerExitDestination
SoulPit.itemIds = config.itemIds

-- ============================================
-- FUNCTIONS
-- ============================================

-- Get the base monster name from a soul core item name
function SoulPit.getSoulCoreMonster(name)
	if not name then return nil end
	for monster, core in pairs(SoulPit.SoulCoresConfiguration.monsterVariationsSoulCore) do
		if core:lower() == name:lower() then return monster end
	end
	return name:lower():match("^(.-) soul core")
end

-- Get variation mapping from monster type name to soul core variant name
function SoulPit.getMonsterVariationNameBySoulCore(searchName)
	local variations = SoulPit.SoulCoresConfiguration.monsterVariationsSoulCore
	-- Case-insensitive lookup (monster name -> soul core variant name)
	local lower = searchName and searchName:lower()
	if lower and variations[lower] then
		return variations[lower]
	end
	-- Fallback: iterate for partial match
	for key, value in pairs(variations) do
		if key:lower() == lower then
			return value
		end
	end
	return nil
end

-- Get difficulty name by stars count
function SoulPit.getDifficultyByStars(stars)
	local diffs = SoulPit.SoulCoresConfiguration.monstersDifficulties
	for name, count in pairs(diffs) do
		if count == stars then
			return name
		end
	end
	return "Unknown"
end

function SoulPit.getMonsterStars(monsterName)
	local normalizedName = monsterName and monsterName:lower()
	if CustomBestiary and CustomBestiary.monstersByRaceId and normalizedName then
		for _, entry in pairs(CustomBestiary.monstersByRaceId) do
			if entry.name and entry.name:lower() == normalizedName then
				return entry.stars or 1
			end
		end
	end

	local monsterType = monsterName and MonsterType(monsterName)
	if monsterType and monsterType.bestiaryStars then
		local ok, stars = pcall(function()
			return monsterType:bestiaryStars()
		end)
		if ok and stars then
			return stars
		end
	end

	return 1
end

function SoulPit.isInside(pos)
	local a, b = SoulPit.zoneArea.fromPos, SoulPit.zoneArea.toPos
	return pos and pos.z == a.z and pos.x >= a.x and pos.x <= b.x and pos.y >= a.y and pos.y <= b.y
end

-- Preserve the original per-race storage values. The base key stores the
-- number of distinct entries after a one-time count of legacy unlocks.
SoulPit.masteryStorageBase = 18000000

function SoulPit.getMasteryKey(monsterName)
	local raceId = monsterName and Game.getSoulPitRaceId(monsterName) or 0
	return raceId > 0 and SoulPit.masteryStorageBase + raceId or nil
end

function SoulPit.hasMastery(player, raceId)
	return raceId and player:hasSoulPitMastery(raceId) or false
end

function SoulPit.getMasteryCount(player)
	return player:getSoulPitMasteryCount()
end

function SoulPit.clearConditions(player)
	for _, kind in ipairs({CONDITION_ROOTED, CONDITION_FEARED, CONDITION_POWERLESS, CONDITION_INTENSEHEX}) do
		player:removeCondition(kind, CONDITIONID_COMBAT, config.conditionSubId)
	end
end

function SoulPit.getMasterySettings()
	local get = configManager.getNumber
	local maximum = math.max(0, math.min(10000, get(configKeys.ANIMUS_MASTERY_MAXIMUM_BPS)))
	local initial = math.max(0, math.min(maximum, get(configKeys.ANIMUS_MASTERY_INITIAL_BPS)))
	local increment = math.max(0, math.min(maximum, get(configKeys.ANIMUS_MASTERY_INCREMENT_BPS)))
	local limit = math.max(0, math.min(0xFFFF, get(configKeys.ANIMUS_MASTERY_CREATURE_LIMIT)))
	return initial, increment, limit, maximum
end

function SoulPit.getMasteryRate(player)
	return player:getSoulPitMasteryRate()
end

function SoulPit.findSoulCoreId(monsterName)
	local variant = SoulPit.SoulCoresConfiguration.monsterVariationsSoulCore[monsterName:lower()]
	local item = ItemType(variant or (monsterName:lower() .. " soul core"))
	local id = item and item:getId() or 0
	return id > 0 and id or nil
end

local function append(pool, key, entry)
	if not pool[key] then pool[key] = {} end
	table.insert(pool[key], entry)
end

function SoulPit.getCatalog()
	if SoulPit.catalog then return SoulPit.catalog end
	local catalog = {byId = {}, byRace = {}, byClass = {}, byStars = {}, all = {}}
	local entries = CustomBestiary and CustomBestiary.monstersByRaceId
	if not entries then return catalog end
	for raceId, entry in pairs(entries) do
		local id = SoulPit.findSoulCoreId(entry.name)
		local item = id and ItemType(id)
		if item and item:getClientId() > 0 and MonsterType(entry.name) then
			local core = {id = id, raceId = raceId, name = entry.name, stars = entry.stars or 1,
				class = entry.class, occurrence = entry.occurrence, outfit = entry.outfit}
			catalog.byRace[raceId] = core
			local prior = catalog.byId[id]
			if not prior or raceId < prior.raceId then catalog.byId[id] = core end
		end
	end
	for _, core in pairs(catalog.byId) do
		table.insert(catalog.all, core)
		append(catalog.byStars, core.stars, core)
		if core.class and core.occurrence and core.occurrence >= 2 then append(catalog.byClass, core.class, core) end
	end
	SoulPit.catalog = catalog
	return catalog
end

function SoulPit.ownsItem(player, item)
	return item and item.isItem and item:isItem() and item:getTopParent() == player
end

function SoulPit.getCoreIds(entries)
	local ids = {}
	for i, entry in ipairs(entries or {}) do
		ids[i] = entry.id
	end
	return ids
end

function SoulPit.onTransformCore(player, item, target, direction)
	if not target or not target.isItem or not target:isItem() then return false end
	local catalog = SoulPit.getCatalog()
	local core = catalog.byId[target:getId()]
	if not core then return false end
	local candidates = catalog.byStars[math.max(0, math.min(5, core.stars + direction))]
	local special = direction > 0 and config.itemIds.ominousSoulCore or 0
	return Game.exchangeSoulPitCore(player, item, target, SoulPit.getCoreIds(candidates), special, config.drops.ominous)
end

function SoulPit.onFuseSoulCores(player, item, target)
	if item == target or item:getId() ~= target:getId() or item:getCount() ~= 1 then return false end
	local catalog = SoulPit.getCatalog()
	if not catalog.byId[item:getId()] then return false end
	return Game.exchangeSoulPitCore(player, item, target, SoulPit.getCoreIds(catalog.all))
end

-- Only common and uncommon creatures with a valid local Core support solo challenges.
function SoulPit.getSoulsealEntry(raceId)
    local core = SoulPit.getCatalog().byRace[raceId]
    if not core or (core.occurrence ~= 1 and core.occurrence ~= 2) then return nil end
    local cost = config.soulseals.costs[core.stars]
    if not cost or cost <= 0 then return nil end
    return core, cost
end

function SoulPit.buildSoulsealEntries(player)
    local entries = {}
    for raceId in pairs(SoulPit.getCatalog().byRace) do
        local core, cost = SoulPit.getSoulsealEntry(raceId)
        if core then
            entries[#entries + 1] = {raceId = raceId, name = core.name, outfit = core.outfit,
                stars = core.stars, cost = cost, mastered = SoulPit.hasMastery(player, raceId)}
        end
    end
    table.sort(entries, function(a, b)
        if a.mastered ~= b.mastered then return not a.mastered end
        if a.name ~= b.name then return a.name < b.name end
        return a.raceId < b.raceId
    end)
    return entries
end

-- Start a SoulPit encounter programmatically (without physical soul core item)
-- Used by the network soulseal fight handler.
function SoulPit.startEncounter(player, monsterName, sealCost)
	return Game.startSoulPitEncounter(player, monsterName, true, 0, sealCost)
end

-- ============================================
-- DEBUG / LOGGING
-- ============================================

function SoulPit.log(message)
	if logger and logger.info then
		logger.info(">> [Soulpit] " .. tostring(message))
	else
		print(">> [Soulpit] " .. tostring(message))
	end
end

return SoulPit
