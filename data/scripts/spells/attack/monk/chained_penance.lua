-- harmony gain (builder)

local function creatureArrayListChain(startCreatureId, maxTargets)
	local currentCreature = Creature(startCreatureId)
	if not currentCreature then
		return {}
	end

	local creaturesArray = {}
	local instanceId = currentCreature:getInstanceId()

	local visited = {}

	while #creaturesArray < maxTargets do
		local bestMonsterId = nil
		local bestPathLength = math.huge
		local bestHealthPercent = -1
		-- Live balance (2026-07-07): initial search uses radius 4; subsequent jumps keep radius 3.
		local range = (#creaturesArray == 0) and 4 or 3

		local spectators = Game.getSpectators(currentCreature:getPosition(), false, false, range, range, range, range)
		for _, candidate in ipairs(spectators) do
			if candidate then
				if candidate:isMonster() and not candidate:getMaster() and candidate:getInstanceId() == instanceId then
					local candidateId = candidate:getId()
					if not visited[candidateId] then
						local targetPos = candidate:getPosition()
							local path = currentCreature:getPosition():isSightClear(targetPos) and currentCreature:getPathTo(targetPos)
						if path then
							local candidatePathLength = #path
							local candidateHealthPercent = (candidate:getHealth() / candidate:getMaxHealth()) * 100

							local isBetter = false
							if not bestMonsterId then
								isBetter = true
							elseif candidatePathLength < bestPathLength then
								isBetter = true
							elseif candidatePathLength == bestPathLength and candidateHealthPercent > bestHealthPercent then
								isBetter = true
							end

							if isBetter then
								bestMonsterId = candidateId
								bestPathLength = candidatePathLength
								bestHealthPercent = candidateHealthPercent
							end
						end
					end
				end
			end
		end

		if bestMonsterId then
			local nextCreature = Creature(bestMonsterId)
			if nextCreature then
				table.insert(creaturesArray, bestMonsterId)
				visited[bestMonsterId] = true
				currentCreature = nextCreature
			else
				break
			end
		else
			break
		end
	end

	return creaturesArray
end

local function executeChain(player, creaturesArray, min, max, effectData)
	if #creaturesArray == 0 then
		return false
	end

	local oldCreature = player
	local hit = false
	for jump, targetId in ipairs(creaturesArray) do
		local newCreature = Creature(targetId)
		if newCreature and newCreature:getInstanceId() == player:getInstanceId() and newCreature:getHealth() > 0 then
			local targetPos = newCreature:getPosition()
			if not oldCreature:getPosition():isSightClear(targetPos) then
				break
			end
			local path = oldCreature:getPathTo(targetPos)
			if path and #path > 0 then
				local tempPos = Position(oldCreature:getPosition())
				for _, direction in ipairs(path) do
					tempPos:getNextPosition(direction, 1)
					if tempPos.x == targetPos.x and tempPos.y == targetPos.y and tempPos.z == targetPos.z then
						break
					end
					tempPos:sendMagicEffect(effectData.effect)
				end
			end

			local damageMultiplier = 0.5 ^ jump
			local adjustedMin = math.floor(min * damageMultiplier + 0.5)
			local adjustedMax = math.floor(max * damageMultiplier + 0.5)
			doTargetCombatHealth(player, newCreature, effectData.combat, adjustedMax, adjustedMin, effectData.effect)
			hit = true
			oldCreature = newCreature
		else
			break
		end
	end

	return hit
end

local config = {
	["energy"] = { effect = CONST_ME_PINK_ENERGY_SPARK, combat = COMBAT_ENERGYDAMAGE },
	["earth"] = { effect = CONST_ME_GREEN_ENERGY_SPARK, combat = COMBAT_EARTHDAMAGE },
	["physical"] = { effect = CONST_ME_WHITE_ENERGY_SPARK, combat = COMBAT_PHYSICALDAMAGE },
}

local function onGetFormulaValues(player, weaponDamage)
	local basePower = 70

	--[[
	local helmetItem = player:getSlotItem(CONST_SLOT_HEAD)
	if helmetItem and helmetItem:getId() == 50274 then -- coned hat of enlightenment
		basePower = math.floor(basePower * 1.06) -- 6%
	end
	]]
	--

	local skill = player:getEffectiveSkillLevel(SKILL_FIST)
	local attackValue = calculateAttackValue(player, skill, weaponDamage)

	local spellFactor = 2.0
	local total = (basePower * attackValue) / 100 + (spellFactor * attackValue)

	local minDamage = -total * 0.9
	local maxDamage = -total * 1.3

	return minDamage, maxDamage
end

local spell = Spell("instant")

function spell.onCastSpell(creature, var)
	local maxTargets = 5
	maxTargets = maxTargets + (creature:getWheelSpellAdditionalTarget("Chained Penance") or 0)

	local legsItem = creature:getSlotItem(CONST_SLOT_LEGS)
	if legsItem and legsItem:getId() == 50146 then -- Sanguine Trousers
		maxTargets = maxTargets + 1
	end

	--logger.warn("[SPELL CHAINED PENANCE] addTargetWheel {}", maxTargets)

	local creaturesArray = creatureArrayListChain(creature:getId(), maxTargets)

	if #creaturesArray == 0 then
		creature:sendCancelMessage("There are no ranged monsters.")
		creature:getPosition():sendMagicEffect(CONST_ME_POFF)
		return false
	end

	local effectData = config[creature:getMonkElementalBond()] or config.physical
	local weaponDamage = creature:getWeaponAttackValue()

	local min, max = onGetFormulaValues(creature, weaponDamage)
	if not executeChain(creature, creaturesArray, min, max, effectData) then
		return false
	end
	creature:addHarmony(1)
	return true
end

spell:group("attack")
spell:id(288)
spell:name("Chained Penance")
spell:words("exori med pug")
spell:level(70)
spell:mana(180)
spell:isPremium(true)
spell:blockWalls(true)
spell:needWeapon(false)
spell:castSound(SOUND_EFFECT_TYPE_SPELL_FLURRY_OF_BLOWS)
spell:groupCooldown(2 * 1000)
spell:cooldown(4 * 1000)

spell:vocation("monk;true", "exalted monk;true")
spell:register()
