local combat = Combat()
combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_HEALING)
combat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_MAGIC_BLUE)
combat:setParameter(COMBAT_PARAM_DISPEL, CONDITION_PARALYZE)
combat:setParameter(COMBAT_PARAM_AGGRESSIVE, false)

function onGetFormulaValues(player, level, magicLevel)
	-- Live balance (2026-09-01): base power increased from 220 to 250.
	local healingScale = 250 / 220
	local min = ((level * 0.2 + magicLevel * 14) + 75) * healingScale
	local max = ((level * 0.2 + magicLevel * 20) + 125) * healingScale
	local sustain = getMonkSustainMultiplier(player)
	return min * sustain, max * sustain
end

combat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValues")

local spell = Spell("instant")

function spell.onCastSpell(creature, variant)
	return combat:execute(creature, variant)
end

spell:name("Spirit Mend")
spell:words("exura gran tio")
spell:group("healing")
spell:vocation("monk", "exalted monk")
spell:id(273)
spell:cooldown(1000)
spell:groupCooldown(1000)
spell:level(80)
spell:mana(210)
spell:isSelfTarget(true)
spell:isAggressive(false)
spell:isPremium(false)
spell:needLearn(false)
spell:register()
