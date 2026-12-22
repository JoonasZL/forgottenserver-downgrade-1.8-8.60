-- harmony loses (spender)

local combatPhysical = Combat()
combatPhysical:setParameter(COMBAT_PARAM_TYPE, COMBAT_PHYSICALDAMAGE)
combatPhysical:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_WHITE_TIGERCLASH)

local combatEnergy = Combat()
combatEnergy:setParameter(COMBAT_PARAM_TYPE, COMBAT_ENERGYDAMAGE)
combatEnergy:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_PINK_TIGERCLASH)

local combatEarth = Combat()
combatEarth:setParameter(COMBAT_PARAM_TYPE, COMBAT_EARTHDAMAGE)
combatEarth:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_GREEN_TIGERCLASH)

function onGetFormulaValues(player, skill, weaponDamage, attackFactor)
	local basePower = 62
	local attackValue = calculateAttackValue(player, skill, weaponDamage)
	local spellFactor = 1.0
	local total = (basePower * attackValue) / 100 + (spellFactor * attackValue)
	total = total * (1 + getHarmonyBonus(player) / 100)
	return -total * 0.9, -total * 1.1
end

onGetFormulaValuesEnergy = onGetFormulaValues
onGetFormulaValuesEarth = onGetFormulaValues
onGetFormulaValuesPhysical = onGetFormulaValues

combatPhysical:setCallback(CALLBACK_PARAM_SKILLVALUE, "onGetFormulaValuesPhysical")
combatEnergy:setCallback(CALLBACK_PARAM_SKILLVALUE, "onGetFormulaValuesEnergy")
combatEarth:setCallback(CALLBACK_PARAM_SKILLVALUE, "onGetFormulaValuesEarth")

local combatTypes = {
	["physical"] = combatPhysical,
	["energy"] = combatEnergy,
	["earth"] = combatEarth,
}

local spell = Spell("instant")

function spell.onCastSpell(creature, var)
	local combat = combatTypes[creature:getMonkElementalBond()] or combatPhysical

	if not combat:execute(creature, var) then
		return false
	end

	local player = creature:getPlayer()
	local party = player and player:getParty()
	if not party then
		return true
	end

	local position, instanceId = player:getPosition(), player:getInstanceId()
	local target, lowestHealthPercent = nil, 100
	for _, member in ipairs(party:getMembers()) do
		local memberPosition = member:getPosition()
		if member:getInstanceId() == instanceId and memberPosition.z == position.z and position:getDistance(memberPosition) <= 7 then
			local healthPercent = member:getHealth() * 100 / member:getMaxHealth()
			if healthPercent < lowestHealthPercent then
				target, lowestHealthPercent = member, healthPercent
			end
		end
	end

	if target then
		local level, magicLevel = player:getLevel(), player:getMagicLevel(COMBAT_HEALING)
		local minHeal = math.floor(level / 5 + magicLevel * 3.5 + 20)
		local maxHeal = math.floor(level / 5 + magicLevel * 5 + 30)
		target:addHealth(math.random(minHeal, maxHeal))
		target:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE, instanceId)
	end

	return true
end

spell:group("attack")
spell:id(293)
spell:name("Devastating Knockout")
spell:words("exori gran nia")
spell:castSound(SOUND_EFFECT_TYPE_SPELL_DEVASTATING_KNOCKOUT)
spell:level(125)
spell:mana(210)
spell:range(1)
spell:harmony(true)
spell:isPremium(true)
spell:needTarget(true)
spell:blockWalls(true)
spell:needWeapon(false)
spell:cooldown(8 * 1000) -- Live balance (2026-09-01)
spell:groupCooldown(2 * 1000)

spell:vocation("monk;true", "exalted monk;true")
spell:register()
