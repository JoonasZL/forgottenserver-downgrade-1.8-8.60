local combat = Combat()
combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_FIREDAMAGE)
combat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_FIREATTACK)
combat:setParameter(COMBAT_PARAM_DISTANCEEFFECT, CONST_ANI_FIRE)

local spell = Spell("instant")

function spell.onCastSpell(creature, var)
	combat:execute(creature, var)
	local targetId = var:getNumber()
	addEvent(castFireMissile, 150, creature:getId(), targetId)
	addEvent(castFireMissile, 300, creature:getId(), targetId)
	addEvent(castFireMissile, 450, creature:getId(), targetId)
	return
end

function castFireMissile(cid, targetId)
	local creature = Creature(cid)
	if creature and Creature(targetId) then
		combat:execute(creature, Variant(targetId))
	end
end

spell:name("fire barrage")
spell:words("###6037")
spell:needLearn(true)
spell:cooldown("2000")
spell:isSelfTarget(false)
spell:needTarget(true)
spell:register()
