local function callback(player, level, magicLevel)
	local min = (level / 5) + (magicLevel * 9) + 50
	local max = (level / 5) + (magicLevel * 13) + 75
	return -min, -max
end

local function createCombat(damageType, effect)
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, damageType)
	combat:setParameter(COMBAT_PARAM_EFFECT, effect)
	combat:setArea(createCombatArea(AREA_CIRCLE6X6))
	combat:setCallback(CallBackParam.LEVELMAGICVALUE, callback)
	return combat
end

local combat = createCombat(COMBAT_ENERGYDAMAGE, CONST_ME_BIGCLOUDS)
local stanceCombats = {
	[STANCE_MASTER_OF_FLAMES] = createCombat(COMBAT_FIREDAMAGE, 339),
	[STANCE_MASTER_OF_DECAY] = createCombat(COMBAT_DEATHDAMAGE, 340),
}

local spell = Spell("instant")
function spell.onCastSpell(creature, variant)
	local player = creature:getPlayer()
	local selected = player and stanceCombats[player:getElementalStance()] or combat
	return selected:execute(creature, variant)
end

spell:group("attack")
spell:id(117)
spell:name("Rage of the Skies")
spell:words("exevo gran mas vis")
spell:level(55)
spell:mana(600)
spell:isPremium(true)
spell:isSelfTarget(true)
spell:cooldown(1 * 1500)
spell:groupCooldown(2 * 1000)
spell:needLearn(false)
spell:vocation("sorcerer", "master sorcerer")
spell:register()
