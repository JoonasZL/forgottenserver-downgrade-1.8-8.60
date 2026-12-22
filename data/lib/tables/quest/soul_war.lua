-- Soul War Quest Lib

SOUL_WAR_LIB = {}

SOUL_WAR_LIB.ENUMS = {
	Lairs = {
		NONE = 0,
		CLAUSTROPHOBIC_INFERNO = 1,
		MIRRORED_NIGHTMARE = 2,
		FURIOUS_CRATER = 3,
		EBB_AND_FLOW = 4,
		ROTTEN_WASTELAND = 5,
	},
	Taints = {
		TaintI = 1,
		TaintII = 2,
		TaintIII = 3,
		TaintIV = 4,
		TaintV = 5,
	},
}

SOUL_WAR_LIB.STORAGE = {
	[SOUL_WAR_LIB.ENUMS.Taints.TaintI] = Storage.U12_40.SoulWar.GoshnarTaints.TaintI,
	[SOUL_WAR_LIB.ENUMS.Taints.TaintII] = Storage.U12_40.SoulWar.GoshnarTaints.TaintII,
	[SOUL_WAR_LIB.ENUMS.Taints.TaintIII] = Storage.U12_40.SoulWar.GoshnarTaints.TaintIII,
	[SOUL_WAR_LIB.ENUMS.Taints.TaintIV] = Storage.U12_40.SoulWar.GoshnarTaints.TaintIV,
	[SOUL_WAR_LIB.ENUMS.Taints.TaintV] = Storage.U12_40.SoulWar.GoshnarTaints.TaintV,
}

SOUL_WAR_LIB.getPlayerTaints = function(pid)
	local player = Player(pid)
	if not player then
		return 0
	end
	
	local taints = 0
	
	for _, taint in pairs(SOUL_WAR_LIB.ENUMS.Taints) do
		local storage = SOUL_WAR_LIB.STORAGE[taint]
		if player:getStorageValue(storage) > 0 then
			taints = taints + 1
		end
	end
	
	return taints
end

SOUL_WAR_LIB.dropBagChancePerTaint = 0.0001 -- 0.001% chance
-- SOUL_WAR_LIB.dropBagChancePerTaint = 10.0

SOUL_WAR_LIB.playerCanDropBag = function(pid)
	local player = Player(pid)
	if not player then
		return false
	end
	
	local taintsCount = SOUL_WAR_LIB.getPlayerTaints(player)
	if taintsCount <= 0 then
		return false
	end

	local chance = (taintsCount * SOUL_WAR_LIB.dropBagChancePerTaint) * 100
	if math.random(0, 100 * 100) <= chance then
		return true
	end
	
	return false
end

local LairsString = {
	[SOUL_WAR_LIB.ENUMS.Lairs.NONE] = "None",
	[SOUL_WAR_LIB.ENUMS.Lairs.CLAUSTROPHOBIC_INFERNO] = "Claustrophobic Inferno",
	[SOUL_WAR_LIB.ENUMS.Lairs.MIRRORED_NIGHTMARE] = "Mirrored Nightmare",
	[SOUL_WAR_LIB.ENUMS.Lairs.FURIOUS_CRATER] = "Furious Crater",
	[SOUL_WAR_LIB.ENUMS.Lairs.EBB_AND_FLOW] = "Ebb and Flow",
	[SOUL_WAR_LIB.ENUMS.Lairs.ROTTEN_WASTELAND] = "Rotten Wasteland",
}

SOUL_WAR_LIB.doCreateBagYouDesirLog = function(playerName, lair)
	local lairName = LairsString[lair]
	
	local text = string.format("Bag You Desir dropped by %s on %s", playerName, lairName)
	
	local logPattern = "[%s] %s"
	local file = io.open("data/bag_you_desire_dropped.log", "a")
	if not file then
		Spdlog.warn("Failed to create drop log")
		return
	end
	io.output(file)
	io.write(string.format(logPattern, os.date("%d/%m/%Y %H:%M"), text .. "\n"))
	io.close(file)
end

SOUL_WAR_LIB.increasePlayerTaint = function(pid)
	local player = Player(pid)
	if not player then
		return false
	end
	
	for taint_id=1, #SOUL_WAR_LIB.STORAGE do
		local storage = SOUL_WAR_LIB.STORAGE[taint_id]
		if player:getStorageValue(storage) <= 0 then
			player:setStorageValue(storage, 1)
			return true
		end
	end
	
	return false
