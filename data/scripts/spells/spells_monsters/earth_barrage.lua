local combat = Combat()
combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_EARTHDAMAGE)
combat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_HITBYPOISON)
combat:setParameter(COMBAT_PARAM_DISTANCEEFFECT, CONST_ANI_SMALLEARTH)

local spell = Spell("instant")

function spell.onCastSpell(creature, var)
	combat:execute(creature, var)
	local targetId = var:getNumber()
	addEvent(castEarthMissile, 150, creature:getId(), targetId)
	addEvent(castEarthMissile, 300, creature:getId(), targetId)
	addEvent(castEarthMissile, 450, creature:getId(), targetId)
	return
end

function castEarthMissile(cid, targetId)
	local creature = Creature(cid)
	if creature and Creature(targetId) then
		combat:execute(creature, Variant(targetId))
	end
end

spell:name("earth barrage")
spell:words("###6039")
spell:needLearn(true)
spell:cooldown("2000")
spell:isSelfTarget(false)
spell:needTarget(true)
spell:register()
