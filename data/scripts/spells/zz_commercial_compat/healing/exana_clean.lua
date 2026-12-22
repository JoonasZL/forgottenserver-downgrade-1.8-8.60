local elementalConditions = {
	CONDITION_POISON,
	CONDITION_FIRE,
	CONDITION_ENERGY,
	CONDITION_BLEEDING,
	CONDITION_DROWN,
	CONDITION_FREEZING,
	CONDITION_DAZZLED,
	CONDITION_CURSED,
}

local spell = Spell("instant")

function spell.onCastSpell(creature, variant)
	local removedCondition = false
	for _, condition in ipairs(elementalConditions) do
		if creature:removeCondition(condition) then
			removedCondition = true
		end
	end

	if removedCondition then
		creature:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
	end
	return true
end

spell:name("Exana Clean")
spell:words("exana clean")
spell:group("healing")
spell:id(5000)
spell:cooldown(3000)
spell:groupCooldown(1000)
spell:mana(350)
spell:isSelfTarget(true)
spell:isAggressive(false)
spell:isPremium(false)
spell:needLearn(false)
spell:register()
