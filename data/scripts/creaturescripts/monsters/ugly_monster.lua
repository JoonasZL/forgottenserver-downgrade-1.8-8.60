local randLoot = {
	{ itemId = 3577 },
	{ itemId = 3582 },
	{ itemId = 836 },
	{ itemId = 3587 },
	{ itemId = 3591 },
	{ itemId = 3593 },
	{ itemId = 3586 },
	{ itemId = 3601 },
	{ itemId = 30059 },
	{ itemId = 30060 },
	{ itemId = 30061 },
}

local activeMonsterId
local removeEvent = nil
local creatureToSpawn = {}

local uglyMonsterSpawn = CreatureEvent("UglyMonsterSpawn")
function uglyMonsterSpawn.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	if not creature then
		return primaryDamage, primaryType, secondaryDamage, secondaryType
	end
	if creatureToSpawn[creature:getId()] then
		return primaryDamage, primaryType, secondaryDamage, secondaryType
	end
	
	local maxHealth = creature:getMaxHealth()
    local currentHealth = creature:getHealth()
    local healthPercent = (currentHealth / maxHealth) * 100
	
	local chance = math.random(1, 25000)
	if healthPercent <= 50 and chance < (primaryDamage + secondaryDamage) and Game.getStorageValue(GlobalStorage.UglyMonster) ~= 1 then
		local monster = Game.createMonster("Ugly Monster", creature:getPosition())
		if not monster then
			return primaryDamage, primaryType, secondaryDamage, secondaryType
		end

		for id in pairs(creatureToSpawn) do
			if not Creature(id) then
				creatureToSpawn[id] = nil
			end
		end
		creatureToSpawn[creature:getId()] = true
		creature:registerEvent("UglyMonsterCleanup")
		monster:registerEvent("UglyMonsterDeath")
		activeMonsterId = monster:getId()
		removeEvent = addEvent(function(id)
			if activeMonsterId ~= id then return end
			activeMonsterId, removeEvent = nil, nil
			Game.setStorageValue(GlobalStorage.UglyMonster, 0)
			local expired = Monster(id)
			if expired then
				expired:getPosition():sendMagicEffect(CONST_ME_POFF)
				expired:remove()
			end
		end, 60000, activeMonsterId)
		if removeEvent then
			Game.setStorageValue(GlobalStorage.UglyMonster, 1)
		else
			activeMonsterId = nil
			monster:remove()
		end
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end

uglyMonsterSpawn:register()

local uglyMonsterDrop = CreatureEvent("UglyMonsterDrop")
function uglyMonsterDrop.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	local chance = math.random(100)
	if chance == 100 then
		chance = math.random(100)
		if chance >= 98 then
			chance = math.random(9, 11)
			Game.createItem(randLoot[chance].itemId, 1, creature:getPosition())
		else
			chance = math.random(8)
			Game.createItem(randLoot[chance].itemId, 1, creature:getPosition())
		end
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end

uglyMonsterDrop:register()

local uglyMonsterDeath = CreatureEvent("UglyMonsterDeath")
function uglyMonsterDeath.onDeath(creature, corpse, killer, mostDamage, unjustified, mostDamage_unjustified)
	if activeMonsterId == creature:getId() then
		if removeEvent then
			stopEvent(removeEvent)
		end
		activeMonsterId, removeEvent = nil, nil
		Game.setStorageValue(GlobalStorage.UglyMonster, 0)
	end
	return true
end

uglyMonsterDeath:register()

local uglyMonsterCleanup = CreatureEvent("UglyMonsterCleanup")
function uglyMonsterCleanup.onDeath(creature, corpse, killer, mostDamage, unjustified, mostDamage_unjustified)
	if not creature then
		return true
	end
	if not creatureToSpawn[creature:getId()] then
		return true
	end
	creatureToSpawn[creature:getId()] = nil
	return true
end

uglyMonsterCleanup:register()