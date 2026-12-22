-- Task Board Protocol: byte-level serialization following Crystal Server/AstraClient wire format.
-- Opcodes: 0x53 (server->client, subtype byte), 0x5F (client->server, action byte),
--           0xEE (resource balance). Task Hunting owns 0xBA/0xBB.
-- All send functions use NetworkMessage. All receive handlers use PacketHandler + NetworkGuard.

if _TASK_BOARD_PROTOCOL_MODULE then
	return _TASK_BOARD_PROTOCOL_MODULE
end

local TaskBoardProtocol = {}
_TASK_BOARD_PROTOCOL_MODULE = TaskBoardProtocol

-- Resource type constants matching Crystal ServerDefinitions.hpp
local RESOURCE_TASK_HUNTING = TaskBoard.Resources.TASK_HUNTING
local RESOURCE_BOUNTY_POINTS = TaskBoard.Resources.BOUNTY_POINTS
local RESOURCE_SOULSEALS_POINTS = TaskBoard.Resources.SOULSEALS_POINTS
-- AstraClient modules/gamelib/const.lua: ResourceTypes.BOUNTY_REROLL_POINTS = 95.
-- This value intentionally equals the C2S Task Board opcode byte, but it is
-- carried inside the unrelated S2C 0xEE resource-balance packet.
local RESOURCE_BOUNTY_REROLL_POINTS_RAW_VALUE = 0x5F

TaskBoardProtocol.RESOURCE_TASK_HUNTING = RESOURCE_TASK_HUNTING
TaskBoardProtocol.RESOURCE_BOUNTY_POINTS = RESOURCE_BOUNTY_POINTS
TaskBoardProtocol.RESOURCE_SOULSEALS_POINTS = RESOURCE_SOULSEALS_POINTS
TaskBoardProtocol.RESOURCE_BOUNTY_REROLL_POINTS = RESOURCE_BOUNTY_REROLL_POINTS_RAW_VALUE

-- Task board option sub-types (opcode 0x53 first byte after opcode)
local TASK_BOARD_BOUNTY = 0x00
local TASK_BOARD_WEEKLY = 0x01
local TASK_BOARD_HUNT_SHOP = 0x02
local TASK_BOARD_SOUL_SEALS = 0x03
local TASK_BOARD_BOUNTY_KILL_UPDATE = 0x04
local TASK_BOARD_WEEKLY_KILL_UPDATE = 0x05

-- Client action options (opcode 0x5F first byte)
local ACTION_OPEN_BOUNTY = 0
local ACTION_OPEN_WEEKLY = 1
local ACTION_CHANGE_DIFFICULTY = 2
local ACTION_REROLL_TASKS = 3
local ACTION_CLAIM_DAILY = 4
local ACTION_SELECT_TASK = 5
local ACTION_CLAIM_REWARD = 6
local ACTION_TALISMAN_UPGRADE = 7
local ACTION_WEEKLY_DELIVER = 8
local ACTION_WEEKLY_SELECT_DIFFICULTY = 9
local ACTION_OPEN_HUNT_SHOP = 10
local ACTION_BUY_SHOP_OFFER = 11
local ACTION_UNLOCK_PREFERRED = 12
local ACTION_CLEAR_PREFERRED = 13
local ACTION_CLEAR_UNWANTED = 14
local ACTION_ASSIGN_PREFERRED = 15
local ACTION_ASSIGN_UNWANTED = 16
local ACTION_OPEN_SOULSEAL = 17
local ACTION_OPEN_PREFERRED = 18
local ACTION_SOULSEAL_FIGHT = 19

