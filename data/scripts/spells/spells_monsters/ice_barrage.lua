local combat = Combat()
combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_ICEDAMAGE)
combat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_ICEAREA)
combat:setParameter(COMBAT_PARAM_DISTANCEEFFECT, CONST_ANI_SMALLICE)

local spell = Spell("instant")

function spell.onCastSpell(creature, var)
	combat:execute(creature, var)
	local targetId = var:getNumber()
	addEvent(castIceMissile, 150, creature:getId(), targetId)
	addEvent(castIceMissile, 300, creature:getId(), targetId)
	addEvent(castIceMissile, 450, creature:getId(), targetId)
	return
end

function castIceMissile(cid, targetId)
	local creature = Creature(cid)
	if creature and Creature(targetId) then
		combat:execute(creature, Variant(targetId))
	end
end

spell:name("ice barrage")
spell:words("###6040")
spell:needLearn(true)
spell:cooldown("2000")
spell:isSelfTarget(false)
spell:needTarget(true)
spell:register()