end

SOUL_WAR_LIB.resetPlayerTaints = function(pid)
	local player = Player(pid)
	if not player then
		return false
	end
	
	for taint_id, storage in pairs(SOUL_WAR_LIB.STORAGE) do
		player:setStorageValue(storage, 0)
	end

	for _, s in pairs(SOUL_WAR_LIB.BOSSES_TAINTS_STORAGE) do
		player:setStorageValue(s, 0)
	end
	return true
end

SOUL_WAR_LIB.decreasePlayerTaint = function(pid, amount)
	local player = Player(pid)
	if not player then
		return false
	end
	
	local count = 0
	for i=#SOUL_WAR_LIB.STORAGE, 1, -1 do
		local storage = SOUL_WAR_LIB.STORAGE[i]
		if storage then
			if count < amount then
				player:setStorageValue(storage, 0)
				count = count + 1
			end
		end
	end
end

SOUL_WAR_LIB.resetPlayerStorages = function(pid)
	local player = Player(pid)
	if not player then
		return false
	end
	for key, value in pairs(Storage.U12_40.SoulWar) do
		if type(value) == "number" then
			player:setStorageValue(value, -1)
		elseif type(value) == "table" then
			for k, str in pairs(value) do
				player:setStorageValue(str, -1)
			end
		end
	end
end

SOUL_WAR_LIB.AREAS = {
	[SOUL_WAR_LIB.ENUMS.Lairs.CLAUSTROPHOBIC_INFERNO] = {
		{Position(33985, 30981, 11), Position(34043, 31099, 11)},
		{Position(33972, 31006, 10), Position(34048, 31109, 10)},
		{Position(33970, 31005, 9), Position(34047, 31100, 9)},
	},
	[SOUL_WAR_LIB.ENUMS.Lairs.MIRRORED_NIGHTMARE] = {
		{Position(33883, 31157, 9), Position(33993, 31236, 12)},
	},
	[SOUL_WAR_LIB.ENUMS.Lairs.FURIOUS_CRATER] = {
		{Position(33818, 31827, 3), Position(33900, 31914, 3)},
		{Position(33823, 31833, 4), Position(33889, 31907, 4)},
		{Position(33829, 31841, 5), Position(33880, 31897, 5)},
	},
	[SOUL_WAR_LIB.ENUMS.Lairs.EBB_AND_FLOW] = {
		{Position(33878, 30995, 9), Position(33957, 31143, 9)},
		{Position(33887, 31006, 8), Position(33955, 31143, 8)},
	},
	[SOUL_WAR_LIB.ENUMS.Lairs.ROTTEN_WASTELAND] = {
		{Position(33920, 30989, 13), Position(33977, 31102, 13)},
		{Position(33900, 30982, 12), Position(33984, 31106, 12)},
		{Position(33901, 30982, 11), Position(33974, 31101, 11)},
	},
}

SOUL_WAR_LIB.EXEPTIONS_AREAS = {
	{Position(33965, 31039, 11), Position(33975, 31053, 11)},
	{Position(33906, 31034, 12), Position(33917, 31042, 12)},
	
	
	{Position(33853, 31829, 3), Position(33868, 31835, 3)},
	{Position(34003, 31007, 9), Position(34018, 31017, 9)},
	
}

SOUL_WAR_LIB.isExpetionArea = function(position)
	for _, area in pairs(SOUL_WAR_LIB.EXEPTIONS_AREAS) do
		if isInRange(position, area[1], area[2]) then
			return true
		end
	end
	return false
end

SOUL_WAR_LIB.getGoshnarLair = function(position)
	if SOUL_WAR_LIB.isExpetionArea(position) then
		return SOUL_WAR_LIB.ENUMS.Lairs.NONE
	end
	for lair, areas in pairs(SOUL_WAR_LIB.AREAS) do
		for _, area in pairs(areas) do
			local fromPos, toPos = area[1], area[2]
			if isInRange(position, fromPos, toPos) then
				return lair
			end
		end
	end
	return SOUL_WAR_LIB.ENUMS.Lairs.NONE
end

SOUL_WAR_LIB.getLairName = function(lair)
	if not lair or not LairsString[lair] then
		return nil
	end
	return LairsString[lair]
end

