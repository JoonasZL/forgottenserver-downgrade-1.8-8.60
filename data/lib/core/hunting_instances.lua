-- Hunting Instances / Dimensional Hunt Core Manager
-- Authoritative server-side state machine for private hunting dimensions,
-- isolated respawns, daily time budget, temporary reservations, FIFO queue,
-- and single-point XP/loot modifiers.

HuntingInstances = HuntingInstances or {}
local HI = HuntingInstances

HI.OPCODE = 0x5C
HI.MARKER = 0x314E4948 -- "HIN1" little-endian
HI.VERSION = 1
HI.MAX_FRAME_PAYLOAD = 4096

-- Client -> Server actions
HI.ACTION_HELLO = 0
HI.ACTION_ENTER = 1
HI.ACTION_LEAVE = 2
HI.ACTION_DETAILS = 3
HI.ACTION_JOIN_QUEUE = 4
HI.ACTION_LEAVE_QUEUE = 5
HI.ACTION_ACCEPT_OFFER = 6

-- Server -> Client message kinds
HI.MSG_SNAPSHOT = 1
HI.MSG_NOTICE = 2

-- Logical client states
HI.STATE_UNAVAILABLE = 0
HI.STATE_AVAILABLE = 1
HI.STATE_QUEUED = 2
HI.STATE_QUEUE_OFFER = 3
HI.STATE_ACTIVE = 4
HI.STATE_RESERVED = 5
HI.STATE_EXPIRED = 6

-- Visual transition triggers (only set on confirmed dimension switch)
HI.TRANSITION_NONE = 0
HI.TRANSITION_ENTER = 1
HI.TRANSITION_LEAVE = 2

-- Snapshot bitflags
HI.FLAG_IN_AUTHORIZED_TILE = 0x01
HI.FLAG_SHADER_ACTIVE = 0x02
HI.FLAG_CAN_ENTER = 0x04
HI.FLAG_CAN_JOIN_QUEUE = 0x08
HI.FLAG_COMBAT_BLOCKED = 0x10
HI.FLAG_PARTY_MODE = 0x20

-- Server-validated reason codes
HI.REASON_NONE = 0
HI.REASON_DISABLED = 1
HI.REASON_OUTSIDE_REGION = 2
HI.REASON_PROTECTION_ZONE = 3
HI.REASON_IN_COMBAT = 4
HI.REASON_PZ_LOCKED = 5
HI.REASON_NO_DAILY_TIME = 6
HI.REASON_SLOTS_FULL = 7
HI.REASON_COOLDOWN = 8
HI.REASON_OFFER_EXPIRED = 9
HI.REASON_ALREADY_ACTIVE = 10
HI.REASON_NOT_IN_INSTANCE = 11
HI.REASON_REQUIREMENTS = 12
HI.REASON_OTHER_INSTANCE = 13

-- Slot display states
HI.SLOT_FREE = 0
HI.SLOT_ACTIVE = 1
HI.SLOT_RESERVED = 2
HI.SLOT_OFFERED = 3

-- Persistent player storages (isolated range 921800..921809)
HI.STORAGE_DAY_STAMP = 921800
HI.STORAGE_DAILY_USED = 921801
HI.STORAGE_ACTIVE_MARKER = 921802

-- Runtime registries (preserved across script reloads when possible)
HI.sessions = HI.sessions or {}                 -- [playerId] = { guid, negotiated, currentAreaId, lastSnapshotHash }
HI.areasById = HI.areasById or {}               -- [areaId] = areaRuntime
HI.orderedAreas = HI.orderedAreas or {}         -- sorted by priority desc, id asc
HI.spatialBuckets = HI.spatialBuckets or {}     -- [z][bucketKey] = { areaRuntime, ... }
HI.activeSlotsByInstance = HI.activeSlotsByInstance or {} -- [instanceId] = slot
HI.ownerSlot = HI.ownerSlot or {}               -- [ownerKey] = slot
HI.ownerQueue = HI.ownerQueue or {}             -- [ownerKey] = { areaId = ... }
HI.recreateCooldown = HI.recreateCooldown or {} -- [ownerKey] = untilMs
HI.monsterMeta = HI.monsterMeta or {}           -- [monsterId] = { instanceId, areaId, slotIndex, spawnIndex, expReduction, lootReduction }
HI.nextInstanceCursor = HI.nextInstanceCursor or 500000
HI.nextOfferCounter = HI.nextOfferCounter or 1
HI.initialized = HI.initialized or false

local CHUNK_SHIFT = 4 -- 16x16 spatial buckets

local function bucketKey(bx, by)
	return bx * 65536 + by
end

local function normalizeBox(a, b)
	return {
		fromPos = Position(math.min(a.x, b.x), math.min(a.y, b.y), math.min(a.z, b.z)),
		toPos = Position(math.max(a.x, b.x), math.max(a.y, b.y), math.max(a.z, b.z)),
	}
end

local function posInBox(pos, box)
	return pos.z >= box.fromPos.z and pos.z <= box.toPos.z
		and pos.x >= box.fromPos.x and pos.x <= box.toPos.x
		and pos.y >= box.fromPos.y and pos.y <= box.toPos.y
end

local function safeText(value, limit)
	return tostring(value or ""):gsub("%z", ""):sub(1, limit)
end

local function nowMs()
	return os.mtime()
end

function HI.getConfig()
	if not HuntingInstancesConfig then
		pcall(dofile, "data/hunting_instances_config.lua")
	end
	return HuntingInstancesConfig
end

function HI.getDayStamp()
	local cfg = HI.getConfig()
	local offset = (cfg and tonumber(cfg.timezoneOffsetSeconds) or 0) - ((cfg and tonumber(cfg.resetHourUtc) or 0) * 3600)
	return math.floor((os.time() + offset) / 86400)
end

function HI.getOwnerKey(player)
	local cfg = HI.getConfig()
	if cfg and cfg.dailyScope == "account" then
		return "acc:" .. tostring(player:getAccountId())
	end
	return "chr:" .. tostring(player:getGuid())
end

function HI.readDailyUsedSeconds(player)
	local cfg = HI.getConfig()
	local today = HI.getDayStamp()
	if cfg and cfg.dailyScope == "account" and kv and kv.scoped then
		local scope = kv.scoped("hunting_instances"):scoped("account"):scoped(tostring(player:getAccountId()))
		local savedDay = tonumber(scope:get("day")) or -1
		if savedDay ~= today then
			scope:set("day", today)
			scope:set("used", 0)
			return 0
		end
		return math.max(0, math.floor(tonumber(scope:get("used")) or 0))
	end

	local savedDay = player:getStorageValue(HI.STORAGE_DAY_STAMP)
	if savedDay ~= today then
		player:setStorageValue(HI.STORAGE_DAY_STAMP, today)
		player:setStorageValue(HI.STORAGE_DAILY_USED, 0)
		return 0
	end
	local used = player:getStorageValue(HI.STORAGE_DAILY_USED)
	return used > 0 and used or 0
end

function HI.writeDailyUsedSeconds(player, usedSeconds)
	local cfg = HI.getConfig()
	local limit = math.max(0, math.floor(tonumber(cfg and cfg.dailyTime) or 10800))
	local clamped = math.max(0, math.min(limit, math.floor(usedSeconds)))
	local today = HI.getDayStamp()

	if cfg and cfg.dailyScope == "account" and kv and kv.scoped then
		local scope = kv.scoped("hunting_instances"):scoped("account"):scoped(tostring(player:getAccountId()))
		scope:set("day", today)
		scope:set("used", clamped)
		return clamped
	end

	player:setStorageValue(HI.STORAGE_DAY_STAMP, today)
	player:setStorageValue(HI.STORAGE_DAILY_USED, clamped)
	return clamped
end

function HI.flushSlotDailyConsumption(slot, player, forcePersist)
	if not slot or slot.state ~= "active" then
		return
	end
	local now = nowMs()
	if not slot.lastTickMs then
		slot.lastTickMs = now
		return
	end
	local currentDay = HI.getDayStamp()
	if slot.dayStamp and slot.dayStamp ~= currentDay then
		-- Day rolled over during active session: reset budget cleanly.
		slot.dayStamp = currentDay
		slot.dailyUsedSec = 0
		slot.accruedMs = 0
		slot.lastTickMs = now
		if player then
			HI.writeDailyUsedSeconds(player, 0)
		end
		return
	end

	local deltaMs = math.max(0, now - slot.lastTickMs)
	slot.lastTickMs = now
	slot.accruedMs = (slot.accruedMs or 0) + deltaMs
	if slot.accruedMs >= 1000 then
		local addSec = math.floor(slot.accruedMs / 1000)
		slot.accruedMs = slot.accruedMs - (addSec * 1000)
		slot.dailyUsedSec = math.min(slot.dailyLimitSec, (slot.dailyUsedSec or 0) + addSec)
	end

	if player and (forcePersist or not slot.lastPersistMs or (now - slot.lastPersistMs) >= 15000) then
		HI.writeDailyUsedSeconds(player, slot.dailyUsedSec)
		slot.lastPersistMs = now
	end
