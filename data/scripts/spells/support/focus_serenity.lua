local spell = Spell("instant")

function spell.onCastSpell(creature, var)
	creature:setHarmony(5)
	creature:setSereneCooldown(7000)
	creature:setSerene(true)
	creature:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)

	creature:clearSpellCooldowns(true)

	return true
end

spell:group("support")
spell:id(281)
spell:name("Focus Serenity")
spell:words("utamo tio")
spell:level(150)
spell:mana(500)
spell:isPremium(false)
spell:needLearn(false)
spell:groupCooldown(2 * 1000)
spell:cooldown(10 * 60 * 1000)
spell:vocation("monk", "exalted monk")
spell:register()
