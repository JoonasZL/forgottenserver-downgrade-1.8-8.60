local ratmiralHealth = CreatureEvent("ratmiralHealth")

local retreatStorage = 51003

local function findMonsterByName(position, name, range)
	for _, mob in ipairs(Game.getSpectators(position, false, false, range, range, range, range) or {}) do
		if mob:getMonster() and mob:getName():lower() == name then
			return mob
		end
	end
	return nil
end

local function rallyRatmiralCrew(ratticusSearchX, ratticusSearchY, ratticusSearchZ, catkillerSearchX, catkillerSearchY, catkillerSearchZ, ratticusX, ratticusY, ratticusZ, catkillerX, catkillerY, catkillerZ, rateyeX, rateyeY, rateyeZ)
	local ratticus = findMonsterByName(Position(ratticusSearchX, ratticusSearchY, ratticusSearchZ), "1st mate ratticus", 10)
	local catkiller = findMonsterByName(Position(catkillerSearchX, catkillerSearchY, catkillerSearchZ), "mister catkiller", 10)

	if ratticus then
		local ratticusChangePos = Position(ratticusX, ratticusY, ratticusZ)
		ratticus:setMoveLocked(false)
		ratticus:teleportTo(ratticusChangePos)
		ratticus:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
	end

	if catkiller then
		local catkillerChangePos = Position(catkillerX, catkillerY, catkillerZ)
		catkiller:setMoveLocked(false)
		catkiller:teleportTo(catkillerChangePos)
		catkiller:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
	end

	Game.createMonster("Rateye Ric", Position(rateyeX, rateyeY, rateyeZ), true, true)
end

function ratmiralHealth.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	if not creature or not creature:getMonster() then
		return primaryDamage, primaryType, secondaryDamage, secondaryType
	end

	if creature:getHealth() > 110000 then
		creature:setStorageValue(retreatStorage, -1)
	end

	local currentHealth = creature:getHealth() + primaryDamage

	if creature:getStorageValue(retreatStorage) ~= 1 and currentHealth <= 110000 then
		creature:setStorageValue(retreatStorage, 1)

		local ratticusSearchPos = Position(33917, 31350, 13)
		local catkillerSearchPos = Position(33891, 31352, 13)
		local ratticusChangePos = Position(33905, 31351, 14)
		local catkillerChangePos = Position(33903, 31350, 14)
		local rateyePos = Position(33905, 31350, 14)

		creature:say("JOIN ME, MY CREW!", TALKTYPE_MONSTER_SAY)

		addEvent(rallyRatmiralCrew, 500, ratticusSearchPos.x, ratticusSearchPos.y, ratticusSearchPos.z, catkillerSearchPos.x, catkillerSearchPos.y, catkillerSearchPos.z, ratticusChangePos.x, ratticusChangePos.y, ratticusChangePos.z, catkillerChangePos.x, catkillerChangePos.y, catkillerChangePos.z, rateyePos.x, rateyePos.y, rateyePos.z)
	end

	return primaryDamage, primaryType, secondaryDamage, secondaryType
end

ratmiralHealth:register()
