local increasing = {
	[419] = 420,
	[431] = 430,
	[452] = 453,
	[563] = 564,
	[549] = 562,
	[10145] = 10146
}

local decreasing = {
	[420] = 419,
	[430] = 431,
	[453] = 452,
	[564] = 563,
	[562] = 549,
	[10146] = 10145
}

local function getRewardCount(player)
	local rewardMethod = player.getRewardList

	if type(rewardMethod) ~= "function" then
		return nil
	end

	local success, rewardList = pcall(rewardMethod, player)
	if not success or rewardList == nil then
		return nil
	end

	local countSuccess, count = pcall(function()
		return #rewardList
	end)

	if not countSuccess then
		return nil
	end

	return count
end

-- onStepIn
local tiles = MoveEvent()

function tiles.onStepIn(creature, item, position, fromPosition)
	if not increasing[item.itemid] then
		return true
	end

	local player = creature:getPlayer()
	if not player or player:isInGhostMode() then
		return true
	end

	item:transform(increasing[item.itemid])

	-- Level tiles: action ID 1000 + nível necessário
	if item.actionid >= 1000 then
		local requiredLevel = item.actionid - 1000

		if player:getLevel() < requiredLevel then
			player:teleportTo(fromPosition, false)
			position:sendMagicEffect(CONST_ME_MAGIC_BLUE)
			player:sendTextMessage(
				MESSAGE_STATUS_DEFAULT,
				"The tile seems to be protected against unwanted intruders."
			)
		end

		return true
	end

	-- Mostrar informações do depot ao pisar em frente a ele
	if Tile(position):hasFlag(TILESTATE_PROTECTIONZONE) then
		local lookPosition = player:getPosition()
		lookPosition:getNextPosition(player:getDirection())

		local lookTile = Tile(lookPosition)
		if lookTile then
			local depotItem = lookTile:getItemByType(ITEM_TYPE_DEPOT)

			if depotItem then
				local depotId = getDepotId(depotItem:getUniqueId())
				local depotChest = player:getDepotChest(depotId, true)
				local depotItems = 0

				if depotChest then
					depotItems = depotChest:getItemHoldingCount()
				end

				local message = "Your Depot contains "
					.. depotItems
					.. " item"
					.. (depotItems == 1 and "." or "s.")

				local rewards = getRewardCount(player)

				if rewards ~= nil then
					message = message
						.. " The Reward Chest contains "
						.. rewards
						.. " bag"
						.. (rewards == 1 and "." or "s.")
				end

				player:sendCancelMessage(message)
				return true
			end
		end
	end

	-- Tiles protegidos por storage
	if item.actionid ~= 0 and player:getStorageValue(item.actionid) <= 0 then
		player:teleportTo(fromPosition, false)
		position:sendMagicEffect(CONST_ME_MAGIC_BLUE)
		player:sendTextMessage(
			MESSAGE_EVENT_ADVANCE,
			"The tile seems to be protected against unwanted intruders."
		)

		return true
	end

	return true
end

tiles:type("stepin")

for itemId in pairs(increasing) do
	tiles:id(itemId)
end

tiles:register()

-- onStepOut
tiles = MoveEvent()

function tiles.onStepOut(creature, item, position, fromPosition)
	if not decreasing[item.itemid] then
		return false
	end

	local player = creature:getPlayer()
	if not player or player:isInGhostMode() then
		return true
	end

	item:transform(decreasing[item.itemid])
	return true
end

tiles:type("stepout")

for itemId in pairs(decreasing) do
	tiles:id(itemId)
end

tiles:register()