end

function HI.getDailyRemainingSeconds(player)
	local cfg = HI.getConfig()
	local limit = math.max(0, math.floor(tonumber(cfg and cfg.dailyTime) or 10800))
	local ownerKey = HI.getOwnerKey(player)
	local slot = HI.ownerSlot[ownerKey]
	if slot and slot.state == "active" then
		HI.flushSlotDailyConsumption(slot, player, false)
		return math.max(0, limit - (slot.dailyUsedSec or 0)), limit
	end
	local used = HI.readDailyUsedSeconds(player)
	return math.max(0, limit - used), limit
end

function HI.isHuntingInstance(instanceId)
	return instanceId ~= nil and instanceId ~= 0 and HI.activeSlotsByInstance[instanceId] ~= nil
end

function HI.getMonsterPenalties(monster)
	if not monster then
		return nil
	end
	local meta = HI.monsterMeta[monster:getId()]
	if meta then
		return meta.expReduction or 0, meta.lootReduction or 0
	end
	local instId = monster:getInstanceId()
	local slot = instId ~= 0 and HI.activeSlotsByInstance[instId] or nil
	if slot and slot.area then
		return slot.area.expReduction or 0, slot.area.lootReduction or 0
	end
	return nil
end

local function parseXmlAttrs(tagText)
	local attrs = {}
	for k, v in tagText:gmatch("([%w_%-]+)%s*=%s*\"([^\"]*)\"") do
		attrs[k:lower()] = v
	end
	return attrs
end

local function discoverSpawnXmlPath()
	local mapName = configManager and configKeys and configKeys.MAP_NAME and configManager.getString(configKeys.MAP_NAME) or "world"
	mapName = mapName:gsub("%.otbm$", "")
	local candidates = {
		string.format("data/world/%s-spawn.xml", mapName),
		"data/world/" .. mapName .. "-spawn.xml",
		"data/world/world-spawn.xml",
	}
	for _, path in ipairs(candidates) do
		local f = io.open(path, "r")
		if f then
			f:close()
			return path
		end
	end
	return nil
end

function HI.areaContainsPoint(area, pos)
	local inside = false
	for _, box in ipairs(area.regions) do
		if posInBox(pos, box) then
			inside = true
			break
		end
	end
	if not inside then
		return false
	end
	for _, ex in ipairs(area.excludedRegions) do
		if posInBox(pos, ex) then
			return false
		end
	end
	return true
end

function HI.isTileAllowed(area, pos)
	if not area or not pos or not HI.areaContainsPoint(area, pos) then
		return false, HI.REASON_OUTSIDE_REGION
	end
	local tile = Tile(pos)
	if not tile or not tile:getGround() then
		return false, HI.REASON_OUTSIDE_REGION
	end
	if tile:hasFlag(TILESTATE_PROTECTIONZONE) or tile:hasFlag(TILESTATE_DEPOT) or tile:getHouse() ~= nil then
		return false, HI.REASON_PROTECTION_ZONE
	end
	if tile:hasFlag(TILESTATE_IMMOVABLEBLOCKSOLID) or tile:hasFlag(TILESTATE_TELEPORT) then
		return false, HI.REASON_OUTSIDE_REGION
	end
	return true, HI.REASON_NONE
end

function HI.getAreaAtPosition(pos)
	if not pos then
		return nil
	end
	local zMap = HI.spatialBuckets[pos.z]
	if not zMap then
		return nil
	end
	local key = bucketKey(math.floor(pos.x / (2 ^ CHUNK_SHIFT)), math.floor(pos.y / (2 ^ CHUNK_SHIFT)))
	local list = zMap[key]
	if not list then
		return nil
	end
	for i = 1, #list do
		local area = list[i]
		if area.enabled and HI.areaContainsPoint(area, pos) then
			return area
		end
	end
	return nil
end

local function loadSpawnsForAreas()
	for _, area in ipairs(HI.orderedAreas) do
		area.resolvedSpawns = {}
	end

	local xmlPath = discoverSpawnXmlPath()
	if xmlPath then
		local f = io.open(xmlPath, "r")
		if f then
			local content = f:read("*a") or ""
			f:close()
			for spawnAttrsStr, inner in content:gmatch("<spawn%s+([^>]+)>(.-)</spawn>") do
				local sp = parseXmlAttrs(spawnAttrsStr)
				local cx, cy, cz = tonumber(sp.centerx), tonumber(sp.centery), tonumber(sp.centerz)
				if cx and cy and cz then
					-- Single <monster ... /> entries
					for mTag in inner:gmatch("<monster%s+([^>]-)/?>") do
						local ma = parseXmlAttrs(mTag)
						if ma.name and ma.x and ma.y and ma.spawntime then
							local pos = Position(cx + (tonumber(ma.x) or 0), cy + (tonumber(ma.y) or 0), tonumber(ma.z) or cz)
							local intervalSec = math.max(10, tonumber(ma.spawntime) or 60)
							local dir = tonumber(ma.direction) or DIRECTION_NORTH
							local area = HI.getAreaAtPosition(pos)
							if area and MonsterType(ma.name) then
								local ok = HI.isTileAllowed(area, pos)
								if ok then
									area.resolvedSpawns[#area.resolvedSpawns + 1] = {
										pos = pos,
										intervalMs = intervalSec * 1000,
										direction = dir,
										choices = { { name = ma.name, chance = 100 } },
									}
								end
							end
						end
					end
					-- Weighted <monsters ...>...</monsters> sets
					for msAttrsStr, msInner in inner:gmatch("<monsters%s+([^>]+)>(.-)</monsters>") do
						local msa = parseXmlAttrs(msAttrsStr)
						if msa.x and msa.y and msa.spawntime then
							local pos = Position(cx + (tonumber(msa.x) or 0), cy + (tonumber(msa.y) or 0), cz)
							local intervalSec = math.max(10, tonumber(msa.spawntime) or 60)
							local area = HI.getAreaAtPosition(pos)
							if area and HI.isTileAllowed(area, pos) then
								local choices = {}
								for cTag in msInner:gmatch("<monster%s+([^>]-)/?>") do
									local ca = parseXmlAttrs(cTag)
									if ca.name and MonsterType(ca.name) then
										choices[#choices + 1] = {
											name = ca.name,
											chance = math.max(1, tonumber(ca.chance) or 50),
										}
									end
								end
								if #choices > 0 then
									area.resolvedSpawns[#area.resolvedSpawns + 1] = {
										pos = pos,
										intervalMs = intervalSec * 1000,
										direction = DIRECTION_NORTH,
										choices = choices,
									}
								end
							end
						end
					end
				end
			end
		end
	end

	-- Merge explicit validated spawns from config (if configured by administrator)
	for _, area in ipairs(HI.orderedAreas) do
		for _, custom in ipairs(area.explicitSpawns or {}) do
			if custom.name and custom.pos and MonsterType(custom.name) then
				local ok = HI.isTileAllowed(area, custom.pos)
				if ok then
					area.resolvedSpawns[#area.resolvedSpawns + 1] = {
						pos = Position(custom.pos.x, custom.pos.y, custom.pos.z),
						intervalMs = math.max(10, tonumber(custom.interval) or 60) * 1000,
						direction = tonumber(custom.direction) or DIRECTION_NORTH,
						choices = { { name = custom.name, chance = 100 } },
					}
				end
			end
		end
	end
end

function HI.reloadConfig()
	HuntingInstancesConfig = nil
	return HI.initialize(true)
end

