local combat = Combat()
combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_ENERGYDAMAGE)
combat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_PURPLEENERGY)
combat:setParameter(COMBAT_PARAM_DISTANCEEFFECT, CONST_ANI_ENERGY)

local spell = Spell("instant")

function spell.onCastSpell(creature, var)
	combat:execute(creature, var)
	local targetId = var:getNumber()
	addEvent(castEnergyMissile, 150, creature:getId(), targetId)
	addEvent(castEnergyMissile, 300, creature:getId(), targetId)
	addEvent(castEnergyMissile, 450, creature:getId(), targetId)
	return
end

function castEnergyMissile(cid, targetId)
	local creature = Creature(cid)
	if creature and Creature(targetId) then
		combat:execute(creature, Variant(targetId))
	end
end

spell:name("energy barrage")
spell:words("###6038")
spell:needLearn(true)
spell:cooldown("2000")
spell:isSelfTarget(false)
spell:needTarget(true)
spell:register()
