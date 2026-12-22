local function callback(player, level, magicLevel)
	local min = (level / 5) + (magicLevel * 9) + 50
	local max = (level / 5) + (magicLevel * 13) + 75
	return -min, -max
end

local function createCombat(damageType, effect)
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, damageType)
	combat:setParameter(COMBAT_PARAM_EFFECT, effect)
	combat:setArea(createCombatArea(AREA_CIRCLE5X5))
	combat:setCallback(CallBackParam.LEVELMAGICVALUE, callback)
	return combat
end

local combat = createCombat(COMBAT_FIREDAMAGE, CONST_ME_FIREAREA)
local stanceCombats = {
	[STANCE_MASTER_OF_THUNDER] = createCombat(COMBAT_ENERGYDAMAGE, 337),
	[STANCE_MASTER_OF_DECAY] = createCombat(COMBAT_DEATHDAMAGE, 338),
}

local spell = Spell("instant")
function spell.onCastSpell(creature, variant)
	local player = creature:getPlayer()
	local selected = player and stanceCombats[player:getElementalStance()] or combat
	return selected:execute(creature, variant)
end

spell:group("attack")
spell:id(114)
spell:name("Hell's Core")
spell:words("exevo gran mas flam")
spell:level(60)
spell:mana(1100)
spell:isPremium(true)
spell:isSelfTarget(true)
spell:cooldown(2 * 1000)
spell:groupCooldown(2 * 1000)
spell:needLearn(false)
spell:vocation("sorcerer", "master sorcerer")
spell:register()
