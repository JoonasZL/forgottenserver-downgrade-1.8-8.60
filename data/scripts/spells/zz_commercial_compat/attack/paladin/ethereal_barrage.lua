-- Ethereal Barrage (Paladin) - Vocation Adjustment
-- Physical burst at the selected tile. Distance is explicit so the formula
-- stays tied to the vocation even when the engine selects another weapon skill.

local combat = Combat()
combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_PHYSICALDAMAGE)
combat:setParameter(COMBAT_PARAM_EFFECT, 320)
combat:setParameter(COMBAT_PARAM_DISTANCEEFFECT, CONST_ANI_ETHEREALSPEAR)
combat:setParameter(COMBAT_PARAM_BLOCKARMOR, 1)
combat:setArea(createCombatArea(AREA_CIRCLE2X2))

-- Use the existing coefficients and weapon/ammo attack. The level callback
-- avoids the weapon's automatic secondary damage in the skill callback.
function onGetEtherealBarrageDamage(player, level)
	local skill = player:getEffectiveSkillLevel(SKILL_DISTANCE)
	local attack = player:getWeaponAttackValue()
	local levelTotal = level / 5
	local min = ((2 * skill + attack / 2500) * 1.50) + levelTotal + 8
	local max = ((2 * skill + attack / 1875) * 2.80) + levelTotal + 14
	return -min, -max
end

combat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetEtherealBarrageDamage")

local spell = Spell("instant")

function spell.onCastSpell(creature, var)
	-- needPosition: var is the clicked tile (cursor/crosshair); the area is cast there.
	return combat:execute(creature, var)
end

spell:group("attack")
spell:id(303)
spell:name("Ethereal Barrage")
spell:words("exori dir moe")
spell:castSound(SOUND_EFFECT_TYPE_SPELL_STRONG_ETHEREAL_SPEAR)
spell:impactSound(SOUND_EFFECT_TYPE_SPELL_STRONG_ETHEREAL_SPEAR)
spell:level(60)
spell:mana(135)
spell:isPremium(true)
spell:isAggressive(true)
spell:range(9)
spell:needPosition(true) -- cast at the clicked tile (cursor/crosshair); var is VARIANT_POSITION
spell:blockWalls(true)
spell:needLearn(false)
spell:cooldown(2 * 1000)
spell:groupCooldown(2 * 1000)

spell:vocation("paladin;true", "royal paladin;true")
spell:register()
