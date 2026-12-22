local minDmg = -3000
local maxDmg = -7000

local arr = {
	{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
	{ 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0 },
	{ 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0 },
	{ 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0 },
	{ 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0 },
	{ 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0 },
	{ 0, 1, 1, 1, 1, 1, 3, 1, 1, 1, 1, 1, 0 },
	{ 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0 },
	{ 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0 },
	{ 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0 },
	{ 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0 },
	{ 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0 },
	{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
}

local area = createCombatArea(arr)

local function createSoulfireCombat()
	local spellCombat = Combat()
	spellCombat:setParameter(COMBAT_PARAM_TYPE, COMBAT_PHYSICALDAMAGE)
	spellCombat:setParameter(COMBAT_PARAM_EFFECT, 262)
	spellCombat:setParameter(COMBAT_PARAM_DISTANCEEFFECT, CONST_ANI_FIRE)
	spellCombat:setArea(area)

	local minDamage = math.min(math.abs(minDmg), math.abs(maxDmg))
	local maxDamage = math.max(math.abs(minDmg), math.abs(maxDmg))
	local randomDamage = -math.random(minDamage, maxDamage)

	local condition = Condition(CONDITION_BLEEDING)
	condition:setParameter(CONDITION_PARAM_DELAYED, 1)
	condition:addDamage(1, 1, randomDamage)
	spellCombat:addCondition(condition)
	return spellCombat
end

local spell = Spell("instant")

function spell.onCastSpell(creature, var)
	creature:say("NOW TREMBLE!", TALKTYPE_MONSTER_SAY)

	local creatureId = creature:getId()
	local targetId = var:getNumber()
	local targetPosition = var:getPosition()

	addEvent(function(delayedCreatureId, delayedTargetId, targetX, targetY, targetZ)
		local delayedCreature = Creature(delayedCreatureId)
		if not delayedCreature then
			return
		end

		local delayedVariant = delayedTargetId > 0 and Variant(delayedTargetId) or Variant(Position(targetX, targetY, targetZ))
		return createSoulfireCombat():execute(delayedCreature, delayedVariant)
	end, 5000, creatureId, targetId, targetPosition.x, targetPosition.y, targetPosition.z)

	return true
end

spell:name("mitmah soulfire")
spell:words("###11723")
spell:isAggressive(true)
spell:blockWalls(true)
spell:needTarget(true)
spell:needLearn(true)
spell:register()
