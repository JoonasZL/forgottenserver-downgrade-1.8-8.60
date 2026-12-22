StaticBossRoom = {}

setmetatable(StaticBossRoom, {
	__call = function(self, config)
		local data = {
			areas = {},
			boss = nil,
			players = {},
			monsters = {},
			events = {},
		}
		if config then
			if config.areas then
				data.areas = config.areas
			end
			if config.exitPosition then
				data.exitPosition = config.exitPosition
			end
			if config.playersPosition then
				data.playersPosition = config.playersPosition
			end
			if config.leverPositions then
				data.leverPositions = config.leverPositions
			end
		end
		return setmetatable(data, {__index = StaticBossRoom})
	end
})

function StaticBossRoom.includeEvent(self, eventId)
	if eventId then
		table.insert(self.events, eventId)
	end
end

function StaticBossRoom.stopEvents(self)
	for _, eventId in pairs(self.events) do
		stopEvent(eventId)
	end
end

function StaticBossRoom.getPlayers(self)
	local resultPlayers = {}
	for index, player in pairs(self.players) do
		local tempPlayer = Player(player)
		if tempPlayer then
			table.insert(resultPlayers, tempPlayer)
		else
			self.players[index] = nil
		end
	end
	return resultPlayers
end

function StaticBossRoom.addPlayer(self, pid)
	local player = Player(pid)
	if not player then
		return false
	end
	
	table.insert(self.players, pid)
	return true
end

function StaticBossRoom.kickPlayers(self, messageText, messageType, toKick)
	-- local tempPlayers = self:getPlayers()
	if self.exitPosition then
		local specs = self:getSpectators(false, true)
		for _, spec in pairs(specs) do
			if table.contains(toKick, spec:getId()) then
				spec:teleportTo(self.exitPosition)
				if messageText then
					spec:sendTextMessage(messageType, messageText)
				end
			end
		end
	end
	self.players = {}
	return true
end

function StaticBossRoom.kickPlayersAfterMinutes(self, minutes, toKick, messageText, messageType)
	if not toKick or type(toKick) ~= "table" then
		Spdlog.warn("[StaticBossRoom.kickPlayersAfterMinutes] Failed to addEvent kickPlayers bossRoom.")
		return false
	end
	
	if not messageText then
		messageText = "Your time is over"
	end
	if not messageType then
		messageType = MESSAGE_STATUS_SMALL
	end
	
	addEvent(function() self:kickPlayers(messageText, messageType, toKick) end, minutes * 60000)
	return true
end

function StaticBossRoom.getBoss(self)
	if not self.boss then
		return false
	end
	local tmp_boss = Creature(self.boss)
	if tmp_boss then
		return tmp_boss
	end
	return false
end

function StaticBossRoom.createBoss(self, monsterType, position, extended, force)
	local tempCreature = Game.createMonster(monsterType, position, extended or false, force or false)
	if tempCreature then
		self.boss = tempCreature:getId()
		return tempCreature
	end
end

function StaticBossRoom.createMonster(self, monsterType, position, extended, force)
	local tempCreature = Game.createMonster(monsterType, position, extended or false, force or false)
	if tempCreature then
		table.insert(self.monsters, tempCreature:getId())
		return tempCreature
	end
	return true
end

function StaticBossRoom.getMonsters(self)
	local resultMonsters = {}
	for index, monsterCid in pairs(self.monsters) do
		local tempCreature = Creature(monsterCid)
		if tempCreature then
			table.insert(resultMonsters, tempCreature)
		else
			self.monsters[index] = nil
		end
	end
	return resultMonsters
end

function StaticBossRoom.getMonstersByName(self, argument)
	local resultMonsters = {}
	if not argument then return resultMonsters end

	local tempMonsters = self:getMonsters()
	for _, tempMonster in pairs(tempMonsters) do
		if type(argument) == "table" then
			for _, name in pairs(argument) do
				if tempMonster:getName():lower() == name:lower() then
					table.insert(resultMonsters, tempMonster)
				end
			end
		elseif type(argument) == "string" then
			if tempMonster:getName():lower() == argument:lower() then
				table.insert(resultMonsters, tempMonster)
			end
		end
	end
	return resultMonsters
end

function StaticBossRoom.getMonstersCountByName(self, argument)
	local tempMonsters = self:getMonstersByName(argument)
	return #tempMonsters
end

function StaticBossRoom.getMonsterByName(self, argument)
	local resultMonster = nil
	local tempMonsters = self:getMonstersByName(argument)
	for _, tempMonster in pairs(tempMonsters) do
		if tempMonster:getName():lower() == argument:lower() then
			resultMonster = tempMonster
			break
		end
	end
	return resultMonster
end

--[[
	usage:
	StaticBossRoom.addArea({
		center = Position(x, y, z),
		range = {x = 1, y = 1},
	})
]]
function StaticBossRoom.addArea(self, center, range_x, range_y)
	if not center or not range_x or not range_y  then
		return false
	end
	table.insert(self.areas, {
		center = center,
		range = {x = range_x, y = range_y},
	})
	return true
end

function StaticBossRoom.getAreas(self)
	return self.areas
end

function StaticBossRoom.getSpectators(self, multiFloor, onlyPlayer)
	local spectatorsResult = {}
	for i, area in pairs(self:getAreas()) do
		local specs = Game.getSpectators(area.center, multiFloor or false, onlyPlayer or false, area.range.x, area.range.x, area.range.y, area.range.y)
		for _, spec in pairs(specs) do
			table.insert(spectatorsResult, spec)
		end
	end
	return spectatorsResult
end

function StaticBossRoom.cleanMonsters(self)
	local specs = self:getSpectators()
	for _, spec in pairs(specs) do
		if spec:isMonster() then
			spec:remove()
		end
	end
	self.monsters = {}
	self:stopEvents()
	return true
end

function StaticBossRoom.isBusy(self)
	local specs = self:getSpectators(false, true)
	for _, spec in pairs(specs) do
		if Player(spec) then
			return true
		end
	end
	return false
end

function getItemIdTypeByClientId(clientId)
	if not clientId or type(clientId) ~= "number" then
		return nil
	end
	local itemType = Game.getItemIdByClientId(clientId)
	if itemType then
		return itemType:getId()
	end
	return nil
end