local VALID_ACTIONS = {
	[ACTION_OPEN_BOUNTY] = true,
	[ACTION_OPEN_WEEKLY] = true,
	[ACTION_CHANGE_DIFFICULTY] = true,
	[ACTION_REROLL_TASKS] = true,
	[ACTION_CLAIM_DAILY] = true,
	[ACTION_SELECT_TASK] = true,
	[ACTION_CLAIM_REWARD] = true,
	[ACTION_TALISMAN_UPGRADE] = true,
	[ACTION_WEEKLY_DELIVER] = true,
	[ACTION_WEEKLY_SELECT_DIFFICULTY] = true,
	[ACTION_OPEN_HUNT_SHOP] = true,
	[ACTION_BUY_SHOP_OFFER] = true,
	[ACTION_UNLOCK_PREFERRED] = true,
	[ACTION_CLEAR_PREFERRED] = true,
	[ACTION_CLEAR_UNWANTED] = true,
	[ACTION_ASSIGN_PREFERRED] = true,
	[ACTION_ASSIGN_UNWANTED] = true,
	[ACTION_OPEN_SOULSEAL] = true,
	[ACTION_OPEN_PREFERRED] = true,
	[ACTION_SOULSEAL_FIGHT] = true,
}

TaskBoardProtocol.ACTION_OPEN_BOUNTY = ACTION_OPEN_BOUNTY
TaskBoardProtocol.ACTION_OPEN_WEEKLY = ACTION_OPEN_WEEKLY
TaskBoardProtocol.ACTION_CHANGE_DIFFICULTY = ACTION_CHANGE_DIFFICULTY
TaskBoardProtocol.ACTION_REROLL_TASKS = ACTION_REROLL_TASKS
TaskBoardProtocol.ACTION_CLAIM_DAILY = ACTION_CLAIM_DAILY
TaskBoardProtocol.ACTION_SELECT_TASK = ACTION_SELECT_TASK
TaskBoardProtocol.ACTION_CLAIM_REWARD = ACTION_CLAIM_REWARD
TaskBoardProtocol.ACTION_TALISMAN_UPGRADE = ACTION_TALISMAN_UPGRADE
TaskBoardProtocol.ACTION_WEEKLY_DELIVER = ACTION_WEEKLY_DELIVER
TaskBoardProtocol.ACTION_WEEKLY_SELECT_DIFFICULTY = ACTION_WEEKLY_SELECT_DIFFICULTY
TaskBoardProtocol.ACTION_OPEN_HUNT_SHOP = ACTION_OPEN_HUNT_SHOP
TaskBoardProtocol.ACTION_BUY_SHOP_OFFER = ACTION_BUY_SHOP_OFFER
TaskBoardProtocol.ACTION_UNLOCK_PREFERRED = ACTION_UNLOCK_PREFERRED
TaskBoardProtocol.ACTION_CLEAR_PREFERRED = ACTION_CLEAR_PREFERRED
TaskBoardProtocol.ACTION_CLEAR_UNWANTED = ACTION_CLEAR_UNWANTED
TaskBoardProtocol.ACTION_ASSIGN_PREFERRED = ACTION_ASSIGN_PREFERRED
TaskBoardProtocol.ACTION_ASSIGN_UNWANTED = ACTION_ASSIGN_UNWANTED
TaskBoardProtocol.ACTION_OPEN_SOULSEAL = ACTION_OPEN_SOULSEAL
TaskBoardProtocol.ACTION_OPEN_PREFERRED = ACTION_OPEN_PREFERRED
TaskBoardProtocol.ACTION_SOULSEAL_FIGHT = ACTION_SOULSEAL_FIGHT

TaskBoardProtocol.TASK_BOARD_BOUNTY = TASK_BOARD_BOUNTY
TaskBoardProtocol.TASK_BOARD_WEEKLY = TASK_BOARD_WEEKLY
TaskBoardProtocol.TASK_BOARD_HUNT_SHOP = TASK_BOARD_HUNT_SHOP
TaskBoardProtocol.TASK_BOARD_SOUL_SEALS = TASK_BOARD_SOUL_SEALS
TaskBoardProtocol.TASK_BOARD_BOUNTY_KILL_UPDATE = TASK_BOARD_BOUNTY_KILL_UPDATE
TaskBoardProtocol.TASK_BOARD_WEEKLY_KILL_UPDATE = TASK_BOARD_WEEKLY_KILL_UPDATE

