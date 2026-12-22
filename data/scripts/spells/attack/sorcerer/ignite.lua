local function createCombat(damageType, missile, conditionType, effect, extraEffect)
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, damageType)
	combat:setParameter(COMBAT_PARAM_DISTANCEEFFECT, missile)
	if effect then
		combat:setParameter(COMBAT_PARAM_EFFECT, effect)
	end

	local condition = Condition(conditionType)
	condition:setParameter(CONDITION_PARAM_DELAYED, 1)
	condition:addDamage(25, 3000, -45)
	combat:addCondition(condition)
	if extraEffect then
		combat:setCallback(CallBackParam.TARGETCREATURE, function(_, target)
			target:getPosition():sendMagicEffect(extraEffect)
			return true
		end)
	end
	return combat
end

local combat = createCombat(COMBAT_FIREDAMAGE, CONST_ANI_FIRE, CONDITION_FIRE)
local stanceCombats = {
	[STANCE_MASTER_OF_THUNDER] = createCombat(COMBAT_ENERGYDAMAGE, 5, CONDITION_ENERGY, 331, 333),
	[STANCE_MASTER_OF_DECAY] = createCombat(COMBAT_DEATHDAMAGE, 11, CONDITION_CURSED, 332, 336),
}

local spell = Spell("instant")
function spell.onCastSpell(creature, variant)
	local player = creature:getPlayer()
	local selected = player and stanceCombats[player:getElementalStance()] or combat
	return selected:execute(creature, variant)
end

spell:group("attack")
spell:id(138)
spell:name("Ignite")
spell:words("utori flam")
spell:level(26)
spell:mana(30)
spell:isAggressive(true)
spell:range(3)
spell:needTarget(true)
spell:blockWalls(true)
spell:cooldown(2 * 1000)
spell:groupCooldown(2 * 1000)

spell:vocation("sorcerer;true", "master sorcerer;true")
spell:register()
