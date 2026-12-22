-- TOP 1 per vocation family: ranking matches the site's reset/level/experience order.
-- The bonus is runtime-only; it follows the current leader without a persistent storage.
local families = {
	{ baseId = 4, name = "Knight", ids = { 4, 8, 14 } },
	{ baseId = 2, name = "Druid", ids = { 2, 6, 12 } },
	{ baseId = 1, name = "Sorcerer", ids = { 1, 5, 11 } },
	{ baseId = 3, name = "Paladin", ids = { 3, 7, 13 } },
	{ baseId = 9, name = "Monk", ids = { 9, 10, 15 } },
}

local familyByBaseId = {}
for _, family in ipairs(families) do
	familyByBaseId[family.baseId] = family
end

TopVocationBonus = TopVocationBonus or {}
TopVocationBonus.winners = TopVocationBonus.winners or {}
TopVocationBonus.initialized = TopVocationBonus.initialized or false

local function bonusDescription()
	return "+5% na recuperação das suas potions de vida e mana e +5% de dano contra monstros e jogadores"
end

local function isEligible(player)
	if not player or not player:isPlayer() or player:isServerControlled() then
		return false
	end
	local accountId = player:getAccountId()
	return accountId ~= 1 and accountId ~= 3 and player:getGroup():getId() < 3
end

local function baseId(player)
	local vocation = player:getVocation()
	local base = vocation and vocation:getBase()
	return base and base:getId() or 0
end

local function isHigher(a, b)
	if not b then return true end
	if a.reset ~= b.reset then return a.reset > b.reset end
	if a.level ~= b.level then return a.level > b.level end
	if a.experience ~= b.experience then return a.experience > b.experience end
	if a.name ~= b.name then return a.name < b.name end
	return a.guid < b.guid
end

local function configuredBotFilter()
	if not ServerPlayerBots or not ServerPlayerBots.getConfiguredNames then
		return ""
	end
	local names = ServerPlayerBots.getConfiguredNames()
	if #names == 0 then return "" end
	local quoted = {}
	for _, name in ipairs(names) do
		quoted[#quoted + 1] = db.escapeString(name)
	end
	return " AND `name` NOT IN (" .. table.concat(quoted, ",") .. ")"
end

local function leaderQuery()
	local branches = {}
	for _, family in ipairs(families) do
		branches[#branches + 1] = ("WHEN `vocation` IN (%s) THEN %d"):format(
			table.concat(family.ids, ","), family.baseId)
	end
	return ([[
		WITH eligible AS (
			SELECT `id`, `name`, `reset`, `level`, `experience`, CASE %s END AS base_id
			FROM `players` WHERE `group_id` < 3 AND `deletion` = 0 AND `account_id` NOT IN (1,3)%s
		), ranked AS (
			SELECT eligible.*, ROW_NUMBER() OVER (PARTITION BY base_id ORDER BY
				`reset` DESC, `level` DESC, `experience` DESC, `name` ASC, `id` ASC) AS place_no
			FROM eligible WHERE base_id IS NOT NULL
		)
		SELECT * FROM ranked WHERE place_no = 1
	]]):format(table.concat(branches, " "), configuredBotFilter())
end

local function applyLeaders(candidates)
	-- Reacquire online players on the game thread, including new logins.
	local online = Game.getPlayers()

	-- Current online progress can be newer than the last asynchronous SQL save.
	for _, player in ipairs(online) do
		if isEligible(player) then
			local id = baseId(player)
			if familyByBaseId[id] then
				local candidate = {
					guid = player:getGuid(), name = player:getName(),
					reset = player:getReset(), level = player:getLevel(),
					experience = player:getExperience(),
				}
				if isHigher(candidate, candidates[id]) then candidates[id] = candidate end
			end
		end
	end

	local winners = {}
	local winnerNames = {}
	for _, family in ipairs(families) do
		local candidate = candidates[family.baseId]
		winners[family.baseId] = candidate and candidate.guid or nil
		winnerNames[family.baseId] = candidate and candidate.name or nil
	end

	for _, player in ipairs(online) do
		local id = baseId(player)
		local hadBonus = player:hasTopVocationBonus()
		local hasBonus = isEligible(player) and winners[id] == player:getGuid()
		player:setTopVocationBonus(hasBonus)
		local family = familyByBaseId[id]
		if family and hasBonus and not hadBonus then
			player:sendTextMessage(MESSAGE_STATUS_CONSOLE_ORANGE,
				("[TOP 1 %s] Parabéns! Você conquistou o topo da sua vocação. Enquanto liderar, receberá %s.")
				:format(family.name, bonusDescription()))
		elseif family and hadBonus and not hasBonus then
			player:sendTextMessage(MESSAGE_STATUS_CONSOLE_ORANGE,
				("[TOP 1 %s] Sua coroa passou para %s. O bônus de TOP 1 foi encerrado. A próxima conquista pode ser sua!")
				:format(family.name, winnerNames[id] or "outro aventureiro"))
		end
	end

	if TopVocationBonus.initialized then
		for _, family in ipairs(families) do
			local id = family.baseId
			if winners[id] and winners[id] ~= TopVocationBonus.winners[id] then
				local message = ("[TOP 1 %s] %s alcancou o topo da vocacao %s e conquistou %s!")
					:format(family.name, winnerNames[id], family.name, bonusDescription())
				for _, player in ipairs(online) do
					player:sendTextMessage(MESSAGE_STATUS_CONSOLE_ORANGE, message)
				end
			end
		end
	end
	TopVocationBonus.winners = winners
	TopVocationBonus.initialized = true
end

local pending
function TopVocationBonus.refresh()
	-- A burst of logins shares one database job. If the queue rejects it,
	-- the next periodic refresh retries and invalidates any late response.
	local now = os.time()
	if pending and now - pending.started < 30 then return end
	local request = {started = now}
	pending = request
	db.asyncStoreQuery(leaderQuery(), function(row)
		if pending ~= request then
			if row then result.free(row) end
			return
		end
		pending = nil
		if not row then return end
		local candidates = {}
		repeat
			candidates[result.getDataInt(row, "base_id")] = {
				guid = result.getDataInt(row, "id"),
				name = result.getDataString(row, "name"),
				reset = result.getDataInt(row, "reset"),
				level = result.getDataInt(row, "level"),
				experience = result.getDataLong(row, "experience"),
			}
		until not result.next(row)
		result.free(row)
		applyLeaders(candidates)
	end)
end

local login = CreatureEvent("TopVocationBonusLogin")
function login.onLogin(player)
	if not player:isServerControlled() then TopVocationBonus.refresh() end
	return true
end
login:register()

local refresh = GlobalEvent("TopVocationBonusRefresh")
function refresh.onThink(interval)
	TopVocationBonus.refresh()
	return true
end
refresh:interval(30000)
refresh:register()
