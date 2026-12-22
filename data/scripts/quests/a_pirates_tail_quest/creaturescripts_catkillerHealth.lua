local catkillerHealth = CreatureEvent("catkillerHealth")

local retreatStorage = 51001

local function retreatCatkiller(creatureId, retreatX, retreatY, retreatZ, ladderX, ladderY, ladderZ)
	local creature = Creature(creatureId)
	if not creature then
		return
	end

	local retreatPos = Position(retreatX, retreatY, retreatZ)
	creature:teleportTo(retreatPos)
	creature:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
	creature:setMoveLocked(true)

	local ladderPos = Position(ladderX, ladderY, ladderZ)
	Game.createItem(5542, 1, ladderPos)

	local ladderSpectators = Game.getSpectators(ladderPos, false, true, 10, 10, 10, 10) or {}
	for _, player in ipairs(ladderSpectators) do
		player:say("A rope ladder has been dropped!", TALKTYPE_MONSTER_SAY, false, player, ladderPos)
	end
end

function catkillerHealth.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	if not creature or not creature:getMonster() then
		return primaryDamage, primaryType, secondaryDamage, secondaryType
	end

	if creature:getHealth() > 25000 then
		creature:setStorageValue(retreatStorage, -1)
	end

	local currentHealth = creature:getHealth() + primaryDamage

	if creature:getStorageValue(retreatStorage) ~= 1 and currentHealth <= 25000 then
		creature:setStorageValue(retreatStorage, 1)

		local retreatPos = Position(33891, 31352, 13)
		local ladderPos = Position(33902, 31347, 15)

		creature:say("RATREAT!", TALKTYPE_MONSTER_SAY)

		addEvent(retreatCatkiller, 500, creature:getId(), retreatPos.x, retreatPos.y, retreatPos.z, ladderPos.x, ladderPos.y, ladderPos.z)
	end

	return primaryDamage, primaryType, secondaryDamage, secondaryType
end

catkillerHealth:register()
