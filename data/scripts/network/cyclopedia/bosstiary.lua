local function isBestiaryEnabled()
	return configManager and configManager.getBoolean and configKeys
		and configManager.getBoolean(configKeys.BESTIARY_SYSTEM_ENABLED)
end

if not isBestiaryEnabled() or not CustomBosstiary then
	return
end

local OPCODE_BOSSTIARY_DATA = 0x61
local OPCODE_BOSSTIARY_SLOTS = 0x62
local OPCODE_BOSSTIARY_WINDOW = 0x73
local OPCODE_BOSSTIARY_OPEN = 0xAE
local OPCODE_BOSSTIARY_OPEN_SLOTS = 0xAF
local OPCODE_BOSSTIARY_SLOT_ACTION = 0xB0
local OPCODE_BOSSTIARY_TRACKER = 0x2A
local MAX_TRACKER_SLOTS = 5
local SLOT_TWO_POINTS = 1500

local function supportsCustomNetwork(player)
	if not player then
		return false
	end
	if CipCyclopedia and CipCyclopedia.active(player) then return true end
	if player.isUsingOtClient and player:isUsingOtClient() then
		return true
	end
	if player.isUsingFonticakClient and player:isUsingFonticakClient() then
		return true
	end
	return player.isUsingAstraClient and player:isUsingAstraClient()
end

local function bossResponse(player, nativeOpcode, cipKind)
	if CipCyclopedia and CipCyclopedia.active(player) then
		return CipCyclopedia.response(player, cipKind)
	end
	local msg = NetworkMessage(player)
	msg:addByte(nativeOpcode)
	return msg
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

local function ensurePlayerRow(playerGuid)
	if not isBestiaryEnabled() or not CustomBosstiary.ensureTables() then
		return false
	end
	db.query("INSERT IGNORE INTO `player_bosstiary` (`player_id`) VALUES (" .. playerGuid .. ")")
	return true
end

local function loadState(playerGuid)
	local state = {points = 0, slotOne = 0, slotTwo = 0, removeTimes = 0}
	if not ensurePlayerRow(playerGuid) then
		return state
	end
	local resultId = db.storeQuery("SELECT `points`, `slot_one`, `slot_two`, `remove_times` FROM `player_bosstiary` WHERE `player_id` = " .. playerGuid)
	if resultId ~= false then
		state.points = result.getDataInt(resultId, "points")
		state.slotOne = result.getDataInt(resultId, "slot_one")
		state.slotTwo = result.getDataInt(resultId, "slot_two")
		state.removeTimes = result.getDataInt(resultId, "remove_times")
		result.free(resultId)
	end
	if Game.getBosstiaryPoints then
		state.points = Game.getBosstiaryPoints(playerGuid)
	end
	return state
end

local function loadKills(playerGuid)
	if not isBestiaryEnabled() then
		return {}
	end

	if Game.getBestiaryKills then
		return Game.getBestiaryKills(playerGuid)
	end

	local kills = {}
	local resultId = db.storeQuery("SELECT `raceid`, `kills` FROM `player_bestiary_kills` WHERE `player_id` = " .. playerGuid)
	if resultId ~= false then
		repeat
			kills[result.getDataInt(resultId, "raceid")] = result.getDataInt(resultId, "kills")
		until not result.next(resultId)
		result.free(resultId)
	end
	return kills
end