local OPCODE_TASK_BOARD_SEND = 0x53
local OPCODE_RESOURCE_BALANCE = 0xEE
local BOUNTY_EXTENSION_MARKER = 0x5441534B424F4152
local CIP_OPCODE = 0x54
local CIP_MARKER = 0x31544845 -- EHT1
local CIP_VERSION = 1
local CIP_RESOURCE = 6
local CIP_RESULT = 7
local CIP_WEEKLY_STATUS = 8
local CIP_WEEKLY_STATUS_VERSION = 1
local cipPlayers = {}

function TaskBoardProtocol.isCip(player)
	local client = player and player:getClient()
	return client and client.os == CLIENTOS_CUSTOM_DLL and client.version == 860
end

function TaskBoardProtocol.clearCip(player)
	cipPlayers[player:getId()] = nil
end

local function isCipSession(player)
	return cipPlayers[player:getId()] == true and TaskBoardProtocol.isCip(player)
end

function TaskBoardProtocol.startCip(player)
	cipPlayers[player:getId()] = true
end

local function taskPacket(player, subtype)
	if not isCipSession(player) then
		local out = NetworkMessage(player)
		out:addByte(OPCODE_TASK_BOARD_SEND)
		out:addByte(subtype)
		return out
	end

	local parts = { string.pack("<BB", CIP_VERSION, subtype) }
	local writer = {}
	function writer:addByte(value) parts[#parts + 1] = string.pack("<B", math.floor(value)) end
	function writer:addU16(value) parts[#parts + 1] = string.pack("<I2", math.floor(value)) end
	function writer:addU32(value) parts[#parts + 1] = string.pack("<I4", math.floor(value)) end
	function writer:addU64(value) parts[#parts + 1] = string.pack("<I8", math.floor(value)) end
	function writer:addString(value)
		-- Native CIP text uses Latin-1, as does NetworkMessage:addString.
		local bytes = {}
		value = value or ""
		if utf8.len(value) then
			for _, cp in utf8.codes(value) do
				if #bytes == 120 then break end
				bytes[#bytes + 1] = string.char(cp > 0 and cp <= 255 and cp or 63)
			end
		else
			bytes[1] = value:sub(1, 120):gsub("%z", "?")
		end
		parts[#parts + 1] = string.pack("<s2", table.concat(bytes))
	end
	function writer:sendToPlayer()
		local payload = table.concat(parts)
		if #payload > 12000 then return false end
		local wire = NetworkMessage(player)
		wire:addByte(CIP_OPCODE)
		wire:addU16(#payload)
		for index = 1, #payload do wire:addByte(payload:byte(index)) end
		return wire:sendToPlayer(player)
	end
	return writer
end

function TaskBoardProtocol.sendCipResult(player, reason)
	local out = taskPacket(player, CIP_RESULT)
	out:addString(reason)
	return out:sendToPlayer(player)
end

function TaskBoardProtocol.readCipMarker(msg)
	return NetworkGuard.canRead(msg, 5) and msg:getU32() == CIP_MARKER
end

local function supportsCustomNetwork(player)
	if not player then
		return false
	end
	if isCipSession(player) or (player.isUsingAstraClient and player:isUsingAstraClient()) then
		return true
	end
	return player.isUsingFonticakClient and player:isUsingFonticakClient()
end

local function clamp(value, minValue, maxValue)
	value = tonumber(value) or minValue
	if value < minValue then return minValue end
	if value > maxValue then return maxValue end
	return value
end

local function normalizeOutfit(outfit)
	outfit = type(outfit) == "table" and outfit or {}
	return {
		type = clamp(outfit.type or outfit.lookType or 0, 0, 0xFFFF),
		head = clamp(outfit.head or outfit.lookHead or 0, 0, 0xFF),
		body = clamp(outfit.body or outfit.lookBody or 0, 0, 0xFF),
		legs = clamp(outfit.legs or outfit.lookLegs or 0, 0, 0xFF),
		feet = clamp(outfit.feet or outfit.lookFeet or 0, 0, 0xFF),
		addons = clamp(outfit.addons or outfit.lookAddons or 0, 0, 0xFF),
	}
end

local function getMonsterDisplay(raceId, fallbackName, fallbackOutfit)
	raceId = tonumber(raceId) or 0
	local entry = nil
	if raceId > 0 and CustomBestiary and CustomBestiary.getMonster then
		entry = CustomBestiary.getMonster(raceId)
	end

	return {
		name = (entry and entry.name) or fallbackName or (raceId > 0 and ("Creature " .. tostring(raceId)) or ""),
		outfit = normalizeOutfit((entry and entry.outfit) or fallbackOutfit),
	}
end

local function writeMonsterDisplay(out, raceId, fallbackName, fallbackOutfit)
	local display = getMonsterDisplay(raceId, fallbackName, fallbackOutfit)
	local outfit = display.outfit or {}
	out:addString(display.name or "")
	out:addU16(clamp(outfit.type or 0, 0, 0xFFFF))
	out:addByte(clamp(outfit.head or 0, 0, 0xFF))
	out:addByte(clamp(outfit.body or 0, 0, 0xFF))
	out:addByte(clamp(outfit.legs or 0, 0, 0xFF))
	out:addByte(clamp(outfit.feet or 0, 0, 0xFF))
	out:addByte(clamp(outfit.addons or 0, 0, 0xFF))
end

local function getClientItemId(itemId)
	itemId = tonumber(itemId) or 0
	if itemId <= 0 then
		return 0
	end

	local itemType = ItemType(itemId)
	local clientId = itemType and itemType:getClientId() or 0
	if clientId and clientId > 0 then
		return clientId
	end
	return itemId
end

-- ============================================
-- RESOURCE BALANCE (opcode 0xEE)
-- ============================================

function TaskBoardProtocol.sendResourceBalance(player, resourceType, amount)
	if isCipSession(player) then
		local out = taskPacket(player, CIP_RESOURCE)
		out:addByte(resourceType)
		out:addU64(math.max(0, tonumber(amount) or 0))
		return out:sendToPlayer(player)
	end
	return TaskBoard.sendResourceBalance(player, resourceType, amount)
end

local function sendKillUpdate(player, subType, raceId, currentKills, totalKills, isCompleted)
	if not supportsCustomNetwork(player) then
		return false
	end

	local out = taskPacket(player, subType)
	out:addU16(clamp(raceId or 0, 0, 0xFFFF))
	out:addU16(clamp(currentKills or 0, 0, 0xFFFF))
	out:addU16(clamp(totalKills or 0, 0, 0xFFFF))
	out:addByte(isCompleted and 1 or 0)
	return out:sendToPlayer(player)
end

function TaskBoardProtocol.sendBountyKillUpdate(player, raceId, currentKills, totalKills, isCompleted)
	return sendKillUpdate(player, TASK_BOARD_BOUNTY_KILL_UPDATE, raceId, currentKills, totalKills, isCompleted)
end

function TaskBoardProtocol.sendWeeklyKillUpdate(player, raceId, currentKills, totalKills, isCompleted)
	return sendKillUpdate(player, TASK_BOARD_WEEKLY_KILL_UPDATE, raceId, currentKills, totalKills, isCompleted)
end

-- ============================================
-- BOUNTY TASK DATA (opcode 0x53, subType 0x00)
-- ============================================

function TaskBoardProtocol.sendBountyTaskData(player, data)
	if not supportsCustomNetwork(player) then
		return false
	end

	TaskBoard.sendAll(player)

	local out = taskPacket(player, TASK_BOARD_BOUNTY)

	-- state, difficulty
	out:addByte(clamp(data.state or 0, 0, 0xFF))
	out:addByte(clamp(data.difficulty or 0, 0, 0xFF))

	-- 3 creature entries
	local creatures = data.creatures or {}
	for i = 1, 3 do
		local c = creatures[i] or {}
		local raceId = clamp(c.raceId or 0, 0, 0xFFFF)
		out:addU16(raceId)
		writeMonsterDisplay(out, raceId, c.name, c.outfit)
		out:addU16(clamp(c.kills or 0, 0, 0xFFFF))
		out:addU16(clamp(c.required or 0, 0, 0xFFFF))
		out:addU16(clamp(c.reward or 0, 0, 0xFFFF))
		out:addU16(clamp(c.bountyPts or 0, 0, 0xFFFF))
		out:addByte(clamp(c.grade or 0, 0, 0xFF))
		out:addByte(clamp(c.claimState or 0, 0, 0xFF))
		out:addByte(clamp(c.index or i - 1, 0, 0xFF))
	end

	-- reroll info
	out:addByte(clamp(data.rerollTokens or 0, 0, 0xFF))
	out:addByte(clamp(data.rerollMode or 0, 0, 0xFF))
	out:addU32(clamp(data.rerollTimestamp or 0, 0, 0xFFFFFFFF))
	out:addByte(clamp(data.upgrade or 0, 0, 0xFF))

	-- 4 talisman paths
	local talismans = data.talismans or {}
	for i = 1, 4 do
		local t = talismans[i] or {}
		out:addByte(clamp(t.tier1 or 0, 0, 0xFF))
		out:addByte(clamp(t.tier2 or 0, 0, 0xFF))
		out:addByte(clamp(t.upgrade or 0, 0, 0xFF))
		out:addU16(clamp(t.ptsToUpgrade or 0, 0, 0xFFFF))
		if isCipSession(player) then
			out:addU16(clamp(t.cipCurrent or 0, 0, 0xFFFF))
			out:addU16(clamp(t.cipNext or 0, 0, 0xFFFF))
		end
	end

	-- preferred lists (5 slots)
	local preferred = data.preferred or {}
	out:addByte(clamp(data.preferredSlots or 0, 0, 0xFF))
	for i = 1, 5 do
		local p = preferred[i] or {}
		out:addByte(p.active and 1 or 0)
		out:addU16(clamp(p.preferredRaceId or 0, 0, 0xFFFF))
		out:addU16(clamp(p.unwantedRaceId or 0, 0, 0xFFFF))
	end

	-- Optional, marked extension used by the Preferred List UI.
	if isCipSession(player) then out:addByte(data.availableRaceIds ~= nil and 1 or 0) end
	if data.availableRaceIds ~= nil then
		local availableRaceIds = data.availableRaceIds
		local offset = isCipSession(player) and (data.cipPreferredOffset or 0) or 0
		local availableCount = math.min(math.max(0, #availableRaceIds - offset), isCipSession(player) and 72 or 0xFFFF)
		out:addU64(BOUNTY_EXTENSION_MARKER)
		out:addU16(clamp(data.preferredClearCost or 0, 0, 0xFFFF))
		out:addU16(availableCount)
		for i = 1, availableCount do
			local raceId = clamp(availableRaceIds[offset + i], 0, 0xFFFF)
			out:addU16(raceId)
			writeMonsterDisplay(out, raceId)
		end
	end

	if TaskBoard and TaskBoard.getTimedBoostRemaining and TaskBoard.Storage then
		out:addU32(clamp(TaskBoard.getTimedBoostRemaining(player, TaskBoard.Storage.BOUNTY_KILL_BOOST_UNTIL), 0, 0xFFFFFFFF))
	end
	if isCipSession(player) then
		out:addByte(clamp(data.cipRerollReward or 0, 0, 0xFF))
		out:addU32(clamp(player:getBountyPoints(), 0, 0xFFFFFFFF))
		out:addU64(math.max(0, player:getTaskHuntingPoints()))
		out:addU32(clamp(player:getSoulsealsPoints(), 0, 0xFFFFFFFF))
		out:addU16(clamp(data.cipPreferredOffset or 0, 0, 0xFFFF))
		out:addU16(clamp(data.cipPreferredTotal or 0, 0, 0xFFFF))
		for i = 1, 5 do
			local p = preferred[i] or {}
			out:addU16(clamp((data.cipPreferredCosts or {})[i] or 0, 0, 0xFFFF))
			out:addString(p.preferredRaceId and getMonsterDisplay(p.preferredRaceId).name or "")
			out:addString(p.unwantedRaceId and getMonsterDisplay(p.unwantedRaceId).name or "")
		end
	end

	return out:sendToPlayer(player)
end

-- ============================================
-- WEEKLY TASK DATA (opcode 0x53, subType 0x01)
-- ============================================

function TaskBoardProtocol.sendWeeklyTaskData(player, data)
	if not supportsCustomNetwork(player) then
		return false
	end

	local out = taskPacket(player, TASK_BOARD_WEEKLY)
	local cip = isCipSession(player)
	if not cip then TaskBoard.sendAll(player) end
	local previous = data.previousWeek
	local legacySummary = not cip and previous or nil

	-- any creature counters
	out:addU16(clamp(data.anyCreatureKills or 0, 0, 0xFFFF))
	out:addU16(clamp(data.anyCreatureTotal or 0, 0, 0xFFFF))

	-- kill tasks
	local killTasks = data.killTasks or {}
	out:addByte(clamp(#killTasks, 0, 0xFF))
	for _, kt in ipairs(killTasks) do
		local raceId = clamp(kt.raceId or 0, 0, 0xFFFF)
		out:addU16(raceId)
		writeMonsterDisplay(out, raceId, kt.name, kt.outfit)
		out:addU16(clamp(kt.kills or 0, 0, 0xFFFF))
		out:addU16(clamp(kt.required or 0, 0, 0xFFFF))
		out:addByte(clamp(kt.grade or 0, 0, 0xFF))
	end

	-- delivery tasks
	local deliveryTasks = data.deliveryTasks or {}
	out:addByte(clamp(#deliveryTasks, 0, 0xFF))
	for _, dt in ipairs(deliveryTasks) do
		out:addU16(clamp(dt.itemId or 0, 0, 0xFFFF))
		out:addU16(clamp(dt.clientId or getClientItemId(dt.itemId), 0, 0xFFFF))
		out:addByte(clamp(dt.amount or 0, 0, 0xFF))
		out:addByte(clamp(dt.required or 0, 0, 0xFF))
		out:addU32(clamp(dt.available or 0, 0, 0xFFFFFFFF))
		out:addByte(clamp(dt.delivered or dt.claimed or 0, 0, 0xFF))
		if cip then
			local item = ItemType(dt.itemId or 0)
			out:addString(item and item:getName() or "")
		end
	end

	-- difficulty / reward data
	out:addByte(clamp(data.difficulty or 0, 0, 0xFF))
	out:addU32(clamp(data.killExp or 0, 0, 0xFFFFFFFF))
	out:addU32(clamp(data.deliveryExp or 0, 0, 0xFFFFFFFF))
	out:addByte(clamp((legacySummary and legacySummary.killDone) or data.completedKills or 0, 0, 0xFF))
	out:addByte(clamp((legacySummary and legacySummary.deliveryDone) or data.completedDeliveries or 0, 0, 0xFF))
	out:addByte(cip and (data.weeklyProgress or 0) or (data.weeklyProgress == 1 and 1 or 0))
	out:addU32(clamp((legacySummary and legacySummary.hunting) or data.huntingPts or 0, 0, 0xFFFFFFFF))
	out:addU32(clamp((legacySummary and legacySummary.seals) or data.soulseals or 0, 0, 0xFFFFFFFF))
	out:addU32(clamp(data.soulsealsBalance or 0, 0, 0xFFFFFFFF))
	out:addByte(data.needsReward and 1 or 0)
	out:addByte(((legacySummary and legacySummary.killTotal == 9) or (not legacySummary and data.hasExpansion)) and 1 or 0)

	if TaskBoard and TaskBoard.getTimedBoostRemaining and TaskBoard.Storage then
		out:addU32(clamp(TaskBoard.getTimedBoostRemaining(player, TaskBoard.Storage.WEEKLY_KILL_BOOST_UNTIL), 0, 0xFFFFFFFF))
		out:addU32(clamp(TaskBoard.getTimedBoostRemaining(player, TaskBoard.Storage.WEEKLY_REDUCED_ITEMS_UNTIL), 0, 0xFFFFFFFF))
	end
	if cip then
		out:addU32(clamp(data.cipResetAt or 0, 0, 0xFFFFFFFF))
		out:addU32(clamp(player:getBountyPoints(), 0, 0xFFFFFFFF))
		out:addU64(math.max(0, player:getTaskHuntingPoints()))
	end

	if not out:sendToPlayer(player) then return false end
	if cip and previous then
		local summary = taskPacket(player, CIP_WEEKLY_STATUS)
		summary:addByte(CIP_WEEKLY_STATUS_VERSION)
		summary:addU32(data.cipResetAt)
		summary:addByte(clamp(previous.killTotal, 6, 9))
		summary:addByte(clamp(previous.deliveryTotal, 6, 9))
		summary:addByte(clamp(previous.killDone or 0, 0, previous.killTotal))
		summary:addByte(clamp(previous.deliveryDone or 0, 0, previous.deliveryTotal))
		summary:addU32(clamp(previous.hunting or 0, 0, 0xFFFFFFFF))
		summary:addU32(clamp(previous.seals or 0, 0, 0xFFFFFFFF))
		summary:addByte(previous.rewardsPaid and 1 or 0)
		for difficulty = 0, 3 do summary:addU16(data.minimumLevel[difficulty]) end
		return summary:sendToPlayer(player)
	end
	return true
end

-- ============================================
-- HUNTING SHOP DATA (opcode 0x53, subType 0x02)
-- ============================================

function TaskBoardProtocol.sendHuntingTaskShopData(player, offers, taskHuntingPoints)
	if not supportsCustomNetwork(player) then
		return false
	end

	local out = taskPacket(player, TASK_BOARD_HUNT_SHOP)

	out:addU32(clamp(taskHuntingPoints or 0, 0, 0xFFFFFFFF))
	if isCipSession(player) then
		out:addU32(clamp(player:getBountyPoints(), 0, 0xFFFFFFFF))
		out:addU32(clamp(player:getSoulsealsPoints(), 0, 0xFFFFFFFF))
	end

	local offerCount = math.min(#offers, isCipSession(player) and 64 or 0xFF)
	out:addByte(offerCount)
	for index = 1, offerCount do
		local offer = offers[index]
		out:addByte(isCipSession(player) and index or clamp(offer.id or 0, 0, 0xFF))
		out:addString(offer.name or "")
		out:addU16(clamp(offer.count or 0, 0, 0xFFFF))
		out:addU32(clamp(offer.price or 0, 0, 0xFFFFFFFF))
		out:addByte(offer.purchased and 1 or 0)
		out:addByte(clamp(offer.type or 0, 0, 0xFF))

		-- type-specific fields
		if offer.type == 0 then -- item
			out:addU16(clamp(offer.clientId or getClientItemId(offer.itemId), 0, 0xFFFF))
		elseif offer.type == 1 then -- mount
			out:addU16(clamp(offer.mountClientId or offer.mountId or 0, 0, 0xFFFF))
		elseif offer.type == 2 then -- outfit
			out:addU16(clamp(offer.outfitId or 0, 0, 0xFFFF))
			out:addU16(clamp(offer.addons or 0, 0, 0xFFFF))
		elseif offer.type == 3 then -- item double
			out:addU16(clamp(offer.clientId or getClientItemId(offer.itemId), 0, 0xFFFF))
		elseif offer.type == 5 then -- weekly expansion
			out:addByte(0) -- placeholder
		end
		-- type 4 (bonus promotion) has no extra fields
	end

	return out:sendToPlayer(player)
end

-- ============================================
-- SOUL SEALS DATA (opcode 0x53, subType 0x03)
-- ============================================

function TaskBoardProtocol.sendSoulSealsData(player, entries, balance)
	if not supportsCustomNetwork(player) then
		return false
	end

	local out = NetworkMessage(player)
	out:addByte(OPCODE_TASK_BOARD_SEND)
	out:addByte(TASK_BOARD_SOUL_SEALS)

	out:addU32(clamp(balance or 0, 0, 0xFFFFFFFF))

	local count = #(entries or {})
	out:addU16(clamp(count, 0, 0xFFFF))

	for _, entry in ipairs(entries or {}) do
		local raceId = clamp(entry.raceId or 0, 0, 0xFFFF)
		out:addU16(raceId)
		writeMonsterDisplay(out, raceId, entry.name or "?", entry.outfit)
		out:addByte(clamp(entry.stars or 0, 0, 0xFF))
		out:addU32(clamp(entry.cost or 0, 0, 0xFFFFFFFF))
		out:addByte(entry.mastered and 1 or 0)
	end

	return out:sendToPlayer(player)
end

-- ============================================
-- PARSE CLIENT ACTION (opcode 0x5F)
-- ============================================

function TaskBoardProtocol.parseTaskBoardAction(msg, cip)
	-- Returns: option, payload table
	-- Returns nil if invalid
	if (msg:len() - msg:tell()) < 1 then
		return nil
	end

	local option = NetworkGuard.readByte(msg)
	if option == nil or not VALID_ACTIONS[option] then
		return nil
	end

	local payload = { option = option }

	if cip and option == ACTION_OPEN_PREFERRED then
		payload.offset = NetworkGuard.readU16(msg)
		if payload.offset == nil then return nil end
	elseif option == ACTION_CHANGE_DIFFICULTY then
		-- payload: difficulty U8
		if (msg:len() - msg:tell()) < 1 then return nil end
		payload.difficulty = NetworkGuard.readByte(msg)
		if payload.difficulty == nil then return nil end

	elseif option == ACTION_SELECT_TASK then
		-- payload: taskIndex U8
		if (msg:len() - msg:tell()) < 1 then return nil end
		payload.taskIndex = NetworkGuard.readByte(msg)
		if payload.taskIndex == nil then return nil end

	elseif option == ACTION_TALISMAN_UPGRADE then
		-- payload: pathIndex U8
		if (msg:len() - msg:tell()) < 1 then return nil end
		payload.pathIndex = NetworkGuard.readByte(msg)
		if payload.pathIndex == nil then return nil end

	elseif option == ACTION_WEEKLY_DELIVER then
		-- payload: taskIndex U8
		if (msg:len() - msg:tell()) < 1 then return nil end
		payload.taskIndex = NetworkGuard.readByte(msg)
		if payload.taskIndex == nil then return nil end

	elseif option == ACTION_WEEKLY_SELECT_DIFFICULTY then
		-- payload: difficulty U8
		if (msg:len() - msg:tell()) < 1 then return nil end
		payload.difficulty = NetworkGuard.readByte(msg)
		if payload.difficulty == nil then return nil end

	elseif option == ACTION_BUY_SHOP_OFFER then
		-- payload: offerIndex U8
		if (msg:len() - msg:tell()) < 1 then return nil end
		payload.offerIndex = NetworkGuard.readByte(msg)
		if payload.offerIndex == nil then return nil end

	elseif option == ACTION_UNLOCK_PREFERRED then
		-- payload: slot U16
		if (msg:len() - msg:tell()) < 2 then return nil end
		payload.slot = NetworkGuard.readU16(msg)
		if payload.slot == nil then return nil end

	elseif option == ACTION_CLEAR_PREFERRED or option == ACTION_CLEAR_UNWANTED then
		-- payload: slot U16
		if (msg:len() - msg:tell()) < 2 then return nil end
		payload.slot = NetworkGuard.readU16(msg)
		if payload.slot == nil then return nil end

	elseif option == ACTION_ASSIGN_PREFERRED or option == ACTION_ASSIGN_UNWANTED then
		-- payload: slot U16, raceId U16
		if (msg:len() - msg:tell()) < 4 then return nil end
		payload.slot = NetworkGuard.readU16(msg)
		payload.raceId = NetworkGuard.readU16(msg)
		if payload.slot == nil or payload.raceId == nil then return nil end

	elseif option == ACTION_SOULSEAL_FIGHT then
		-- payload: raceId U16
		if (msg:len() - msg:tell()) < 2 then return nil end
		payload.raceId = NetworkGuard.readU16(msg)
		if payload.raceId == nil then return nil end
	end

	-- Every Task Board action has a fixed payload. Reject trailing data so a
	-- malformed action cannot be reinterpreted by later protocol code.
	if (msg:len() - msg:tell()) ~= 0 then
		return nil
	end

	return payload
end

return TaskBoardProtocol
