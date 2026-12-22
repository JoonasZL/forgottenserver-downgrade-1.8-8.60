-- Experimental server-controlled PvP players.
--
-- The C++ feature flag serverPlayerBotsEnabled must also be true. Enable it
-- only in the isolated arena/laboratory until the regression tests pass.
local config = {
	-- Strategy (target selection, route changes and group coordination) stays
	-- deliberately slow. Survival and rune use have their own lightweight ticks
	-- below, so a 2 s decision does not make a bot wait 2 s to heal or attack.
	behaviorHoldMs = 1500,
	tacticalMoveInterval = 1500,
	retreatRetargetDelay = 5000,
	maxActiveBots = 200, -- Total across named bots, event bots and the managed population.
	-- Acao em lote do painel /bot. Cada clique tenta ativar apenas esta
	-- quantidade, em ordem de ID. Assim a carga pode ser aumentada gradualmente.
	bulkLogin = {
		maxActiveBots = 20,
		minimumLevel = 250,
		maximumLevel = 320,
		basicSkill = 80,
		paladinMagicLevel = 20,
		basicBackpackId = 2854,
	},
	loginOnStartup = false,
	-- Bring back, after a restart, the bots that were active when the server
	-- stopped (see persistActiveBots). Bots that were off stay off.
	restoreActiveOnStartup = true,
	-- Set false to permit configured bot characters without a guild. Guildless
	-- bots treat every other player as an enemy and can still receive personal
	-- frags when the corresponding server settings are enabled.
	requireGuild = true,
	-- PvP bots that can see one another coordinate their target selection. Once a
	-- target is chosen, keep that focus briefly so a group does not oscillate
	-- between enemies every decision tick.
	groupFocusLockMs = 4000,
	-- A target that has no normal path is ignored briefly. This prevents a bot
	-- from repeatedly selecting a creature behind an inaccessible wall while
	-- still allowing a later route/door change to make it eligible again.
	unreachableTargetCooldown = 8000,
	targetPathCheckInterval = 2000,
	routeNodeTimeout = 4000,
	autonomousStallTimeout = 4000,
	echoPortalItemId = 54133,
	echoPortalScanInterval = 1000,
	echoPortalStallTimeout = 4000,
	echoPortalRetryCooldown = 8000,
	mageManaRetreatThreshold = 10,
	mageManaResumePercent = 80,
	emergencyHealthRetreatThreshold = 35,
	emergencyHealthResumePercent = 85,
	retreatStallTimeout = 1500,
	-- Profiles are indexed by the root vocation returned by Vocation:getBase().
	-- Promotions and Black promotions therefore inherit the correct setup.
	vocationProfiles = {
		[1] = { -- Sorcerer
			mageManaRetreat = true,
			maintainManaShield = true,
			stancePolicy = "sorcerer",
			recovery = {
				{ type = "spell", words = "exura vita", resource = "health", belowPercent = 70, minLevel = 30 },
				{ type = "item", id = 23373, resource = "mana", belowPercent = 65 }, -- Ultimate Mana Potion
			},
			attacks = {
				{ words = "exori flam", minLevel = 14 },
				{ words = "exori vis", minLevel = 12 },
				{ words = "exori mort", minLevel = 16 },
				{ words = "exori gran flam", minLevel = 70 },
				{ words = "exori gran vis", minLevel = 80 },
				{ words = "exori max vis", minLevel = 100 },
				{ type = "item", id = 3155, charges = 100, minLevel = 8 }, -- Sudden Death Rune
			},
		},
		[2] = { -- Druid
			mageManaRetreat = true,
			maintainManaShield = true,
			stancePolicy = "druid",
			recovery = {
				{ type = "spell", words = "exura vita", resource = "health", belowPercent = 70, minLevel = 30 },
				{ type = "item", id = 23373, resource = "mana", belowPercent = 65 }, -- Ultimate Mana Potion
			},
			attacks = {
				{ words = "exori frigo", minLevel = 15 },
				{ words = "exori tera", minLevel = 13 },
				{ words = "exori moe ico", minLevel = 16 },
				{ words = "exori gran frigo", minLevel = 80 },
				{ words = "exori gran tera", minLevel = 70 },
				{ words = "exori max tera", minLevel = 90 },
				{ type = "item", id = 3155, charges = 100, minLevel = 8 }, -- Sudden Death Rune
			},
		},
		[3] = { -- Paladin
			stancePolicy = "paladin",
			recovery = {
				{ type = "spell", words = "exura gran san", resource = "health", belowPercent = 75, minLevel = 60 },
				{ type = "item", id = 23374, resource = "health", belowPercent = 70 }, -- Ultimate Spirit Potion
				{ type = "item", id = 23374, resource = "mana", belowPercent = 55 },
			},
			attacks = {
				{ words = "exori con", minLevel = 23 },
				{ words = "exori gran con", minLevel = 90 },
				{ words = "exori san", minLevel = 40 },
				{ words = "exori dir san", minLevel = 70 },
				{ words = "exori dir moe", minLevel = 60 },
			},
		},
		[4] = { -- Knight
			stancePolicy = "knight",
			recovery = {
				{ type = "spell", words = "exura med ico", resource = "health", belowPercent = 80, minLevel = 300 },
				{ type = "spell", words = "exura ico", resource = "health", belowPercent = 80, minLevel = 8 },
				{ type = "item", id = 23375, resource = "health", belowPercent = 80 }, -- Supreme Health Potion
			},
			attacks = {
				{ words = "exori ico", minLevel = 16 },
				{ words = "exori hur", minLevel = 28 },
				{ words = "exori", minLevel = 35, radius = 1 },
				{ words = "exori gran", minLevel = 90, radius = 1 },
				{ words = "exori mas", minLevel = 33, radius = 3 },
				{ words = "exori scu", minLevel = 30, radius = 1 },
				{ words = "exori ico scu", minLevel = 18 },
			},
		},
		[9] = { -- Monk
			stancePolicy = "monk",
			recovery = {
				{ type = "spell", words = "exura gran tio", resource = "health", belowPercent = 75, minLevel = 80 },
				{ type = "item", id = 23374, resource = "health", belowPercent = 70 }, -- Ultimate Spirit Potion
				{ type = "item", id = 23374, resource = "mana", belowPercent = 55 },
			},
			attacks = {
				{ words = "exori pug", minLevel = 14 },
				{ words = "exori nia", minLevel = 18 },
				{ words = "exori amp pug", minLevel = 30 },
				{ words = "exori gran mas nia", minLevel = 300, radius = 3 },
				{ words = "exori gran nia", minLevel = 125 },
				{ words = "exori gran pug", minLevel = 110 },
				{ words = "exori med pug", minLevel = 70, radius = 1 },
				{ words = "exori mas nia", minLevel = 60, radius = 1 },
			},
		},
	},
	routes = {
		-- PvP City is intentionally not a hand-written patrol. Bots explore safe
		-- destinations inside this envelope and share the stairs/holes/teleports
		-- they confirm while walking.
		["pvp city explorer"] = {
			name = "PvP City - Navegacao autonoma",
			type = "pvp",
			autonomous = {
				from = Position(123, 27, 5),
				to = Position(221, 75, 7),
				-- 123,27,7 is the map boundary only. Bots restart from the
				-- established PvP City/temple entry when navigation gets stuck.
				restartPosition = Position(155, 55, 7),
				transitionEveryMs = 18000,
				stuckRescueMs = 60000,
			},
			nodes = {},
		},
		["pvp city 1"] = {
			name = "PvP City - Rota 1",
			type = "pvp",
			combatStartIndex = 3,
			nodes = {
				{ position = Position(155, 60, 7) },
				{ random = {
					Position(151, 61, 7),
					Position(155, 63, 7),
					Position(162, 62, 7),
				} },
				{ position = Position(163, 57, 7), transitionToZ = 6, itemId = 22566 },
				{ position = Position(160, 51, 6), transitionToZ = 5, itemId = 1977 },
				{ position = Position(166, 49, 5) },
				{ position = Position(160, 50, 5) },
				{ position = Position(160, 51, 5), transitionToZ = 6, itemId = 566 },
				{ position = Position(169, 51, 6) },
				{ position = Position(173, 44, 6) },
				{ position = Position(172, 36, 6) },
				{ position = Position(164, 30, 6) },
				{ position = Position(163, 27, 6) },
				{ position = Position(163, 26, 6), transitionToZ = 7, itemId = 411 },
				{ position = Position(152, 34, 7) },
				{ position = Position(141, 42, 7) },
				{ position = Position(139, 45, 7) },
				{ position = Position(139, 44, 7), transitionToZ = 6, itemId = 5258 },
				{ position = Position(142, 52, 6) },
				{ position = Position(138, 64, 6) },
				{ position = Position(138, 65, 6), transitionToZ = 7, itemId = 469 },
				{ position = Position(135, 67, 7) },
				{ position = Position(134, 67, 7), transitionToZ = 6, itemId = 1978 },
				{ position = Position(120, 69, 6) },
				{ position = Position(134, 67, 6), transitionToZ = 7 },
				{ position = Position(149, 62, 7) },
			},
		},
		["pvp city 2"] = {
			name = "PvP City - Rota 2",
			type = "pvp",
			combatStartIndex = 1,
			nodes = {
				{ position = Position(151, 55, 7) },
				{ position = Position(139, 54, 7) },
				{ position = Position(131, 56, 7) },
				{ position = Position(118, 61, 7) },
				{ position = Position(127, 63, 7) },
				{ position = Position(144, 62, 7) },
				{ position = Position(151, 61, 7) },
			},
		},
		["hunt inicial"] = {
			name = "Hunt Inicial",
			type = "hunt",
			allowRetaliation = true,
			combatStartIndex = 1,
			nodes = {
				{ position = Position(151, 56, 7), transitionToZ = 8 },
				{ position = Position(152, 61, 8) },
				{ position = Position(153, 67, 8) },
				{ position = Position(153, 71, 8) },
				{ position = Position(160, 75, 8) },
				{ position = Position(164, 71, 8) },
				{ position = Position(164, 65, 8) },
				{ position = Position(165, 60, 8) },
				{ position = Position(155, 58, 8) },
				{ position = Position(151, 56, 8), transitionToZ = 7 },
				{ position = Position(157, 51, 7), transitionToZ = 5 },
				{ position = Position(32235, 32181, 5), transition = true },
				{ position = Position(2770, 5393, 5) },
				{ position = Position(2767, 5402, 5) },
				{ position = Position(2767, 5410, 5) },
				{ position = Position(2762, 5416, 5) },
				{ position = Position(2751, 5418, 5) },
				{ position = Position(2744, 5409, 5) },
				{ position = Position(2744, 5400, 5) },
				{ position = Position(2752, 5398, 5) },
				{ position = Position(2759, 5397, 5) },
				{ position = Position(2768, 5390, 5), transition = true },
				{ position = Position(32233, 32181, 5), transition = true },
				{ position = Position(2687, 5412, 5) },
				{ position = Position(2689, 5416, 5) },
				{ position = Position(2699, 5421, 5) },
				{ position = Position(2708, 5415, 5) },
				{ position = Position(2711, 5402, 5) },
				{ position = Position(2706, 5394, 5) },
				{ position = Position(2700, 5387, 5) },
				{ position = Position(2690, 5389, 5) },
				{ position = Position(2682, 5397, 5) },
				{ position = Position(2682, 5407, 5) },
				{ position = Position(2687, 5411, 5) },
				{ position = Position(2694, 5405, 5), transition = true },
				{ position = Position(32243, 32181, 5), transition = true },
				{ position = Position(2857, 5399, 5) },
				{ position = Position(2858, 5389, 5), transition = true },
				{ position = Position(32243, 32173, 5), transition = true },
				{ position = Position(3070, 5253, 5) },
				{ position = Position(3070, 5248, 5), transition = true },
				{ position = Position(32239, 32184, 5), transitionToZ = 7 },
				{ position = Position(146, 54, 7) },
				{ position = Position(139, 55, 7) },
				{ position = Position(124, 56, 7) },
				{ position = Position(118, 56, 7), transitionToZ = 6 },
				{ position = Position(119, 53, 6), transitionToZ = 5 },
				{ position = Position(120, 55, 5), pauseMs = 60000 },
				{ position = Position(122, 50, 5), transitionToZ = 7 },
				{ position = Position(155, 60, 7) },
			},
		},
		-- Rota temporaria usada exclusivamente pelo Castle Arena. Os bots sao
		-- colocados diretamente na ante-sala (1114,329,4), escolhem um dos quatro
		-- teleportes de entrada e passam a patrulhar a arena toda, retornando
		-- frequentemente ao objetivo central.
		["castle arena"] = {
			name = "Castle Arena",
			type = "pvp",
			-- Os dois primeiros nos existem apenas para atravessar um dos
			-- teleportes. Depois da chegada na arena, nunca volte para a ante-sala.
			loopFromIndex = 3,
			nodes = {
				{ position = Position(1114, 329, 4) },
				{
					random = { Position(1111, 326, 4), Position(1113, 326, 4), Position(1115, 326, 4), Position(1117, 326, 4) },
					transition = true,
					-- Os quatro teleportes podem deixar o bot em pontos diferentes
					-- da arena externa. Assim que ele cair em qualquer ponto valido
					-- dela, a proxima rota o conduz para a patrulha interna/centro.
					arrivalArea = { from = Position(1010, 265, 4), to = Position(1057, 318, 4) },
				},
				-- Patrulha ampla: cantos e laterais da area de batalha.
				{ random = { Position(1018, 274, 4), Position(1027, 276, 4), Position(1039, 275, 4), Position(1048, 282, 4) } },
				-- Centro: objetivo, alavanca ou Emperium.
				{ random = { Position(1031, 290, 4), Position(1034, 290, 4), Position(1030, 293, 4), Position(1036, 293, 4) } },
				{ random = { Position(1048, 294, 4), Position(1045, 307, 4), Position(1038, 312, 4), Position(1027, 312, 4) } },
				{ random = { Position(1031, 294, 4), Position(1034, 294, 4), Position(1032, 301, 4), Position(1035, 297, 4) } },
				-- Duas passagens seguidas pelo centro tornam a disputa do dominio
				-- mais frequente que a volta aos extremos da arena.
				{ random = { Position(1032, 306, 4), Position(1032, 301, 4), Position(1035, 297, 4), Position(1033, 293, 4) } },
				{ random = { Position(1018, 305, 4), Position(1018, 291, 4), Position(1023, 282, 4), Position(1044, 285, 4) } },
				{ random = { Position(1031, 290, 4), Position(1034, 294, 4), Position(1031, 297, 4), Position(1036, 293, 4) } },
			},
		},
	},
	routeGroups = {
		["pvp city"] = {
			name = "PvP City",
			variants = { "pvp city explorer" },
		},
	},
	bots = {
		{ name = "Laurindo", spawn = Position(155, 55, 7), instanceId = 0, routeName = "pvp city" },
		{ name = "Coringa", spawn = Position(155, 55, 7), instanceId = 0, routeName = "pvp city" },
		{ name = "Mlk Insano", spawn = Position(155, 55, 7), instanceId = 0, routeName = "pvp city" },
		{ name = "Poland", spawn = Position(155, 55, 7), instanceId = 0, routeName = "pvp city" },
		{ name = "Spider Mano", spawn = Position(155, 55, 7), instanceId = 0, routeName = "pvp city" },
		{ name = "Thor", spawn = Position(155, 55, 7), instanceId = 0, routeName = "pvp city" },
	}
}

local activeBots = {}
-- Set only while a Castle round is active. It lets an administrator add a
-- guilded bot manually during the battle without exposing the arena route as
-- a normal, permanent patrol.
local castleArenaMode = nil
local joinCastleArenaBot

