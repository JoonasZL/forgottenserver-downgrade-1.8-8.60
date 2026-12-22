-- The CIP calendar uses UTC, like the legacy daily reward reset.
local Calendar = {}
local daySeconds = 86400
local keys = {
	tokens = 921500, onlineDay = 921501, onlineSeconds = 921502,
	vipDay = 921503, vipMask = 921504, firstDay = 921505,
	claimed = 921510, protected = 921513, month = 921516,
	purchases = 921600, paid = 921700,
}
local rewardTypes = { token = 1, prey = 2, gold = 3, xp = 4 }
local rewardNames = { "Cosmetic Tokens", "Prey Wildcards", "Gold", "XP Boost" }
local rotation = {
	{ "token", 3 }, { "prey", 1 }, { "gold", 2500 }, { "xp", 30 },
	{ "token", 5 }, { "gold", 5000 }, { "token", 8 },
}
local milestones = { { 20, 10, 1 }, { 50, 20, 3 }, { 85, 35, 5 } }
local vip = { { 3600, "prey", 1 }, { 7200, "token", 5 } }
-- Price and IDs are server-owned. Outfits are resolved against each server's
-- registry at runtime. The original outfit names and mounted look are retained.
local offerConfig = {
	{ 1, "outfit", "Elementalist", 60, 432, 433 },
	{ 2, "outfit", "Deepling", 200, 463, 464 },
	{ 3, "mount", "Widow Queen", 60, 1 },
	{ 4, "mount", "Racing Bird", 90, 2 },
	{ 5, "outfit", "Yalaharian", 80, 325, 324 },
}
local sessions = {}

local function read(player, key)
	return math.max(0, player:getStorageValue(key) or 0)
end

local function set(player, key, value)
	player:setStorageValue(key, value)
end

local function monthNumber(date)
	return date.year * 12 + date.month - 1
end

local function monthInfo(month)
	local year, number = month // 12, month % 12 + 1
	local days = ({ 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 })[number]
	if number == 2 and year % 4 == 0 and (year % 100 ~= 0 or year % 400 == 0) then days = 29 end
	return year, number, days
end

local function monthMask(player, month, firstKey)
	local slot = month % 3
	return read(player, keys.month + slot) == month and read(player, firstKey + slot) or 0
end

local function trackDay(player, month, day, firstKey, restore)
	local slot = month % 3
	local monthKey = keys.month + slot
	local claimedKey, protectedKey = keys.claimed + slot, keys.protected + slot
	for _, key in ipairs({ monthKey, claimedKey, protectedKey }) do
		if restore[key] == nil then restore[key] = read(player, key) end
	end
	if read(player, monthKey) ~= month then
		set(player, monthKey, month)
		set(player, claimedKey, 0)
		set(player, protectedKey, 0)
	end
	local key = firstKey + slot
	set(player, key, read(player, key) | (1 << (day - 1)))
end

