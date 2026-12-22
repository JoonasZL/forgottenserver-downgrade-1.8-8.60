local function callback(player, level, magicLevel)
	local min = (level / 5) + (magicLevel * 1.4) + 8
	local max = (level / 5) + (magicLevel * 2.2) + 14
	return -min, -max
end

local function createCombat(damageType, effect, missile, extraEffect)
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, damageType)
	combat:setParameter(COMBAT_PARAM_EFFECT, effect)
	combat:setParameter(COMBAT_PARAM_DISTANCEEFFECT, missile)
	combat:setCallback(CallBackParam.LEVELMAGICVALUE, callback)
	if extraEffect then
		combat:setCallback(CallBackParam.TARGETCREATURE, function(_, target)
			target:getPosition():sendMagicEffect(extraEffect)
			return true
		end)
	end
	return combat
end

local combat = createCombat(COMBAT_FIREDAMAGE, CONST_ME_FIREATTACK, CONST_ANI_FIRE)
local stanceCombats = {
	[STANCE_MASTER_OF_THUNDER] = createCombat(COMBAT_ENERGYDAMAGE, 331, 5, 333),
	[STANCE_MASTER_OF_DECAY] = createCombat(COMBAT_DEATHDAMAGE, 332, 11, 336),
}

local spell = Spell("instant")
function spell.onCastSpell(creature, variant)
	local player = creature:getPlayer()
	local selected = player and stanceCombats[player:getElementalStance()] or combat
	return selected:execute(creature, variant)
end

spell:group("attack")
spell:id(111)
spell:name("Flame Strike")
spell:words("exori flam")
spell:level(14)
spell:mana(20)
spell:isPremium(true)
spell:range(3)
spell:needCasterTargetOrDirection(true)
spell:blockWalls(true)
spell:cooldown(2 * 1000)
spell:groupCooldown(2 * 1000)
spell:needLearn(false)
spell:vocation("sorcerer", "master sorcerer", "druid", "elder druid")
spell:register()