SOUL_WAR_LIB.TaintI = {}

SOUL_WAR_LIB.TaintI.monsters = {"many faces", "bony sea devil", "cloak of terror", "branchy crawler", "brachiodemon"}

SOUL_WAR_LIB.TaintI.data = {}

SOUL_WAR_LIB.TaintI.onAppear = function(monster)
	if not table.contains(SOUL_WAR_LIB.TaintI.data, monster:getId()) then
		table.insert(SOUL_WAR_LIB.TaintI.data, monster:getId())
	end
end

SOUL_WAR_LIB.TaintI.onDisappear = function(monster)
	for index, cid in pairs(SOUL_WAR_LIB.TaintI.data) do
		if cid == monster:getId() then
			table.remove(SOUL_WAR_LIB.TaintI.data, index)
			return
		end
	end
end

SOUL_WAR_LIB.TaintI.onThink = function()
	for index, cid in pairs(SOUL_WAR_LIB.TaintI.data) do
		local creature = Creature(cid)
		if creature and creature:isMonster() then
			if not creature:isIdle() then
				SOUL_WAR_LIB.TaintI.doMonsterTaintI(creature)
			end
		end
	end
end

SOUL_WAR_LIB.TaintI.getTaintINearPlayers = function(position)
	local spectators = Game.getSpectators(position, false, true, 10, 10, 10, 10)
	local candidates = {}
	for _, spec in pairs(spectators) do
		if spec:getStorageValue(Storage.U12_40.SoulWar.GoshnarTaints.TaintI) > 0 then
			if spec:getStorageValue(Storage.U12_40.SoulWar.GoshnarTaints.TaintICooldown) < os.time() then
				table.insert(candidates, spec)
			end
		end
	end
	
	table.sort(candidates, function (v1, v2)
		return v1:getPosition():getDistance(position) < v2:getPosition():getDistance(position)
	end)
	
	return candidates
end

