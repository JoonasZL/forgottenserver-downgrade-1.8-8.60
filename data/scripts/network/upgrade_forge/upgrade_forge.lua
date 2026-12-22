local config = dofile("data/upgrade_forge_config.lua")
local opcode, version, pageSize = 0x56, 1, 24
local presentationKind = 3
local RouletteWindow = require('data/scripts/magic-roulette-master/lib/client_window')
local levelKey = "uf_level"
local stats = { "attack", "defense", "armor", "damage", "magic", "fist", "club", "sword", "axe", "distance", "shielding", "fishing" }
local sessions, cooldowns = {}, {}
local nextSession = 0

local function integer(value, lo, hi)
	return type(value) == "number" and value % 1 == 0 and value >= lo and value <= hi
end

assert(integer(config.itemId, 1, 65535) and ItemType(config.itemId):getClientId() > 0, "Upgrade Forge item ID is missing")
assert(integer(config.actionId, 1, 65535) and integer(config.distance, 0, 8), "Invalid Upgrade Forge placement")
for _, variant in ipairs({"processing", "success", "failure"}) do
	assert(integer(config.effects[variant], 0, 65535), "Invalid Upgrade Forge effect: " .. variant)
end
assert(integer(config.maxLevel, 1, 255) and integer(config.failureLevels, 0, 255), "Invalid Upgrade Forge levels")
assert(integer(config.bankCost, 0, 4294967295) and integer(config.cooldownMs, 0, 60000), "Invalid Upgrade Forge cost or cooldown")
for level = 1, config.maxLevel do
	assert(integer(config.chances[level], 0, 100), "A success chance is required for every upgrade level")
end
local function validateAmounts(amounts)
	for level, amount in pairs(amounts or {}) do
		assert(integer(level, 1, config.maxLevel) and integer(amount, 1, 65535),
			"Invalid Upgrade Forge material quantity")
	end
end