-- Active bots survive a restart. The list is rewritten only when a bot is turned
-- on or off, changes route or pause state, or leaves the native scheduler; it is
-- stored in the KV, which the SaveManager writes with the hourly save and at
-- shutdown. Removals done by onShutdown itself and steps of a running restore do
-- not rewrite it. Bots loaded only for a Castle round stay out, as they are logged
-- out when the round ends.
local BOT_RESTORE_SCOPE, BOT_RESTORE_KEY = "server-player-bots", "active"
local MANAGED_ACCOUNT, MANAGED_ENABLED_KEY = "baiak_world_bots", "managed-enabled"
local MANUAL_BATCH_LIMIT = 50
local RESTORABLE_ROUTES = { ["pvp city"] = true, ["pvp city explorer"] = true }
local botRestore = { shuttingDown = false, restoring = false, stepMs = 200, startDelayMs = 5000 }

local function botRestoreStore()
	if not kv or not kv.scoped then
		return nil
	end
	return kv.scoped(BOT_RESTORE_SCOPE)
end

local function persistActiveBots()
	if botRestore.shuttingDown or botRestore.restoring then
		return
	end
	local store = botRestoreStore()
	if not store then
		return
	end
	local lines = {}
	for _, entry in pairs(activeBots) do
		local restore = entry.castleRestore
		if not entry.definition.managed and not (restore and restore.autoActivated) then
			local routeName = (restore and restore.configuredRouteName) or entry.configuredRouteName or ""
			local paused = restore and restore.routePaused or (not restore and entry.routePaused)
			lines[#lines + 1] = table.concat({ entry.definition.name, routeName, paused and "1" or "0" }, "\t")
		end
	end
	table.sort(lines)
	store:set(BOT_RESTORE_KEY, table.concat(lines, "\n"))
end

local botDeath = CreatureEvent("ServerPlayerBotDeath")
function botDeath.onDeath(player)
	if not player or not player:isServerControlled() then
		return true
	end
	for _, entry in pairs(activeBots) do
		if entry.id == player:getId() then
			entry.pendingDeathRestart = true
			break
		end
	end
	return true
end
botDeath:type("death")
botDeath:register()

local function findBotIndex(identifier)
	local number = tonumber(identifier)
	if number and number % 1 == 0 and config.bots[number] then
		return number
	end

	local searchedName = tostring(identifier or ""):lower():gsub("^%s*(.-)%s*$", "%1")
	for index, definition in ipairs(config.bots) do
		if definition.name:lower() == searchedName then
			return index
		end
	end
	return nil
end
local missingRouteApiLogged = false
local resolveRoute
local navigationCache = {
	builtAt = 0,
	transitionsByFloor = {},
	validCount = 0,
	invalidCount = 0,
}
-- Shared, runtime-only knowledge for the autonomous PvP City. Static
-- candidates are rebuilt from the map at startup; a candidate becomes a
-- confirmed link only after a bot has actually crossed it.
local pvpCityNavigation = {
	scanned = false,
	candidatesByFloor = {},
	confirmedByFloor = {},
	candidateKeys = {},
	confirmedKeys = {},
}

local function positionKey(position)
	return ("%d:%d:%d"):format(position.x, position.y, position.z)
end

-- Preserve a path while its purpose and destination are unchanged. A new
-- intent explicitly replaces an old path, including a patrol interrupted by
-- combat or an emergency. The core otherwise keeps the active walk list.
local function walkWithIntent(bot, kind, destination, enterDestination)
	if not destination then return false, false end
	return bot:serverBotWalkWithIntent(kind, destination, enterDestination)
end

local function setBehavior(entry, behavior, force)
	local now = os.mtime()
	if entry.behavior == behavior then return true end
	if not force and now < (entry.behaviorUntil or 0) then return false end
	entry.behavior = behavior
	entry.behaviorUntil = now + config.behaviorHoldMs
	return true
end

-- Combat positioning and emergency fallback must never step into a portal or
-- an unplanned floor change; normal route transitions are handled separately.
local function isSafeTacticalTile(bot, position)
	local tile = Tile(position)
	if not tile or tile:hasFlag(TILESTATE_PROTECTIONZONE) or tile:hasFlag(TILESTATE_NOPVPZONE)
		or not tile:isWalkable() or (bot and tile:queryAdd(bot) ~= RETURNVALUE_NOERROR) then return false end
	local function changesLocation(item)
		if not item then return false end
		local itemType = ItemType(item:getId())
		return (type(item.getDestination) == "function" and item:getDestination() ~= nil)
			or (type(itemType.getFloorChange) == "function" and itemType:getFloorChange() ~= 0)
	end
	if changesLocation(tile:getGround()) then return false end
	for _, item in ipairs(tile:getItems() or {}) do
		if changesLocation(item) then return false end
	end
	return true
end

local function isInsideAutonomousBounds(position, autonomous)
	return position and autonomous and position.x >= autonomous.from.x and position.x <= autonomous.to.x
		and position.y >= autonomous.from.y and position.y <= autonomous.to.y
		and position.z >= autonomous.from.z and position.z <= autonomous.to.z
end

local function addPvPCityCandidate(position, itemId, destination)
	local key = positionKey(position)
	if pvpCityNavigation.candidateKeys[key] then
		return
	end
	pvpCityNavigation.candidateKeys[key] = true
	pvpCityNavigation.candidatesByFloor[position.z] = pvpCityNavigation.candidatesByFloor[position.z] or {}
	table.insert(pvpCityNavigation.candidatesByFloor[position.z], {
		position = Position(position.x, position.y, position.z),
		itemId = itemId,
		destination = destination and Position(destination.x, destination.y, destination.z) or nil,
	})
end

local function rememberPvPCityTransition(fromPosition, toPosition, itemId)
	if not fromPosition or not toPosition then
		return
	end
	local key = positionKey(fromPosition) .. ">" .. positionKey(toPosition)
	if pvpCityNavigation.confirmedKeys[key] then
		return
	end
	pvpCityNavigation.confirmedKeys[key] = true
	pvpCityNavigation.confirmedByFloor[fromPosition.z] = pvpCityNavigation.confirmedByFloor[fromPosition.z] or {}
	table.insert(pvpCityNavigation.confirmedByFloor[fromPosition.z], {
		position = Position(fromPosition.x, fromPosition.y, fromPosition.z),
		to = Position(toPosition.x, toPosition.y, toPosition.z),
		toZ = toPosition.z,
		itemId = itemId,
	})
	logger.info(
		"[ServerPlayerBots] PvP City learned transition %d,%d,%d -> %d,%d,%d.",
		fromPosition.x, fromPosition.y, fromPosition.z, toPosition.x, toPosition.y, toPosition.z
	)
end

local function scanPvPCityNavigation(route)
	local autonomous = route and route.autonomous
	if not autonomous or pvpCityNavigation.scanned then
		return
	end

	local candidates = 0
	for z = autonomous.from.z, autonomous.to.z do
		for y = autonomous.from.y, autonomous.to.y do
			for x = autonomous.from.x, autonomous.to.x do
				local position = Position(x, y, z)
				local tile = Tile(position)
				if tile then
					local function inspectTransitionItem(item)
						if not item then
							return
						end
						local itemType = ItemType(item:getId())
						local floorChange = type(itemType.getFloorChange) == "function"
							and itemType:getFloorChange() or 0
						local destination = type(item.getDestination) == "function"
							and item:getDestination() or nil
						-- Teleports are deliberately excluded from this patrol. They often
						-- lead to quests, rooms or one-way destinations outside PvP City.
						-- Stairs and holes have floor-change metadata and are safe to learn.
						if floorChange ~= 0 and not destination then
							addPvPCityCandidate(position, item:getId(), destination)
							candidates = candidates + 1
						end
					end
					-- Floor-change flags are commonly carried by the ground itself,
					-- while teleports live in the ordinary item list; inspect both.
					inspectTransitionItem(tile:getGround())
					for _, item in ipairs(tile:getItems() or {}) do
						inspectTransitionItem(item)
					end
				end
			end
		end
	end
	pvpCityNavigation.scanned = true
	logger.info("[ServerPlayerBots] PvP City navigation scanned: %d stair/hole/teleport candidate(s).", candidates)
end

local function rebuildNavigationCache()
	local cache = {
		builtAt = os.time(),
		transitionsByFloor = {},
		validCount = 0,
		invalidCount = 0,
	}
	local seen = {}

	for routeName, route in pairs(config.routes) do
		for index, node in ipairs(route.nodes) do
			if node.position and node.transitionToZ then
				local position = node.position
				local key = ("%d:%d:%d:%d"):format(position.x, position.y, position.z, node.transitionToZ)
				if not seen[key] then
					seen[key] = true
					local tile = Tile(position)
					local itemValid = tile and (not node.itemId or tile:getItemById(node.itemId))
					if itemValid then
						cache.transitionsByFloor[position.z] = cache.transitionsByFloor[position.z] or {}
						cache.transitionsByFloor[position.z][#cache.transitionsByFloor[position.z] + 1] = {
							position = Position(position.x, position.y, position.z),
							toZ = node.transitionToZ,
							itemId = node.itemId,
							routeName = routeName,
							routeIndex = index,
						}
						cache.validCount = cache.validCount + 1
					else
						cache.invalidCount = cache.invalidCount + 1
						logger.warn(
							"[ServerPlayerBots] Navigation cache ignored stale transition %s point%s at %d,%d,%d (route %s, point %d).",
							node.transitionToZ < position.z and "up" or "down",
							node.itemId and (" item " .. node.itemId) or "",
							position.x, position.y, position.z, routeName, index
						)
					end
				end
			end
		end
	end

	navigationCache = cache
	logger.info(
		"[ServerPlayerBots] Navigation cache rebuilt: %d valid transition(s), %d stale transition(s).",
		cache.validCount, cache.invalidCount
	)
	return cache
end

local function ensureNavigationCache()
	if navigationCache.builtAt == 0 then
		rebuildNavigationCache()
	end
	return navigationCache
end

local function findTransitionNear(position, destinationZ, radius)
	local transitions = ensureNavigationCache().transitionsByFloor[position.z] or {}
	local best
	local bestDistance = math.huge
	for _, transition in ipairs(transitions) do
		local distance = position:getDistance(transition.position)
		if transition.toZ == destinationZ and distance <= radius and distance < bestDistance then
			best = transition
			bestDistance = distance
		end
	end
	return best
end

local function guildId(player)
	local guild = player and player:getGuild()
	return guild and guild:getId() or 0
end

local function isAlly(bot, other)
	local ownGuild = guildId(bot)
	return ownGuild ~= 0 and ownGuild == guildId(other)
end

local validPlayerEnemy = Game.isServerBotPlayerTarget
local validMonsterEnemy = Game.isServerBotMonsterTarget

local function isTargetVisibleToBot(bot, target)
	if not target then
		return false
	end
	local from = bot:getPosition()
	local to = target:getPosition()
	return from.z == to.z and math.abs(from.x - to.x) <= 8 and math.abs(from.y - to.y) <= 6
end

local function rememberVisibleTarget(bot, entry, target)
	if not isTargetVisibleToBot(bot, target) then
		return
	end
	local position = target:getPosition()
	entry.targetMemory = {
		id = target:getId(),
		position = Position(position.x, position.y, position.z),
		seenAt = os.mtime(),
	}
end

local function inferTargetTransition(entry, target)
	local memory = entry.targetMemory
	if not memory or not target or target:getId() ~= memory.id or os.mtime() - memory.seenAt > 3000 then
		return
	end

	local currentPosition = target:getPosition()
	if currentPosition.z == memory.position.z then
		return
	end

	local transition = findTransitionNear(memory.position, currentPosition.z, 2)
	if transition then
		entry.transitionChase = {
			position = Position(transition.position.x, transition.position.y, transition.position.z),
			toZ = transition.toZ,
			targetId = memory.id,
			expiresAt = os.mtime() + 12000,
		}
	end
end

local function followRememberedTransition(bot, entry)
	local chase = entry.transitionChase
	if not chase then
		return false
	end
	local now = os.mtime()
	local position = bot:getPosition()
	if now >= chase.expiresAt then
		entry.transitionChase = nil
		return false
	end
	if position.z == chase.toZ then
		entry.transitionChase = nil
		entry.targetMemory = nil
		return false
	end
	if position.z ~= chase.position.z then
		entry.transitionChase = nil
		return false
	end

	walkWithIntent(bot, "chase-transition", chase.position, true)
	return true
end

local function isTargetOnCooldown(entry, candidate)
	return Game.isServerBotTargetOnCooldown(entry.id, candidate:getId())
end

local function lockedPvpTarget(bot, entry)
	local lock = entry.groupFocusLock
	if not lock then
		return nil
	end
	if os.mtime() >= lock.expiresAt then
		entry.groupFocusLock = nil
		return nil
	end

	local target = Creature(lock.targetId)
	if validPlayerEnemy(bot, target) and isTargetVisibleToBot(bot, target) and not isTargetOnCooldown(entry, target) then
		return target
	end
	entry.groupFocusLock = nil
	return nil
end

local function lockPvpTarget(entry, target)
	-- Human duels are assigned afresh by the native local limit.
	if not target:isServerControlled() then
		entry.groupFocusLock = nil
		return
	end
	entry.groupFocusLock = {
		targetId = target:getId(),
		expiresAt = os.mtime() + config.groupFocusLockMs,
	}
end

local function rejectUnreachableTarget(bot, entry, target, reason)
	if target then
		Game.setServerBotTargetCooldown(entry.id, target:getId(), config.unreachableTargetCooldown)
	end
end

local function choosePvpTarget(bot, entry, opponent, focusTarget)
	if focusTarget and not isTargetOnCooldown(entry, focusTarget) then
		lockPvpTarget(entry, focusTarget)
		return focusTarget
	end

	local lockedTarget = lockedPvpTarget(bot, entry)
	if lockedTarget then
		return lockedTarget
	end

	if opponent and isTargetOnCooldown(entry, opponent) then
		local _, nextOpponent = Game.getServerBotPvpChoices(bot)
		opponent = nextOpponent
	end
	if opponent then
		lockPvpTarget(entry, opponent)
		return opponent
	end
	return Game.getServerBotMonsterTarget(bot)
end

-- Revisit consensus during combat as well, rather than waiting for the old
-- opponent to die. Runs only on the existing strategic tick, never on each SD.
local function synchronizePvpFocus(bot, entry, target, focus)
	if not focus or focus == target then
		return target
	end
	if type(bot.canServerBotReachTarget) == "function" and not bot:canServerBotReachTarget(focus) then
		rejectUnreachableTarget(bot, entry, focus, "group focus has no path")
		return target
	end
	if not bot:setServerBotTarget(focus) then
		rejectUnreachableTarget(bot, entry, focus, "group focus assignment rejected")
		return bot:getTarget()
	end
	lockPvpTarget(entry, focus)
	entry.nextTargetPathCheckAt = os.mtime() + config.targetPathCheckInterval
	entry.targetMemory = nil
	entry.transitionChase = nil
	Game.clearServerBotWalkIntent(entry.id)
	entry.nextTacticalMoveAt = 0
	return focus
end

local function chooseHuntTarget(bot, entry)
	local retaliator = bot:getRecentServerBotPlayerAttacker(10000)
	if entry.route.allowRetaliation ~= false and validPlayerEnemy(bot, retaliator) and not isTargetOnCooldown(entry, retaliator) then
		entry.retaliationTargetId = retaliator:getId()
		return retaliator
	end

	return Game.getServerBotMonsterTarget(bot)
end

local function resolveRouteNode(entry)
	local route = entry.route
	local node = route and route.nodes[entry.routeIndex or 1]
	if not node then
		return nil
	end
	if node.random then
		entry.randomRouteNodes = entry.randomRouteNodes or {}
		if not entry.randomRouteNodes[entry.routeIndex] then
			entry.randomRouteNodes[entry.routeIndex] = node.random[math.random(#node.random)]
		end
		-- Preserve transition metadata on randomized nodes. The Castle entry
		-- teleport is random, but it still needs its arrival-area validation.
		local resolved = {}
		for key, value in pairs(node) do
			resolved[key] = value
		end
		resolved.position = entry.randomRouteNodes[entry.routeIndex]
		return resolved
	end
	return node
end

local function advanceRoute(entry)
	local completedNode = entry.route and entry.route.nodes[entry.routeIndex or 1]
	if completedNode and completedNode.pauseMs then
		entry.routeWaitUntil = os.mtime() + completedNode.pauseMs
	end
	entry.routeIndex = (entry.routeIndex or 1) + 1
	if entry.routeIndex > #entry.route.nodes then
		entry.routeIndex = entry.route.loopFromIndex or 1
		entry.randomRouteNodes = {}
	end
	entry.nextRouteWalkAt = 0
	entry.routeNodeStartedAt = 0
	entry.routeFailureCount = 0
	entry.routeStalledTicks = 0
end

local function copyPosition(position)
	return Position(position.x, position.y, position.z)
end

-- Find an actual stair/hole used by the active route on the bot's current
-- floor. Using route nodes (instead of a remembered landing square) matters:
-- the landing square is often already occupied after a floor change and
-- walking to it again cannot trigger the reverse transition.
local function findNearestRouteTransition(route, position, destinationZ)
	if not route or not route.nodes then
		return nil
	end

	local best
	local bestDistance = math.huge
	if route.autonomous then
		for _, transition in ipairs(pvpCityNavigation.confirmedByFloor[position.z] or {}) do
			if not destinationZ or transition.toZ == destinationZ then
				local distance = position:getDistance(transition.position)
				if distance < bestDistance then
					best = {
						position = copyPosition(transition.position),
						toZ = transition.toZ,
					}
					bestDistance = distance
				end
			end
		end
		-- A fleeing bot cannot wait for a previously confirmed link: the first
		-- emergency may happen before any patrol has crossed a stair. Candidates
		-- are scanned only from real floor-change tiles (teleports are excluded).
		if best then
			return best
		end
		for _, transition in ipairs(not destinationZ and (pvpCityNavigation.candidatesByFloor[position.z] or {}) or {}) do
			local distance = position:getDistance(transition.position)
			if distance < bestDistance then
				best = {
					position = copyPosition(transition.position),
					toZ = transition.toZ,
				}
				bestDistance = distance
			end
		end
		return best
	end

	for _, node in ipairs(route.nodes) do
		if node.transitionToZ and node.position and node.position.z == position.z
			and (not destinationZ or node.transitionToZ == destinationZ) then
			local distance = position:getDistance(node.position)
			if distance < bestDistance then
				best = {
					position = copyPosition(node.position),
					toZ = node.transitionToZ,
				}
				bestDistance = distance
			end
		end
	end
	return best
end

local function restartRoute(entry, selectRouteVariant)
	if selectRouteVariant and resolveRoute and entry.configuredRouteName then
		local route, selectedRouteName = resolveRoute(entry.configuredRouteName)
		if route then
			entry.route = route
			entry.routeName = selectedRouteName
		end
	end
	entry.routeIndex = 1
	entry.randomRouteNodes = {}
	entry.nextRouteWalkAt = 0
	entry.leftSpawn = false
	entry.lastFailedRouteIndex = nil
	entry.lastRoutePosition = nil
	entry.routeStalledTicks = 0
	entry.routeNodeStartedAt = 0
	entry.routeFailureCount = 0
	Game.clearServerBotTargetCooldowns(entry.id)
	entry.retaliationTargetId = nil
	entry.routeWaitUntil = 0
	entry.echoPortalPosition = nil
	entry.echoPortalLastPosition = nil
	entry.echoPortalStalledAt = 0
	entry.autoNavigation = nil
	entry.survivalRetreatState = nil
	Game.clearServerBotWalkIntent(entry.id)
	entry.behavior = "patrol"
	entry.behaviorUntil = 0
	Game.resetServerBotCombatCooldowns(entry.id)
end

local function recordRouteRecovery(bot, entry, detail)
	-- Path failures are expected in crowded routes. Recovery is deliberately
	-- silent so normal bot navigation does not pollute the server console.
end

local function skipUnreachableRouteNode(bot, entry, position)
	local skippedIndex = entry.routeIndex
	local failedNode = resolveRouteNode(entry)

	-- A floor transition is a mandatory link in the route. Searching for any
	-- later waypoint with the same Z used to jump from point 3 to 14 (or 22 to
	-- 25), silently discarding the entire section between both stairs. Restart
	-- the route instead, allowing pathing/crowding to clear without corrupting
	-- the route's floor sequence.
	if failedNode and (failedNode.transitionToZ or failedNode.transition) then
		restartRoute(entry)
		recordRouteRecovery(
			bot, entry,
			("transition point %d could not be entered; route restarted"):format(skippedIndex)
		)
		return
	end

	-- A normal waypoint may be skipped only to its immediate successor and
	-- only if that successor remains on the current floor. This is the cavebot
	-- style recovery requested for an obstructed stack, without large jumps.
	advanceRoute(entry)
	local nextNode = resolveRouteNode(entry)
	if nextNode and nextNode.position and nextNode.position.z == position.z then
		recordRouteRecovery(
			bot, entry,
			("blocked point %d skipped to point %d on floor %d"):format(skippedIndex, entry.routeIndex, position.z)
		)
		return
	end

	restartRoute(entry)
	recordRouteRecovery(
		bot, entry,
		("point %d could not be skipped safely; route restarted"):format(skippedIndex)
	)
end

local function choosePvPCityPatrolPosition(autonomous, current, bot)
	for attempt = 1, 24 do
		-- Prefer a nearby tile before exploring farther away. The native path
		-- finder has a 50-SQM search bound; walls and portals are never goals.
		local near = attempt <= 8
		local candidate = Position(
			math.random(near and math.max(autonomous.from.x, current.x - 12) or autonomous.from.x,
				near and math.min(autonomous.to.x, current.x + 12) or autonomous.to.x),
			math.random(near and math.max(autonomous.from.y, current.y - 12) or autonomous.from.y,
				near and math.min(autonomous.to.y, current.y + 12) or autonomous.to.y),
			current.z
		)
		if current:getDistance(candidate) > 1 and current:getDistance(candidate) <= 45
			and isSafeTacticalTile(bot, candidate) then
			return candidate
		end
	end
	return nil
end

local function rejectPvPCityTransition(navigation, position, now)
	local rejected = navigation.rejectedTransitions or {}
	navigation.rejectedTransitions = rejected
	local key = positionKey(position)
	local count, oldestKey, oldestAt = 0, nil, math.huge
	for id, expiresAt in pairs(rejected) do
		if expiresAt <= now then rejected[id] = nil
		else
			count = count + 1
			if expiresAt < oldestAt then oldestKey, oldestAt = id, expiresAt end
		end
	end
	if not rejected[key] and count >= 16 then rejected[oldestKey] = nil end
	rejected[key] = now + 60000
end

local function choosePvPCityTransition(current, navigation)
	local choices = {}
	local rejected = navigation.rejectedTransitions or {}
	local now = os.mtime()
	for key, expiresAt in pairs(rejected) do if expiresAt <= now then rejected[key] = nil end end
	-- Prefer the nearest few exits instead of a remote stair behind the walls.
	for _, candidate in ipairs(pvpCityNavigation.candidatesByFloor[current.z] or {}) do
		local distance = current:getDistance(candidate.position)
		if distance <= 45 and not rejected[positionKey(candidate.position)] then
			local at = #choices + 1
			for i, option in ipairs(choices) do if distance < option.distance then at = i; break end end
			if at <= 3 then
				table.insert(choices, at, {candidate = candidate, distance = distance})
				if #choices > 3 then table.remove(choices) end
			end
		end
	end
	return #choices > 0 and choices[math.random(#choices)].candidate or nil
end

-- Outside the city, keep one small patrol around the actual landing position.
-- Never scan the map, reuse the city stair list, or walk to another floor.
local function followLocalPatrol(bot, navigation, position, now)
	local home = navigation.home
	if not home or home.z ~= position.z or home:getDistance(position) > 24 then
		home = copyPosition(position)
		navigation.home = home
		navigation.patrolTarget = nil
		navigation.retryAt = nil
	end
	if now < (navigation.retryAt or 0) then return true end
	local target = navigation.patrolTarget
	if not target or position:getDistance(target) <= 1 then
		target = nil
		for attempt = 1, 12 do
			local origin = attempt <= 8 and home or position
			local radius = attempt <= 8 and 9 or 3
			local x, y = origin.x + math.random(-radius, radius), origin.y + math.random(-radius, radius)
			if x > 0 and y > 0 and x < 65535 and y < 65535 then
				local dest = Position(x, y, position.z)
				local tile = Tile(dest)
				if tile and not tile:getHouse() and position:getDistance(dest) > 1
					and isSafeTacticalTile(bot, dest) and position:isSightClear(dest, true) then
					target = dest
					break
				end
			end
		end
		navigation.patrolTarget = target
	end
	if target then
		local started, blocked = walkWithIntent(bot, "patrol", target, false)
		if started or blocked then return true end
	end
	navigation.patrolTarget = nil
	navigation.retryAt = now + 750
	return true
end

local function followAutonomousPvPCity(bot, entry)
	local route = entry.route
	local autonomous = route and route.autonomous
	if not autonomous then
		return false
	end
	if type(bot.serverBotWalkTo) ~= "function" then
		return false
	end

	scanPvPCityNavigation(route)
	local position = bot:getPosition()
	entry.autoNavigation = entry.autoNavigation or {}
	local navigation = entry.autoNavigation
	local now = os.mtime()
	if navigation.lastPosition and position == navigation.lastPosition then
		navigation.stalledSince = navigation.stalledSince or now
		if now - navigation.stalledSince >= config.autonomousStallTimeout then
			-- Force one fresh A* calculation rather than preserving a stale
			-- auto-walk list forever after a crowded/blocked passage.
			bot:stopWalk()
			if navigation.transitionAttempt and not navigation.transitionAttempt.temporarilyBlocked then
				rejectPvPCityTransition(navigation, navigation.transitionAttempt.from, now)
			end
			navigation.patrolTarget = nil
			navigation.transitionAttempt = nil
			navigation.stalledSince = now
			return true
		end
	else
		navigation.lastPosition = copyPosition(position)
		navigation.stalledSince = nil
	end
	if not isInsideAutonomousBounds(position, autonomous) then
		return followLocalPatrol(bot, navigation, position, now)
	end
	local attempt = navigation.transitionAttempt
	if attempt then
		local crossed = position.z ~= attempt.from.z
			or (attempt.destination and position:getDistance(attempt.destination) <= 1)
		if crossed then
			rememberPvPCityTransition(attempt.from, position, attempt.itemId)
			navigation.transitionAttempt = nil
			navigation.patrolTarget = nil
			navigation.nextTransitionAt = now + math.random(autonomous.transitionEveryMs, autonomous.transitionEveryMs * 2)
			return true
		end
		if now < attempt.expiresAt then
			local started, blocked = walkWithIntent(bot, "transition", attempt.from, true)
			attempt.temporarilyBlocked = blocked
			if not started and not blocked then
				rejectPvPCityTransition(navigation, attempt.from, now)
				navigation.transitionAttempt = nil
				navigation.nextTransitionAt = now + 1000
			end
			return true
		end
		if not attempt.temporarilyBlocked then rejectPvPCityTransition(navigation, attempt.from, now) end
		-- A floor-change-looking decoration that did not move the bot is harmless,
		-- but it must not trap the whole patrol in repeated attempts.
		navigation.transitionAttempt = nil
		navigation.nextTransitionAt = now + autonomous.transitionEveryMs
	end

	if now >= (navigation.nextTransitionAt or 0) then
		local transition = choosePvPCityTransition(position, navigation)
		if transition then
			navigation.transitionAttempt = {
				from = Position(transition.position.x, transition.position.y, transition.position.z),
				itemId = transition.itemId,
				destination = transition.destination,
				expiresAt = now + 8000,
			}
			local started, blocked = walkWithIntent(bot, "transition", transition.position, true)
			navigation.transitionAttempt.temporarilyBlocked = blocked
			if not started and not blocked then
				rejectPvPCityTransition(navigation, transition.position, now)
				navigation.transitionAttempt = nil
				navigation.nextTransitionAt = now + 1000
			end
			return true
		end
		navigation.nextTransitionAt = now + autonomous.transitionEveryMs
	end

	local target = navigation.patrolTarget
	if not target or target.z ~= position.z or position:getDistance(target) <= 1 then
		navigation.patrolTarget = choosePvPCityPatrolPosition(autonomous, position, bot)
		target = navigation.patrolTarget
	end
	if target then
		walkWithIntent(bot, "patrol", target, false)
		return true
	end
	return false
end

-- Observe real movement independently from the short A* retry timer. A room
-- inside the patrol rectangle can be just as unreachable as an accidental
-- teleport outside it. Neither a failed path nor retrying a stair is progress.
-- Rescues are routine (about one per bot every few minutes), so they are
-- summarized: the first one is logged at once, the rest once per interval with
-- the count per reason, the bot rescued most often and the latest position.
-- A failed rescue is still logged individually.
local recoveryLog = { interval = 300000, nextAt = 0, startedAt = 0, stalled = 0, outside = 0, byBot = {} }

local function flushRecoveryLog(now)
	local log = recoveryLog
	local total = log.stalled + log.outside
	if total == 0 then
		return
	end
	local topName, topCount, bots = "-", 0, 0
	for name, count in pairs(log.byBot) do
		bots = bots + 1
		if count > topCount then
			topName, topCount = name, count
		end
	end
	logger.info("[ServerPlayerBots] Recovered %d time(s) in %d seconds (%d bot(s)): %d without movement, %d outside PvP City; most: '%s' x%d; last: %s.",
		total, math.floor((now - log.startedAt) / 1000), bots, log.stalled, log.outside, topName, topCount, log.last or "-")
	log.stalled, log.outside, log.byBot, log.last = 0, 0, {}, nil
	log.startedAt = now
	log.nextAt = now + log.interval
end

local function noteRecovery(bot, position, inside, restartPosition)
	local log = recoveryLog
	local now = os.mtime()
	if log.startedAt == 0 then
		log.startedAt = now
	end
	if inside then
		log.stalled = log.stalled + 1
	else
		log.outside = log.outside + 1
	end
	local name = bot:getName()
	log.byBot[name] = (log.byBot[name] or 0) + 1
	log.last = ("'%s' from %d,%d,%d to %d,%d,%d"):format(name, position.x, position.y, position.z,
		restartPosition.x, restartPosition.y, restartPosition.z)
	if now >= log.nextAt then
		flushRecoveryLog(now)
	end
end

-- Bounded ring search: startup, an explicit staff request or a bot refused at home.
local function openPatrolTile(center, bot, maxRadius)
	for radius = 1, maxRadius or 5 do
		for dx = -radius, radius do
			for dy = -radius, radius do
				if math.max(math.abs(dx), math.abs(dy)) == radius then
					local x, y = center.x + dx, center.y + dy
					if x > 0 and y > 0 and x < 65535 and y < 65535 then
						local pos = Position(x, y, center.z)
						local tile = Tile(pos)
						if tile and tile:getCreatureCount() == 0 and not tile:getHouse()
							and isSafeTacticalTile(bot, pos) and center:isSightClear(pos, true) then
							return pos
						end
					end
				end
			end
		end
	end
end

-- The temple is a protection zone and the engine refuses it to a bot with a
-- skull or PZ lock. Send that bot to the street in front of it instead, as the
-- engine does on death; otherwise it stays stuck where it is for good.
local function teleportBotHome(bot, home)
	if bot:teleportTo(home, true, CONST_ME_TELEPORT) then
		return home
	end
	local outside = openPatrolTile(home, bot, 8)
	if outside and bot:teleportTo(outside, true, CONST_ME_TELEPORT) then
		return outside
	end
	return nil
end

local function recoverAutonomousPvPCityExit(bot, entry)
	local route = entry.route
	local autonomous = route and route.autonomous
	if not autonomous then return false end
	if entry.castleArena or entry.routePaused then
		if entry.autoNavigation then
			entry.autoNavigation.observedPosition = nil
		end
		return false
	end

	entry.autoNavigation = entry.autoNavigation or {}
	local navigation = entry.autoNavigation
	local now = os.mtime()
	local position = bot:getPosition()
	local inside = isInsideAutonomousBounds(position, autonomous)
	if navigation.inside ~= inside or (not inside and navigation.floor ~= position.z) then
		navigation = { inside = inside, floor = position.z }
		entry.autoNavigation = navigation
		Game.clearServerBotWalkIntent(entry.id)
	end
	if not navigation.observedPosition or position ~= navigation.observedPosition then
		navigation.observedPosition = copyPosition(position)
		navigation.stationarySince = now
	end

	-- Losing the attack target does not mean that combat has ended. Respect
	-- the native infight condition as well as the current pursuit.
	if bot:getTarget() or bot:getFollowCreature() or bot:getCondition(CONDITION_INFIGHT) then
		navigation.stationarySince = now
		return false
	end

	-- A floor outside the old envelope is a patrol, not a failed route.
	-- The local 4 s retry above drops blocked destinations without teleporting.
	if not inside or now - navigation.stationarySince < autonomous.stuckRescueMs then return false end
	if now < (navigation.nextRescueAt or 0) then return false end
	navigation.nextRescueAt = now + 10000
	local restartPosition = autonomous.restartPosition or entry.definition.spawn
	if not restartPosition then return not inside end
	bot:setServerBotTarget(nil)
	bot:setFollowCreature(nil)
	bot:stopWalk()
	local destination = teleportBotHome(bot, restartPosition)
	if not destination then
		logger.warn("[ServerPlayerBots] Could not recover '%s' from %d,%d,%d; retrying in 10 seconds.",
			bot:getName(), position.x, position.y, position.z)
		return not inside
	end
	noteRecovery(bot, position, inside, destination)
	restartRoute(entry, true)
	entry.routePaused = false
	entry.nextDecisionAt = now
	return true
end

local function followRoute(bot, entry)
	if not entry.route then
		return false
	end
	if entry.route.autonomous then
		return followAutonomousPvPCity(bot, entry)
	end
	if os.mtime() < (entry.routeWaitUntil or 0) then
		bot:stopWalk()
		return true
	end
	if type(bot.serverBotWalkTo) ~= "function" then
		if not missingRouteApiLogged then
			logger.error("[ServerPlayerBots] Player:serverBotWalkTo is unavailable. Publish the updated C++ sources, rebuild tfs and restart the server.")
			missingRouteApiLogged = true
		end
		return false
	end

	local node = resolveRouteNode(entry)
	if not node then
		return false
	end
	local position = bot:getPosition()
	if node.transition then
		local arrivalArea = node.arrivalArea
		if arrivalArea and position.z == arrivalArea.from.z
			and position.x >= arrivalArea.from.x and position.x <= arrivalArea.to.x
			and position.y >= arrivalArea.from.y and position.y <= arrivalArea.to.y then
			advanceRoute(entry)
			return true
		end
		local nextIndex = (entry.routeIndex or 1) % #entry.route.nodes + 1
		local nextNode = entry.route.nodes[nextIndex]
		-- Some teleports land on a tile different from the next route waypoint.
		-- Without arrivalPosition the bot stays forever on that landing tile,
		-- because it still tries to validate the transition against the next node.
		local destination = node.arrivalPosition or (nextNode and nextNode.position)
		if destination and position.z == destination.z and position:getDistance(destination) <= 1 then
			advanceRoute(entry)
			return true
		end
	end
	if node.transitionToZ and position.z == node.transitionToZ then
		advanceRoute(entry)
		return true
	end
	-- Regular waypoints use a one-tile tolerance so multiple bots never wait
	-- forever trying to occupy the same coordinate. Floor transitions remain
	-- exact because the bot must actually step onto the stair/hole tile.
	if not node.transition and not node.transitionToZ and position.z == node.position.z and
		position:getDistance(node.position) <= (node.pauseMs and 0 or 1) then
		advanceRoute(entry)
		return true
	end
	if position.z ~= node.position.z then
		return false
	end

	local now = os.mtime()
	if not entry.routeNodeStartedAt or entry.routeNodeStartedAt == 0 then
		entry.routeNodeStartedAt = now
	end
	if entry.lastRoutePosition and position ~= entry.lastRoutePosition then
		-- A long route is not stalled while the bot keeps making progress.
		entry.routeNodeStartedAt = now
	end
	local nodeTimeout = config.routeNodeTimeout
	if now - entry.routeNodeStartedAt >= nodeTimeout or (entry.routeFailureCount or 0) >= 10 then
		bot:stopWalk()
		skipUnreachableRouteNode(bot, entry, position)
		return true
	end
	if now < (entry.nextRouteWalkAt or 0) then
		return true
	end

	-- An auto-walk path can become stale when another player enters its next
	-- tile. After two unchanged decisions, discard it and calculate a fresh
	-- path to the closest reachable tile around the waypoint.
	if entry.lastRoutePosition and position == entry.lastRoutePosition then
		entry.routeStalledTicks = (entry.routeStalledTicks or 0) + 1
	else
		entry.routeStalledTicks = 0
		entry.lastRoutePosition = Position(position.x, position.y, position.z)
	end
	if entry.routeStalledTicks >= 2 then
		bot:stopWalk()
		entry.routeStalledTicks = 0
	end

	local walking, temporarilyBlocked = walkWithIntent(bot, "route", node.position,
		node.transition == true or node.transitionToZ ~= nil or node.pauseMs ~= nil)
	-- A single failed calculation is expected in crowded passages. Only the
	-- timeout/skip path above emits a warning for an actually abandoned node.
	entry.lastFailedRouteIndex = walking and nil or entry.routeIndex
	if temporarilyBlocked then
		-- The route exists, but another creature currently occupies a required
		-- passage/approach tile. Do not consume the timeout or skip the stair.
		entry.routeFailureCount = 0
		entry.routeNodeStartedAt = now
	elseif walking then
		entry.routeFailureCount = 0
	else
		entry.routeFailureCount = (entry.routeFailureCount or 0) + 1
	end
	entry.nextRouteWalkAt = now + 400
	return true
end

local function resetRouteWalkAfterEcho(entry)
	entry.routeNodeStartedAt = 0
	entry.routeFailureCount = 0
	entry.routeStalledTicks = 0
	entry.lastRoutePosition = nil
	entry.nextRouteWalkAt = 0
end

local function findVisibleEchoPortal(bot, entry, now)
	-- A portal item exists only while the Echo raid manager tracks it. With none
	-- alive there is nothing to find, which is the usual case.
	if type(Game.getEchoPortalCount) == "function" and Game.getEchoPortalCount() == 0 then
		return nil
	end
	local center = bot:getPosition()
	local cx, cy, cz = center.x, center.y, center.z
	local portalId = config.echoPortalItemId
	local blockedKey = now < (entry.echoPortalBlockedUntil or 0) and entry.echoPortalBlockedKey or nil
	local instanceId
	local bestPosition
	local bestDistance = math.huge
	-- Same order and tie-break as before. Every tile of this 17x13 window on the
	-- bot's own floor is inside Creature::canSee (Map::maxViewportX/Y = 11), so the
	-- former per-tile bot:canSee call was always true and is not repeated here.
	for x = cx - 8, cx + 8 do
		for y = cy - 6, cy + 6 do
			local tile = x >= 0 and y >= 0 and Tile(x, y, cz)
			local portal = tile and tile:getItemById(portalId)
			if portal and (not blockedKey or blockedKey ~= ("%d:%d:%d"):format(x, y, cz)) then
				instanceId = instanceId or bot:getInstanceId()
				if portal:getInstanceId() == instanceId and portal:getCustomAttribute("echo_raid_race_id") ~= nil then
					local position = Position(x, y, cz)
					local distance = center:getDistance(position)
					if distance < bestDistance then
						bestDistance = distance
						bestPosition = position
					end
				end
			end
		end
	end
	return bestPosition
end

local function clearEchoPortalTarget(entry)
	entry.echoPortalPosition = nil
	entry.echoPortalLastPosition = nil
	entry.echoPortalStalledAt = 0
	resetRouteWalkAfterEcho(entry)
end

local function tryEchoPortal(bot, entry)
	if entry.retaliationTargetId then
		local target = bot:getTarget()
		if target and target:getId() == entry.retaliationTargetId and validPlayerEnemy(bot, target) then
			if entry.echoPortalPosition then
				bot:stopWalk()
				clearEchoPortalTarget(entry)
			end
			return false
		end
	end

	local now = os.mtime()
	local position = entry.echoPortalPosition
	if position then
		local tile = Tile(position)
		local portal = tile and tile:getItemById(config.echoPortalItemId)
		if not portal or portal:getInstanceId() ~= bot:getInstanceId() or
			portal:getCustomAttribute("echo_raid_race_id") == nil or not bot:canSee(position) then
			bot:stopWalk()
			clearEchoPortalTarget(entry)
			position = nil
		end
	end
	if not position and now >= (entry.nextEchoPortalScanAt or 0) then
		entry.nextEchoPortalScanAt = now + config.echoPortalScanInterval
		position = findVisibleEchoPortal(bot, entry, now)
		if position then
			bot:stopWalk()
			entry.echoPortalPosition = position
			entry.echoPortalStalledAt = now
			entry.echoPortalLastPosition = bot:getPosition()
			resetRouteWalkAfterEcho(entry)
		end
	end
	if not position then
		return false
	end

	bot:setServerBotTarget(nil)
	bot:setFollowCreature(nil)
	local current = bot:getPosition()
	if current == position then
		local portal = Tile(position):getItemById(config.echoPortalItemId)
		if portal then
			local activated = Game.activateEchoRaid(bot, portal)
			if not activated then
				entry.echoPortalBlockedKey = ("%d:%d:%d"):format(position.x, position.y, position.z)
				entry.echoPortalBlockedUntil = now + config.echoPortalRetryCooldown
			end
		end
		clearEchoPortalTarget(entry)
		return true
	end
	if current ~= entry.echoPortalLastPosition then
		entry.echoPortalLastPosition = Position(current.x, current.y, current.z)
		entry.echoPortalStalledAt = now
	end
	if now - entry.echoPortalStalledAt >= config.echoPortalStallTimeout then
		local key = ("%d:%d:%d"):format(position.x, position.y, position.z)
		entry.echoPortalBlockedKey = key
		entry.echoPortalBlockedUntil = now + config.echoPortalRetryCooldown
		bot:stopWalk()
		clearEchoPortalTarget(entry)
		return false
	end
	walkWithIntent(bot, "echo-portal", position, true)
	return true
end

local function resourcePercent(bot, resource)
	if resource == "health" then
		return math.floor(bot:getHealth() * 100 / math.max(1, bot:getMaxHealth()))
	end

	return math.floor(bot:getMana() * 100 / math.max(1, bot:getMaxMana()))
end

local function retreatWalkTo(bot, entry, retreat, destination, enterDestination)
	local now = os.mtime()
	local position = bot:getPosition()
	if not retreat.lastPosition or position ~= retreat.lastPosition then
		retreat.lastPosition = copyPosition(position)
		retreat.lastProgressAt = now
	elseif now - (retreat.lastProgressAt or now) >= config.retreatStallTimeout then
		-- An active auto-walk path can be invalidated by a creature closing a
		-- passage. Cancel it once, then the next lightweight tick calculates a
		-- fresh path instead of leaving the bot frozen at the transition.
		bot:stopWalk()
		retreat.lastProgressAt = now
		return false
	end
	return walkWithIntent(bot, "retreat-" .. retreat.phase, destination, enterDestination)
end

local tacticalOffsets = {
	{ 0, -1 }, { 1, -1 }, { 1, 0 }, { 1, 1 },
	{ 0, 1 }, { -1, 1 }, { -1, 0 }, { -1, -1 },
}

local function chooseEscapeStep(bot, threat, entry)
	if not threat or threat.z ~= bot:getPosition().z then return nil end
	local origin = bot:getPosition()
	local best, bestScore
	for offset = 1, #tacticalOffsets do
		local direction = tacticalOffsets[(offset + (entry.formationSlot or 0) - 1) % #tacticalOffsets + 1]
		local position = Position(origin.x + direction[1], origin.y + direction[2], origin.z)
		if isSafeTacticalTile(bot, position) then
			local score = position:getDistance(threat)
			if score > origin:getDistance(threat) and (not bestScore or score > bestScore) then
				best, bestScore = position, score
			end
		end
	end
	return best
end

local function chooseEmergencyExit(bot, entry, threat, excludedKey)
	local position = bot:getPosition()
	local options = {}
	local function add(transition, confirmed)
		if transition.position and transition.position.z == position.z
			and position:getDistance(transition.position) <= 45
			and positionKey(transition.position) ~= excludedKey then
			options[#options + 1] = { position = transition.position, toZ = transition.toZ,
				to = transition.to, confirmed = confirmed }
		end
	end
	if entry.route and entry.route.autonomous then
		for _, transition in ipairs(pvpCityNavigation.confirmedByFloor[position.z] or {}) do add(transition, true) end
		for _, transition in ipairs(pvpCityNavigation.candidatesByFloor[position.z] or {}) do add(transition, false) end
	elseif entry.route then
		for _, node in ipairs(entry.route.nodes or {}) do
			if node.transitionToZ then add({ position = node.position, toZ = node.transitionToZ }, true) end
		end
	end
	table.sort(options, function(a, b) return position:getDistance(a.position) < position:getDistance(b.position) end)
	local best, bestScore
	for index = 1, math.min(4, #options) do
		local option = options[index]
		local score = -position:getDistance(option.position) * 3 + (option.confirmed and 10 or 0)
		if threat and threat.z == position.z then score = score + option.position:getDistance(threat) * 2 end
		if option.to then
			score = score - Game.countServerBotPlayerThreats(bot, option.to) * 20
			for _, reverse in ipairs(pvpCityNavigation.confirmedByFloor[option.to.z] or {}) do
				if reverse.toZ == position.z and option.to:getDistance(reverse.position) <= 8 then
					score = score + 8
					break
				end
			end
		end
		if not bestScore or score > bestScore then best, bestScore = option, score end
	end
	return best
end

local function finishRetreat(entry, retreat)
	entry.survivalRetreatState = nil
	if retreat.threatId then
		Game.setServerBotTargetCooldown(entry.id, retreat.threatId, config.retreatRetargetDelay)
	end
end

-- A critical bot leaves combat before it becomes an easy kill. Health is an
-- emergency for every vocation; almost-empty mana is additionally an emergency
-- for mages. The exit is a real stair/hole from the active route/navigation
-- cache, never a blind random tile or an ordinary teleport.
local function handleEmergencyRetreat(bot, entry, profile)
	local retreat = entry.survivalRetreatState
	local health = resourcePercent(bot, "health")
	local mana = resourcePercent(bot, "mana")
	if not retreat then
		local reason
		if health <= config.emergencyHealthRetreatThreshold then
			reason = "health"
		elseif profile and profile.mageManaRetreat and mana <= config.mageManaRetreatThreshold then
			reason = "mana"
		else
			return false, false
		end

		local position = bot:getPosition()
		local target = bot:getTarget()
		local threat = target and target:getPosition() or nil
		local exit = chooseEmergencyExit(bot, entry, threat)
		-- Discard a prior chase/patrol path before replacing it with the escape
		-- path; otherwise the active list can still carry the bot toward danger.
		bot:stopWalk()
		retreat = {
			reason = reason,
			phase = exit and "escape" or "evade",
			exit = exit,
			threat = threat and copyPosition(threat) or nil,
			threatId = target and target:getId() or nil,
			escapeStartedAt = os.mtime(),
			nextExitRetryAt = os.mtime() + 5000,
			originZ = position.z,
			returnPosition = copyPosition(position),
			returnRouteIndex = entry.routeIndex,
		}
		entry.survivalRetreatState = retreat
		setBehavior(entry, "retreat", true)
	end

	bot:setServerBotTarget(nil)
	bot:setFollowCreature(nil)

	local position = bot:getPosition()
	if retreat.phase == "evade" then
		if health >= config.emergencyHealthResumePercent and (retreat.reason ~= "mana" or mana >= config.mageManaResumePercent) then
			finishRetreat(entry, retreat)
			setBehavior(entry, "return", true)
			return false, false
		end
		if os.mtime() >= (retreat.nextEvadeAt or 0) then
			retreat.nextEvadeAt = os.mtime() + config.tacticalMoveInterval
			local attacker = retreat.threatId and Creature(retreat.threatId)
			if attacker and not attacker:isRemoved() and attacker:getPosition().z == position.z then
				retreat.threat = copyPosition(attacker:getPosition())
			end
			local step = chooseEscapeStep(bot, retreat.threat, entry)
			if step then walkWithIntent(bot, "retreat-evade", step, true) end
		end
		if os.mtime() >= retreat.nextExitRetryAt then
			retreat.nextExitRetryAt = os.mtime() + 5000
			local exit = chooseEmergencyExit(bot, entry, retreat.threat, retreat.excludedExitKey)
			if exit then
				retreat.exit, retreat.phase, retreat.escapeStartedAt = exit, "escape", os.mtime()
			end
		end
		return true, true
	end
	if retreat.phase == "escape" then
		-- Autonomous candidates do not know their destination floor until the
		-- first crossing, so any genuine floor change completes the escape.
		if position.z ~= retreat.originZ then
			if entry.route and entry.route.autonomous and retreat.lastPosition
				and retreat.lastPosition.z == retreat.originZ
				and retreat.lastPosition:getDistance(retreat.exit.position) <= 1 then
				rememberPvPCityTransition(retreat.exit.position, position, retreat.exit.itemId)
			end
			retreat.phase = "recover"
			setBehavior(entry, "recover", true)
			bot:stopWalk()
			return true, true
		end
		if os.mtime() - retreat.escapeStartedAt > 8000 then
			retreat.excludedExitKey = positionKey(retreat.exit.position)
			local alternate = chooseEmergencyExit(bot, entry, retreat.threat, retreat.excludedExitKey)
			retreat.exit = alternate
			retreat.escapeStartedAt = os.mtime()
			if not alternate then retreat.phase = "evade"; return true, true end
		end
		retreatWalkTo(bot, entry, retreat, retreat.exit.position, true)
		return true, false
	end

	if retreat.phase == "recover" then
		local recovered = health >= config.emergencyHealthResumePercent
			and (retreat.reason ~= "mana" or mana >= config.mageManaResumePercent)
		if not recovered then
			bot:stopWalk()
			return true, true
		end
		retreat.returnExit = findNearestRouteTransition(entry.route, position, retreat.returnPosition.z)
		if not retreat.returnExit then
			finishRetreat(entry, retreat)
			return false, false
		end
		retreat.phase = "return"
		retreat.returnStartedAt = os.mtime()
		setBehavior(entry, "return", true)
	end

	if retreat.phase == "return" then
		if os.mtime() - retreat.returnStartedAt > 12000 then
			finishRetreat(entry, retreat)
			return false, false
		end
		if position.z == retreat.returnPosition.z then
			retreat.phase = "resume"
		else
			retreatWalkTo(bot, entry, retreat, retreat.returnExit.position, true)
			return true, false
		end
	end

	if retreat.phase == "resume" then
		if position:getDistance(retreat.returnPosition) > 1 then
			local walking = retreatWalkTo(bot, entry, retreat, retreat.returnPosition, false)
			if walking then
				return true, false
			end
		end
		entry.routeIndex = retreat.returnRouteIndex or entry.routeIndex
		finishRetreat(entry, retreat)
	end

	return false, false
end

local STANCE_WORDS = {
	[STANCE_PROTECTOR] = "utamo tempo",
	[STANCE_BLOOD_RAGE] = "utito tempo",
	[STANCE_DIVINE_DEFIANCE] = "utori hur",
	[STANCE_SHARPSHOOTER] = "utori con",
	[STANCE_EXPOSE_WEAKNESS] = "exori moe tempo",
	[STANCE_SAP_STRENGTH] = "exori kor tempo",
	[STANCE_MASTER_OF_FLAMES] = "uteta flam",
	[STANCE_MASTER_OF_THUNDER] = "uteta vis",
	[STANCE_MASTER_OF_DECAY] = "uteta mort",
	[STANCE_SHARED_CONSERVATION] = "utura sio",
	[STANCE_ELEMENTAL_SYNTHESIS] = "utito dru",
}

local STANCE_MIN_LEVEL = {
	[STANCE_PROTECTOR] = 55,
	[STANCE_BLOOD_RAGE] = 60,
	[STANCE_DIVINE_DEFIANCE] = 100,
	[STANCE_SHARPSHOOTER] = 60,
	[STANCE_EXPOSE_WEAKNESS] = 175,
	[STANCE_SAP_STRENGTH] = 175,
	[STANCE_MASTER_OF_FLAMES] = 20,
	[STANCE_MASTER_OF_THUNDER] = 20,
	[STANCE_MASTER_OF_DECAY] = 20,
	[STANCE_SHARED_CONSERVATION] = 100,
	[STANCE_ELEMENTAL_SYNTHESIS] = 100,
}

local function nearbyCombatState(bot)
	return Game.getServerBotCombatCounts(bot)
end

local function desiredCombatStances(bot, profile, target)
	local policy = profile and profile.stancePolicy
	if not policy or not target then
		return nil, nil
	end

	local hp = resourcePercent(bot, "health")
	local mana = resourcePercent(bot, "mana")
	local distance = bot:getPosition():getDistance(target:getPosition())
	local enemies, woundedAllies = nearbyCombatState(bot)
	local current = bot:getStance()

	if policy == "knight" then
		-- Protector absorbs pressure; Blood Rage is reserved for a healthy knight
		-- that has already closed melee distance. The wider exit thresholds stop
		-- the bot oscillating between both stances around one health percentage.
		if hp <= 55 or enemies >= 3 or (current == STANCE_PROTECTOR and hp < 72) then
			return STANCE_PROTECTOR, nil
		elseif distance <= 2 and hp >= 75 and enemies <= 2 then
			return STANCE_BLOOD_RAGE, nil
		end
	elseif policy == "paladin" then
		if hp <= 60 or enemies >= 3 or distance <= 2
			or (current == STANCE_DIVINE_DEFIANCE and hp < 75) then
			return STANCE_DIVINE_DEFIANCE, nil
		elseif hp >= 75 and distance >= 3 then
			return STANCE_SHARPSHOOTER, nil
		end
	elseif policy == "sorcerer" then
		local primary = (hp <= 58 or mana <= 30 or enemies >= 3)
			and STANCE_SAP_STRENGTH or STANCE_EXPOSE_WEAKNESS
		-- Death stance strengthens the SD-oriented PvP profile. Against monsters,
		-- alternate fire/energy by target id so a squad does not use one element.
		local elemental
		if target:getPlayer() then
			elemental = STANCE_MASTER_OF_DECAY
		elseif target:getId() % 2 == 0 then
			elemental = STANCE_MASTER_OF_THUNDER
		else
			elemental = STANCE_MASTER_OF_FLAMES
		end
		return primary, elemental
	elseif policy == "druid" then
		if hp <= 65 or mana <= 30 or enemies >= 3 or woundedAllies > 0
			or (current == STANCE_SHARED_CONSERVATION and hp < 78) then
			return STANCE_SHARED_CONSERVATION, nil
		end
		return STANCE_ELEMENTAL_SYNTHESIS, nil
	end

	return nil, nil
end

local function tryStance(bot, entry, desired, elemental)
	if not desired or bot:getLevel() < (STANCE_MIN_LEVEL[desired] or 1) then
		return false
	end

	local current = elemental and bot:getElementalStance() or bot:getStance()
	if current == desired then
		return false
	end

	local now = os.mtime()
	local retryKey = elemental and "nextElementalStanceAttemptAt" or "nextStanceAttemptAt"
	if now < (entry[retryKey] or 0) then
		return false
	end

	-- Some stance groups have a 10/30 second cooldown. Failed casts are retried
	-- calmly rather than on every 400 ms decision tick.
	entry[retryKey] = now + (elemental and 5000 or 3000)
	return bot:castInstantSpell(STANCE_WORDS[desired])
end

local function tryCombatSupport(bot, entry, profile, target)
	if not profile then
		return false
	end

	if profile.stancePolicy == "monk" then
		local hp = resourcePercent(bot, "health")
		local desiredVirtue = hp <= 60 and VIRTUE_SUSTAIN
			or (hp >= 80 and VIRTUE_JUSTICE or VIRTUE_HARMONY)
		local virtueWords = {
			[VIRTUE_SUSTAIN] = "utura tio",
			[VIRTUE_JUSTICE] = "utito virtu",
			[VIRTUE_HARMONY] = "utori virtu",
		}
		local now = os.mtime()
		if bot:getLevel() >= 20 and bot:getVirtue() ~= desiredVirtue
			and now >= (entry.nextVirtueAttemptAt or 0) then
			entry.nextVirtueAttemptAt = now + 3000
			if bot:castInstantSpell(virtueWords[desiredVirtue]) then
				return true
			end
		end

		-- Serenity is the emergency reset; Harmony is rebuilt proactively before
		-- an offensive sequence instead of being wasted on every cooldown.
		if hp <= 45 and bot:getLevel() >= 150 and bot:getHarmony() < 3
			and now >= (entry.nextFocusAttemptAt or 0) then
			entry.nextFocusAttemptAt = now + 30000
			if bot:castInstantSpell("utamo tio") then
				return true
			end
		elseif bot:getLevel() >= 275 and bot:getHarmony() <= 1
			and now >= (entry.nextFocusAttemptAt or 0) then
			entry.nextFocusAttemptAt = now + 15000
			if bot:castInstantSpell("utevo nia") then
				return true
			end
		end
	end

	local primary, elemental = desiredCombatStances(bot, profile, target)
	if tryStance(bot, entry, primary, false) then
		return true
	end
	if tryStance(bot, entry, elemental, true) then
		return true
	end

	-- These Summer spells are useful only against ordinary ranged monsters.
	-- Their own spell scripts reject bosses and targets that already fight near.
	if target:isMonster() then
		local words
		local minLevel
		if profile.stancePolicy == "knight" then
			words, minLevel = "exeta amp res", 150
		elseif profile.stancePolicy == "paladin" then
			words, minLevel = "exana amp res", 250
		elseif profile.stancePolicy == "monk" then
			words, minLevel = "exori mas res", 175
		end
		if words and bot:getLevel() >= minLevel then
			local now = os.mtime()
			if now >= (entry.nextSummerSupportAttemptAt or 0) then
				entry.nextSummerSupportAttemptAt = now + 6000
				if bot:castInstantSpell(words) then
					return true
				end
			end
		end
	end

	return false
end

local function validRouteTarget(bot, entry, target, routeType)
	if routeType == "hunt" then
		if validMonsterEnemy(bot, target) and isTargetVisibleToBot(bot, target) then
			return true
		end
		if entry.route.allowRetaliation == false then
			return false
		end
		local retaliator = bot:getRecentServerBotPlayerAttacker(10000)
		if retaliator and target == retaliator and validPlayerEnemy(bot, target) then
			entry.retaliationTargetId = target:getId()
		end
		-- Once retaliation begins, preserve the normal follow attack until the
		-- aggressor dies, reaches PZ/another instance or becomes unreachable.
		return target and target:getId() == entry.retaliationTargetId and validPlayerEnemy(bot, target)
	end
	return isTargetVisibleToBot(bot, target) and routeType == "pvp" and (validPlayerEnemy(bot, target) or validMonsterEnemy(bot, target))
end

local function tacticalCombat(bot, entry, target, baseVocationId)
	local position, targetPosition = bot:getPosition(), target:getPosition()
	if position.z ~= targetPosition.z then return false end
	local melee = baseVocationId == 4 or baseVocationId == 9
	local minDistance = baseVocationId == 3 and 3 or 4
	local maxDistance = baseVocationId == 3 and 4 or 5
	local distance = position:getDistance(targetPosition)
	if melee or distance > maxDistance then
		setBehavior(entry, "engage", true)
		Game.clearServerBotWalkIntent(entry.id)
		if bot:getFollowCreature() ~= target then
			return bot:setFollowCreature(target)
		end
		return true
	end

	-- Keeping a target without a follow creature retains weapon attacks and SD
	-- while ranged bots use their own bounded movement decisions.
	if bot:getFollowCreature() then bot:setFollowCreature(nil) end
	if distance >= minDistance then
		local wasHolding = entry.behavior == "hold"
		if not setBehavior(entry, "hold", false) then return true end
		if not wasHolding then
			bot:stopWalk()
			Game.clearServerBotWalkIntent(entry.id)
		end
		return true
	end
	if not setBehavior(entry, "kite", distance <= 1) then return true end
	local now = os.mtime()
	if now < (entry.nextTacticalMoveAt or 0) then return true end
	entry.nextTacticalMoveAt = now + config.tacticalMoveInterval
	local best, bestScore
	for offset = 1, #tacticalOffsets do
		local direction = tacticalOffsets[(offset + (entry.formationSlot or 0) - 1) % #tacticalOffsets + 1]
		local candidate = Position(position.x + direction[1], position.y + direction[2], position.z)
		if isSafeTacticalTile(bot, candidate) then
			local newDistance = candidate:getDistance(targetPosition)
			local score = newDistance <= maxDistance and newDistance or maxDistance - (newDistance - maxDistance)
			if newDistance > distance and (not bestScore or score > bestScore) then
				best, bestScore = candidate, score
			end
		end
	end
	if best then walkWithIntent(bot, "combat-kite", best, true) end
	return true
end

local function thinkBot(entry)
	local now = os.mtime()
	local bot = Player(entry.id)
	if not bot or not bot:isServerControlled() or bot:isRemoved() then
		activeBots[entry.number] = nil
		persistActiveBots()
		return
	end
	if bot:getHealth() <= 0 then
		return
	end

	if entry.pendingDeathRestart then
		entry.pendingDeathRestart = false
		bot:setServerBotTarget(nil)
		bot:setFollowCreature(nil)
		bot:stopWalk()
		-- Normal bots respawn at their configured spawn. A Castle participant is
		-- immediately moved to the event ante-room instead, so it never remains
		-- at the temple without a route after dying in the arena.
		local respawnPosition = entry.definition.spawn
		if entry.castleArena and entry.route and entry.route.nodes[1] then
			respawnPosition = entry.route.nodes[1].position
		end
		if respawnPosition and bot:getPosition() ~= respawnPosition then
			bot:teleportTo(respawnPosition, true, CONST_ME_TELEPORT)
		end
		-- During the Castle the temporary route must survive deaths; the normal
		-- configured route is restored only when the event ends.
		restartRoute(entry, not entry.castleArena)
		entry.routePaused = false
	end

	local baseVocationId = bot:getVocation():getBase():getId()
	local profile = config.vocationProfiles[baseVocationId]
	-- Mage bots restore Magic Shield even at the spawn/PZ and also after death,
	-- dispel or expiration. Failed attempts are throttled to avoid spell spam.
	if Game.maintainServerBotManaShield(bot) then
		return
	end

	if not entry.route then
		bot:setServerBotTarget(nil)
		bot:setFollowCreature(nil)
		return
	end

	-- Server-controlled players respawn immediately at their configured spawn.
	-- Detect that return without retaining a Creature pointer or relying on a
	-- death callback, then restart the route from its first waypoint.
	local botPosition = bot:getPosition()
	local atSpawn = botPosition == entry.definition.spawn
	if atSpawn and entry.leftSpawn then
		bot:setServerBotTarget(nil)
		bot:setFollowCreature(nil)
		bot:stopWalk()
		restartRoute(entry, true)
	elseif not atSpawn then
		entry.leftSpawn = true
	end

	-- Refresh patrol bounds before the PZ branch, including after teleports.
	if recoverAutonomousPvPCityExit(bot, entry) then
		return
	end

	-- A bot may be born or respawn inside the temple protection zone. While it
	-- remains there, it must only walk: attacking or following an enemy would
	-- repeatedly invoke actions that the game rules will reject.
	local botTile = bot:getTile()
	if not botTile or botTile:hasFlag(TILESTATE_PROTECTIONZONE) then
		bot:setServerBotTarget(nil)
		bot:setFollowCreature(nil)
		if entry.routePaused then
			bot:stopWalk()
		else
			followRoute(bot, entry)
		end
		return
	end

	-- Castle bots travel without fighting until they have actually entered the
	-- arena. This prevents unrelated PvP outside the event from delaying them.
	if entry.castleArena then
		local insideArena = CastleWoe and type(CastleWoe.isBotInsideArena) == "function"
			and CastleWoe.isBotInsideArena(bot)
		if not insideArena then
			bot:setServerBotTarget(nil)
			bot:setFollowCreature(nil)
			followRoute(bot, entry)
			return
		end
		if type(CastleWoe.botTryControl) == "function" then
			CastleWoe.botTryControl(bot)
		end
	end

	-- Keep the core target state for every vocation. Besides pursuing the enemy,
	-- it preserves the normal weapon attack. Mage SD is an additional explicit
	-- action below; it must not disable the character's equipped weapon.
	local focusTarget, opponent, scannedForOpponent
	local target = bot:getTarget()
	if entry.route.type == "pvp" then
		scannedForOpponent = not validRouteTarget(bot, entry, target, "pvp")
			or (target and isTargetOnCooldown(entry, target))
		focusTarget, opponent = Game.getServerBotPvpChoices(bot, scannedForOpponent)
		target = synchronizePvpFocus(bot, entry, target, focusTarget)
		if focusTarget and target ~= focusTarget then focusTarget = nil end
	end
	if target then
		if isTargetVisibleToBot(bot, target) then
			rememberVisibleTarget(bot, entry, target)
		else
			inferTargetTransition(entry, target)
		end
	end
	if target and isTargetOnCooldown(entry, target) then
		bot:setServerBotTarget(nil)
		bot:setFollowCreature(nil)
		target = nil
	end
	if not validRouteTarget(bot, entry, target, entry.route.type) then
		if target and target:getId() == entry.retaliationTargetId then
			entry.retaliationTargetId = nil
		end
		if entry.route.type == "hunt" then
			target = chooseHuntTarget(bot, entry)
		else
			if not scannedForOpponent then
				local _, nextOpponent = Game.getServerBotPvpChoices(bot, true)
				opponent = nextOpponent
			end
			target = choosePvpTarget(bot, entry, opponent, focusTarget)
		end
		if target and type(bot.canServerBotReachTarget) == "function" and not bot:canServerBotReachTarget(target) then
			rejectUnreachableTarget(bot, entry, target, "no normal path")
			target = nil
		end
		if not bot:setServerBotTarget(target) then
			-- The target may have moved, become protected or lost its follow path
			-- between selection and assignment. Try another target briefly.
			if target then
				rejectUnreachableTarget(bot, entry, target, "target assignment rejected")
			end
			target = nil
		elseif target then
			entry.nextTargetPathCheckAt = now + config.targetPathCheckInterval
		end
	end
	if target and now >= entry.nextTargetPathCheckAt then
		entry.nextTargetPathCheckAt = now + config.targetPathCheckInterval
		if type(bot.canServerBotReachTarget) == "function" and not bot:canServerBotReachTarget(target) then
			rejectUnreachableTarget(bot, entry, target, "path lost")
			if target:getId() == entry.retaliationTargetId then
				entry.retaliationTargetId = nil
			end
			bot:setServerBotTarget(nil)
			bot:setFollowCreature(nil)
			target = nil
		end
	end

	-- In lever modes, the Castle objective has priority over ordinary patrols
	-- and monsters. Enemy players still have absolute priority; otherwise a bot
	-- whose guild is not dominant walks straight to the lever until it can use it.
	if entry.castleArena and CastleWoe and type(CastleWoe.botNeedsControl) == "function"
		and CastleWoe.botNeedsControl(bot) then
		local enemyPlayer = target and target:getPlayer()
		if not enemyPlayer then
			if target then
				bot:setServerBotTarget(nil)
				bot:setFollowCreature(nil)
				target = nil
			end
			if type(CastleWoe.botTryControl) == "function" and CastleWoe.botTryControl(bot) then
				return
			end
			local controlPosition = type(CastleWoe.getControlPosition) == "function"
				and CastleWoe.getControlPosition() or nil
			if controlPosition and type(bot.serverBotWalkTo) == "function" then
				walkWithIntent(bot, "castle-control", controlPosition, false)
				return
			end
		end
	end

	local retreating = handleEmergencyRetreat(bot, entry, profile)
	if retreating then
		return
	end
	if not entry.castleArena and tryEchoPortal(bot, entry) then
		return
	end

	if target and tryCombatSupport(bot, entry, profile, target) then
		return
	end

	if not target then
		setBehavior(entry, "patrol", false)
		if entry.routePaused then
			bot:stopWalk()
			return
		end
		if followRememberedTransition(bot, entry) then
			return
		end
		followRoute(bot, entry)
		return
	end

	-- Combat pauses route traversal. Give the current waypoint a fresh timeout
	-- after combat instead of counting the fighting time as a navigation stall.
	entry.routeNodeStartedAt = 0
	entry.routeFailureCount = 0
	entry.lastRoutePosition = nil
	entry.routeStalledTicks = 0

	-- Target always has priority over the route. Reassert follow attack when a
	-- failed path, floor transition or target movement clears the follow state.
	if not tacticalCombat(bot, entry, target, baseVocationId) then
		rejectUnreachableTarget(bot, entry, target, "follow rejected")
		bot:setServerBotTarget(nil)
		followRoute(bot, entry)
		return
	end

	-- The 200 ms combat task handles explicit actions (e.g. mage SD) on its
	-- own 1.2 s cooldown. Keeping target/follow here preserves normal weapon
	-- attacks without tying either attack to the 2 s strategic decision.
end

local function activeBotCount()
	return Game.getServerBotCount()
end

resolveRoute = function(routeName)
	if not routeName then
		return nil, nil
	end

	local group = config.routeGroups[routeName]
	if group then
		local variants = group.variants or {}
		if #variants == 0 then
			return nil, nil
		end
		local selectedRouteName = variants[math.random(#variants)]
		return config.routes[selectedRouteName], selectedRouteName
	end

	return config.routes[routeName], routeName
end

local function makeActiveEntry(index, bot, definition)
	local route, selectedRouteName = resolveRoute(definition.routeName)
	assert(Game.trackServerBot(bot:getId(), index), "Could not register the server bot with its native scheduler.")
	return {
		id = bot:getId(),
		definition = definition,
		number = index,
		route = route,
		routeName = selectedRouteName,
		configuredRouteName = definition.routeName,
		routeIndex = 1,
		randomRouteNodes = {},
		leftSpawn = false,
		lastFailedRouteIndex = nil,
		routeNodeStartedAt = 0,
		routeFailureCount = 0,
		targetMemory = nil,
		transitionChase = nil,
		retaliationTargetId = nil,
		nextTargetPathCheckAt = 0,
		survivalRetreatState = nil,
		behavior = "patrol",
		behaviorUntil = 0,
		formationSlot = bot:getId() % 8,
	}
end

local function ensureBotBackpack(bot)
	local backpack = bot:getSlotItem(CONST_SLOT_BACKPACK)
	if backpack then
		return backpack
	end
	return bot:addItem(config.bulkLogin.basicBackpackId, 1, false, 0, CONST_SLOT_BACKPACK)
end

-- Combat consumables are virtual in C++; keep backpacks for equipment and loot only.

local function raiseSkillTo(bot, skill, minimum)
	local current = skill == SKILL_MAGLEVEL and bot:getBaseMagicLevel() or bot:getSkillLevel(skill)
	if current >= minimum then
		return false
	end
	return bot:addSkill(skill, minimum - current, true)
end

-- Mesma arma do ultimo tier da recompensa de level. Ela so substitui a arma
-- inicial e e equipada na mao que ela ocupava; equipamentos de personagem
-- existente jamais sao removidos por este lote.
local BOOTSTRAP_STARTER_WEAPONS = { [1] = 3074, [2] = 3066, [3] = 3347, [4] = 7773, [9] = 50171 }
local BOOTSTRAP_WEAPONS = { [1] = 16096, [2] = 16118, [3] = 16163, [4] = 16175, [9] = 50160 }

local function baseVocationId(bot)
	local vocation = bot:getVocation()
	local base = vocation and vocation:getBase()
	return base and base:getId() or 0
end

local function replaceStarterWeapon(bot, baseVocation)
	local starterId, rewardId = BOOTSTRAP_STARTER_WEAPONS[baseVocation], BOOTSTRAP_WEAPONS[baseVocation]
	if not starterId or not rewardId then return false end
	for _, slot in ipairs({ CONST_SLOT_RIGHT, CONST_SLOT_LEFT }) do
		local weapon = bot:getSlotItem(slot)
		if weapon and weapon:getId() == starterId then
			weapon:remove()
			local replacement = bot:addItem(rewardId, 1, false, 0, slot)
			if replacement then return true end
			-- Nunca deixe o bot sem arma se o slot nao aceitar a recompensa.
			bot:addItem(starterId, 1, false, 0, slot)
			return false
		end
	end
	return false
end

local function bootstrapDatabaseBot(bot)
	local changes = { level = false, skills = false, weapon = false, backpack = false }
	-- Apenas o lote administrativo abre esta janela curta de treino. O core
	-- continua bloqueando ganho de skills para todos os demais bots.
	bot:setServerBotPersistentState(true)
	bot:setServerBotBootstrap(true)
	local backpack = ensureBotBackpack(bot)
	changes.backpack = backpack ~= nil

	if bot:getLevel() < config.bulkLogin.minimumLevel then
		local targetLevel = math.random(config.bulkLogin.minimumLevel, config.bulkLogin.maximumLevel)
		bot:addExperience(Game.getExperienceForLevel(targetLevel) - bot:getExperience(), false)
		changes.level = targetLevel
	end

	local base = baseVocationId(bot)
	if base == 4 then -- Knight: os tres estilos fisicos ficam utilizaveis.
		changes.skills = raiseSkillTo(bot, SKILL_SWORD, config.bulkLogin.basicSkill) or changes.skills
		changes.skills = raiseSkillTo(bot, SKILL_AXE, config.bulkLogin.basicSkill) or changes.skills
		changes.skills = raiseSkillTo(bot, SKILL_CLUB, config.bulkLogin.basicSkill) or changes.skills
	elseif base == 3 then -- Paladin
		changes.skills = raiseSkillTo(bot, SKILL_DISTANCE, config.bulkLogin.basicSkill) or changes.skills
		changes.skills = raiseSkillTo(bot, SKILL_MAGLEVEL, config.bulkLogin.paladinMagicLevel) or changes.skills
	elseif base == 1 or base == 2 then -- Sorcerer / Druid
		changes.skills = raiseSkillTo(bot, SKILL_MAGLEVEL, config.bulkLogin.basicSkill) or changes.skills
	elseif base == 9 then -- Monk
		changes.skills = raiseSkillTo(bot, SKILL_FIST, config.bulkLogin.basicSkill) or changes.skills
	end

	changes.weapon = replaceStarterWeapon(bot, base)
	bot:setServerBotBootstrap(false)
	return changes
end

-- Session-only gear for controlled actors. Never replace existing equipment
-- or grant items to a character going through persistent bootstrap.
local mageSet = { 27647, 27565, 29423, 16107, 27649, 3079 }
local botSets = {
	[1] = mageSet, [2] = mageSet,
	[3] = { 3387, 27565, 13994, 27650, 16111, 10323 },
	[4] = { 16109, 27565, 13993, 27650, 13999, 13997 },
	[9] = { 3387, 27565, 3388, 0, 3398, 3079 },
}
local gearSlots = { CONST_SLOT_HEAD, CONST_SLOT_NECKLACE, CONST_SLOT_ARMOR, CONST_SLOT_LEFT, CONST_SLOT_LEGS, CONST_SLOT_FEET }
local function equipBot(bot)
	local kit = botSets[baseVocationId(bot)]
	if not kit or not bot:isServerControlled() then return end
	for i, slot in ipairs(gearSlots) do
		if kit[i] > 0 and not bot:getSlotItem(slot) then
			local item = bot:addItem(kit[i], 1, false, 1, slot)
			if item and bot:getSlotItem(slot) ~= item then item:remove() end
		end
	end
end

local function loginBot(index, options)
	if type(Game.createServerPlayer) ~= "function" then
		return false, "O servidor atual não oferece suporte ao controle de bots."
	end

	local definition = config.bots[index]
	if not definition then
		return false, "Número de bot inválido. Use /bot list para consultar a lista."
	end

	local online = Player(definition.name)
	if online then
		if online:isServerControlled() then
			if options and options.bootstrap then bootstrapDatabaseBot(online) end
			ensureBotBackpack(online)
			online:registerEvent("PlayerDeath")
			online:registerEvent("ServerPlayerBotDeath")
			activeBots[index] = makeActiveEntry(index, online, definition)
			if not definition.managed then
				persistActiveBots()
			end
			return false, ("Bot %d (%s) ja esta online."):format(index, definition.name)
		end
		return false, ("O jogador %s está conectado e não pode ser ativado como bot."):format(online:getName())
	end

	if activeBotCount() >= config.maxActiveBots then
		return false, ("O limite de bots ativos (%d) foi atingido."):format(config.maxActiveBots)
	end

	local bot, errorMessage = Game.createServerPlayer(
		definition.name,
		definition.spawn,
		false,
		true,
		definition.instanceId or 0
	)
	if not bot then
		return false, ("Não foi possível conectar o bot %d (%s): %s"):format(index, definition.name, errorMessage or "erro desconhecido")
	end

	local botGuildId = guildId(bot)
	if config.requireGuild and not definition.dynamic and botGuildId == 0 then
		bot:remove()
		return false, ("O bot %d (%s) não pertence a uma guilda e não foi carregado."):format(index, definition.name)
	end
	definition.name = bot:getName()
	if options and options.bootstrap then bootstrapDatabaseBot(bot) else equipBot(bot) end
	ensureBotBackpack(bot)

	activeBots[index] = makeActiveEntry(index, bot, definition)
	bot:registerEvent("PlayerDeath")
	bot:registerEvent("ServerPlayerBotDeath")
	logger.info("[ServerPlayerBots] Loaded bot %d '%s' (guild %d).", index, bot:getName(), botGuildId)

	local baseVocationId = bot:getVocation():getBase():getId()
	local profile = config.vocationProfiles[baseVocationId]
	if not profile then
		logger.warn("[ServerPlayerBots] '%s' has no profile for base vocation %d.", bot:getName(), baseVocationId)
	end

	if not definition.managed then
		persistActiveBots()
	end
	return true, ("Bot %d (%s) logado com sucesso."):format(index, definition.name)
end

local function loginBotByName(name)
	name = tostring(name or ""):gsub("^%s*(.-)%s*$", "%1")
	if name == "" then
		return false, "Informe o nome do personagem que sera ativado como bot."
	end

	local existingIndex = findBotIndex(name)
	if existingIndex then
		return loginBot(existingIndex)
	end

	local online = Player(name)
	if online then
		if not online:isServerControlled() then
			return false, ("O jogador %s está conectado e não pode ser ativado como bot."):format(online:getName())
		end
		return false, ("O personagem %s ja esta ativo como bot."):format(online:getName())
	end

	local index = #config.bots + 1
	config.bots[index] = {
		name = name,
		spawn = Position(155, 55, 7),
		instanceId = 0,
		dynamic = true,
		routeName = "pvp city",
	}

	local success, message = loginBot(index)
	if not success then
		config.bots[index] = nil
		return false, message
	end
	return true, message .. (" Use /bot route %s, <rota> para iniciar o percurso e /bot off %s para desliga-lo."):format(
		config.bots[index].name, config.bots[index].name
	)
end

local function logoutBot(index)
	local definition = config.bots[index]
	if not definition then
		return false, "Número de bot inválido. Use /bot list para consultar a lista."
	end

	local bot = Player(definition.name)
	if not bot then
		activeBots[index] = nil
		if not definition.managed then
			persistActiveBots()
		end
		return false, ("Bot %d (%s) ja esta offline."):format(index, definition.name)
	end
	if not bot:isServerControlled() then
		return false, ("O personagem %s está conectado como jogador e não será desconectado."):format(definition.name)
	end

	activeBots[index] = nil
	if not definition.managed then
		persistActiveBots()
	end
	bot:setServerBotTarget(nil)
	bot:setFollowCreature(nil)
	bot:stopWalk()
	if not definition.managed then
		bot:teleportTo(definition.spawn, true)
	end
	bot:remove()
	logger.info("[ServerPlayerBots] Removed bot %d '%s'.", index, definition.name)
	return true, ("Bot %d (%s) voltou para 155,55,7 e foi desligado."):format(index, definition.name)
end

local function setBotRoute(index, routeName)
	-- Keep the existing default alias, but expose only Castle and autonomous navigation.
	if routeName ~= "castle arena" and routeName ~= "pvp city explorer" and routeName ~= "pvp city" then
		return false, "Rota indisponivel. Escolha Castle Arena ou Navegacao automatica."
	end
	local definition = config.bots[index]
	if not definition then
		return false, "Número de bot inválido. Use /bot list para consultar a lista."
	end
	local route = config.routes[routeName]
	local routeGroup = config.routeGroups[routeName]
	if not route and not routeGroup then
		return false, ("A rota '%s' não existe. Use /bot routes para consultar as opções."):format(routeName)
	end
	if routeName == "castle arena" then
		if not castleArenaMode then
			return false, "A rota da Castle Arena só pode ser aplicada durante o evento. Os bots que pertencem a uma guilda são convocados no início."
		end
		local bot = Player(definition.name)
		if not bot or not bot:isServerControlled() then
			return false, ("Ative o bot %d (%s) antes de envia-lo para o Castle."):format(index, definition.name)
		end
		if guildId(bot) == 0 then
			return false, ("O bot %d (%s) precisa estar em uma guilda para participar do Castle."):format(index, definition.name)
		end
		return joinCastleArenaBot(index, castleArenaMode, false)
	end

	definition.routeName = routeName
	local bot = Player(definition.name)
	if bot and bot:isServerControlled() then
		bot:setServerBotTarget(nil)
		bot:setFollowCreature(nil)
		bot:stopWalk()
		bot:teleportTo(definition.spawn, true)
		activeBots[index] = makeActiveEntry(index, bot, definition)
		persistActiveBots()
	end
	local entry = activeBots[index]
	local selectedName = entry and entry.route and entry.route.name or nil
	local displayName = routeGroup and routeGroup.name or route.name
	if selectedName then
		return true, ("Bot %d (%s) configurado em %s; rota sorteada: %s."):format(index, definition.name, displayName, selectedName)
	end
	return true, ("Bot %d (%s) configurado em %s. A variante sera sorteada quando ele conectar."):format(index, definition.name, displayName)
end

local function setBotRoutePaused(index, paused)
	local definition = config.bots[index]
	if not definition then
		return false, "Número de bot inválido. Use /bot list para consultar a lista."
	end

	local bot = Player(definition.name)
	local entry = activeBots[index]
	if not bot or not bot:isServerControlled() or not entry then
		return false, ("O bot %d (%s) não está ativo."):format(index, definition.name)
	end

	paused = paused == true
	if entry.routePaused == paused then
		return true, ("A rota do bot %d (%s) ja esta %s."):format(
			index, definition.name, paused and "pausada" or "em andamento"
		)
	end

	entry.routePaused = paused
	persistActiveBots()
	entry.nextRouteWalkAt = 0
	entry.routeNodeStartedAt = 0
	entry.routeFailureCount = 0
	entry.lastRoutePosition = nil
	entry.routeStalledTicks = 0
	if paused then
		bot:stopWalk()
	end

	return true, ("Rota do bot %d (%s) %s."):format(
		index, definition.name, paused and "pausada" or "retomada"
	)
end

local function resetTemporaryRoute(entry)
	entry.routeIndex = 1
	entry.randomRouteNodes = {}
	entry.routeWaitUntil = 0
	entry.nextRouteWalkAt = 0
	entry.routeNodeStartedAt = 0
	entry.routeFailureCount = 0
	entry.routeStalledTicks = 0
	entry.lastRoutePosition = nil
	entry.targetMemory = nil
	entry.transitionChase = nil
	Game.clearServerBotTargetCooldowns(entry.id)
	entry.retaliationTargetId = nil
	entry.nextTargetPathCheckAt = 0
	entry.survivalRetreatState = nil
	Game.resetServerBotCombatCooldowns(entry.id)
	Game.clearServerBotWalkIntent(entry.id)
	entry.behavior = "patrol"
	entry.behaviorUntil = 0
end

joinCastleArenaBot = function(index, mode, autoActivated)
	local route = config.routes["castle arena"]
	local entry = activeBots[index]
	if not route or not entry then
		return false, "A rota do Castle não está disponível para este bot."
	end

	local bot = Player(entry.id)
	if not bot or not bot:isServerControlled() or bot:isRemoved() or guildId(bot) == 0 then
		return false, "Somente bots ativos que pertencem a uma guilda podem entrar no Castle."
	end

	if not entry.castleRestore then
		entry.castleRestore = {
			route = entry.route,
			routeName = entry.routeName,
			configuredRouteName = entry.configuredRouteName,
			routePaused = entry.routePaused == true,
			autoActivated = autoActivated == true,
		}
	elseif autoActivated then
		entry.castleRestore.autoActivated = true
	end
	entry.castleArena = { mode = mode }
	entry.route = route
	entry.routeName = "castle arena"
	entry.routePaused = false
	resetTemporaryRoute(entry)
	bot:setServerBotTarget(nil)
	bot:setFollowCreature(nil)
	bot:stopWalk()
	-- A rota comeca diretamente na ante-sala do Castle. Dali cada bot escolhe
	-- um dos quatro teleportes de entrada da arena.
	bot:teleportTo(route.nodes[1].position, true, CONST_ME_TELEPORT)
	return true, ("Bot %d (%s) enviado para o Castle Arena."):format(index, bot:getName())
end

local function startCastleArenaBots(mode)
	local route = config.routes["castle arena"]
	if not route then
		return 0
	end

	castleArenaMode = mode
	local autoActivated = {}
	-- The event must not depend on an administrator pre-logging every bot. Load
	-- each configured character that is offline, then keep only guilded bots in
	-- the Castle. Those loaded exclusively for this round are logged out again
	-- when the event ends, restoring their former offline state.
	for index, definition in ipairs(config.bots) do
		if not Player(definition.name) then
			local success = loginBot(index)
			local bot = Player(definition.name)
			if success and bot and bot:isServerControlled() then
				if guildId(bot) > 0 then
					autoActivated[index] = true
				else
					logoutBot(index)
				end
			end
		end
	end

	local sent = 0
	for index, entry in pairs(activeBots) do
		if joinCastleArenaBot(index, mode, autoActivated[index]) then
			sent = sent + 1
		end
	end
	-- loginBot above recorded the round-only bots; drop them again.
	persistActiveBots()
	return sent
end

local function finishCastleArenaBots()
	local restored = 0
	local logoutAfterEvent = {}
	for _, entry in pairs(activeBots) do
		local restore = entry.castleRestore
		local bot = Player(entry.id)
		if restore then
			if bot and bot:isServerControlled() and not bot:isRemoved() then
				bot:setServerBotTarget(nil)
				bot:setFollowCreature(nil)
				bot:stopWalk()
				teleportBotHome(bot, entry.definition.spawn)
			end
			entry.route = restore.route
			entry.routeName = restore.routeName
			entry.configuredRouteName = restore.configuredRouteName
			entry.routePaused = restore.routePaused
			entry.castleArena = nil
			entry.castleRestore = nil
			restartRoute(entry, false)
			if entry.routePaused and bot then bot:stopWalk() end
			if restore.autoActivated then
				logoutAfterEvent[#logoutAfterEvent + 1] = entry.number
			end
			restored = restored + 1
		end
	end
	castleArenaMode = nil
	for _, index in ipairs(logoutAfterEvent) do
		logoutBot(index)
	end
	return restored
end

ServerPlayerBots = ServerPlayerBots or {}
if ServerPlayerBots.cancelOfflineBatch then
	ServerPlayerBots.cancelOfflineBatch()
end

function ServerPlayerBots.rebuildNavigationCache()
	local cache = rebuildNavigationCache()
	return ("Cache de navegacao reconstruido: %d transicao(oes) valida(s), %d desatualizada(s)."):format(
		cache.validCount, cache.invalidCount
	)
end

function ServerPlayerBots.login(index)
	return loginBot(tonumber(index))
end

function ServerPlayerBots.loginByName(name)
	return loginBotByName(name)
end

local offlineBatch
local managedLogoutBatch

function ServerPlayerBots.getLimit()
	return config.maxActiveBots
end

function ServerPlayerBots.loginAll(requesterId)
	if managedLogoutBatch then
		return 0, { "Desligamento em andamento. Aguarde e use /bot all novamente." }
	end
	local logged = 0
	local messages = {}
	for index = 1, #config.bots do
		if not config.bots[index].managed and not activeBots[index] then
			local success, message = loginBot(index)
			if success then
				logged = logged + 1
			end
			messages[#messages + 1] = message
		end
	end
	if requesterId then
		local _, message = ServerPlayerBots.startManagedPopulation(requesterId)
		messages[#messages + 1] = message
	end
	return logged, messages
end

local offlineBatchStepMs = 200
local managedBatchStepMs = 100
local offlineBatchPageSize = 50
local managedSpawnTiles

local outpost = Position(34113, 32051, 13)

function ServerPlayerBots.patrolHere(player, count)
	if not count or count < 1 or count > 20 or count % 1 ~= 0 then
		return false, "Uso: /bot aqui <1-20>."
	end
	local center = player:getPosition()
	local origin = player:getTile()
	if player:getInstanceId() ~= 0 or not origin or origin:getHouse()
		or origin:hasFlag(TILESTATE_PROTECTIONZONE) or origin:hasFlag(TILESTATE_NOPVPZONE) then
		return false, "Escolha uma area PvP publica, fora de casas, instancias e PZ."
	end
	local moved = 0
	for index = #config.bots, 1, -1 do
		local entry = activeBots[index]
		if entry and entry.definition.managed and entry.route and entry.route.autonomous
			and not entry.castleArena and not entry.routePaused and not entry.pendingDeathRestart then
			local bot = Player(entry.id)
			if bot and bot:isServerControlled() and bot:getHealth() > 0 and bot:getInstanceId() == 0
				and (bot:getPosition().z ~= center.z or bot:getPosition():getDistance(center) > 8) then
				local dest = openPatrolTile(center, bot)
				if not dest then break end
				if bot:teleportTo(dest, true, CONST_ME_TELEPORT) then
					bot:setServerBotTarget(nil)
					bot:setFollowCreature(nil)
					bot:stopWalk()
					restartRoute(entry, false)
					entry.groupFocusLock = nil
					entry.nextDecisionAt = 0
					moved = moved + 1
					if moved >= count then break end
				end
			end
		end
	end
	return moved > 0, ("%d/%d bots em patrulha aqui. Ao morrer voltam ao ponto original."):format(moved, count)
end

local function getManagedSpawn(index, name)
	local number = tonumber(name:match("^City Bot (%d+)$"))
	if number and number >= 1 and number <= 12 then
		local pos = openPatrolTile(outpost)
		if pos then return pos end
	end
	if not managedSpawnTiles then
		managedSpawnTiles = {}
		for _, routeName in ipairs({ "pvp city 1", "pvp city 2" }) do
			for _, node in ipairs(config.routes[routeName].nodes) do
				local position = node.position
				local tile = position and Tile(position)
				if tile and tile:getGround() and not tile:hasFlag(TILESTATE_PROTECTIONZONE) and not node.transitionToZ then
					managedSpawnTiles[#managedSpawnTiles + 1] = position
				end
			end
		end
	end
	if #managedSpawnTiles == 0 then
		return Position(155, 55, 7)
	end
	return managedSpawnTiles[(index - 1) % #managedSpawnTiles + 1]
end

local function readOfflineBotPage(cursor, managed)
	local accountFilter = managed
		and ("AND a.`name` = %s AND p.`save` = 0"):format(db.escapeString(MANAGED_ACCOUNT))
		or ("AND a.`name` <> %s"):format(db.escapeString(MANAGED_ACCOUNT))
	local query = [[
		SELECT p.`id`, p.`name`
		FROM `players` p
		INNER JOIN `accounts` a ON a.`id` = p.`account_id`
		LEFT JOIN `players_online` po ON po.`player_id` = p.`id`
		WHERE p.`id` > %d
		  AND po.`player_id` IS NULL
		  AND p.`deletion` = 0
		  AND p.`group_id` <= 1
		  AND a.`type` = 1
		  %s
		  AND LOWER(p.`name`) <> 'account manager'
		  AND LOWER(p.`name`) NOT LIKE '%%sample%%'
		ORDER BY p.`id` ASC
		LIMIT %d
	]]
	local page = {}
	local resultId = db.storeQuery(query:format(cursor, accountFilter, offlineBatchPageSize))
	if resultId then
		repeat
			page[#page + 1] = result.getString(resultId, "name")
			cursor = result.getNumber(resultId, "id")
		until not result.next(resultId)
		result.free(resultId)
	end
	return page, cursor
end

local function finishOfflineBatch(batch)
	offlineBatch = nil
	local active = activeBotCount()
	local message = ("Lote concluído. Bots ativos: %d/%d. Novas ativações: %d."):format(
		active, batch.target, batch.started)
	local requester = Player(batch.requesterId)
	if requester then
		requester:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, message)
	end
	logger.info("[ServerPlayerBots] Offline batch finished: %d active, target %d, %d started.",
		active, batch.target, batch.started)
end

local function runOfflineBotStep()
	local batch = offlineBatch
	if not batch then
		return
	end
	batch.timer = nil
	if activeBotCount() >= batch.target then
		finishOfflineBatch(batch)
		return
	end

	batch.position = batch.position + 1
	local name = batch.page[batch.position]
	if not name then
		batch.page, batch.cursor = readOfflineBotPage(batch.cursor, batch.managed)
		batch.position = 1
		name = batch.page[1]
	end
	if not name then
		finishOfflineBatch(batch)
		return
	end

	if not Player(name) then
		local index = findBotIndex(name)
		local inserted = not index
		if inserted then
			index = #config.bots + 1
			config.bots[index] = {
				name = name,
				spawn = batch.managed and getManagedSpawn(index, name) or Position(155, 55, 7),
				instanceId = 0,
				dynamic = true,
				fromDatabaseBatch = true,
				managed = batch.managed,
				routeName = "pvp city",
			}
		end
		local ok, success = pcall(loginBot, index, { bootstrap = batch.bootstrap })
		if ok and success then
			batch.started = batch.started + 1
		else
			if not ok then
				logger.error("[ServerPlayerBots] Offline batch login failed: %s", tostring(success))
				local bot = Player(name)
				if bot and bot:isServerControlled() then
					bot:remove()
				end
			end
			if inserted then
				config.bots[index] = nil
			end
		end
	end

	if offlineBatch == batch then
		if activeBotCount() >= batch.target then
			finishOfflineBatch(batch)
		else
			batch.timer = addEvent(runOfflineBotStep, batch.stepMs)
		end
	end
end

function ServerPlayerBots.cancelOfflineBatch()
	local batch = offlineBatch
	offlineBatch = nil
	if batch and batch.timer then
		stopEvent(batch.timer)
	end
end

-- An explicit target is the requested total. The legacy button still adds
-- up to its configured batch size and keeps its existing bootstrap behavior.
function ServerPlayerBots.queueOfflineBots(requesterId, target, managed)
	if offlineBatch or managedLogoutBatch then
		return false, "Já existe um lote de ativação em andamento."
	end
	local active = activeBotCount()
	local bootstrap = target == nil
	local limit = managed and config.maxActiveBots or MANUAL_BATCH_LIMIT
	if target and (target < 1 or target > limit or target % 1 ~= 0) then
		return false, ("Informe um total entre 1 e %d bots."):format(limit)
	end
	target = target or math.min(active + config.bulkLogin.maxActiveBots, limit)
	if active >= target then
		return false, ("Já há %d bots ativos."):format(active)
	end
	offlineBatch = {
		requesterId = requesterId,
		target = target,
		bootstrap = bootstrap,
		managed = managed,
		stepMs = managed and managedBatchStepMs or offlineBatchStepMs,
		started = 0,
		page = {},
		cursor = 0,
		position = 0,
	}
	offlineBatch.timer = addEvent(runOfflineBotStep, offlineBatch.stepMs)
	return true, ("Ativando até %d bots no total. Aguarde a confirmação no chat."):format(target)
end

function ServerPlayerBots.startManagedPopulation(requesterId)
	local account = db.storeQuery(("SELECT `id` FROM `accounts` WHERE `name` = %s LIMIT 1"):format(db.escapeString(MANAGED_ACCOUNT)))
	if not account then
		return false, "A conta reservada de bots nao foi provisionada."
	end
	result.free(account)
	local store = botRestoreStore()
	if requesterId > 0 and store then
		store:set(MANAGED_ENABLED_KEY, true)
	end
	return ServerPlayerBots.queueOfflineBots(requesterId, config.maxActiveBots, true)
end

function ServerPlayerBots.logout(index)
	return logoutBot(tonumber(index))
end

function ServerPlayerBots.logoutByIdentifier(identifier)
	local index = findBotIndex(identifier)
	if not index then
		return false, ("Nenhum bot configurado foi encontrado para '%s'."):format(tostring(identifier or ""))
	end
	return logoutBot(index)
end

function ServerPlayerBots.logoutAll()
	ServerPlayerBots.cancelOfflineBatch()
	-- A delayed startup callback must not bring the bots back after /bot off.
	botRestore.restoring = false
	local store = botRestoreStore()
	if store then
		store:set(MANAGED_ENABLED_KEY, false)
	end
	local removed = 0
	local messages = {}
	local managed = {}
	for index = 1, #config.bots do
		if config.bots[index].managed then
			if activeBots[index] then
				managed[#managed + 1] = index
			end
		else
			local success, message = logoutBot(index)
			if success then
				removed = removed + 1
			end
			messages[#messages + 1] = message
		end
	end
	if #managed > 0 and not managedLogoutBatch then
		managedLogoutBatch = managed
		local position = 0
		local function step()
			position = position + 1
			if not managed[position] or botRestore.shuttingDown then
				managedLogoutBatch = nil
				return
			end
			logoutBot(managed[position])
			addEvent(step, 50)
		end
		addEvent(step, 50)
		messages[#messages + 1] = ("%d bots da conta reservada serao desligados em fila."):format(#managed)
	end
	return removed, messages
end

function ServerPlayerBots.setRoute(index, routeName)
	return setBotRoute(tonumber(index), tostring(routeName or ""):lower())
end

function ServerPlayerBots.setRouteByIdentifier(identifier, routeName)
	local index = findBotIndex(identifier)
	if not index then
		return false, ("Nenhum bot configurado foi encontrado para '%s'."):format(tostring(identifier or ""))
	end
	return setBotRoute(index, tostring(routeName or ""):lower())
end

function ServerPlayerBots.setRouteAll(routeName)
	local changed = 0
	local messages = {}
	for index = 1, #config.bots do
		local success, message = setBotRoute(index, tostring(routeName or ""):lower())
		if success then
			changed = changed + 1
		end
		messages[#messages + 1] = message
	end
	return changed, messages
end

function ServerPlayerBots.setPausedByIdentifier(identifier, paused)
	local index = findBotIndex(identifier)
	if not index then
		return false, ("Nenhum bot configurado foi encontrado para '%s'."):format(tostring(identifier or ""))
	end
	return setBotRoutePaused(index, paused)
end

function ServerPlayerBots.setPausedAll(paused)
	local changed = 0
	local messages = {}
	for index = 1, #config.bots do
		local success, message = setBotRoutePaused(index, paused)
		if success then
			changed = changed + 1
		end
		messages[#messages + 1] = message
	end
	return changed, messages
end

function ServerPlayerBots.startCastleArena(mode)
	return startCastleArenaBots(mode)
end

function ServerPlayerBots.finishCastleArena()
	return finishCastleArenaBots()
end

function ServerPlayerBots.getMenuBots(page)
	local pageSize = 50
	local pageCount = math.max(1, math.ceil(#config.bots / pageSize))
	page = math.min(math.max(1, page or 1), pageCount)
	local result = {}
	for index = (page - 1) * pageSize + 1, math.min(page * pageSize, #config.bots) do
		local definition = config.bots[index]
		local bot = Player(definition.name)
		local entry = activeBots[index]
		local status = "offline"
		if bot then
			if bot:isServerControlled() then
				status = entry and entry.routePaused and "bot online - rota pausada" or "bot online"
			else
				status = "jogador online"
			end
		end
		result[#result + 1] = {
			identifier = tostring(index),
			name = definition.name,
			label = ("%d - %s [%s]"):format(index, definition.name, status),
		}
	end
	return result, page, pageCount
end

function ServerPlayerBots.getMenuRoutes()
	return {
		{ key = "castle arena", label = "Castle Arena [somente evento ativo]" },
		{ key = "pvp city explorer", label = "PvP City - Navegacao automatica" },
	}
end

function ServerPlayerBots.getRoutes()
	return {
		"castle arena - Castle Arena [somente evento ativo]",
		"pvp city explorer - PvP City - Navegacao automatica",
	}
end

function ServerPlayerBots.getList(page)
	local pageSize = 50
	local pageCount = math.max(1, math.ceil(#config.bots / pageSize))
	page = math.min(math.max(1, page or 1), pageCount)
	local result = {}
	for index = (page - 1) * pageSize + 1, math.min(page * pageSize, #config.bots) do
		local definition = config.bots[index]
		local bot = Player(definition.name)
		local status = bot and (bot:isServerControlled() and "online (bot)" or "online (jogador)") or "offline"
		local entry = activeBots[index]
		local route = entry and entry.route or (definition.routeName and config.routes[definition.routeName])
		local routeGroup = definition.routeName and config.routeGroups[definition.routeName]
		local position = bot and bot:getPosition()
		local runtime = ""
		if entry and position then
			local target = bot:getTarget()
			local follow = bot:getFollowCreature()
			local tile = bot:getTile()
			runtime = (" | percurso: %s | ponto: %d | pos: %d,%d,%d | PZ: %s | alvo: %s | follow: %s"):format(
				entry.routePaused and "pausado" or "ativo",
				entry.routeIndex or 1, position.x, position.y, position.z,
				tile and tile:hasFlag(TILESTATE_PROTECTIONZONE) and "sim" or "nao",
				target and target:getName() or "nenhum",
				follow and follow:getName() or "nenhum"
			)
		end
		result[#result + 1] = ("%d - %s: %s | rota: %s%s"):format(
			index, definition.name, status,
			route and route.name or (routeGroup and (routeGroup.name .. " (aguardando sorteio)") or "nenhuma"), runtime
		)
	end
	return result, page, pageCount
end

function ServerPlayerBots.getConfiguredNames()
	local names = {}
	for _, definition in ipairs(config.bots) do
		names[#names + 1] = definition.name
	end
	return names
end

-- Logs the saved bots back in one per step, through loginBot, so the rules
-- (limit, guild, real player online with the name, already active) stay the same
-- and no instance is created twice. The offline-batch bootstrap is not repeated.
local function restoreActiveBots()
	local store = botRestoreStore()
	local saved = store and store:get(BOT_RESTORE_KEY)
	if type(saved) ~= "string" or saved == "" then
		return 0
	end
	local queue = {}
	for line in saved:gmatch("[^\n]+") do
		local name, routeName, paused = line:match("^([^\t]+)\t([^\t]*)\t([01])$")
		if name then
			queue[#queue + 1] = { name = name, routeName = routeName, paused = paused == "1" }
		end
	end
	if #queue == 0 then
		return 0
	end

	botRestore.restoring = true
	local restored, position = 0, 0
	local function step()
		if not botRestore.restoring then
			return
		end
		position = position + 1
		local item = queue[position]
		if not item or botRestore.shuttingDown then
			botRestore.restoring = false
			logger.info("[ServerPlayerBots] Restored %d of %d bot(s) that were active before the restart.",
				restored, #queue)
			persistActiveBots()
			return
		end
		local index = findBotIndex(item.name)
		local inserted = not index
		if inserted then
			index = #config.bots + 1
			config.bots[index] = {
				name = item.name,
				spawn = Position(155, 55, 7),
				instanceId = 0,
				dynamic = true,
				routeName = "pvp city",
			}
		end
		if RESTORABLE_ROUTES[item.routeName] then
			config.bots[index].routeName = item.routeName
		end
		local ok, success = pcall(loginBot, index)
		if ok and success then
			restored = restored + 1
			if item.paused then
				setBotRoutePaused(index, true)
			end
		else
			if not ok then
				logger.error("[ServerPlayerBots] Restoring '%s' failed: %s", item.name, tostring(success))
			end
			if inserted and index == #config.bots then
				config.bots[index] = nil
			end
		end
		addEvent(step, botRestore.stepMs)
	end
	addEvent(step, botRestore.startDelayMs)
	return #queue
end

local startup = GlobalEvent("ServerPlayerBotsStartup")

local function clearManagedOnlineRows()
	return db.query(("DELETE po FROM `players_online` po JOIN `players` p ON p.`id` = po.`player_id` "
		.. "JOIN `accounts` a ON a.`id` = p.`account_id` WHERE a.`name` = %s AND p.`save` = 0"):format(
		db.escapeString(MANAGED_ACCOUNT)))
end

local function restoreManagedPopulation()
	if botRestore.shuttingDown then
		return
	end
	if botRestore.restoring then
		addEvent(restoreManagedPopulation, 1000)
		return
	end
	local store = botRestoreStore()
	if store and store:get(MANAGED_ENABLED_KEY) == false then
		return
	end
	local _, message = ServerPlayerBots.startManagedPopulation(0)
	logger.info("[ServerPlayerBots] " .. message)
end

function startup.onStartup()
	clearManagedOnlineRows()
	-- Build the bounded PvP City candidate map once the world map is loaded.
	-- Confirmed floor links are then learned only from actual bot movement.
	scanPvPCityNavigation(config.routes["pvp city explorer"])
	if config.loginOnStartup then
		local logged = ServerPlayerBots.loginAll()
		logger.info("[ServerPlayerBots] Automatically logged in %d bot(s).", logged)
	else
		logger.info("[ServerPlayerBots] Manual login ready. Use /bot all or /bot <number>.")
	end
	if config.restoreActiveOnStartup then
		local queued = restoreActiveBots()
		if queued > 0 then
			logger.info("[ServerPlayerBots] Restoring %d bot(s) that were active before the restart.", queued)
		end
	end
	addEvent(restoreManagedPopulation, botRestore.startDelayMs)
	return true
end

startup:register()

-- Called only for the individual job whose native deadline has expired.
local function runBotWork(id, index, work)
	local entry = activeBots[index]
	if not entry or entry.id ~= id then
		return false
	end
	if work == 3 then -- session removed
		activeBots[index] = nil
		if not entry.definition.managed then
			persistActiveBots()
		end
		return true
	end
	if work == 2 then -- strategy
		thinkBot(entry)
	elseif work == 0 then -- recovery
		local bot = Player(id)
		if not bot then
			return false
		end
		local vocation = bot:getVocation()
		local base = vocation and vocation:getBase()
		local profile = base and config.vocationProfiles[base:getId()] or nil
		handleEmergencyRetreat(bot, entry, profile)
	end
	if activeBots[index] == entry then
		Game.setServerBotCombatState(id, entry.route and entry.route.type or "",
			entry.route and entry.route.allowRetaliation ~= false or false,
			entry.survivalRetreatState ~= nil, entry.retaliationTargetId or 0, entry.routePaused == true)
	end
	return true
end

assert(Game.configureServerBotRuntime(runBotWork, config.vocationProfiles,
	config.emergencyHealthRetreatThreshold, config.mageManaRetreatThreshold),
	"Could not register the native server bot policy.")

local shutdown = GlobalEvent("ServerPlayerBotsShutdown")

function shutdown.onShutdown()
	-- Record the bots active right now (the KV is written by the shutdown save that
	-- follows), then keep that list: the removals below are the shutdown itself.
	if not botRestore.restoring then
		persistActiveBots()
	end
	botRestore.shuttingDown = true
	flushRecoveryLog(os.mtime())
	ServerPlayerBots.cancelOfflineBatch()
	-- The player removal path still cleans each online row if the batch query fails.
	clearManagedOnlineRows()
	for _, entry in pairs(activeBots) do
		local bot = Player(entry.id)
		if bot and bot:isServerControlled() then
			bot:setServerBotTarget(nil)
			bot:setFollowCreature(nil)
			bot:remove()
		end
	end
	activeBots = {}
	return true
end

shutdown:register()
