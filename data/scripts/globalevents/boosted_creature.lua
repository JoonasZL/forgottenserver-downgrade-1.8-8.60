local function today()
	return os.date('%Y-%m-%d')
end

local function getSaved(date)
	local query = db.storeQuery('SELECT `boostname` FROM `boosted_creature` WHERE `date` = '
		.. db.escapeString(date) .. ' ORDER BY `slot`')
	if not query then return {} end
	local names = {}
	repeat
		names[#names + 1] = result.getString(query, 'boostname')
	until not result.next(query)
	result.free(query)
	return names
end

local function pickFour()
	local pool, seen = {}, {}
	for _, name in ipairs(BOOSTED_MONSTER_LIST) do
		local key = name:lower()
		if not seen[key] then
			seen[key] = true
			pool[#pool + 1] = name
		end
	end
	local names = {}
	for i = 1, math.min(4, #pool) do
		local chosen = math.random(i, #pool)
		pool[i], pool[chosen] = pool[chosen], pool[i]
		names[i] = pool[i]
	end
	return names
end

local function boostedMessage(names)
	return "[Criaturas do dia] " .. table.concat(names, ", ")
		.. ". Experiência e saque em dobro, com reaparecimento mais rápido."
end

local currentDate = ''
local function refreshBoosted(announce)
	local date = today()
	if date == currentDate then return end
	local names = getSaved(date)
	if #names ~= 4 then
		names = pickFour()
		for slot, name in ipairs(names) do
			local query = 'INSERT INTO `boosted_creature` (`date`,`slot`,`boostname`) VALUES ('
				.. db.escapeString(date) .. ',' .. slot .. ',' .. db.escapeString(name)
				.. ') ON DUPLICATE KEY UPDATE `boostname` = VALUES(`boostname`)'
			if not db.query(query) then
				logError('Unable to save boosted creature: ' .. name)
			end
		end
	end
	Game.setBoostedCreatures(names)
	currentDate = date
	local message = boostedMessage(names)
	if announce then
		for _, player in ipairs(Game.getPlayers()) do
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, message)
		end
	end
	logInfo('>> ' .. message)
end

local boostedStartup = GlobalEvent('BoostedCreatureStartup')
function boostedStartup.onStartup()
	refreshBoosted(false)
	return true
end
boostedStartup:register()

local boostedRefresh = GlobalEvent('BoostedCreatureRefresh')
boostedRefresh:interval(60 * 1000)
function boostedRefresh.onThink(interval)
	refreshBoosted(true)
	return true
end
boostedRefresh:register()

local loginBoosted = CreatureEvent('BoostedCreatureLogin')
function loginBoosted.onLogin(player)
	local names = Game.getBoostedCreatures()
	if #names > 0 then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, boostedMessage(names))
	end
	if player.isUsingAstraClient and player:isUsingAstraClient()
		and CustomBosstiary and CustomBosstiary.getBoostedBoss then
		local boss = CustomBosstiary.getBoostedBoss()
		if boss and boss.name then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE,
				'[Chefe do dia] ' .. boss.name .. '. Saque e progresso no Bosstiário adicionais.')
		end
	end
	return true
end
loginBoosted:register()
