local mateRatticusHealth = CreatureEvent("mateRatticusHealth")

local retreatStorage = 51002

local function findMonsterByName(position, name, range)
	for _, mob in ipairs(Game.getSpectators(position, false, false, range, range, range, range) or {}) do
		if mob:getMonster() and mob:getName():lower() == name then
			return mob
		end
	end
	return nil
end

local function retreatRatticus(creatureId, ratticusX, ratticusY, ratticusZ, ratmiralX, ratmiralY, ratmiralZ, searchX, searchY, searchZ)
	local ratticus = Creature(creatureId)
	if ratticus then
		local ratticusChangePos = Position(ratticusX, ratticusY, ratticusZ)
		ratticus:teleportTo(ratticusChangePos)
		ratticus:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
		ratticus:setMoveLocked(true)
	end

	local ratmiral = findMonsterByName(Position(searchX, searchY, searchZ), "ratmiral blackwhiskers", 5)
	if ratmiral then
		local ratmiralChangePos = Position(ratmiralX, ratmiralY, ratmiralZ)
		ratmiral:setMoveLocked(false)
		ratmiral:teleportTo(ratmiralChangePos)
		ratmiral:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
	end
end

function mateRatticusHealth.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	if not creature or not creature:getMonster() then
		return primaryDamage, primaryType, secondaryDamage, secondaryType
	end

	if creature:getHealth() > 25000 then
		creature:setStorageValue(retreatStorage, -1)
	end

	local currentHealth = creature:getHealth() + primaryDamage

	if creature:getStorageValue(retreatStorage) ~= 1 and currentHealth <= 25000 then
		creature:setStorageValue(retreatStorage, 1)

		local ratticusChangePos = Position(33917, 31350, 13)
		local ratmiralChangePos = Position(33904, 31349, 14)
		local ratmiralSpawnPos = Position(33917, 31350, 13)

		creature:say("RATREAT!", TALKTYPE_MONSTER_SAY)

		addEvent(retreatRatticus, 500, creature:getId(), ratticusChangePos.x, ratticusChangePos.y, ratticusChangePos.z, ratmiralChangePos.x, ratmiralChangePos.y, ratmiralChangePos.z, ratmiralSpawnPos.x, ratmiralSpawnPos.y, ratmiralSpawnPos.z)
	end

	return primaryDamage, primaryType, secondaryDamage, secondaryType
end

mateRatticusHealth:register()