local function rewardFor(day)
	return table.unpack(rotation[(day - 1) % #rotation + 1])
end

local function onlineTime(player, session, now)
	local currentDay = now // daySeconds
	local saved = read(player, keys.onlineDay) == currentDay and read(player, keys.onlineSeconds) or 0
	return math.min(daySeconds, saved + math.max(0, now - math.max(session.since, currentDay * daySeconds)))
end

function Calendar.login(player)
	sessions[player:getId()] = { since = os.time(), enabled = false }
end

function Calendar.logout(player)
	local session = sessions[player:getId()]
	if session then
		local now = os.time()
		set(player, keys.onlineSeconds, onlineTime(player, session, now))
		set(player, keys.onlineDay, now // daySeconds)
		sessions[player:getId()] = nil
	end
end

function Calendar.enable(player)
	if not sessions[player:getId()] then Calendar.login(player) end
	sessions[player:getId()].enabled = true
end

function Calendar.active(player)
	local session = sessions[player:getId()]
	return session and session.enabled
end

function Calendar.transact(player, callback)
	local id = player:getId()
	local session = sessions[id]
	if not session or not session.enabled or session.pending then return end
	session.pending = true
	if not player:drainAsyncSave(function(drained)
		if sessions[id] ~= session then return end
		session.pending = false
		local current = Player(id)
		if current then callback(current, drained) end
	end) then
		session.pending = false
		callback(player, false)
	end
end

local function streakState(player, storages, today)
	local last = read(player, storages.lastDay)
	local jokers = math.min(5, read(player, storages.jokerTokens))
	local missed = last > 0 and math.max(0, today - last - 1) or 0
	local streak = last > 0 and missed <= jokers and math.max(1, read(player, storages.streak)) or 0
	return last, streak, jokers, missed
end

local function streakBonus(streak)
	for index = #milestones, 1, -1 do
		if streak >= milestones[index][1] then return milestones[index][3] end
	end
	return 0
end

function Calendar.streakXp(player, storages)
	if read(player, keys.firstDay) == 0 then return 0 end
	local _, streak = streakState(player, storages, os.time() // daySeconds)
	return streakBonus(streak)
end

local function prize(player, name, amount)
	if name == "token" then
		local old = read(player, keys.tokens)
		set(player, keys.tokens, math.min(0x7fffffff, old + amount))
		return function() set(player, keys.tokens, old) end
	elseif name == "prey" then
		local old = player:getPreyWildcards()
		if old > 53 - amount then return nil, "Your Prey Wildcard balance is full." end
		player:setPreyWildcards(old + amount)
		return function() player:setPreyWildcards(old) end
	elseif name == "gold" then
		local old = player:getBankBalance()
		if not player:creditBankBalance(amount) then return nil, "Your bank account is full." end
		return function() player:setBankBalance(old) end
	elseif name == "xp" then
		local previousTime, previousPercent = player:getXpBoostTime(), player:getXpBoostPercent()
		if previousTime > 65535 - amount * 60 then return nil, "Your XP Boost duration is full." end
		player:setXpBoostPercent(previousTime > 0 and previousPercent or 50)
		player:setXpBoostTime(previousTime + amount * 60)
		return function()
			player:setXpBoostPercent(previousPercent)
			player:setXpBoostTime(previousTime)
		end
	end
end

function Calendar.hasAvailableReward(player, storages)
	local now = os.time()
	local today = now // daySeconds
	if read(player, storages.lastDay) < today then
		return true
	end
	if not player:isPremium() then
		return false
	end
	local elapsed = onlineTime(player, sessions[player:getId()], now)
	local mask = read(player, keys.vipDay) == today and read(player, keys.vipMask) or 0
	for index, bonus in ipairs(vip) do
		if elapsed >= bonus[1] and (mask & (1 << (index - 1))) == 0 then
			return true
		end
	end
	return false
end

function Calendar.wall(player, storages, send, number, stringField, notice)
	local session = sessions[player:getId()]
	local now = os.time()
	local today = now // daySeconds
	local date = os.date("!*t", now)
	local month = monthNumber(date)
	local last, streak, jokers = streakState(player, storages, today)
	local premium = player:isPremium()
	local mask = read(player, keys.vipDay) == today and read(player, keys.vipMask) or 0
	if read(player, keys.firstDay) == 0 then set(player, keys.firstDay, today) end
	local firstDay = read(player, keys.firstDay)
	local currentStart = today - date.day + 1
	local _, _, currentDays = monthInfo(month)
	local parts = {
		string.char(1, 3, date.day, last == today and 1 or 0, premium and 1 or 0, mask, streakBonus(streak)),
		number(today, 4), number((today + 1) * daySeconds - now, 4),
		number(onlineTime(player, session, now), 4), number(streak, 2), number(jokers, 2),
		number(read(player, keys.tokens), 4), number(read(player, storages.instantTokens), 4),
	}
	stringField(parts, notice, 128)
	for _, milestone in ipairs(milestones) do
		parts[#parts + 1] = number(milestone[1], 2) .. number(milestone[2], 2)
	end
	for _, bonus in ipairs(vip) do
		parts[#parts + 1] = number(bonus[1], 4) .. string.char(rewardTypes[bonus[2]]) .. number(bonus[3], 2)
	end
	for offset = -1, 1 do
		local shownMonth = month + offset
		local year, monthIndex, days = monthInfo(shownMonth)
		local claimed = monthMask(player, shownMonth, keys.claimed)
		local protected = monthMask(player, shownMonth, keys.protected)
		local start = offset == -1 and currentStart - days or offset == 1 and currentStart + currentDays or currentStart
		local missed = 0
		if offset == 0 and last == today then claimed = claimed | (1 << (date.day - 1)) end
		for i = 0, days - 1 do
			local flag = 1 << i
			if start + i < today and start + i >= firstDay and ((claimed | protected) & flag) == 0 then
				missed = missed | flag
			end
		end
		parts[#parts + 1] = number(year, 2) .. string.char(monthIndex, days)
		parts[#parts + 1] = number(claimed, 4) .. number(protected, 4) .. number(missed, 4)
		for day = 1, days do
			local name, amount = rewardFor(day)
			parts[#parts + 1] = string.char(rewardTypes[name]) .. number(amount, 2)
		end
	end
	return send(player, parts)
end

function Calendar.claim(player, expectedDay, kind, storages, history, legacyCount)
	local now = os.time()
	local today = now // daySeconds
	if expectedDay ~= today then return "The reward day has changed." end
	local last, streak, jokers, missed = streakState(player, storages, today)
	local restore, undo = {}, {}
	local function change(key, value)
		if restore[key] == nil then restore[key] = read(player, key) end
		set(player, key, value)
	end
	local date = os.date("!*t", now)
	local name, amount
	if kind == 0 then
		if last >= today then return "Today's reward is already collected." end
		name, amount = rewardFor(date.day)
	else
		local bonus = vip[kind]
		if not bonus or not player:isPremium() then return "Premium is required for VIP bonuses." end
		if onlineTime(player, sessions[player:getId()], now) < bonus[1] then return "The online time requirement has not been reached." end
		local mask = read(player, keys.vipDay) == today and read(player, keys.vipMask) or 0
		if (mask & (1 << (kind - 1))) ~= 0 then return "This VIP bonus is already collected." end
		name, amount = bonus[2], bonus[3]
	end
	local remove, reason = prize(player, name, amount)
	if not remove then return reason or "Could not grant the reward." end
	undo[#undo + 1] = remove
	if kind == 0 then
		streak = streak + 1
		if missed > 0 then
			local protectedDays = missed <= jokers and missed or 0
			change(storages.jokerTokens, protectedDays > 0 and jokers - protectedDays or 0)
			for index = 1, protectedDays do
				local protected = os.date("!*t", (last + index) * daySeconds)
				trackDay(player, monthNumber(protected), protected.day, keys.protected, restore)
			end
		end
		change(storages.lastDay, today)
		change(storages.streak, streak)
		change(storages.rewardIndex, (read(player, storages.rewardIndex) + 1) % legacyCount)
		trackDay(player, monthNumber(date), date.day, keys.claimed, restore)
		for _, milestone in ipairs(milestones) do
			if streak == milestone[1] then
				undo[#undo + 1] = prize(player, "token", milestone[2])
				break
			end
		end
	else
		local mask = read(player, keys.vipDay) == today and read(player, keys.vipMask) or 0
		change(keys.vipDay, today)
		change(keys.vipMask, mask | (1 << (kind - 1)))
	end
	if not player:save() then
		for i = #undo, 1, -1 do undo[i]() end
		for key, previous in pairs(restore) do set(player, key, previous) end
		return "The reward could not be saved. Try again."
	end
	local description = string.format("%d%s %s", amount, name == "xp" and " min" or "", rewardNames[rewardTypes[name]])
	history(player, streak, (kind ~= 0 and "VIP: " or "") .. description)
	return "Collected " .. description .. "."
end

local function availableOffers(player)
	local result, outfits, mounts = {}, {}, {}
	for _, sex in ipairs({ PLAYERSEX_FEMALE, PLAYERSEX_MALE }) do
		for _, outfit in ipairs(Game.getOutfits(sex) or {}) do outfits[outfit.lookType] = outfit end
	end
	for _, mount in ipairs(Game.getMounts()) do mounts[mount.id] = mount end
	for _, entry in ipairs(offerConfig) do
		local id, kind, name, price, first, second = table.unpack(entry)
		local display, actual, premium, owned
		if kind == "outfit" and outfits[first] and outfits[second] and
				outfits[first].name == name and outfits[second].name == name then
			actual = player:getSex() == PLAYERSEX_FEMALE and second or first
			display = actual
			premium = outfits[actual].premium
			owned = player:hasOutfit(first, 3) and player:hasOutfit(second, 3)
		elseif kind == "mount" and mounts[first] and mounts[first].name == name then
			display = mounts[first].clientId
			premium = mounts[first].premium
			owned = player:ownsMount(first)
		end
		if display and display > 0 then
			result[#result + 1] = {
				id = id, kind = kind, name = name, price = price, first = first, second = second,
				display = display, owned = owned, locked = premium and not player:isPremium(),
			}
		end
	end
	return result
end

function Calendar.cosmetics(player, send, number, stringField, notice, outcome)
	local offers = availableOffers(player)
	local parts = { string.char(1, 4, outcome or 0), number(read(player, keys.tokens), 4), string.char(#offers) }
	stringField(parts, notice, 128)
	for _, offer in ipairs(offers) do
		parts[#parts + 1] = number(offer.id, 4) .. string.char(offer.kind == "outfit" and 1 or 2,
			offer.owned and 1 or offer.locked and 2 or 0)
		parts[#parts + 1] = number(offer.display, 2) .. number(offer.price, 4)
		parts[#parts + 1] = number(read(player, keys.purchases + offer.id), 4) .. number(read(player, keys.paid + offer.id), 4)
		stringField(parts, offer.name, 72)
	end
	return send(player, parts)
end

function Calendar.buy(player, id, price)
	local offer
	for _, candidate in ipairs(availableOffers(player)) do
		if candidate.id == id then offer = candidate; break end
	end
	if not offer or offer.price ~= price then return false, "The offer has changed." end
	if offer.owned then return false, "This cosmetic is already owned." end
	if offer.locked then return false, "Premium is required for this cosmetic." end
	local balance = read(player, keys.tokens)
	if balance < price then return false, "Not enough Cosmetic Tokens." end

	local undo = {}
	if offer.kind == "outfit" then
		for _, look in ipairs({ offer.first, offer.second }) do
			if not player:hasOutfit(look, 3) then
				local base = player:hasOutfit(look)
				local addons = (player:hasOutfit(look, 1) and 1 or 0) | (player:hasOutfit(look, 2) and 2 or 0)
				player:addOutfitAddon(look, 3)
				undo[#undo + 1] = function()
					player:removeOutfitAddon(look, 3)
					if base then player:addOutfitAddon(look, addons) else player:removeOutfit(look) end
				end
			end
		end
	elseif player:addMount(offer.first) then
		undo[1] = function() player:removeMount(offer.first) end
	else
		return false, "Could not unlock this mount."
	end
	local purchaseKey, paidKey = keys.purchases + id, keys.paid + id
	local previousDate, previousPaid = read(player, purchaseKey), read(player, paidKey)
	set(player, keys.tokens, balance - price)
	set(player, purchaseKey, os.time())
	set(player, paidKey, price)
	if not player:save() then
		for i = #undo, 1, -1 do undo[i]() end
		set(player, keys.tokens, balance)
		set(player, purchaseKey, previousDate)
		set(player, paidKey, previousPaid)
		return false, "The purchase could not be saved. Try again."
	end
	return true, "Purchased " .. offer.name .. "."
end

return Calendar