local function getBestNearPosition(pos)
	local positions = {}
	for x=-1, 1 do
		for y=-1, 1 do
			local p = Position(pos.x+x, pos.y+y, pos.z)
			if not pos:compare(p) then
				local tile = Tile(p)
				if tile and tile:isWalkable(true, true, true, true, true) then
					return p
				end
			end
		end
	end
	-- return positions[math.random(1, #positions)]
	return nil
end

local function removeMoveLocked(cid)
	local creature = Creature(cid)
	if creature then
		creature:setMoveLocked(false)
	end
end

SOUL_WAR_LIB.TaintI.doMonsterTaintI = function(monster)
	if math.random(1,100) <= 10 then
		local candidates = SOUL_WAR_LIB.TaintI.getTaintINearPlayers(monster:getPosition())
		local farthestPlayer = Player(candidates[#candidates])
		if farthestPlayer and farthestPlayer:getZone() ~= ZONE_PROTECTION and not SOUL_WAR_LIB.isExpetionArea(farthestPlayer:getPosition()) then
			farthestPlayer:getPosition():sendMagicEffect(CONST_ME_MORTAREA)
			farthestPlayer:setStorageValue(Storage.U12_40.SoulWar.GoshnarTaints.TaintICooldown, os.time() + 10)
			local teleportPos = getBestNearPosition(farthestPlayer:getPosition())
			if teleportPos and not SOUL_WAR_LIB.isExpetionArea(teleportPos) then
				monster:setMoveLocked(true)
				monster:setTarget(farthestPlayer)
				monster:teleportTo(teleportPos)
				addEvent(removeMoveLocked, 1000, monster:getId())
			end
			
		end
	end
end

SOUL_WAR_LIB.TaintII = {}
SOUL_WAR_LIB.TaintII.lairsMonstersSpawn = {
	[SOUL_WAR_LIB.ENUMS.Lairs.CLAUSTROPHOBIC_INFERNO] = "Brachiodemon",
	[SOUL_WAR_LIB.ENUMS.Lairs.MIRRORED_NIGHTMARE] = "Many Faces",
	[SOUL_WAR_LIB.ENUMS.Lairs.FURIOUS_CRATER] = "Cloak of Terror",
	[SOUL_WAR_LIB.ENUMS.Lairs.EBB_AND_FLOW] = "Bony Sea Devil",
	[SOUL_WAR_LIB.ENUMS.Lairs.ROTTEN_WASTELAND] = "Branchy Crawler",
}

SOUL_WAR_LIB.TaintII.doLairSpawn = function(pid, lair)
	local player = Player(pid)
	if not player then
		return
	end
	
	local lairMonster = SOUL_WAR_LIB.TaintII.lairsMonstersSpawn[lair]
	if not lairMonster then
		return
	end
	
	if SOUL_WAR_LIB.isExpetionArea(player:getPosition()) then
		return
	end
	
	if player:getStorageValue(Storage.U12_40.SoulWar.GoshnarTaints.TaintIICooldown) > os.time() then
		return
	end
	
	player:setStorageValue(Storage.U12_40.SoulWar.GoshnarTaints.TaintIICooldown, os.time() + 30)
	
	local spawnPos = getBestNearPosition(player:getPosition())
	if spawnPos then
		local newMonster = Game.createMonster(lairMonster, spawnPos)
		if newMonster then
			SOUL_WAR_LIB.TaintI.onAppear(newMonster)
			newMonster:registerEvent("Taint1_onDeath")
		end
		spawnPos:sendMagicEffect(CONST_ME_TELEPORT)
	end
end

local taints_storage = {
	["goshnar's malice"] = Storage.U12_40.SoulWar.GoshnarMaliceTaint,
	["goshnar's hatred"] = Storage.U12_40.SoulWar.GoshnarHatredTaint,
	["goshnar's spite"] = Storage.U12_40.SoulWar.GoshnarSpiteTaint,
	["goshnar's cruelty"] = Storage.U12_40.SoulWar.GoshnarCrueltyTaint,
	["goshnar's greed"] = Storage.U12_40.SoulWar.GoshnarGreedTaint,
}

SOUL_WAR_LIB.BOSSES_TAINTS_STORAGE = taints_storage

SOUL_WAR_LIB.onKillBoss = function(monster)
	
	local taint_storage = taints_storage[monster:getName():lower()]
	if taint_storage then
	
		for key, value in pairs(monster:getDamageMap()) do
			local player = Player(key)
			if player then
				if player:getStorageValue(taint_storage) < 1 then
				
					if SOUL_WAR_LIB.increasePlayerTaint(player) then
						player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You received one more Goshnar's Taint, you have "..SOUL_WAR_LIB.getPlayerTaints(player).." Taints.")
					end
					player:setStorageValue(taint_storage, 1)
					
				else
					
					if player:getStorageValue(Storage.U12_40.SoulWar.GoshnarMegalomaniaKilled) < 1 and SOUL_WAR_LIB.getPlayerTaints(player) <= 3 then
						if SOUL_WAR_LIB.increasePlayerTaint(player) then
							player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You received one more Goshnar's Taint, you have "..SOUL_WAR_LIB.getPlayerTaints(player).." Taints.")
						end
					end
					
				end
			end
		end
		
	else
	
		if monster:getName():lower() == "goshnar's megalomania" then
			for key, value in pairs(monster:getDamageMap()) do
				local player = Player(key)
				if player then
					SOUL_WAR_LIB.resetPlayerTaints(player)
					player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "All Goshnar's Taint have been removed.")
				end
			end
		end
		
	end
end

SOUL_WAR_LIB.megalomaniaArea = {Position(33700, 31625, 14), Position(33720, 31642, 14)}
SOUL_WAR_LIB.isMegalomaniaRoom = function(position)
	if isInRange(position, SOUL_WAR_LIB.megalomaniaArea[1], SOUL_WAR_LIB.megalomaniaArea[2]) then
		return true
	end
	return false
end

SOUL_WAR_LIB.hasMegalomaniaOnRoom = function()
	for _, spec in pairs(Game.getSpectators(Position(33710, 31634, 14), false, false, 12, 12, 12, 12)) do
		if spec:isMonster() and spec:getName():lower() == "goshnar's megalomania" then
			return true
		end
	end
	return false
end

SOUL_WAR_LIB.checkPlayer = function(pid)
	local player = Player(pid)
	if not player then
		return
	end
	
	if player:getStorageValue(Storage.U12_40.SoulWar.LastBossKilledTime) < os.time() then
		SOUL_WAR_LIB.resetPlayerTaints(player)
	end
end

SOUL_WAR_LIB.setMonsterMovementBlocked = function(monster, blocked)
	if monster then
		monster:setMovementBlocked(blocked)
	end
end