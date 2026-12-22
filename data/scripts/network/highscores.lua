local opcode, marker = 0xB1, 0x31525348 -- HSR1
local ALL_VOCATIONS = 0xFFFFFFFF
local FIRST, OWN = 0, 1
local options = {
	refreshSeconds = 60,
	excludedCharacters = { "Account Manager" },
	excludedAccounts = {}, -- Add account IDs for QA characters that should be private.
}
local categoryOrder = {
	{ 0, "Experience Points", "experience" },
	{ 8, "Magic Level", "maglevel" },
	{ 1, "Fist Fighting", "skill_fist" },
	{ 2, "Club Fighting", "skill_club" },
	{ 3, "Sword Fighting", "skill_sword" },
	{ 4, "Axe Fighting", "skill_axe" },
	{ 5, "Distance Fighting", "skill_dist" },
	{ 6, "Shielding", "skill_shielding" },
	{ 7, "Fishing", "skill_fishing" },
}
local categories = {}
for _, category in ipairs(categoryOrder) do
	categories[category[1]] = category
end

-- The legacy protocol already reserves these five filter IDs.
local families = { 4, 3, 1, 2, 9 }
local vocations = { { ALL_VOCATIONS, "(all)", {} } }
local vocationById = { [ALL_VOCATIONS] = vocations[1] }
local vocationNames = {}
local function loadAdditionalCategories()
	if getAchievements and PlayerStorageKeys and PlayerStorageKeys.achievementsBase then
		local cases = {}
		local definitions = getAchievements()
		local base = PlayerStorageKeys.achievementsBase
		for id = 1, #definitions do
			local points = definitions[id].points
			if math.type(points) == "integer" and points > 0 then
				cases[#cases + 1] = ("WHEN %d THEN %d"):format(base + id, points)
			end
		end
		if #cases > 0 then
			local join = ("LEFT JOIN (SELECT s.player_id, SUM(CASE s.%s %s ELSE 0 END) AS points " ..
				"FROM player_storage s WHERE s.%s BETWEEN %d AND %d AND s.value > 0 GROUP BY s.player_id) score " ..
				"ON score.player_id = p.id"):format("`key`", table.concat(cases, " "), "`key`", base + 1, base + #definitions)
			local row = { 9, "Achievement Points", nil, "COALESCE(score.points, 0)", join }
			categoryOrder[#categoryOrder + 1], categories[row[1]] = row, row
		end
	end
	if configManager.getBoolean(configKeys.BESTIARY_SYSTEM_ENABLED) and Game.getBosstiaryPoints then
		local row = { 10, "Boss Points", nil, "COALESCE(score.points, 0)",
			"LEFT JOIN player_bosstiary score ON score.player_id = p.id" }
		categoryOrder[#categoryOrder + 1], categories[row[1]] = row, row
	end
end

local function loadVocations()
	if next(vocationNames) then return end
	loadAdditionalCategories()
	local byRoot = {}
	for _, vocation in ipairs(Game.getVocations()) do
		local id = vocation:getId()
		vocationNames[id] = vocation:getName():sub(1, 64)
		local base = vocation
		for depth = 1, 16 do
			local previous = base:getDemotion()
			if not previous or previous:getId() == base:getId() or previous:getId() == 0 then
				break
			end
			base = previous
		end
		local root = base:getId()
		byRoot[root] = byRoot[root] or {}
		table.insert(byRoot[root], id)
	end
	for filterId, root in ipairs(families) do
		if byRoot[root] then
			local row = { filterId, vocationNames[root], byRoot[root] }
			vocations[#vocations + 1], vocationById[filterId] = row, row
		end
	end
end

local restrictions
local function allowedRows(vocation)
	if not restrictions then
		local fields = { "p.group_id <= 1", "p.deletion = 0", "a.type = " .. ACCOUNT_TYPE_NORMAL }
		local names, accounts = {}, {}
		for _, name in ipairs(options.excludedCharacters) do
			names[#names + 1] = db.escapeString(name)
		end
		for _, id in ipairs(options.excludedAccounts) do
			if math.type(id) == "integer" and id > 0 then accounts[#accounts + 1] = id end
		end
		if #names > 0 then fields[#fields + 1] = "p.name NOT IN (" .. table.concat(names, ",") .. ")" end
		if #accounts > 0 then fields[#fields + 1] = "p.account_id NOT IN (" .. table.concat(accounts, ",") .. ")" end
		restrictions = table.concat(fields, " AND ")
	end
	local ids = vocationById[vocation][3]
	return restrictions .. (#ids > 0 and " AND p.vocation IN (" .. table.concat(ids, ",") .. ")" or "")
end

local function publicWorld()
	local mode = Game.getWorldType()
	local flag = mode == WORLD_TYPE_NO_PVP and 2 or mode == WORLD_TYPE_PVP_ENFORCED and 4 or 1
	return configManager.getString(configKeys.SERVER_NAME):sub(1, 64), flag
end

-- Cache only requested pages. Concurrent requests for an identical page share one DB job.
local cache, pending, latest = {}, {}, {}
local cacheCount, inFlight = 0, 0
local function cacheResult(key, value)
	if not cache[key] and cacheCount >= 96 then
		local oldestKey, oldest
		for k, entry in pairs(cache) do
			if not oldest or entry.timestamp < oldest then oldestKey, oldest = k, entry.timestamp end
		end
		cache[oldestKey], cacheCount = nil, cacheCount - 1
	end
	if not cache[key] then cacheCount = cacheCount + 1 end
	cache[key] = value
end

local function sendCip(player, request, snapshot, status)
	local rows, world, worldType = {}, publicWorld()
	local own = player:getGuid()
	for _, row in ipairs(snapshot and snapshot.rows or {}) do
		rows[#rows + 1] = string.pack("<I4s2s2I4BI4I4", row.rank, row.name,
			vocationNames[row.vocation] or "", row.level, row.id == own and 1 or 0, row.low, row.high)
	end
	local lists = { string.pack("<B", #vocations) }
	for _, row in ipairs(vocations) do lists[#lists + 1] = string.pack("<I4s2", row[1], row[2]) end
	lists[#lists + 1] = string.pack("<B", #categoryOrder)
	for _, row in ipairs(categoryOrder) do lists[#lists + 1] = string.pack("<Bs2", row[1], row[2]) end
	local data = string.pack("<I4BI4Bs2BBI4BI4I4I4I4B", marker, 1, request.serial, status,
		world, worldType, request.worldMask, request.vocation, request.category,
		snapshot and snapshot.page or 1, snapshot and snapshot.pages or 1,
		snapshot and snapshot.timestamp or 0,
		snapshot and math.max(0, os.time() - snapshot.timestamp) or 0, #rows) .. table.concat(rows) .. table.concat(lists)
	local frame = string.pack("<BI2", opcode, #data) .. data
	local out <close> = NetworkMessage()
	if out.addBytes then
		if not out:addBytes(frame) then return end
	else
		for i = 1, #frame do out:addByte(frame:byte(i)) end
	end
	out:sendToPlayer(player)
end

local function sendLegacy(player, request, snapshot)
	local world = publicWorld()
	local own = player:getGuid()
	local out <close> = NetworkMessage()
	out:addByte(opcode)
	out:addByte(0)
	out:addByte(1)
	out:addString(world)
	out:addString(request.world == "" and "All Game Worlds" or world)
	out:addByte(0)
	out:addByte(0)
	out:addByte(#vocations)
	for _, row in ipairs(vocations) do out:addU32(row[1]); out:addString(row[2]) end
	out:addU32(request.vocation)
	local legacyCategories = 9
	out:addByte(legacyCategories)
	for i = 1, legacyCategories do
		local row = categoryOrder[i]
		out:addByte(row[1])
		out:addString(row[2])
	end
	out:addByte(request.category)
	out:addU16(math.min(snapshot.page, 65535))
	out:addU16(math.min(snapshot.pages, 65535))
	out:addByte(#snapshot.rows)
	for _, row in ipairs(snapshot.rows) do
		out:addU32(row.rank)
		out:addString(row.name)
		out:addString("")
		out:addByte(math.min(row.vocation, 255))
		out:addString(world)
		out:addU16(math.min(row.level, 65535))
		out:addByte(row.id == own and 1 or 0)
		out:addU32(row.low)
		out:addU32(row.high)
	end
	out:addByte(0xFF)
	out:addByte(0)
	out:addByte(1)
	out:addU32(snapshot.timestamp)
	out:sendToPlayer(player)
end

local function respond(player, request, snapshot, status)
	if request.serial then
		sendCip(player, request, snapshot, status)
	elseif snapshot then
		sendLegacy(player, request, snapshot)
	end
end

local function queryFor(request, guid)
	local category = categories[request.category]
	local points = category[4] or ("p." .. category[3])
	local consider = category[5] or ""
	local pageField = request.action == OWN and "GREATEST(1, CEIL(summary.own_rank / %d))"
		or "LEAST(%d, summary.pages)"
	local pageExpr = pageField:format(request.action == OWN and request.limit or request.page)
	return ([[
		WITH ranked AS (
			SELECT p.id, p.name, p.level, p.vocation, %s AS points,
			       ROW_NUMBER() OVER (ORDER BY %s DESC, p.level DESC, p.name ASC, p.id ASC) AS placement
			FROM players p JOIN accounts a ON a.id = p.account_id
			%s
			WHERE %s
		), summary AS (
			SELECT GREATEST(1, CEIL(COUNT(*) / %d)) AS pages,
			       COALESCE(MAX(CASE WHEN id = %d THEN placement ELSE 0 END), 0) AS own_rank
			FROM ranked
		), bounds AS (
			SELECT %s AS page, pages, own_rank FROM summary
		)
		SELECT bounds.page, bounds.pages, bounds.own_rank, r.id, r.name, r.level, r.vocation, r.placement,
		       MOD(r.points, 4294967296) AS low_points, CAST(r.points AS DECIMAL(20, 0)) DIV 4294967296 AS high_points
		FROM bounds LEFT JOIN ranked r ON r.placement > (bounds.page - 1) * %d AND r.placement <= bounds.page * %d
		ORDER BY r.placement ASC
	]]):format(points, points, consider, allowedRows(request.vocation), request.limit, guid, pageExpr, request.limit, request.limit)
end

local function loadPage(player, request)
	local id, guid = player:getId(), player:getGuid()
	local own = request.action == OWN and guid or 0
	local key = table.concat({ request.category, request.vocation, request.limit, own,
		request.action == OWN and 1 or request.page }, "/")
	local now = os.time()
	local entry = cache[key]
	if entry and now - entry.timestamp < options.refreshSeconds then
		latest[id] = nil
		respond(player, request, entry, request.action == OWN and not entry.own and 2 or 0)
		return
	end
	local task = pending[key]
	if not task and inFlight >= 8 then
		respond(player, request, nil, 1)
		return
	end
	if task and task.count >= 128 and not task.waiters[id] then
		respond(player, request, nil, 1)
		return
	end
	latest[id] = request
	if task then
		if not task.waiters[id] then task.count = task.count + 1 end
		task.waiters[id] = { request, guid }
		return
	end
	task = { waiters = { [id] = { request, guid } }, count = 1 }
	pending[key], inFlight = task, inFlight + 1
	db.asyncStoreQuery(queryFor(request, own), function(resultId)
		pending[key], inFlight = nil, inFlight - 1
		local snapshot
		if resultId then
			snapshot = {
				page = result.getDataLong(resultId, "page"),
				pages = result.getDataLong(resultId, "pages"),
				own = result.getDataLong(resultId, "own_rank") ~= 0,
				timestamp = now,
				rows = {},
			}
			repeat
				local characterId = result.getDataInt(resultId, "id")
				if characterId and characterId > 0 then
					snapshot.rows[#snapshot.rows + 1] = {
						id = characterId,
						name = (result.getDataString(resultId, "name") or ""):sub(1, 64),
						vocation = result.getDataInt(resultId, "vocation"),
						level = math.min(0xFFFFFFFF, result.getDataLong(resultId, "level")),
						rank = result.getDataLong(resultId, "placement"),
						low = result.getDataLong(resultId, "low_points"),
						high = result.getDataLong(resultId, "high_points"),
					}
				end
			until not result.next(resultId)
			result.free(resultId)
			cacheResult(key, snapshot)
		end
		for playerId, waiter in pairs(task.waiters) do
			local wanted, owner = waiter[1], waiter[2]
			if latest[playerId] == wanted then
				latest[playerId] = nil
				local viewer = Player(playerId)
				if viewer and viewer:getGuid() == owner then
					local status = not snapshot and 1 or wanted.action == OWN and not snapshot.own and 2 or 0
					respond(viewer, wanted, snapshot, status)
				end
			end
		end
	end)
end

local function readRequest(msg, cip)
	if cip then
		if NetworkGuard.remaining(msg) ~= 21 or msg:getU32() ~= marker or msg:getByte() ~= 1 then return end
		local request = { serial = msg:getU32(), action = msg:getByte(), category = msg:getByte(),
			vocation = msg:getU32(), page = msg:getU32(), worldMask = msg:getByte(), limit = 20, world = "" }
		-- The server page field is fixed-width, followed by one reserved byte.
		if msg:getByte() ~= 0 or request.serial == 0 or request.worldMask > 31 then return end
		return request
	end
	local request = { action = NetworkGuard.readByte(msg), category = NetworkGuard.readByte(msg),
		vocation = NetworkGuard.readU32(msg), world = NetworkGuard.readString(msg, 64) }
	if request.world == nil or not NetworkGuard.canRead(msg, 2) then return end
	request.worldMask = msg:getByte()
	msg:getByte() -- BattlEye
	request.page = request.action == FIRST and NetworkGuard.readU16(msg) or 1
	local limit = NetworkGuard.readByte(msg)
	if not request.page or not limit then return end
	request.limit = math.max(5, math.min(30, limit))
	return request
end

local handler = PacketHandler(opcode)
function handler.onReceive(player, msg)
	local client = player:getClient()
	local cip = client and client.os == CLIENTOS_CUSTOM_DLL and client.version == 860
	if not cip and not player:isUsingAstraClient() and not player:isUsingFonticakClient() then return end
	local request = readRequest(msg, cip)
	if not request or request.action ~= FIRST and request.action ~= OWN then return end
	loadVocations()
	if not categories[request.category] or not cip and request.category > 8 then return end
	if not vocationById[request.vocation] or not NetworkGuard.cooldown(player, "highscores", 650) then return end
	request.page = math.max(1, request.page)
	local world, flag = publicWorld()
	if request.world ~= "" and request.world ~= world or request.worldMask ~= 0 and request.worldMask & flag == 0 then
		latest[player:getId()] = nil
		local empty = { page = 1, pages = 1, timestamp = os.time(), rows = {} }
		respond(player, request, empty, request.action == OWN and 2 or 0)
		return
	end
	loadPage(player, request)
end
handler:register()