function HI.initialize(forceRebuild)
	if HI.initialized and not forceRebuild then
		return true
	end
	local cfg = HI.getConfig()
	if not cfg then
		return false
	end

	HI.nextInstanceCursor = math.max(HI.nextInstanceCursor or 0, tonumber(cfg.instanceIdMin) or 500000)
	HI.spatialBuckets = {}
	local oldAreas = HI.areasById or {}
	HI.areasById = {}
	HI.orderedAreas = {}

	for _, raw in ipairs(cfg.areas or {}) do
		local id = tonumber(raw.id)
		if id and id > 0 and id <= 0xFFFF and not HI.areasById[id] and raw.regions and #raw.regions > 0 then
			local regions = {}
			local minX, minY, minZ = math.huge, math.huge, math.huge
			local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
			for _, r in ipairs(raw.regions) do
				if r.from and r.to then
					local norm = normalizeBox(r.from, r.to)
					regions[#regions + 1] = norm
					minX = math.min(minX, norm.fromPos.x)
					minY = math.min(minY, norm.fromPos.y)
					minZ = math.min(minZ, norm.fromPos.z)
					maxX = math.max(maxX, norm.toPos.x)
					maxY = math.max(maxY, norm.toPos.y)
					maxZ = math.max(maxZ, norm.toPos.z)
				end
			end
			local excluded = {}
			for _, ex in ipairs(raw.excludedRegions or {}) do
				if ex.from and ex.to then
					excluded[#excluded + 1] = normalizeBox(ex.from, ex.to)
				end
			end
			if #regions > 0 then
				local prev = oldAreas[id]
				local maxSlots = math.max(1, math.min(16, math.floor(tonumber(raw.maxInstances) or tonumber(cfg.defaultMaxInstances) or 3)))
				local area = {
					id = id,
					name = safeText(raw.name or ("Hunting Area " .. id), 64),
					enabled = raw.enabled ~= false and cfg.enabled ~= false,
					priority = tonumber(raw.priority) or 0,
					maxSlots = maxSlots,
					reservationSec = math.max(5, math.min(3600, math.floor(tonumber(raw.reservationTime) or tonumber(cfg.reservationTime) or 60))),
					expReduction = math.max(0, math.min(95, math.floor(tonumber(raw.experienceReduction) or tonumber(cfg.experienceReduction) or 30))),
					lootReduction = math.max(0, math.min(95, math.floor(tonumber(raw.lootReduction) or tonumber(cfg.lootReduction) or 30))),
					allowParty = raw.allowParty ~= nil and raw.allowParty or (cfg.allowParty == true),
					minLevel = math.max(1, math.floor(tonumber(raw.minLevel) or 1)),
					regions = regions,
					excludedRegions = excluded,
					boundsFrom = Position(minX, minY, minZ),
					boundsTo = Position(maxX, maxY, maxZ),
					explicitSpawns = raw.spawns or {},
					resolvedSpawns = {},
					slots = prev and prev.slots or {},
					queue = prev and prev.queue or {},
				}
				for s = 1, maxSlots do
					if not area.slots[s] then
						area.slots[s] = { index = s, area = area, state = "free" }
					else
						area.slots[s].area = area
					end
				end
				HI.areasById[id] = area
				HI.orderedAreas[#HI.orderedAreas + 1] = area
			end
		end
	end

	table.sort(HI.orderedAreas, function(a, b)
		if a.priority ~= b.priority then
			return a.priority > b.priority
		end
		return a.id < b.id
	end)

	for _, area in ipairs(HI.orderedAreas) do
		local seen = {}
		for _, box in ipairs(area.regions) do
			for z = box.fromPos.z, box.toPos.z do
				HI.spatialBuckets[z] = HI.spatialBuckets[z] or {}
				local bx1 = math.floor(box.fromPos.x / (2 ^ CHUNK_SHIFT))
				local bx2 = math.floor(box.toPos.x / (2 ^ CHUNK_SHIFT))
				local by1 = math.floor(box.fromPos.y / (2 ^ CHUNK_SHIFT))
				local by2 = math.floor(box.toPos.y / (2 ^ CHUNK_SHIFT))
				for bx = bx1, bx2 do
					for by = by1, by2 do
						local k = bucketKey(bx, by)
						local tag = z * 4294967296 + k
						if not seen[tag] then
							seen[tag] = true
							local list = HI.spatialBuckets[z][k]
							if not list then
								list = {}
								HI.spatialBuckets[z][k] = list
							end
							list[#list + 1] = area
						end
					end
				end
			end
		end
	end

	loadSpawnsForAreas()
	HI.initialized = true
	return true
end

local function allocateInstanceId()
	local cfg = HI.getConfig()
	local minId = tonumber(cfg and cfg.instanceIdMin) or 500000
	local maxId = tonumber(cfg and cfg.instanceIdMax) or 599999
	local span = math.max(1, maxId - minId + 1)
	for _ = 1, span do
		local candidate = HI.nextInstanceCursor
		HI.nextInstanceCursor = candidate >= maxId and minId or (candidate + 1)
		if not HI.activeSlotsByInstance[candidate] and Game.getInstanceArea(candidate) == nil then
			return candidate
		end
	end
	return nil
end

local function pickSpawnMonsterName(spawnDef)
	local choices = spawnDef.choices
	if not choices or #choices == 0 then
		return nil
	end
	if #choices == 1 then
		return choices[1].name
	end
	local total = 0
	for i = 1, #choices do
		total = total + (choices[i].chance or 1)
	end
	local roll = math.random(1, math.max(1, total))
	local acc = 0
	for i = 1, #choices do
		acc = acc + (choices[i].chance or 1)
		if roll <= acc then
			return choices[i].name
		end
	end
	return choices[1].name
end

function HI.spawnSlotEntry(slot, spawnIndex, isInitial)
	if not slot or (slot.state ~= "active" and slot.state ~= "reserved") then
		return false
	end
	local instanceId = slot.instanceId
	if not instanceId or instanceId == 0 or HI.activeSlotsByInstance[instanceId] ~= slot then
		return false
	end
	slot.respawnEvents[spawnIndex] = nil
	local spawnDef = slot.area.resolvedSpawns[spawnIndex]
	if not spawnDef then
		return false
	end
	local monsterName = pickSpawnMonsterName(spawnDef)
	if not monsterName then
		return false
	end
	local effect = isInitial and CONST_ME_NONE or CONST_ME_TELEPORT
	local monster = Game.createMonster(monsterName, spawnDef.pos, false, false, effect, instanceId)
	if not monster then
		monster = Game.createMonster(monsterName, spawnDef.pos, true, false, effect, instanceId)
	end
	if not monster then
		-- Tile temporarily obstructed; retry after 10 seconds while slot stays alive.
		slot.respawnEvents[spawnIndex] = addEvent(function(instId, sIdx)
			local current = HI.activeSlotsByInstance[instId]
			if current then
				HI.spawnSlotEntry(current, sIdx, false)
			end
		end, 10000, instanceId, spawnIndex)
		return false
	end

	if spawnDef.direction then
		monster:setDirection(spawnDef.direction)
	end
	local mId = monster:getId()
	slot.liveMonsters[mId] = spawnIndex
	HI.monsterMeta[mId] = {
		instanceId = instanceId,
		areaId = slot.area.id,
		slotIndex = slot.index,
		spawnIndex = spawnIndex,
		expReduction = slot.area.expReduction,
		lootReduction = slot.area.lootReduction,
	}
	monster:registerEvent("HuntingInstanceMonsterDeath")
	return true
end

function HI.onPrivateMonsterDeath(monster)
	if not monster then
		return
	end
	local mId = monster:getId()
	local meta = HI.monsterMeta[mId]
	if not meta then
		return
	end
	local slot = HI.activeSlotsByInstance[meta.instanceId]
	if slot and (slot.state == "active" or slot.state == "reserved") then
		slot.liveMonsters[mId] = nil
		local spawnDef = slot.area.resolvedSpawns[meta.spawnIndex]
		if spawnDef and not slot.respawnEvents[meta.spawnIndex] then
			local intervalMs = math.max(10000, spawnDef.intervalMs or 60000)
			local instId = slot.instanceId
			local sIdx = meta.spawnIndex
			slot.respawnEvents[sIdx] = addEvent(function()
				local activeSlot = HI.activeSlotsByInstance[instId]
				if activeSlot then
					HI.spawnSlotEntry(activeSlot, sIdx, false)
				end
			end, intervalMs)
		end
	end
	-- Keep monsterMeta briefly so onGainExperience / onDropLoot always read penalties safely.
	addEvent(function(deadId)
		HI.monsterMeta[deadId] = nil
	end, 5000, mId)
end

local function cleanupPrivateGroundItems(area, instanceId)
	if not area or not instanceId or instanceId == 0 then
		return
	end
	for _, box in ipairs(area.regions) do
		for z = box.fromPos.z, box.toPos.z do
			for x = box.fromPos.x, box.toPos.x do
				for y = box.fromPos.y, box.toPos.y do
					local tile = Tile(Position(x, y, z))
					if tile then
						local items = tile:getItems()
						if items then
							local toRemove = {}
							for i = 1, #items do
								local it = items[i]
								if it and not it:isLoadedFromMap() and it:getInstanceId() == instanceId then
									toRemove[#toRemove + 1] = it
								end
							end
							for i = 1, #toRemove do
								toRemove[i]:remove()
							end
						end
					end
				end
			end
		end
	end
end

local function cleanupPrivateCreatures(area, instanceId)
	if not area or not instanceId or instanceId == 0 then
		return
	end
	local cx = math.floor((area.boundsFrom.x + area.boundsTo.x) / 2)
	local cy = math.floor((area.boundsFrom.y + area.boundsTo.y) / 2)
	local rx = math.ceil((area.boundsTo.x - area.boundsFrom.x) / 2) + 2
	local ry = math.ceil((area.boundsTo.y - area.boundsFrom.y) / 2) + 2
	for z = area.boundsFrom.z, area.boundsTo.z do
		local specs = Game.getSpectators(Position(cx, cy, z), false, false, rx, rx, ry, ry)
		local monsters = {}
		local strandedPlayers = {}
		for _, spec in ipairs(specs) do
			if spec:getInstanceId() == instanceId then
				if spec:isPlayer() then
					strandedPlayers[#strandedPlayers + 1] = spec
				elseif spec:isMonster() and not spec:getMaster() then
					monsters[#monsters + 1] = spec
				end
			end
		end
		for _, m in ipairs(monsters) do
			local summons = m:getSummons()
			if summons then
				for _, s in ipairs(summons) do
					s:remove()
				end
			end
			HI.monsterMeta[m:getId()] = nil
			m:remove()
		end
		for _, p in ipairs(strandedPlayers) do
			p:setInstanceId(0)
		end
	end
end

function HI.destroySlot(slot, applyRecreateCooldown)
	if not slot or slot.state == "free" then
		return
	end
	local area = slot.area
	local instanceId = slot.instanceId
	local ownerKey = slot.ownerKey
	local ownerGuid = slot.ownerGuid

	if slot.reservationEvent then
		stopEvent(slot.reservationEvent)
		slot.reservationEvent = nil
	end
	if slot.respawnEvents then
		for k, ev in pairs(slot.respawnEvents) do
			stopEvent(ev)
			slot.respawnEvents[k] = nil
		end
	end

	if ownerKey and HI.ownerSlot[ownerKey] == slot then
		HI.ownerSlot[ownerKey] = nil
		if applyRecreateCooldown then
			local cfg = HI.getConfig()
			local cdSec = math.max(0, math.floor(tonumber(cfg and cfg.recreateCooldownSeconds) or 20))
			if cdSec > 0 then
				HI.recreateCooldown[ownerKey] = nowMs() + (cdSec * 1000)
			end
		end
	end

	if instanceId and instanceId ~= 0 then
		HI.activeSlotsByInstance[instanceId] = nil
		cleanupPrivateCreatures(area, instanceId)
		cleanupPrivateGroundItems(area, instanceId)
		Game.unregisterInstanceArea(instanceId)
	end

	slot.state = "free"
	slot.instanceId = nil
	slot.ownerKey = nil
	slot.ownerGuid = nil
	slot.ownerName = nil
	slot.dailyUsedSec = nil
	slot.dailyLimitSec = nil
	slot.accruedMs = nil
	slot.lastTickMs = nil
	slot.lastPersistMs = nil
	slot.dayStamp = nil
	slot.reservedUntilMs = nil
	slot.liveMonsters = nil
	slot.respawnEvents = nil

	if ownerGuid then
		local prevOwner = Player(ownerGuid)
		if prevOwner then
			prevOwner:setStorageValue(HI.STORAGE_ACTIVE_MARKER, 0)
			HI.pushPlayerSnapshot(prevOwner, 0, HI.TRANSITION_NONE, HI.STATE_EXPIRED)
		end
	end

	if area then
		HI.processAreaQueue(area)
		HI.broadcastAreaWatchers(area, ownerGuid)
	end
end

function HI.checkCombatRestrictions(player, forEnter)
	local cfg = HI.getConfig()
	if not cfg then
		return false, HI.REASON_DISABLED, "Hunting Instances are disabled."
	end
	if forEnter and cfg.blockRedOrBlackSkullEnter then
		local skull = player:getSkull()
		if skull == SKULL_RED or skull == SKULL_BLACK then
			return false, HI.REASON_PZ_LOCKED, "Players with Red or Black Skull cannot enter a Hunting Instance."
		end
	end
	if player:isPzLocked() then
		if (forEnter and cfg.blockPzLockEnter) or ((not forEnter) and cfg.blockPzLockVoluntaryLeave) then
			return false, HI.REASON_PZ_LOCKED, "You cannot change dimension while PZ-locked."
		end
	end
	if player:getCondition(CONDITION_INFIGHT, CONDITIONID_DEFAULT) ~= nil then
		if (forEnter and cfg.blockInFightEnter) or ((not forEnter) and cfg.blockInFightVoluntaryLeave) then
			return false, HI.REASON_IN_COMBAT, "You cannot change dimension while in combat."
		end
	end
	return true, HI.REASON_NONE, ""
end

local function countUsedSlots(area)
	local used = 0
	for i = 1, area.maxSlots do
		local s = area.slots[i]
		if s and s.state ~= "free" then
			used = used + 1
		end
	end
	-- Count active queue offers holding a reserved spot
	for _, q in ipairs(area.queue) do
		if q.state == "offered" and used < area.maxSlots then
			used = used + 1
		end
	end
	return used
end

local function findFreeSlotForImmediateEntry(area, allowIgnoringOfferedForOwnerKey)
	local freeCount = 0
	local firstFree = nil
	for i = 1, area.maxSlots do
		local s = area.slots[i]
		if s and s.state == "free" then
			freeCount = freeCount + 1
			firstFree = firstFree or s
		end
	end
	if not firstFree then
		return nil
	end
	local offeredCount = 0
	for _, q in ipairs(area.queue) do
		if q.state == "offered" and q.ownerKey ~= allowIgnoringOfferedForOwnerKey then
			offeredCount = offeredCount + 1
		end
	end
	if freeCount <= offeredCount then
		return nil
	end
	return firstFree
end

function HI.removePlayerFromQueue(ownerKey, notifyArea)
	local ref = HI.ownerQueue[ownerKey]
	if not ref then
		return false
	end
	HI.ownerQueue[ownerKey] = nil
	local area = HI.areasById[ref.areaId]
	if not area then
		return true
	end
	local hadOffer = false
	for i = #area.queue, 1, -1 do
		local entry = area.queue[i]
		if entry.ownerKey == ownerKey then
			if entry.offerEvent then
				stopEvent(entry.offerEvent)
				entry.offerEvent = nil
			end
			if entry.state == "offered" then
				hadOffer = true
			end
			table.remove(area.queue, i)
		end
	end
	if hadOffer then
		HI.processAreaQueue(area)
	end
	if notifyArea ~= false then
		HI.broadcastAreaWatchers(area)
	end
	return true
end

function HI.processAreaQueue(area)
	if not area or not area.enabled then
		return
	end
	local now = nowMs()
	local cfg = HI.getConfig()
	local offerSec = math.max(10, math.min(300, math.floor(tonumber(cfg and cfg.queueOfferSeconds) or 45)))

	while #area.queue > 0 do
		local freeSlot = findFreeSlotForImmediateEntry(area, nil)
		if not freeSlot then
			break
		end

		local candidateIdx = nil
		for i = 1, #area.queue do
			local q = area.queue[i]
			if q.state == "waiting" then
				local p = Player(q.guid)
				if not p then
					HI.ownerQueue[q.ownerKey] = nil
					table.remove(area.queue, i)
					candidateIdx = -1
					break
				end
				local dailyRem = HI.getDailyRemainingSeconds(p)
				if dailyRem <= 0 then
					HI.ownerQueue[q.ownerKey] = nil
					table.remove(area.queue, i)
					HI.sendNotice(p, 0, HI.REASON_NO_DAILY_TIME, true, "Your daily Hunting Instance time has been exhausted.")
					HI.pushPlayerSnapshot(p, 0, HI.TRANSITION_NONE)
					candidateIdx = -1
					break
				end
				candidateIdx = i
				break
			end
		end

		if not candidateIdx then
			break
		elseif candidateIdx > 0 then
			local entry = area.queue[candidateIdx]
			HI.nextOfferCounter = (HI.nextOfferCounter % 0x7FFFFFFF) + 1
			if HI.nextOfferCounter == 0 then HI.nextOfferCounter = 1 end
			entry.state = "offered"
			entry.offerId = HI.nextOfferCounter
			entry.offerExpiresMs = now + (offerSec * 1000)
			local areaId = area.id
			local ownerKey = entry.ownerKey
			local offerId = entry.offerId
			entry.offerEvent = addEvent(function()
				local a = HI.areasById[areaId]
				if not a then return end
				for idx, qe in ipairs(a.queue) do
					if qe.ownerKey == ownerKey and qe.offerId == offerId then
						qe.offerEvent = nil
						HI.ownerQueue[ownerKey] = nil
						table.remove(a.queue, idx)
						local p = Player(qe.guid)
						if p then
							p:sendTextMessage(MESSAGE_EVENT_ORANGE, "[Hunting Instance] Your slot offer expired.")
							HI.sendNotice(p, 0, HI.REASON_OFFER_EXPIRED, true, "Your Hunting Instance queue offer expired.")
							HI.pushPlayerSnapshot(p, 0, HI.TRANSITION_NONE)
						end
						HI.processAreaQueue(a)
						HI.broadcastAreaWatchers(a)
						break
					end
				end
			end, offerSec * 1000)

			local p = Player(entry.guid)
			if p then
				p:sendTextMessage(MESSAGE_EVENT_ADVANCE,
					string.format("[Hunting Instance] A private slot in %s is ready! Confirm entry within %d seconds.", area.name, offerSec))
				HI.pushPlayerSnapshot(p, 0, HI.TRANSITION_NONE)
			end
		end
	end
end

local function activateSlotForPlayer(area, slot, player, isResume)
	local ownerKey = HI.getOwnerKey(player)
	local dailyRem, dailyLimit = HI.getDailyRemainingSeconds(player)
	if dailyRem <= 0 then
		return false, HI.REASON_NO_DAILY_TIME, "You have no Daily Hunting Instance time remaining today."
	end

	if isResume then
		if slot.reservationEvent then
			stopEvent(slot.reservationEvent)
			slot.reservationEvent = nil
		end
		slot.state = "active"
		slot.ownerName = player:getName()
		slot.ownerGuid = player:getGuid()
		slot.dailyLimitSec = dailyLimit
		slot.dailyUsedSec = math.max(0, dailyLimit - dailyRem)
		slot.dayStamp = HI.getDayStamp()
		slot.accruedMs = 0
		slot.lastTickMs = nowMs()
		slot.lastPersistMs = slot.lastTickMs
		slot.reservedUntilMs = nil
		player:setStorageValue(HI.STORAGE_ACTIVE_MARKER, slot.instanceId)
		player:setInstanceId(slot.instanceId)
		return true, HI.REASON_NONE, ""
	end

	local instanceId = allocateInstanceId()
	if not instanceId then
		return false, HI.REASON_SLOTS_FULL, "No Hunting Instance channel IDs are currently available."
	end

	Game.registerInstanceArea(instanceId, area.boundsFrom, area.boundsTo)
	slot.state = "active"
	slot.instanceId = instanceId
	slot.ownerKey = ownerKey
	slot.ownerGuid = player:getGuid()
	slot.ownerName = player:getName()
	slot.dailyLimitSec = dailyLimit
	slot.dailyUsedSec = math.max(0, dailyLimit - dailyRem)
	slot.dayStamp = HI.getDayStamp()
	slot.accruedMs = 0
	slot.lastTickMs = nowMs()
	slot.lastPersistMs = slot.lastTickMs
	slot.reservedUntilMs = nil
	slot.liveMonsters = {}
	slot.respawnEvents = {}

	HI.activeSlotsByInstance[instanceId] = slot
	HI.ownerSlot[ownerKey] = slot

	-- Spawn initial private monsters strictly inside this instanceId
	for idx = 1, #area.resolvedSpawns do
		HI.spawnSlotEntry(slot, idx, true)
	end

	player:setStorageValue(HI.STORAGE_ACTIVE_MARKER, instanceId)
	player:setInstanceId(instanceId)
	return true, HI.REASON_NONE, ""
end

function HI.leaveToReservation(player, slot, reserveSeconds, reasonMessage, serial)
	if not slot or slot.state ~= "active" then
		return false
	end
	HI.flushSlotDailyConsumption(slot, player, true)
	local dailyRem = math.max(0, slot.dailyLimitSec - (slot.dailyUsedSec or 0))

	if player and player:getInstanceId() == slot.instanceId then
		player:setStorageValue(HI.STORAGE_ACTIVE_MARKER, 0)
		player:setInstanceId(0)
	end

	if dailyRem <= 0 or reserveSeconds <= 0 then
		if player then
			if reasonMessage and reasonMessage ~= "" then
				player:sendTextMessage(MESSAGE_EVENT_ORANGE, reasonMessage)
			end
			HI.pushPlayerSnapshot(player, serial or 0, HI.TRANSITION_LEAVE, HI.STATE_EXPIRED)
		end
		HI.destroySlot(slot, false)
		return true
	end

	if slot.reservationEvent then
		stopEvent(slot.reservationEvent)
	end
	slot.state = "reserved"
	slot.lastTickMs = nil
	slot.accruedMs = 0
	slot.reservedUntilMs = nowMs() + (reserveSeconds * 1000)
	local instId = slot.instanceId
	slot.reservationEvent = addEvent(function()
		local current = HI.activeSlotsByInstance[instId]
		if current and current.state == "reserved" then
			current.reservationEvent = nil
			local owner = current.ownerGuid and Player(current.ownerGuid) or nil
			if owner then
				owner:sendTextMessage(MESSAGE_EVENT_ORANGE,
					string.format("[Hunting Instance] Your reservation in %s has expired.", current.area.name))
			end
			HI.destroySlot(current, true)
		end
	end, reserveSeconds * 1000)

	if player then
		if reasonMessage and reasonMessage ~= "" then
			player:sendTextMessage(MESSAGE_EVENT_ORANGE, reasonMessage)
		end
		HI.pushPlayerSnapshot(player, serial or 0, HI.TRANSITION_LEAVE)
	end
	HI.broadcastAreaWatchers(slot.area, player and player:getGuid() or nil)
	return true
end

local function sendFrame(player, payload)
	local session = HI.sessions[player:getId()]
	if not session or not session.negotiated or #payload > HI.MAX_FRAME_PAYLOAD then
		return false
	end
	local client = player:getClient()
	if not client or client.os ~= CLIENTOS_CUSTOM_DLL or client.version ~= 860 then
		return false
	end
	local msg <close> = NetworkMessage()
	local frame = string.pack("<BI2", HI.OPCODE, #payload) .. payload
	if msg.addBytes then
		if not msg:addBytes(frame) then
			return false
		end
	else
		for i = 1, #frame do
			msg:addByte(frame:byte(i))
		end
	end
	msg:sendToPlayer(player)
	return true
end

function HI.sendNotice(player, serial, reasonCode, isError, message)
	local payload = string.pack("<I4BBI4BBs2",
		HI.MARKER, HI.VERSION, HI.MSG_NOTICE,
		serial or 0, reasonCode or HI.REASON_NONE, isError and 1 or 0,
		safeText(message, 192))
	return sendFrame(player, payload)
end

function HI.buildAndSendSnapshot(player, serial, transition, overrideState)
	HI.initialize(false)
	local cfg = HI.getConfig()
	local ownerKey = HI.getOwnerKey(player)
	local ownSlot = HI.ownerSlot[ownerKey]
	local ownQueueRef = HI.ownerQueue[ownerKey]
	local pos = player:getPosition()
	local posArea = HI.getAreaAtPosition(pos)
	local currentInstance = player:getInstanceId()

	-- Never interfere with non-hunting instances (Boss Room, Dungeon, Forge, Imbuement)
	if currentInstance ~= 0 and not HI.isHuntingInstance(currentInstance) then
		local payload = string.pack("<I4BBI4BBBBI2I4I4I2I2I2I4BBBBI2I2s2s2BB",
			HI.MARKER, HI.VERSION, HI.MSG_SNAPSHOT,
			serial or 0, HI.STATE_UNAVAILABLE, HI.TRANSITION_NONE, 0, HI.REASON_OTHER_INSTANCE,
			0, 0, tonumber(cfg and cfg.dailyTime) or 10800, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
			"", "", 0, 0)
		return sendFrame(player, payload)
	end

	local area = nil
	if ownSlot and ownSlot.area then
		area = ownSlot.area
	elseif ownQueueRef and HI.areasById[ownQueueRef.areaId] then
		area = HI.areasById[ownQueueRef.areaId]
	else
		area = posArea
	end

	local dailyRem, dailyLimit = HI.getDailyRemainingSeconds(player)
	if not cfg or not cfg.enabled or not area or not area.enabled then
		local payload = string.pack("<I4BBI4BBBBI2I4I4I2I2I2I4BBBBI2I2s2s2BB",
			HI.MARKER, HI.VERSION, HI.MSG_SNAPSHOT,
			serial or 0, overrideState or HI.STATE_UNAVAILABLE, transition or HI.TRANSITION_NONE, 0,
			(not cfg or not cfg.enabled) and HI.REASON_DISABLED or HI.REASON_OUTSIDE_REGION,
			0, dailyRem, dailyLimit, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
			"", "", 0, 0)
		return sendFrame(player, payload)
	end

	local tileOk, tileReason = HI.isTileAllowed(area, pos)
	local inAuthorizedTile = (posArea == area) and tileOk
	local combatOk, combatReason, combatMsg = HI.checkCombatRestrictions(player, ownSlot == nil or ownSlot.state ~= "active")

	local state = overrideState or HI.STATE_UNAVAILABLE
	local resRemSec = 0
	local offerRemSec = 0
	local offerId = 0
	local ownQueuePos = 0
	local now = nowMs()

	if ownSlot and ownSlot.area == area then
		if ownSlot.state == "active" and currentInstance == ownSlot.instanceId then
			state = HI.STATE_ACTIVE
		elseif ownSlot.state == "reserved" then
			state = HI.STATE_RESERVED
			resRemSec = math.max(0, math.ceil(((ownSlot.reservedUntilMs or now) - now) / 1000))
		end
	elseif ownQueueRef and ownQueueRef.areaId == area.id then
		for idx, qe in ipairs(area.queue) do
			if qe.ownerKey == ownerKey then
				ownQueuePos = idx
				if qe.state == "offered" then
					state = HI.STATE_QUEUE_OFFER
					offerId = qe.offerId or 0
					offerRemSec = math.max(0, math.ceil(((qe.offerExpiresMs or now) - now) / 1000))
				else
					state = HI.STATE_QUEUED
				end
				break
			end
		end
	elseif inAuthorizedTile then
		state = overrideState or HI.STATE_AVAILABLE
	else
		state = overrideState or HI.STATE_UNAVAILABLE
	end

	local usedSlots = countUsedSlots(area)
	local freeSlot = findFreeSlotForImmediateEntry(area, ownerKey)
	local cdUntil = HI.recreateCooldown[ownerKey] or 0
	local cdRemSec = cdUntil > now and math.ceil((cdUntil - now) / 1000) or 0

	local reasonCode = HI.REASON_NONE
	local statusText = ""

	if not inAuthorizedTile and state ~= HI.STATE_ACTIVE then
		reasonCode = tileReason ~= HI.REASON_NONE and tileReason or HI.REASON_OUTSIDE_REGION
		if reasonCode == HI.REASON_PROTECTION_ZONE then
			statusText = "Stand outside the protection zone to enter."
		elseif state == HI.STATE_RESERVED or state == HI.STATE_QUEUED or state == HI.STATE_QUEUE_OFFER then
			statusText = "Return to " .. area.name .. " to enter."
		end
	elseif player:getLevel() < area.minLevel then
		reasonCode = HI.REASON_REQUIREMENTS
		statusText = string.format("Minimum level %d required.", area.minLevel)
	elseif state ~= HI.STATE_ACTIVE and dailyRem <= 0 then
		reasonCode = HI.REASON_NO_DAILY_TIME
		statusText = "Daily Hunting Instance time exhausted."
	elseif not combatOk then
		reasonCode = combatReason
		statusText = combatMsg
	elseif state == HI.STATE_AVAILABLE and cdRemSec > 0 then
		reasonCode = HI.REASON_COOLDOWN
		statusText = string.format("Wait %ds before opening a new dimension.", cdRemSec)
	elseif state == HI.STATE_AVAILABLE and not freeSlot then
		reasonCode = HI.REASON_SLOTS_FULL
		statusText = "All private instances are occupied. You can join the queue."
	end

	local canEnter = false
	if inAuthorizedTile and dailyRem > 0 and combatOk and player:getLevel() >= area.minLevel then
		if state == HI.STATE_RESERVED or state == HI.STATE_QUEUE_OFFER then
			canEnter = true
		elseif state == HI.STATE_AVAILABLE and freeSlot ~= nil and cdRemSec == 0 then
			canEnter = true
		end
	end

	local canJoinQueue = inAuthorizedTile and state == HI.STATE_AVAILABLE and freeSlot == nil
		and dailyRem > 0 and player:getLevel() >= area.minLevel and #area.queue < (tonumber(cfg.maxQueuePerArea) or 32)

	local flags = 0
	if inAuthorizedTile then flags = flags | HI.FLAG_IN_AUTHORIZED_TILE end
	if state == HI.STATE_ACTIVE then flags = flags | HI.FLAG_SHADER_ACTIVE end
	if canEnter then flags = flags | HI.FLAG_CAN_ENTER end
	if canJoinQueue then flags = flags | HI.FLAG_CAN_JOIN_QUEUE end
	if not combatOk then flags = flags | HI.FLAG_COMBAT_BLOCKED end
	if area.allowParty then flags = flags | HI.FLAG_PARTY_MODE end

	local showNames = cfg.showOccupantNames ~= false
	local slotChunks = {}
	-- Map active offers to free slots visually so occupants + offers match usedSlots cleanly
	local offeredEntries = {}
	for _, qe in ipairs(area.queue) do
		if qe.state == "offered" then
			offeredEntries[#offeredEntries + 1] = qe
		end
	end
	local offerCursor = 1

	for i = 1, area.maxSlots do
		local s = area.slots[i]
		local sState = HI.SLOT_FREE
		local sFlags = 0
		local sRem = 0
		local sName = "Available"

		if s.state == "active" then
			sState = HI.SLOT_ACTIVE
			local isSelf = (s.ownerKey == ownerKey)
			if isSelf then sFlags = sFlags | 0x01 end
			local ownerPlayer = s.ownerGuid and Player(s.ownerGuid) or nil
			if ownerPlayer then
				HI.flushSlotDailyConsumption(s, ownerPlayer, false)
			end
			sRem = math.max(0, (s.dailyLimitSec or dailyLimit) - (s.dailyUsedSec or 0))
			sName = (isSelf or showNames) and (s.ownerName or "Hunter") or "Private Hunter"
		elseif s.state == "reserved" then
			sState = HI.SLOT_RESERVED
			local isSelf = (s.ownerKey == ownerKey)
			if isSelf then sFlags = sFlags | 0x01 end
			sRem = math.max(0, math.ceil(((s.reservedUntilMs or now) - now) / 1000))
			sName = (isSelf or showNames) and (s.ownerName or "Hunter") or "Private Hunter"
		elseif offerCursor <= #offeredEntries then
			local oe = offeredEntries[offerCursor]
			offerCursor = offerCursor + 1
			sState = HI.SLOT_OFFERED
			local isSelf = (oe.ownerKey == ownerKey)
			if isSelf then sFlags = sFlags | 0x01 end
			sRem = math.max(0, math.ceil(((oe.offerExpiresMs or now) - now) / 1000))
			sName = (isSelf or showNames) and (oe.name or "Queued Hunter") or "Offered Slot"
		end

		slotChunks[#slotChunks + 1] = string.pack("<BBI4s2", sState, sFlags, sRem, safeText(sName, 32))
	end

	local queueLimit = math.min(#area.queue, 24)
	local queueChunks = {}
	for i = 1, queueLimit do
		local qe = area.queue[i]
		local isSelf = (qe.ownerKey == ownerKey) and 1 or 0
		local qState = (qe.state == "offered") and 1 or 0
		local qRem = qState == 1 and math.max(0, math.ceil(((qe.offerExpiresMs or now) - now) / 1000)) or 0
		local qName = (isSelf == 1 or showNames) and (qe.name or "Player") or ("Queue #" .. i)
		queueChunks[#queueChunks + 1] = string.pack("<BBI2s2", isSelf, qState, qRem, safeText(qName, 32))
	end

	local header = string.pack("<I4BBI4BBBBI2I4I4I2I2I2I4BBBBI2I2s2s2BB",
		HI.MARKER, HI.VERSION, HI.MSG_SNAPSHOT,
		serial or 0,
		state,
		transition or HI.TRANSITION_NONE,
		flags,
		reasonCode,
		area.id,
		dailyRem,
		dailyLimit,
		resRemSec,
		area.reservationSec,
		offerRemSec,
		offerId,
		area.expReduction,
		area.lootReduction,
		usedSlots,
		area.maxSlots,
		#area.queue,
		ownQueuePos,
		safeText(area.name, 64),
		safeText(statusText, 160),
		#slotChunks,
		#queueChunks)

	local session = HI.sessions[player:getId()]
	if session then
		session.currentAreaId = state ~= HI.STATE_UNAVAILABLE and area.id or nil
	end
	return sendFrame(player, header .. table.concat(slotChunks) .. table.concat(queueChunks))
end

function HI.pushPlayerSnapshot(player, serial, transition, overrideState)
	if not player then
		return false
	end
	return HI.buildAndSendSnapshot(player, serial, transition, overrideState)
end

function HI.broadcastAreaWatchers(area, skipGuid)
	if not area then
		return
	end
	for playerId, session in pairs(HI.sessions) do
		if session.negotiated then
			local p = Player(playerId)
			if not p then
				HI.sessions[playerId] = nil
			elseif p:getGuid() ~= skipGuid then
				local ownerKey = HI.getOwnerKey(p)
				local ownSlot = HI.ownerSlot[ownerKey]
				local ownQ = HI.ownerQueue[ownerKey]
				if session.currentAreaId == area.id
					or (ownSlot and ownSlot.area == area)
					or (ownQ and ownQ.areaId == area.id)
					or HI.getAreaAtPosition(p:getPosition()) == area then
					HI.pushPlayerSnapshot(p, 0, HI.TRANSITION_NONE)
				end
			end
		end
	end
end

function HI.handleClientPacket(player, msg)
	HI.initialize(false)
	local client = player:getClient()
	if not client or client.os ~= CLIENTOS_CUSTOM_DLL or client.version ~= 860 then
		return
	end
	if NetworkGuard.remaining(msg) ~= 14 then
		return
	end
	local marker = msg:getU32()
	local version = msg:getByte()
	local action = msg:getByte()
	local serial = msg:getU32()
	local param = msg:getU32()
	if marker ~= HI.MARKER or version ~= HI.VERSION or action > HI.ACTION_ACCEPT_OFFER then
		return
	end

	local pId = player:getId()
	local session = HI.sessions[pId]
	if not session or session.guid ~= player:getGuid() then
		session = { guid = player:getGuid(), negotiated = true, currentAreaId = nil }
		HI.sessions[pId] = session
	else
		session.negotiated = true
	end

	if action == HI.ACTION_HELLO or action == HI.ACTION_DETAILS then
		if not NetworkGuard.cooldown(player, "hi-sync", action == HI.ACTION_HELLO and 150 or 200) then
			return
		end
		HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
		return
	end

	if not NetworkGuard.cooldown(player, "hi-action", 350) then
		return
	end

	local cfg = HI.getConfig()
	if not cfg or not cfg.enabled then
		HI.sendNotice(player, serial, HI.REASON_DISABLED, true, "Hunting Instances are currently disabled.")
		HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
		return
	end

	local ownerKey = HI.getOwnerKey(player)
	local ownSlot = HI.ownerSlot[ownerKey]
	local ownQueueRef = HI.ownerQueue[ownerKey]
	local pos = player:getPosition()
	local posArea = HI.getAreaAtPosition(pos)

	if action == HI.ACTION_ENTER then
		if player:getInstanceId() ~= 0 then
			if HI.isHuntingInstance(player:getInstanceId()) then
				HI.sendNotice(player, serial, HI.REASON_ALREADY_ACTIVE, true, "You are already inside a Hunting Instance.")
			else
				HI.sendNotice(player, serial, HI.REASON_OTHER_INSTANCE, true, "You are already inside another instance.")
			end
			HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
			return
		end
		if not posArea or not posArea.enabled then
			HI.sendNotice(player, serial, HI.REASON_OUTSIDE_REGION, true, "You are not inside an authorized Hunting Instance cave.")
			HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
			return
		end
		local tileOk, tileReason = HI.isTileAllowed(posArea, pos)
		if not tileOk then
			local msgText = tileReason == HI.REASON_PROTECTION_ZONE
				and "Leave the protection zone before entering a Hunting Instance."
				or "You cannot enter a Hunting Instance from this tile."
			HI.sendNotice(player, serial, tileReason, true, msgText)
			HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
			return
		end
		if player:getLevel() < posArea.minLevel then
			HI.sendNotice(player, serial, HI.REASON_REQUIREMENTS, true, string.format("You need at least level %d.", posArea.minLevel))
			HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
			return
		end
		if not posArea.allowParty and player:getParty() ~= nil then
			-- Allow solo entry if party mode disabled? Prompt says: "Uma vaga por jogador (party desativada)" -> solo instance per player regardless, just don't bring party!
		end
		local combatOk, combatReason, combatMsg = HI.checkCombatRestrictions(player, true)
		if not combatOk then
			HI.sendNotice(player, serial, combatReason, true, combatMsg)
			HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
			return
		end

		-- Case 1: Resuming player's own temporary reservation in this exact cave
		if ownSlot then
			if ownSlot.area ~= posArea then
				HI.sendNotice(player, serial, HI.REASON_ALREADY_ACTIVE, true,
					string.format("You already hold a reservation in %s.", ownSlot.area.name))
				HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
				return
			end
			if ownSlot.state == "reserved" then
				local ok, rCode, rMsg = activateSlotForPlayer(posArea, ownSlot, player, true)
				if not ok then
					HI.sendNotice(player, serial, rCode, true, rMsg)
					HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
					return
				end
				HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_ENTER)
				HI.broadcastAreaWatchers(posArea, player:getGuid())
				return
			end
		end

		-- Case 2: Player holds an active queue offer in this cave -> treat Enter as accepting offer!
		if ownQueueRef and ownQueueRef.areaId == posArea.id then
			for _, qe in ipairs(posArea.queue) do
				if qe.ownerKey == ownerKey and qe.state == "offered" then
					param = qe.offerId
					action = HI.ACTION_ACCEPT_OFFER
					break
				end
			end
		end

		if action == HI.ACTION_ENTER then
			local cdUntil = HI.recreateCooldown[ownerKey] or 0
			local now = nowMs()
			if cdUntil > now then
				local waitSec = math.ceil((cdUntil - now) / 1000)
				HI.sendNotice(player, serial, HI.REASON_COOLDOWN, true,
					string.format("Please wait %d second(s) before opening a new Hunting Instance.", waitSec))
				HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
				return
			end

			local freeSlot = findFreeSlotForImmediateEntry(posArea, ownerKey)
			if not freeSlot then
				HI.sendNotice(player, serial, HI.REASON_SLOTS_FULL, true,
					"All private instances in this cave are occupied. Join the queue in the Hunting Instance panel.")
				HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
				return
			end

			HI.removePlayerFromQueue(ownerKey, false)
			local ok, rCode, rMsg = activateSlotForPlayer(posArea, freeSlot, player, false)
			if not ok then
				HI.sendNotice(player, serial, rCode, true, rMsg)
				HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
				return
			end

			HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_ENTER)
			HI.broadcastAreaWatchers(posArea, player:getGuid())
			return
		end
	end

	if action == HI.ACTION_ACCEPT_OFFER then
		if not ownQueueRef then
			HI.sendNotice(player, serial, HI.REASON_OFFER_EXPIRED, true, "You do not have an active queue offer.")
			HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
			return
		end
		local qArea = HI.areasById[ownQueueRef.areaId]
		if not qArea or posArea ~= qArea then
			HI.sendNotice(player, serial, HI.REASON_OUTSIDE_REGION, true, "Stand inside the hunting cave to accept your slot offer.")
			HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
			return
		end
		local tileOk, tileReason = HI.isTileAllowed(qArea, pos)
		if not tileOk then
			HI.sendNotice(player, serial, tileReason, true, "Stand on a valid hunting tile outside protection zones to accept.")
			HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
			return
		end
		local combatOk, combatReason, combatMsg = HI.checkCombatRestrictions(player, true)
		if not combatOk then
			HI.sendNotice(player, serial, combatReason, true, combatMsg)
			HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
			return
		end

		local matchedEntry = nil
		for _, qe in ipairs(qArea.queue) do
			if qe.ownerKey == ownerKey and qe.state == "offered" and (param == 0 or qe.offerId == param) then
				matchedEntry = qe
				break
			end
		end
		if not matchedEntry or (matchedEntry.offerExpiresMs or 0) <= nowMs() then
			HI.removePlayerFromQueue(ownerKey, true)
			HI.sendNotice(player, serial, HI.REASON_OFFER_EXPIRED, true, "Your slot offer has expired.")
			HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
			return
		end

		local freeSlot = findFreeSlotForImmediateEntry(qArea, ownerKey)
		if not freeSlot then
			HI.sendNotice(player, serial, HI.REASON_SLOTS_FULL, true, "No free slot is currently available.")
			HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
			return
		end

		HI.removePlayerFromQueue(ownerKey, false)
		local ok, rCode, rMsg = activateSlotForPlayer(qArea, freeSlot, player, false)
		if not ok then
			HI.processAreaQueue(qArea)
			HI.sendNotice(player, serial, rCode, true, rMsg)
			HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
			return
		end

		HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_ENTER)
		HI.broadcastAreaWatchers(qArea, player:getGuid())
		return
	end

	if action == HI.ACTION_LEAVE then
		if not ownSlot or ownSlot.state ~= "active" or player:getInstanceId() ~= ownSlot.instanceId then
			HI.sendNotice(player, serial, HI.REASON_NOT_IN_INSTANCE, true, "You are not currently inside a Hunting Instance.")
			HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
			return
		end
		local combatOk, combatReason, combatMsg = HI.checkCombatRestrictions(player, false)
		if not combatOk then
			HI.sendNotice(player, serial, combatReason, true, combatMsg)
			HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
			return
		end
		HI.leaveToReservation(player, ownSlot, ownSlot.area.reservationSec, nil, serial)
		return
	end

	if action == HI.ACTION_JOIN_QUEUE then
		if ownSlot then
			HI.sendNotice(player, serial, HI.REASON_ALREADY_ACTIVE, true, "You already own an active or reserved Hunting Instance.")
			HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
			return
		end
		if ownQueueRef then
			HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
			return
		end
		if not posArea or not posArea.enabled or not HI.isTileAllowed(posArea, pos) then
			HI.sendNotice(player, serial, HI.REASON_OUTSIDE_REGION, true, "Stand inside the hunting cave to join its queue.")
			HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
			return
		end
		local dailyRem = HI.getDailyRemainingSeconds(player)
		if dailyRem <= 0 then
			HI.sendNotice(player, serial, HI.REASON_NO_DAILY_TIME, true, "You have no Daily Hunting Instance time remaining today.")
			HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
			return
		end
		if findFreeSlotForImmediateEntry(posArea, ownerKey) ~= nil then
			HI.sendNotice(player, serial, HI.REASON_NONE, false, "A slot is free right now — click the portal to enter directly.")
			HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
			return
		end
		if #posArea.queue >= (tonumber(cfg.maxQueuePerArea) or 32) then
			HI.sendNotice(player, serial, HI.REASON_SLOTS_FULL, true, "The waiting queue for this cave is currently full.")
			HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
			return
		end

		posArea.queue[#posArea.queue + 1] = {
			ownerKey = ownerKey,
			guid = player:getGuid(),
			name = player:getName(),
			state = "waiting",
			joinedMs = nowMs(),
		}
		HI.ownerQueue[ownerKey] = { areaId = posArea.id }
		HI.processAreaQueue(posArea)
		HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
		HI.broadcastAreaWatchers(posArea, player:getGuid())
		return
	end

	if action == HI.ACTION_LEAVE_QUEUE then
		HI.removePlayerFromQueue(ownerKey, true)
		HI.pushPlayerSnapshot(player, serial, HI.TRANSITION_NONE)
		return
	end
end

function HI.onPlayerPositionChange(player, oldPos, newPos)
	if not player then
		return
	end
	HI.initialize(false)
	local instId = player:getInstanceId()
	local ownerKey = HI.getOwnerKey(player)
	local ownSlot = HI.ownerSlot[ownerKey]

	-- Mandatory boundary exit if inside a private Hunting Instance and stepped outside allowed tiles
	if instId ~= 0 and HI.isHuntingInstance(instId) then
		local slot = HI.activeSlotsByInstance[instId]
		if not slot or slot.ownerKey ~= ownerKey then
			player:setInstanceId(0)
			HI.pushPlayerSnapshot(player, 0, HI.TRANSITION_LEAVE)
			return
		end
		local allowed = HI.isTileAllowed(slot.area, newPos)
		if not allowed then
			HI.leaveToReservation(player, slot, slot.area.reservationSec,
				string.format("[Hunting Instance] You left %s. Your slot is reserved for %d seconds.",
					slot.area.name, slot.area.reservationSec), 0)
			return
		end
	end

	local oldArea = HI.getAreaAtPosition(oldPos)
	local newArea = HI.getAreaAtPosition(newPos)
	local oldAllowed = oldArea and HI.isTileAllowed(oldArea, oldPos) or false
	local newAllowed = newArea and HI.isTileAllowed(newArea, newPos) or false

	if oldArea ~= newArea or oldAllowed ~= newAllowed then
		HI.pushPlayerSnapshot(player, 0, HI.TRANSITION_NONE)
	end
end

function HI.onPlayerLogin(player)
	HI.initialize(false)
	-- Safety recovery after crash/restart: players always reconnect in instance 0
	if player:getInstanceId() ~= 0 and not HI.isHuntingInstance(player:getInstanceId()) then
		-- Leave non-hunting instances untouched
		return
	end
	if player:getStorageValue(HI.STORAGE_ACTIVE_MARKER) > 0 and player:getInstanceId() == 0 then
		player:setStorageValue(HI.STORAGE_ACTIVE_MARKER, 0)
	end
	local ownerKey = HI.getOwnerKey(player)
	local slot = HI.ownerSlot[ownerKey]
	if slot then
		slot.ownerGuid = player:getGuid()
		slot.ownerName = player:getName()
	end
end

function HI.onPlayerLogout(player)
	local pId = player:getId()
	HI.sessions[pId] = nil
	local ownerKey = HI.getOwnerKey(player)
	HI.removePlayerFromQueue(ownerKey, true)

	local slot = HI.ownerSlot[ownerKey]
	if slot and slot.state == "active" then
		local cfg = HI.getConfig()
		local logoutRes = math.max(0, math.min(slot.area.reservationSec, math.floor(tonumber(cfg and cfg.logoutReservationTime) or 60)))
		HI.flushSlotDailyConsumption(slot, player, true)
		player:setStorageValue(HI.STORAGE_ACTIVE_MARKER, 0)
		player:setInstanceIdRaw(0)
		local dailyRem = math.max(0, slot.dailyLimitSec - (slot.dailyUsedSec or 0))
		if logoutRes <= 0 or dailyRem <= 0 then
			HI.destroySlot(slot, false)
		else
			slot.state = "reserved"
			slot.lastTickMs = nil
			slot.accruedMs = 0
			slot.reservedUntilMs = nowMs() + (logoutRes * 1000)
			local instId = slot.instanceId
			if slot.reservationEvent then stopEvent(slot.reservationEvent) end
			slot.reservationEvent = addEvent(function()
				local current = HI.activeSlotsByInstance[instId]
				if current and current.state == "reserved" then
					current.reservationEvent = nil
					HI.destroySlot(current, false)
				end
			end, logoutRes * 1000)
			HI.broadcastAreaWatchers(slot.area, player:getGuid())
		end
	end
end

function HI.onPlayerPrepareDeath(player)
	local ownerKey = HI.getOwnerKey(player)
	local slot = HI.ownerSlot[ownerKey]
	if slot and slot.state == "active" and player:getInstanceId() == slot.instanceId then
		HI.flushSlotDailyConsumption(slot, player, true)
		player:setStorageValue(HI.STORAGE_ACTIVE_MARKER, 0)
		-- Switch raw to instance 0 right before death processing so corpse/temple spawn occurs cleanly in world 0
		player:setInstanceIdRaw(0)
		HI.pushPlayerSnapshot(player, 0, HI.TRANSITION_LEAVE)
		HI.destroySlot(slot, false)
	end
end

function HI.onPeriodicTick()
	HI.initialize(false)
	for _, slot in pairs(HI.activeSlotsByInstance) do
		if slot.state == "active" then
			local owner = slot.ownerGuid and Player(slot.ownerGuid) or nil
			if not owner or owner:getInstanceId() ~= slot.instanceId then
				-- Safety net if player lost instance abnormally
				local cfg = HI.getConfig()
				local logoutRes = math.max(0, math.floor(tonumber(cfg and cfg.logoutReservationTime) or 60))
				HI.leaveToReservation(owner, slot, logoutRes, nil, 0)
			else
				HI.flushSlotDailyConsumption(slot, owner, false)
				local rem = math.max(0, (slot.dailyLimitSec or 10800) - (slot.dailyUsedSec or 0))
				if rem <= 0 then
					HI.leaveToReservation(owner, slot, 0,
						"[Hunting Instance] Your daily Hunting Instance time has ended. Returning to the public world.", 0)
				end
			end
		end
	end
end

function HI.onServerShutdown()
	for _, slot in pairs(HI.activeSlotsByInstance) do
		if slot.state == "active" then
			local owner = slot.ownerGuid and Player(slot.ownerGuid) or nil
			if owner then
				HI.flushSlotDailyConsumption(slot, owner, true)
				owner:setStorageValue(HI.STORAGE_ACTIVE_MARKER, 0)
				owner:setInstanceIdRaw(0)
			end
		end
	end
end