local stoneIds = {}
assert(#config.stones >= 1 and #config.stones <= 3, "Upgrade Forge supports one to three stone entries")
for _, stone in ipairs(config.stones) do
	assert(integer(stone.id, 1, 65535) and not stoneIds[stone.id] and ItemType(stone.id):getClientId() > 0
		and ItemType(stone.id):isPickupable() and ItemType(stone.id):isMovable(),
		"Invalid or duplicate Upgrade Stone ID")
	assert(integer(stone.cap, 1, config.maxLevel) and integer(stone.bonus, 0, 100)
		and type(stone.name) == "string" and #stone.name <= 96, "Invalid Upgrade Stone properties")
	assert(integer(stone.amount or 1, 1, 65535), "Invalid Upgrade Forge material quantity")
	validateAmounts(stone.amountByLevel)
	for category, amounts in pairs(stone.amountByCategory or {}) do
		assert(type(category) == "string", "Invalid Upgrade Forge material category")
		validateAmounts(amounts)
	end
	stoneIds[stone.id] = true
end
local validStat = {}
for _, stat in ipairs(stats) do
	validStat[stat] = true
end
local function validateBonuses(bonuses)
	for stat, value in pairs(bonuses) do
		assert(validStat[stat] and integer(value, 0, math.floor(100000 / config.maxLevel)), "Invalid Upgrade Forge bonus: " .. stat)
	end
end
for _, bonuses in pairs(config.rules) do
	validateBonuses(bonuses)
end
for id, rule in pairs(config.items) do
	assert(integer(id, 1, 65535) and ItemType(id):getClientId() > 0, "Unknown equipment in Upgrade Forge")
	if rule then
		assert(type(rule.name) == "string" and #rule.name <= 48 and integer(rule.maxLevel or config.maxLevel, 1, config.maxLevel))
		validateBonuses(rule.bonuses)
	end
end

local weapons = {
	[WEAPON_SWORD] = "Sword", [WEAPON_AXE] = "Axe", [WEAPON_CLUB] = "Club",
	[WEAPON_DISTANCE] = "Distance", [WEAPON_SHIELD] = "Shield",
}
local slots = {
	{SLOTP_ARMOR, "Armor"}, {SLOTP_HEAD, "Helmet"}, {SLOTP_LEGS, "Legs"},
	{SLOTP_FEET, "Boots"}, {SLOTP_RING, "Ring"}, {SLOTP_NECKLACE, "Amulet"},
}
local function ruleFor(item, itemType)
	local id = item:getId()
	if stoneIds[id] or itemType:isStackable() or itemType:isContainer() or not itemType:isPickupable()
			or (item:getAttribute(ITEM_ATTRIBUTE_UNIQUEID) or 0) ~= 0 then
		return nil
	end
	local rule = config.items[id]
	if rule ~= nil then
		return rule or nil
	end
	local weapon = itemType:getWeaponType()
	local name = weapons[weapon]
	if weapon == WEAPON_WAND then
		name = itemType:getName():lower():find("rod", 1, true) and "Rod" or "Wand"
	elseif not name then
		local positions = itemType:getSlotPosition()
		for _, slot in ipairs(slots) do
			if (positions & slot[1]) ~= 0 then
				name = slot[2]
				break
			end
		end
	end
	if name and config.rules[name] then
		return { name = name, bonuses = config.rules[name] }
	end
end

local function levelOf(item)
	return math.min(255, math.max(0, math.floor(tonumber(item:getCustomAttribute(levelKey)) or 0)))
end

local function inventory(player)
	local rows, stones = {}, {}
	local function inspect(item)
		local id = item:getId()
		local itemType = ItemType(id)
		if stoneIds[id] then
			if item:getUpgradeBonus(levelKey) == 0 then
				local stock = stones[id]
				if not stock then
					stock = { count = 0 }
					stones[id] = stock
				end
				if (item:getAttribute(ITEM_ATTRIBUTE_UNIQUEID) or 0) ~= 0 then
					stock.hasUniqueItem = true
				else
					stock.first = stock.first or item
					stock.count = stock.count + (itemType:isStackable() and item:getCount() or 1)
				end
			end
			return
		end
		local rule = ruleFor(item, itemType)
		if rule then
			rows[#rows + 1] = { item = item, id = item:getUpgradeRuntimeId(), type = itemType, rule = rule, level = levelOf(item) }
		end
	end
	for slot = CONST_SLOT_HEAD, CONST_SLOT_AMMO do
		local item = player:getSlotItem(slot)
		if item then
			inspect(item)
			if item:isContainer() then
				for _, nested in ipairs(item:getItems(true)) do
					inspect(nested)
				end
			end
		end
	end
	return rows, stones
end

local function maxLevel(row)
	return row.rule.maxLevel or config.maxLevel
end

local function requiredAmount(row, stone)
	local nextLevel = row.level + 1
	local category = stone.amountByCategory and stone.amountByCategory[row.rule.name]
	return (category and category[nextLevel]) or (stone.amountByLevel and stone.amountByLevel[nextLevel])
		or stone.amount or 1
end

local function probability(row, stone)
	if row.level >= maxLevel(row) or row.level >= stone.cap then
		return 0
	end
	return math.min(100, config.chances[row.level + 1] + stone.bonus)
end

local function failureLevel(level)
	return math.max(0, level - config.failureLevels)
end

local function publish(player, kind, session, writeFields)
	local length, fields = 0, {}
	local function field(method, value, width)
		length = length + width
		fields[#fields + 1] = {method, value}
	end
	local function byte(value) field("addByte", value, 1) end
	local function word(value) field("addU16", value, 2) end
	local function dword(value) field("addU32", value, 4) end
	local function str(value, limit)
		value = value:sub(1, limit)
		field("addString", value, 2 + #value)
	end
	byte(version)
	byte(kind)
	dword(session.id)
	if writeFields then
		writeFields(byte, word, dword, str)
	end
	local out = NetworkMessage()
	out:addByte(opcode)
	out:addU16(length)
	for _, v in ipairs(fields) do
		out[v[1]](out, v[2])
	end
	out:sendToPlayer(player)
end

local function update(player, session, request, result, message, selected, rows, stones)
	if not rows then
		rows, stones = inventory(player)
	end
	local pages = math.max(1, math.ceil(#rows / pageSize))
	session.page = math.min(session.page, pages - 1)
	session.revision = session.revision + 1
	session.targets = {}
	local start = session.page * pageSize
	local count = math.min(pageSize, #rows - start)
	local preferred = 0
	for i = 1, count do
		local row = rows[start + i]
		session.targets[i] = { id = row.id, type = row.type:getId(), level = row.level }
		if row.id == selected then
			preferred = i
		end
	end
	publish(player, 1, session, function(byte, word, dword, str)
		dword(session.revision)
		dword(request)
		byte(result)
		word(session.page)
		word(pages)
		word(preferred)
		dword(config.bankCost)
		str(message, 160)
		byte(#config.stones)
		for _, stone in ipairs(config.stones) do
			word(ItemType(stone.id):getClientId())
			dword(stones[stone.id] and stones[stone.id].count or 0)
			byte(stone.cap)
			byte(stone.bonus)
			str(stone.name, 96)
		end
		byte(count)
		for i = 1, count do
			local row = rows[start + i]
			word(row.type:getClientId())
			byte(row.level)
			byte(maxLevel(row))
			byte(failureLevel(row.level))
			str(row.item:getName(), 96)
			str(row.rule.name, 48)
			for _, stone in ipairs(config.stones) do
				byte(probability(row, stone))
			end
			local bonuses = {}
			for statId, stat in ipairs(stats) do
				local rate = row.rule.bonuses[stat] or 0
				local current = row.item:getUpgradeBonus("uf_" .. stat)
				if rate ~= 0 or current ~= 0 then
					bonuses[#bonuses + 1] = {statId, current, rate}
				end
			end
			byte(#bonuses)
			for _, bonus in ipairs(bonuses) do
				byte(bonus[1])
				dword(bonus[2])
				dword(row.level < maxLevel(row) and bonus[3] * (row.level + 1) or bonus[2])
				dword(bonus[3] * failureLevel(row.level))
			end
		end
	end)
end

local function close(player, session, notify)
	if session.watchEvent then
		stopEvent(session.watchEvent)
		session.watchEvent = nil
	end
	sessions[player:getId()] = nil
	player:setUpgradeForgeRange(nil)
	if notify then
		publish(player, 2, session)
	end
end

local function valid(player, session)
	if not player:hasUpgradeForgeRange() or player:getHealth() <= 0 then
		return false
	end
	local tile = Tile(session.position)
	for _, item in ipairs(tile and tile:getItems() or {}) do
		if item:getId() == session.itemId and item:getActionId() == config.actionId then
			return true
		end
	end
	return false
end

local function watch(playerId, sessionId)
	local session = sessions[playerId]
	if not session or session.id ~= sessionId then
		return
	end
	session.watchEvent = nil
	local player = Player(playerId)
	if not player or player:getGuid() ~= session.guid then
		sessions[playerId] = nil
	elseif not valid(player, session) then
		close(player, session, true)
	else
		session.watchEvent = addEvent(watch, 500, playerId, sessionId)
	end
end

local action = Action()
function action.onUse(player, item, fromPosition)
	if item:getId() ~= config.itemId or item:getActionId() ~= config.actionId or fromPosition.x == 0xFFFF then
		return false
	end
	if not player:supportsDllUpgradeForge() then
		player:sendCancelMessage(config.messages.client)
		return true
	end
	if not player:canUpgradeForge() then
		player:sendCancelMessage(config.messages.busy)
		return true
	end
	player:setUpgradeForgeRange(fromPosition, config.distance)
	if not player:hasUpgradeForgeRange() then
		return false
	end
	local id = player:getId()
	nextSession = nextSession % 0xFFFFFFFF + 1
	local previous = sessions[id]
	if previous and previous.watchEvent then
		stopEvent(previous.watchEvent)
	end
	local session = { id = nextSession, guid = player:getGuid(), revision = 0, lastRequest = 0, page = 0,
		position = fromPosition, itemId = item:getId(), nextPacket = 0 }
	sessions[id] = session
	update(player, session, 0, 0, config.messages.select)
	publish(player, presentationKind, session, function(_, word)
		word(ItemType(session.itemId):getClientId())
		word(fromPosition.x)
		word(fromPosition.y)
		word(config.effects.processing)
		word(config.effects.success)
		word(config.effects.failure)
	end)
	session.watchEvent = addEvent(watch, 500, id, session.id)
	return true
end
action:aid(config.actionId)
action:allowFarUse(config.distance > 1)
action:register()

local sessionEnd = CreatureEvent("UpgradeForgeLogout")
function sessionEnd.onLogout(player)
	local session = sessions[player:getId()]
	if session and session.watchEvent then
		stopEvent(session.watchEvent)
	end
	sessions[player:getId()] = nil
	cooldowns[player:getId()] = nil
	return true
end
sessionEnd:register()
local death = CreatureEvent("UpgradeForgeDeath")
function death.onDeath(player)
	local session = sessions[player:getId()]
	if session then
		close(player, session, true)
	end
	return true
end
death:register()
local login = CreatureEvent("UpgradeForgeLogin")
function login.onLogin(player)
	player:registerEvent("UpgradeForgeLogout")
	player:registerEvent("UpgradeForgeDeath")
	return true
end
login:register()

local function perform(player, session, request, handle, stoneIndex)
	local target = session.targets[handle]
	local stone = config.stones[stoneIndex]
	if not player:canUpgradeForge() then
		update(player, session, request, 3, config.messages.busy)
		return
	end
	local rows, stones = inventory(player)
	local row
	for _, current in ipairs(rows) do
		if target and current.id == target.id and current.type:getId() == target.type and current.level == target.level then
			row = current
			break
		end
	end
	local function reject(message)
		update(player, session, request, 3, message, row and row.id, rows, stones)
	end
	if not row then
		return reject(config.messages.stale)
	end
	if os.mtime() < (cooldowns[player:getId()] or 0) then
		return reject(config.messages.cooldown)
	end
	local stock = stone and stones[stone.id]
	if not stone or row.level >= math.min(maxLevel(row), stone.cap) then
		return reject(config.messages.unavailable)
	end
	local amount = requiredAmount(row, stone)
	if not stock or stock.count < amount then
		return reject(string.format(config.messages.materials, amount, stone.name))
	end
	if not player:hasBankBalance(config.bankCost) then
		return reject(config.messages.funds)
	end
	local firstCount = ItemType(stone.id):isStackable() and stock.first:getCount() or 1
	if firstCount >= amount then
		if not stock.first:remove(amount) then
			return reject(config.messages.unavailable)
		end
	elseif stock.hasUniqueItem or not player:removeItem(stone.id, amount, -1, false, true) then
		-- The native inventory removal prechecks the amount and excludes upgraded items.
		return reject(config.messages.unavailable)
	end
	stock.count = stock.count - amount
	-- This handler runs on the dispatcher. Ownership, removal and mutation run together.
	cooldowns[player:getId()] = os.mtime() + config.cooldownMs
	if config.bankCost > 0 then
		player:debitBankBalance(config.bankCost)
	end
	local success = math.random(100) <= probability(row, stone)
	row.level = success and row.level + 1 or failureLevel(row.level)
	for _, stat in ipairs(stats) do
		local key = "uf_" .. stat
		local bonus = (row.rule.bonuses[stat] or 0) * row.level
		if bonus > 0 then
			row.item:setCustomAttribute(key, bonus)
		else
			row.item:removeCustomAttribute(key)
		end
	end
	if row.level > 0 then
		row.item:setCustomAttribute(levelKey, row.level)
	else
		row.item:removeCustomAttribute(levelKey)
	end
	player:updateUpgradeForgeEquipment(row.item)
	update(player, session, request, success and 1 or 2, success and config.messages.success or config.messages.failure, row.id, rows, stones)
end

local handler = PacketHandler(opcode)
function handler.onReceive(player, msg)
	local size = msg:len() - msg:tell()
	if size < 1 then return end
	local wireVersion = msg:getByte()
	if wireVersion == RouletteWindow.version then
		return RouletteWindow.receive(player, msg, size - 1)
	end
	if size ~= 6 and size ~= 16 and size ~= 17 then return end
	local actionId = msg:getByte()
	local sessionId = msg:getU32()
	local session = sessions[player:getId()]
	if wireVersion ~= version or not session or sessionId ~= session.id or not player:supportsDllUpgradeForge() then
		return
	end
	if actionId == 2 and size == 6 then
		close(player, session, false)
		return
	end
	if size ~= (actionId == 1 and 17 or actionId == 3 and 16 or -1) then
		return
	end
	if not valid(player, session) then
		close(player, session, true)
		return
	end
	local revision, request = msg:getU32(), msg:getU32()
	local now = os.mtime()
	if request <= session.lastRequest or revision ~= session.revision or now < session.nextPacket then
		return
	end
	session.lastRequest = request
	session.nextPacket = now + 150
	local value = msg:getU16()
	if actionId == 3 then
		session.page = value
		update(player, session, request, 0, config.messages.select)
	else
		perform(player, session, request, value, msg:getByte())
	end
end
handler:register()
