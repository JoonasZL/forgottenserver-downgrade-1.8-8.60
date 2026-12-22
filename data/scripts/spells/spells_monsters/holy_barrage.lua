local combat = Combat()
combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_HOLYDAMAGE)
combat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_HOLYDAMAGE)
combat:setParameter(COMBAT_PARAM_DISTANCEEFFECT, CONST_ANI_SMALLHOLY)

local spell = Spell("instant")

function spell.onCastSpell(creature, var)
	combat:execute(creature, var)
	local targetId = var:getNumber()
	addEvent(castHolyMissile, 150, creature:getId(), targetId)
	addEvent(castHolyMissile, 300, creature:getId(), targetId)
	addEvent(castHolyMissile, 450, creature:getId(), targetId)
	return
end

function castHolyMissile(cid, targetId)
	local creature = Creature(cid)
	if creature and Creature(targetId) then
		combat:execute(creature, Variant(targetId))
	end
end

spell:name("holy barrage")
spell:words("###6041")
spell:needLearn(true)
spell:cooldown("2000")
spell:isSelfTarget(false)
spell:needTarget(true)
spell:register()
