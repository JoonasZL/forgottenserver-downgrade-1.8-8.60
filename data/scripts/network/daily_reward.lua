local Calendar = dofile("data/lib/core/reward_calendar.lua")
local OPCODE, MARKER = 0x4F, 0x31575244 -- DRW1
local LEGACY_CYCLE_LENGTH, HISTORY_LIMIT = 7, 25
local STORAGES = {
	lastDay = PlayerStorageKeys.dailyRewardLastDay,
	rewardIndex = PlayerStorageKeys.dailyRewardIndex,
	streak = PlayerStorageKeys.dailyRewardStreak,
	jokerTokens = PlayerStorageKeys.dailyRewardJokerTokens,
	instantTokens = 921506, -- 90724 is the buyer's death reduction storage.
	jokerMonth = 90725,
}

local function supportsCalendar(player)
	local client = player and player:getClient()
	return client and client.os == CLIENTOS_CUSTOM_DLL and client.version == 860
end

local function readStorage(player, key)
	return math.max(0, player:getStorageValue(key) or 0)
end

local function checkMonthlyJoker(player)
	local month = tonumber(os.date("!%Y%m"))
	if readStorage(player, STORAGES.jokerMonth) >= month then
		return
	end
	local tokens = readStorage(player, STORAGES.jokerTokens)
	local limit = player:isPremium() and 5 or 3
	if tokens < limit then
		player:setStorageValue(STORAGES.jokerTokens, tokens + 1)
	end
	player:setStorageValue(STORAGES.jokerMonth, month)
end

local function wireNumber(value, size)
	return string.pack("<I" .. size, math.floor(math.max(0, math.min(value, 256 ^ size - 1))))
end

local function appendText(parts, text, maxBytes)
	local source = tostring(text or ""):gsub("%z", "")
	if not utf8.len(source) then
		parts[#parts + 1] = string.pack("<s2", source:sub(1, maxBytes))
		return
	end
	local plain = {}
	for _, codepoint in utf8.codes(source, true) do
		plain[#plain + 1] = string.char(codepoint <= 255 and codepoint or 63)
		if #plain == maxBytes then break end
	end
	parts[#parts + 1] = string.pack("<s2", table.concat(plain))
end

local function sendReward(player, parts)
	local payload = table.concat(parts)
	if #payload > 8192 then return false end
	local out <close> = NetworkMessage(player)
	out:addByte(OPCODE)
	out:addU16(#payload)
	if not out:addBytes(payload) then return false end
	return out:sendToPlayer(player)
end

local function sendHighlight(player)
	if CipProgression.supported(player) then
		CipProgression.highlight(player, CipProgression.Reward, Calendar.hasAvailableReward(player, STORAGES))
	end
end

local function recordHistory(player, streak, description)
	db.query("INSERT INTO daily_reward_history (player_id, daystreak, timestamp, description) VALUES (" ..
		player:getGuid() .. ", " .. math.min(streak, 0xFFFF) .. ", " .. os.time() .. ", " ..
		db.escapeString(description) .. ")")
end

local function sendHistory(player)
	local entries = {}
	local query = db.storeQuery("SELECT timestamp, daystreak, description FROM daily_reward_history WHERE player_id = " ..
		player:getGuid() .. " ORDER BY timestamp DESC, id DESC LIMIT " .. HISTORY_LIMIT)
	if query then
		repeat
			local entry = {
				timestamp = result.getNumber(query, "timestamp"),
				streak = result.getNumber(query, "daystreak"),
				description = result.getString(query, "description"),
			}
			entries[#entries + 1] = entry
		until not result.next(query)
		result.free(query)
	end
	local parts = { string.char(1, 2, #entries) }
	for _, entry in ipairs(entries) do
		parts[#parts + 1] = wireNumber(entry.timestamp, 4) .. wireNumber(entry.streak, 2)
		appendText(parts, entry.description, 128)
	end
	return sendReward(player, parts)
end

DailyRewardSystem = DailyRewardSystem or {}

function DailyRewardSystem.getCalendarStreakXp(player)
	return Calendar.streakXp(player, STORAGES)
end

function DailyRewardSystem.openRewardWall(player)
	if not supportsCalendar(player) then
		player:sendCancelMessage("Use the Baiak Black client to open Daily Rewards.")
		return false
	end
	Calendar.enable(player)
	checkMonthlyJoker(player)
	sendHighlight(player)
	return Calendar.wall(player, STORAGES, sendReward, wireNumber, appendText)
end

local function claim(player, day, kind)
	Calendar.transact(player, function(current, ready)
		local notice = "The character is saving. Try again."
		if ready then
			checkMonthlyJoker(current)
			notice = Calendar.claim(current, day, kind, STORAGES, function(recipient, streak, description)
				recordHistory(recipient, streak, description)
				if kind == 0 and BattlePassSystem and BattlePassSystem.addProgress then
					BattlePassSystem.addProgress(recipient, "daily_reward", 1)
				end
			end, LEGACY_CYCLE_LENGTH)
		end
		sendHighlight(current)
		Calendar.wall(current, STORAGES, sendReward, wireNumber, appendText, notice)
	end)
end

local handler = PacketHandler(OPCODE)
function handler.onReceive(player, msg)
	if not supportsCalendar(player) or not NetworkGuard.canRead(msg, 5) or msg:getU32() ~= MARKER then return end
	local action = msg:getByte()
	local left = NetworkGuard.remaining(msg)
	if action == 4 and left == 0 then
		Calendar.enable(player)
	elseif action == 1 and left == 0 and NetworkGuard.cooldown(player, "daily-reward-open", 500) then
		DailyRewardSystem.openRewardWall(player)
	elseif Calendar.active(player) then
		if action == 2 and left == 0 and NetworkGuard.cooldown(player, "daily-reward-history", 500) then
			sendHistory(player)
		elseif action == 5 and left == 5 and NetworkGuard.cooldown(player, "daily-reward-claim", 500) then
			local day, kind = msg:getU32(), msg:getByte()
			if kind <= 2 then claim(player, day, kind) end
		elseif action == 6 and left == 0 and NetworkGuard.cooldown(player, "cosmetics-open", 500) then
			Calendar.cosmetics(player, sendReward, wireNumber, appendText)
		elseif action == 7 and left == 8 and NetworkGuard.cooldown(player, "cosmetics-buy", 750) then
			local id, price = msg:getU32(), msg:getU32()
			Calendar.transact(player, function(current, ready)
				local ok, notice = false, "The character is saving. Try again."
				if ready then ok, notice = Calendar.buy(current, id, price) end
				Calendar.cosmetics(current, sendReward, wireNumber, appendText, notice, ok and 1 or 2)
			end)
		end
	end
end
handler:register()

local previousOpen = PacketHandler(0xB4)
function previousOpen.onReceive(player, msg)
	if NetworkGuard.remaining(msg) <= 1 and NetworkGuard.cooldown(player, "daily-reward-open", 500) then
		DailyRewardSystem.openRewardWall(player)
	end
end
previousOpen:register()

local logout = CreatureEvent("DailyRewardDllLogout")
function logout.onLogout(player)
	Calendar.logout(player)
	return true
end
logout:register()

local login = CreatureEvent("DailyRewardDllLogin")
function login.onLogin(player)
	Calendar.login(player)
	player:registerEvent("DailyRewardDllLogout")
	checkMonthlyJoker(player)
	sendHighlight(player)
	return true
end
login:register()

local reconnect = CreatureEvent("DailyRewardDllReconnect")
function reconnect.onReconnect(player)
	sendHighlight(player)
	return true
end
reconnect:register()
