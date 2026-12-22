local leverId = 30007
local teleportPosition = Position(33316, 31574, 15)
local stonePosition = Position(33314, 31575, 15)
local destination = Position(33328, 31592, 14)
local resetEvent

local function resetLever(playerId, guid)
	resetEvent = nil
	local current = Item(leverId)
	if not current or current:getId() ~= 2773 then return end

	local portalTile = Tile(teleportPosition)
	local portal = portalTile and portalTile:getItemById(1949)
	if portal then
		portal:remove()
	end
	local stoneTile = Tile(stonePosition)
	if stoneTile and not stoneTile:getItemById(1842) then
		Game.createItem(1842, 1, stonePosition)
	end
	current:transform(2772)
	teleportPosition:sendMagicEffect(CONST_ME_POFF)

	local player = playerId and Player(playerId)
	if player and player:getGuid() == guid then
		player:say("*Poff*", TALKTYPE_MONSTER_SAY, false, player, teleportPosition)
	end
end

local lever = Action()
function lever.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	if item:getId() == 2772 then
		local stoneTile = Tile(stonePosition)
		local stone = stoneTile and stoneTile:getItemById(1842)
		if not stone then return true end

		local portal = Game.createItem(1949, 1, teleportPosition)
		if not portal then return true end
		portal:setDestination(destination)
		stone:remove()
		item:transform(2773)
		teleportPosition:sendMagicEffect(CONST_ME_TELEPORT)
		player:say("*click*", TALKTYPE_MONSTER_SAY, false, player, toPosition)
		resetEvent = addEvent(resetLever, 30000, player:getId(), player:getGuid())
		if not resetEvent then
			resetLever()
		end
	elseif item:getId() == 2773 then
		if resetEvent then
			stopEvent(resetEvent)
		end
		resetLever()
	end
	return true
end

lever:uid(leverId)
lever:register()
