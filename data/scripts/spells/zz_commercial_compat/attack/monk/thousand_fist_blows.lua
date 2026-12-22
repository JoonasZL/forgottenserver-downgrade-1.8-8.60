-- harmony gain (builder)
-- Thousand Fist Blows (Monk) id 301 - Vocation Adjustment
-- Crosshair/target spell: needTarget + setArea so the engine resolves the
-- target creature and applies a burst (AREA_CIRCLE3X3, matches client radius 3)
-- centered on the target's tile, hitting the target and its surroundings.
-- Physical monk-fist damage with weapon-elemental-bond conversion
-- (physical/energy/earth) like Mystic Repulse / Flurry of Blows.
-- Builder: grants 1 harmony per cast (creature:addHarmony(1)).

local AREA = AREA_CIRCLE2X2

local combatPhysical = Combat()
combatPhysical:setParameter(COMBAT_PARAM_TYPE, COMBAT_PHYSICALDAMAGE)
combatPhysical:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_THOUSAND_FIST_PHYSICAL)
combatPhysical:setArea(createCombatArea(AREA))

local combatEnergy = Combat()
combatEnergy:setParameter(COMBAT_PARAM_TYPE, COMBAT_ENERGYDAMAGE)
combatEnergy:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_THOUSAND_FIST_ENERGY)
combatEnergy:setArea(createCombatArea(AREA))

local combatEarth = Combat()
combatEarth:setParameter(COMBAT_PARAM_TYPE, COMBAT_EARTHDAMAGE)
combatEarth:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_THOUSAND_FIST_EARTH)
combatEarth:setArea(createCombatArea(AREA))

function onGetFormulaValues(player, skill, weaponDamage, attackFactor)
	local basePower = 62 -- client id 301 mean: 62
	local attackValue = calculateAttackValue(player, skill, weaponDamage)
	local spellFactor = 0.8
	local total = (basePower * attackValue) / 100 + (spellFactor * attackValue)
	return -total * 0.9, -total * 1.5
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
	creature:addHarmony(1)
	return true
end

spell:group("attack")
spell:id(301)
spell:name("Thousand Fist Blows")
spell:words("exori mas amp pug")
spell:castSound(SOUND_EFFECT_TYPE_SPELL_FLURRY_OF_BLOWS)
spell:level(120)
spell:mana(145)
spell:isPremium(true)
spell:isAggressive(true)
spell:range(7)
spell:needPosition(true) -- cast at the clicked tile (cursor/crosshair); var is VARIANT_POSITION
spell:blockWalls(true)
spell:needWeapon(false)
spell:needLearn(false)
spell:cooldown(2 * 1000) -- Live balance (2026-09-01)
spell:groupCooldown(2 * 1000)

spell:vocation("monk;true", "exalted monk;true")
spell:register()