local function loadTracker(playerGuid)
	local tracker = {}
	if not isBestiaryEnabled() then
		return tracker
	end

	local resultId = db.storeQuery("SELECT `bossid` FROM `player_bosstiary_tracker` WHERE `player_id` = " ..
		playerGuid .. " ORDER BY `slot` ASC, `bossid` ASC")
	if resultId ~= false then
		repeat
			tracker[#tracker + 1] = result.getDataInt(resultId, "bossid")
		until not result.next(resultId)
		result.free(resultId)
	end
	return tracker
end

local function getFinishedBosses(kills)
	local bosses = {}
	for raceId, entry in pairs(CustomBosstiary.monstersByRaceId) do
		if CustomBosstiary.getProgress(entry, kills[raceId] or 0) >= 3 then
			bosses[#bosses + 1] = raceId
		end
	end
	table.sort(bosses)
	return bosses
end

local function getBoostedBoss()
	return CustomBosstiary.getBoostedBoss()
end

local function contains(list, value)
	for _, entry in ipairs(list or {}) do
		if entry == value then
			return true
		end
	end
	return false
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

local function writeOptionalCreatureInfo(out, entry)
	if not entry then
		out:addByte(0)
		return
	end

	out:addByte(1)
	writeCreatureInfo(out, entry)
end

local function sendBaseData(player)
	if not isBestiaryEnabled() or not supportsCustomNetwork(player) then
		return false
	end

	local out = bossResponse(player, OPCODE_BOSSTIARY_DATA, 17)
	for category = 1, 3 do
		for _, value in ipairs(CustomBosstiary.getThresholds(category)) do
			out:addU16(value)
		end
	end
	for category = 1, 3 do
		for _, value in ipairs(CustomBosstiary.getRewards(category)) do
			out:addU16(value)
		end
	end
	return out:sendToPlayer(player)
end

local function sendWindow(player)
	if not isBestiaryEnabled() or not supportsCustomNetwork(player) then
		return false
	end

	sendBaseData(player)
	local playerGuid = player:getGuid()
	local kills = loadKills(playerGuid)
	local tracker = loadTracker(playerGuid)
	local entries = {}
	for _, entry in pairs(CustomBosstiary.monstersByRaceId) do
		entries[#entries + 1] = entry
	end
	table.sort(entries, function(a, b) return a.raceId < b.raceId end)

	local out = bossResponse(player, OPCODE_BOSSTIARY_WINDOW, 18)
	out:addU16(math.min(#entries, 0xFFFF))
	for i = 1, math.min(#entries, 0xFFFF) do
		local entry = entries[i]
		out:addU32(entry.raceId)
		out:addByte(entry.category - 1)
		out:addU32(clamp(kills[entry.raceId] or 0, 0, 0xFFFFFFFF))
		out:addByte(0)
		out:addByte(contains(tracker, entry.raceId) and 1 or 0)
		writeCreatureInfo(out, entry)
	end
	return out:sendToPlayer(player)
end

-- CIP and Astra keep separate envelopes. Chunks carry a complete ordered snapshot.
local bossSubscriptions = {}
local function writeCipBossAppearance(out, entry, kills)
	local outfit = entry.outfit
	out:addU16(clamp(outfit.type, 0, 0xFFFF))
	out:addU16(clamp(outfit.typeEx, 0, 0xFFFF))
	for _, key in ipairs({"head", "body", "legs", "feet", "addons"}) do
		out:addByte(clamp(outfit[key], 0, 0xFF))
	end
	out:addString(kills > 0 and entry.name or "")
end

local function sendCipWindow(player, serial)
	if not CipCyclopedia.active(player) or serial == 0 then return false end
	local entries = {}
	for _, entry in pairs(CustomBosstiary.monstersByRaceId) do entries[#entries + 1] = entry end
	local total = #entries
	local function fail(message)
		local out = CipCyclopedia.response(player, 25)
		out:addU32(serial)
		out:addString(message)
		out:sendToPlayer(player)
		return false
	end
	if total > 8192 then return fail("The Bosstiary catalog exceeds its entry limit.") end
	table.sort(entries, function(a, b) return a.raceId < b.raceId end)
	local guid = player:getGuid()
	local kills, tracked = loadKills(guid), {}
	for _, race in ipairs(loadTracker(guid)) do tracked[race] = true end
	bossSubscriptions[player:getId()] = nil
	local offset = 0
	repeat
		local out = CipCyclopedia.response(player, 23)
		out:addU32(serial)
		out:addU16(total)
		out:addU16(offset)
		local bytes, last = 11 + (offset == 0 and 36 or 0), offset
		while last < total do
			local entry = entries[last + 1]
			local nameBytes = (kills[entry.raceId] or 0) > 0 and math.min(#entry.name, 2048) or 0
			if bytes + 21 + nameBytes > CipCyclopedia.payloadLimit then break end
			bytes, last = bytes + 21 + nameBytes, last + 1
		end
		if offset == last and total ~= 0 then return fail("A Bosstiary record exceeds the packet limit.") end
		out:addU16(last - offset)
		if offset == 0 then
			for category = 1, 3 do
				for _, value in ipairs(CustomBosstiary.getThresholds(category)) do out:addU16(value) end
			end
			for category = 1, 3 do
				for _, value in ipairs(CustomBosstiary.getRewards(category)) do out:addU16(value) end
			end
		end
		for i = offset + 1, last do
			local entry = entries[i]
			local count = clamp(kills[entry.raceId], 0, 0xFFFFFFFF)
			out:addU32(entry.raceId)
			out:addByte(entry.category - 1)
			out:addU32(count)
			out:addByte(tracked[entry.raceId] and 1 or 0)
			writeCipBossAppearance(out, entry, count)
		end
		out:sendToPlayer(player)
		offset = last
	until offset == total
	bossSubscriptions[player:getId()] = serial
	return true
end

local function sendCipDelta(player, raceId, kind)
	local serial = bossSubscriptions[player:getId()]
	if not serial or not CipCyclopedia.active(player) then return end
	local out = CipCyclopedia.response(player, 24)
	out:addU32(serial)
	out:addU32(raceId)
	out:addByte(kind)
	return out
end

function CustomBosstiary.sendProgress(player, entry, newKills)
	local out = sendCipDelta(player, entry.raceId, 0)
	if not out then return end
	out:addU32(clamp(newKills, 0, 0xFFFFFFFF))
	writeCipBossAppearance(out, entry, newKills)
	out:sendToPlayer(player)
end

local function getLootBonus(points)
	return math.min(60, math.floor(math.max(0, tonumber(points) or 0) / 50))
end

local function getNextLootBonusPoints(points)
	return (getLootBonus(points) + 1) * 50
end

local function getRemovePrice(removeTimes)
	return math.min(100000000, 100000 * (2 ^ math.min(10, math.max(0, tonumber(removeTimes) or 0))))
end

local function sendSlotBytes(out, entry, kills, lootBonus, killBonus, inactive, removePrice)
	out:addByte(entry.category - 1)
	out:addU32(clamp(kills, 0, 0xFFFFFFFF))
	out:addU16(clamp(lootBonus, 0, 0xFFFF))
	out:addByte(clamp(killBonus, 0, 0xFF))
	out:addByte(entry.category - 1)
	out:addU32(inactive and 0 or clamp(removePrice, 0, 0xFFFFFFFF))
	out:addByte(inactive and 1 or 0)
end

local function sendSlots(player)
	if not isBestiaryEnabled() or not supportsCustomNetwork(player) then
		return false
	end

	sendBaseData(player)
	local playerGuid = player:getGuid()
	local state = loadState(playerGuid)
	local kills = loadKills(playerGuid)
	local finished = getFinishedBosses(kills)
	local currentBonus = getLootBonus(state.points)
	local removePrice = getRemovePrice(state.removeTimes)
	local out = bossResponse(player, OPCODE_BOSSTIARY_SLOTS, 19)
	out:addU32(state.points)
	out:addU32(getNextLootBonusPoints(state.points))
	out:addU16(currentBonus)
	out:addU16(currentBonus + 1)

	local slotOneEntry = CustomBosstiary.getMonster(state.slotOne)
	if state.slotOne > 0 and not slotOneEntry then
		state.slotOne = 0
		db.query("UPDATE `player_bosstiary` SET `slot_one` = 0 WHERE `player_id` = " .. playerGuid)
	end
	local slotOneUnlocked = #finished > 0
	out:addByte(slotOneUnlocked and 1 or 0)
	out:addU32(slotOneUnlocked and state.slotOne or 0)
	if slotOneUnlocked and state.slotOne > 0 then
		local bonus = currentBonus + (CustomBosstiary.getProgress(slotOneEntry, kills[state.slotOne] or 0) >= 3 and 25 or 0)
		sendSlotBytes(out, slotOneEntry, kills[state.slotOne] or 0, bonus, 0, false, removePrice)
	end
	writeOptionalCreatureInfo(out, slotOneUnlocked and state.slotOne > 0 and slotOneEntry or nil)

	local slotTwoEntry = CustomBosstiary.getMonster(state.slotTwo)
	if state.slotTwo > 0 and not slotTwoEntry then
		state.slotTwo = 0
		db.query("UPDATE `player_bosstiary` SET `slot_two` = 0 WHERE `player_id` = " .. playerGuid)
	end
	local slotTwoUnlocked = state.points >= SLOT_TWO_POINTS
	out:addByte(slotTwoUnlocked and 1 or 0)
	out:addU32(slotTwoUnlocked and state.slotTwo or SLOT_TWO_POINTS)
	if slotTwoUnlocked and state.slotTwo > 0 then
		local bonus = currentBonus + (CustomBosstiary.getProgress(slotTwoEntry, kills[state.slotTwo] or 0) >= 3 and 25 or 0)
		sendSlotBytes(out, slotTwoEntry, kills[state.slotTwo] or 0, bonus, 0, false, removePrice)
	end
	writeOptionalCreatureInfo(out, slotTwoUnlocked and state.slotTwo > 0 and slotTwoEntry or nil)

	local boostedBoss = getBoostedBoss()
	out:addByte(boostedBoss and 1 or 0)
	out:addU32(boostedBoss and boostedBoss.raceId or 0)
	if boostedBoss then
		local boostedLootBonus = currentBonus + CustomBosstiary.getBoostedBossLootBonus()
		local boostedKillBonus = 1 + CustomBosstiary.getBoostedBossKillBonus()
		sendSlotBytes(out, boostedBoss, kills[boostedBoss.raceId] or 0, boostedLootBonus, boostedKillBonus, false, 0)
	end
	writeOptionalCreatureInfo(out, boostedBoss)

	local selectable = {}
	for _, raceId in ipairs(finished) do
		if raceId ~= state.slotOne and raceId ~= state.slotTwo then
			selectable[#selectable + 1] = raceId
		end
	end
	out:addByte(#selectable > 0 and 1 or 0)
	if #selectable > 0 then
		out:addU16(math.min(#selectable, 0xFFFF))
		for i = 1, math.min(#selectable, 0xFFFF) do
			local entry = CustomBosstiary.getMonster(selectable[i])
			out:addU32(selectable[i])
			out:addByte(entry and (entry.category - 1) or 0)
		end
	end

	return out:sendToPlayer(player)
end

local function removePlayerGold(player, amount)
	return amount == 0 or player:removeTotalMoney(amount)
end

local function handleSlotAction(player, slot, raceId)
	if not isBestiaryEnabled() or (slot ~= 1 and slot ~= 2) then
		return
	end

	local playerGuid = player:getGuid()
	local state = loadState(playerGuid)
	local kills = loadKills(playerGuid)
	local finished = getFinishedBosses(kills)
	if slot == 1 and #finished == 0 then
		return
	elseif slot == 2 and state.points < SLOT_TWO_POINTS then
		return
	end

	if raceId > 0 and (not CustomBosstiary.getMonster(raceId) or not contains(finished, raceId)) then
		return
	end
	if raceId > 0 and ((slot == 1 and raceId == state.slotTwo) or (slot == 2 and raceId == state.slotOne)) then
		return
	end

	local oldRaceId = slot == 1 and state.slotOne or state.slotTwo
	if oldRaceId > 0 and oldRaceId ~= raceId then
		local price = getRemovePrice(state.removeTimes)
		if not removePlayerGold(player, price) then
			player:sendTextMessage(MESSAGE_STATUS_SMALL, "You do not have enough gold to remove this boss.")
			return
		end
		db.query("UPDATE `player_bosstiary` SET `remove_times` = `remove_times` + 1 WHERE `player_id` = " .. playerGuid)
	end

	local column = slot == 1 and "slot_one" or "slot_two"
	db.query("UPDATE `player_bosstiary` SET `" .. column .. "` = " .. raceId .. " WHERE `player_id` = " .. playerGuid)
	sendSlots(player)
end

local function toggleTracker(player, raceId, enabled, serial)
	if not supportsCustomNetwork(player) or not CustomBosstiary.getMonster(raceId) then return end
	if serial and serial ~= bossSubscriptions[player:getId()] then return end

	local playerGuid = player:getGuid()
	local tracker = loadTracker(playerGuid)
	local tracked = contains(tracker, raceId)
	local status = 0
	if enabled and not tracked then
		if (loadKills(playerGuid)[raceId] or 0) == 0 then
			status = 1
		elseif #tracker >= MAX_TRACKER_SLOTS then
			status = 2
		elseif db.query("INSERT INTO `player_bosstiary_tracker` (`player_id`, `bossid`, `slot`) VALUES (" ..
			playerGuid .. ", " .. raceId .. ", " .. (#tracker + 1) .. ") ON DUPLICATE KEY UPDATE `slot` = VALUES(`slot`)") then
			tracked = true
		else
			status = 3
		end
	elseif not enabled and tracked then
		if db.query("DELETE FROM `player_bosstiary_tracker` WHERE `player_id` = " .. playerGuid .. " AND `bossid` = " .. raceId) then
			tracked = false
		else
			status = 3
		end
	end
	if serial then
		local out = sendCipDelta(player, raceId, 1)
		if out then
			out:addByte(tracked and 1 or 0)
			out:addByte(status)
			out:sendToPlayer(player)
		end
	else
		sendWindow(player)
	end
end

local openHandler = PacketHandler(OPCODE_BOSSTIARY_OPEN)
function openHandler.onReceive(player, msg)
	if not isBestiaryEnabled() then
		return
	end
	sendWindow(player)
end
openHandler:register()

local slotsHandler = PacketHandler(OPCODE_BOSSTIARY_OPEN_SLOTS)
function slotsHandler.onReceive(player, msg)
	if not isBestiaryEnabled() then
		return
	end
	sendSlots(player)
end
slotsHandler:register()

local slotActionHandler = PacketHandler(OPCODE_BOSSTIARY_SLOT_ACTION)
function slotActionHandler.onReceive(player, msg)
	if not isBestiaryEnabled() then
		return
	end

	if msg:len() - msg:tell() < 5 then
		return
	end
	handleSlotAction(player, msg:getByte(), msg:getU32())
end
slotActionHandler:register()

local trackerHandler = PacketHandler(OPCODE_BOSSTIARY_TRACKER)
function trackerHandler.onReceive(player, msg)
	if not isBestiaryEnabled() then
		return
	end

	if msg:len() - msg:tell() < 5 then
		return
	end
	toggleTracker(player, msg:getU32(), msg:getByte() == 1)
end
trackerHandler:register()

CustomBosstiary.sendWindow = sendWindow
CustomBosstiary.sendSlots = sendSlots

CipCyclopediaBoss = {
	open = sendWindow, openV1 = sendCipWindow, slots = sendSlots, select = handleSlotAction, track = toggleTracker,
	reset = function(player) bossSubscriptions[player:getId()] = nil end,
}
