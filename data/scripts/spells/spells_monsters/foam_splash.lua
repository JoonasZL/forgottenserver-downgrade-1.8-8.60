local combat = Combat()
combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_ICEDAMAGE)
combat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_WATERSPLASH)
combat:setArea(createCombatArea({
	{ 0, 1, 0 },
	{ 1, 3, 1 },
	{ 0, 1, 0 },
}))

local combat2 = Combat()
combat2:setParameter(COMBAT_PARAM_TYPE, COMBAT_ICEDAMAGE)
combat2:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_WATERSPLASH)
combat2:setArea(createCombatArea({
	{ 0, 1, 1, 1, 0 },
	{ 1, 1, 0, 1, 1 },
	{ 1, 0, 2, 0, 1 },
	{ 1, 1, 0, 1, 1 },
	{ 0, 1, 1, 1, 0 },
}))

local combat3 = Combat()
combat3:setParameter(COMBAT_PARAM_TYPE, COMBAT_ICEDAMAGE)
combat3:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_WATERSPLASH)
combat3:setArea(createCombatArea({
	{ 0, 0, 0, 1, 1, 1, 0, 0, 0 },
	{ 0, 0, 1, 1, 1, 1, 1, 0, 0 },
	{ 0, 1, 1, 0, 0, 0, 1, 1, 0 },
	{ 1, 1, 0, 0, 0, 0, 0, 1, 1 },
	{ 1, 1, 0, 0, 2, 0, 0, 1, 1 },
	{ 1, 1, 0, 0, 0, 0, 0, 1, 1 },
	{ 0, 1, 1, 0, 0, 0, 1, 1, 0 },
	{ 0, 0, 1, 1, 1, 1, 1, 0, 0 },
	{ 0, 0, 0, 1, 1, 1, 0, 0, 0 },
}))

local spell = Spell("instant")

local combats = { combat, combat2, combat3 }

local function runSpell(cid, combatIndex, x, y, z)
	local creature = Creature(cid)
	local delayedCombat = combats[combatIndex]
	if creature and delayedCombat then
		delayedCombat:execute(creature, Variant(Position(x, y, z)))
	end
end

function spell.onCastSpell(creature, var)
	local position = creature:getPosition()
	addEvent(runSpell, 1000, creature:getId(), 1, position.x, position.y, position.z)
	addEvent(runSpell, 2000, creature:getId(), 2, position.x, position.y, position.z)
	addEvent(runSpell, 3000, creature:getId(), 3, position.x, position.y, position.z)
	return true
end

spell:name("foamsplash")
spell:words("###491")
spell:blockWalls(true)
spell:needDirection(false)
spell:needLearn(true)
spell:register()
