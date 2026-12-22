-- Live party locations for Astra's minimap. The old client never receives
-- this extended opcode. Packets are snapshots, so removals and floor changes
-- do not leave permanent map flags behind.
local OPCODE = 233
local INTERVAL = 1000
local HEARTBEAT = 10000
local MAX_CHUNK = 7000 -- comfortably below Player.sendExtendedOpcode's 8192 limit
local cache = {}

local function safeName(name)
	return (name or ""):gsub("[|\r\n]", " ")
end

local function buildSnapshot(viewer)
	local party = viewer:getParty()
	if not party then return "" end
	local leader = party:getLeader()
	local leaderId = leader and leader:getId() or 0
	local members = party:getMembers() or {}
	if leader then members[#members + 1] = leader end
	local rows, seen = {}, {}
	local instance = viewer:getInstanceId()
	for _, member in ipairs(members) do
		local id = member:getId()
		if id ~= viewer:getId() and not seen[id] and not member:isRemoved()
			and member:getInstanceId() == instance and not member:isInGhostMode() then
			local pos = member:getPosition()
			if pos and pos.x > 0 and pos.y > 0 and pos.z >= 0 and pos.z <= 15 then
				local vocation = member:getVocation()
				local base = vocation and vocation:getBase()
				rows[#rows + 1] = { id = id, text = string.format("%d|%d|%d|%d|%d|%d|%s\n",
					id, pos.x, pos.y, pos.z, id == leaderId and 1 or 0,
					base and base:getId() or 0, safeName(member:getName())) }
				seen[id] = true
			end
		end
	end
	table.sort(rows, function(a, b) return a.id < b.id end)
	local result = {}
	for _, row in ipairs(rows) do result[#result + 1] = row.text end
	return table.concat(result)
end

local function sendSnapshot(player, payload, state, now)
	local chunks, current, size = {}, {}, 0
	for row in payload:gmatch("[^\n]+\n") do
		if size > 0 and size + #row > MAX_CHUNK then
			chunks[#chunks + 1] = table.concat(current)
			current, size = {}, 0
		end
		current[#current + 1] = row
		size = size + #row
	end
	chunks[#chunks + 1] = table.concat(current)
	state.sequence = (state.sequence or 0) + 1
	for index, chunk in ipairs(chunks) do
		if not player:sendExtendedOpcode(OPCODE, string.format("v1|%d|%d|%d\n%s",
			state.sequence, index, #chunks, chunk)) then
			return false
		end
	end
	state.payload, state.sentAt = payload, now
	return true
end

local event = GlobalEvent("AstraPartyMap")
function event.onThink()
	local now, online = os.mtime(), {}
	for _, player in ipairs(Game.getPlayers()) do
		if player.isUsingAstraClient and player:isUsingAstraClient() then
			local id = player:getId()
			online[id] = true
			local state = cache[id] or { sequence = 0 }
			cache[id] = state
			local payload = buildSnapshot(player)
			if state.payload ~= payload or (payload ~= "" and now - (state.sentAt or 0) >= HEARTBEAT) then
				sendSnapshot(player, payload, state, now)
			end
		end
	end
	for id in pairs(cache) do
		if not online[id] then cache[id] = nil end
	end
	return true
end
event:interval(INTERVAL)
event:register()
