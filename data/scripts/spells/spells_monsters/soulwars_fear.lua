local combat = Combat()
combat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_BLUE_GHOST)

local condition = Condition(CONDITION_FEARED)
condition:setParameter(CONDITION_PARAM_TICKS, 3000)
combat:addCondition(condition)

local function executeCombat(cid, targetId)
	local creature = Creature(cid)
	if not creature or not Creature(targetId) then
		return
	end
	return combat:execute(creature, Variant(targetId))
end

local spell = Spell("instant")

function spell.onCastSpell(creature, var)
	creature:getPosition():sendMagicEffect(CONST_ME_GHOST_SMOKE)
	local targetId = var:getNumber()
	addEvent(executeCombat, 2000, creature:getId(), targetId)
	return true
end

spell:name("soulwars fear")
spell:words("###611")
spell:isAggressive(true)
spell:blockWalls(true)
spell:needTarget(true)
spell:needLearn(true)
spell:register()
