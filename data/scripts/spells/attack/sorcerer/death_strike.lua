local function callback(player, level, magicLevel)
	local min = (level / 5) + (magicLevel * 1.4) + 8
	local max = (level / 5) + (magicLevel * 2.2) + 14
	return -min, -max
end

local function createCombat(damageType, effect, missile)
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, damageType)
	combat:setParameter(COMBAT_PARAM_EFFECT, effect)
	combat:setParameter(COMBAT_PARAM_DISTANCEEFFECT, missile)
	combat:setCallback(CallBackParam.LEVELMAGICVALUE, callback)
	return combat
end

local combat = createCombat(COMBAT_DEATHDAMAGE, CONST_ME_MORTAREA, CONST_ANI_DEATH)
local stanceCombats = {
	[STANCE_MASTER_OF_FLAMES] = createCombat(COMBAT_FIREDAMAGE, 334, 4),
	[STANCE_MASTER_OF_THUNDER] = createCombat(COMBAT_ENERGYDAMAGE, 335, 5),
}

local spell = Spell("instant")
function spell.onCastSpell(creature, variant)
	local player = creature:getPlayer()
	local selected = player and stanceCombats[player:getElementalStance()] or combat
	return selected:execute(creature, variant)
end

spell:group("attack")
spell:id(101)
spell:name("Death Strike")
spell:words("exori mort")
spell:level(16)
spell:mana(20)
spell:isPremium(true)
spell:range(3)
spell:needCasterTargetOrDirection(true)
spell:blockWalls(true)
spell:cooldown(2 * 1000)
spell:groupCooldown(2 * 1000)
spell:needLearn(false)
spell:vocation("sorcerer", "master sorcerer")
spell:register()
