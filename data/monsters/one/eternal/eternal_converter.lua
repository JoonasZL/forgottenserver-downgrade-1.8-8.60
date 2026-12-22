local mType = Game.createMonsterType("Eternal Converter")
local monster = {}

monster.description = "an eternal converter"
monster.experience = 12800
monster.outfit = {
	lookType = 1623,
	lookHead = 0,
	lookBody = 0,
	lookLegs = 0,
	lookFeet = 0,
	lookAddons = 0,
	lookMount = 0
}

monster.health = 15000
monster.maxHealth = 15000
monster.race = "undead"
monster.corpse = 43567
monster.speed = 500
monster.manaCost = 0

monster.changeTarget = {
	interval = 4000,
	chance = 10
}

monster.flags = {
	summonable = false,
	attackable = true,
	hostile = true,
	convinceable = false,
	pushable = false,
	rewardBoss = false,
	illusionable = false,
	canPushItems = true,
	canPushCreatures = true,
	staticAttackChance = 90,
	targetDistance = 1,
	runHealth = 800,
	healthHidden = false,
	ignoreSpawnBlock = true,
	canWalkOnEnergy = false,
	canWalkOnFire = true,
	canWalkOnPoison = true
}

monster.light = {
	level = 0,
	color = 0
}

monster.voices = {

}

monster.loot = {
	{id = 3043, chance = 100000, maxCount = 1}, -- 1 crystal coin
	{id = 3043, chance = 75000, maxCount = 1},  -- 1 crystal coin
	{id = 3043, chance = 50000, maxCount = 2},  -- 2 crystal coins
	{id = 3043, chance = 25000, maxCount = 4}   -- 4 crystal coins
}

monster.attacks = {
	{ name ="melee", interval = 2000, chance = 100, minDamage = 0, maxDamage = -338 },
	{ name ="combat", interval = 2000, chance = 15, type = COMBAT_DEATHDAMAGE, minDamage = -188, maxDamage = -525, range = 7, radius = 4, shootEffect = CONST_ANI_SUDDENDEATH, effect = CONST_ME_MORTAREA, target = true },
	{ name ="combat", interval = 2000, chance = 18, type = COMBAT_FIREDAMAGE, minDamage = -188, maxDamage = -675, radius = 3, effect = CONST_ME_FIREAREA, target = false },
	{ name ="combat", interval = 2000, chance = 22, type = COMBAT_DEATHDAMAGE, minDamage = -188, maxDamage = -675, radius = 4, effect = CONST_ME_EXPLOSIONHIT, target = false },
	{ name ="combat", interval = 2000, chance = 24, type = COMBAT_FIREDAMAGE, minDamage = -188, maxDamage = -750, radius = 4, effect = CONST_ME_EXPLOSIONAREA, target = false },
	{ name ="combat", interval = 2000, chance = 10, type = COMBAT_DEATHDAMAGE, minDamage = -150, maxDamage = -863, length = 8, effect = CONST_ME_EXPLOSIONHIT, target = false },
}

monster.defenses = {
	defense = 100,
	armor = 100
}

monster.elements = {
	{ type = COMBAT_PHYSICALDAMAGE, percent = -20 },
	{ type = COMBAT_ENERGYDAMAGE, percent = -10 },
	{ type = COMBAT_EARTHDAMAGE, percent = 10 },
	{ type = COMBAT_FIREDAMAGE, percent = 25 },
	{ type = COMBAT_LIFEDRAIN, percent = 0 },
	{ type = COMBAT_MANADRAIN, percent = 0 },
	{ type = COMBAT_DROWNDAMAGE, percent = 0 },
	{ type = COMBAT_ICEDAMAGE, percent = 0 },
	{ type = COMBAT_HOLYDAMAGE , percent = 35 },
	{ type = COMBAT_DEATHDAMAGE , percent = -15 }
}

monster.immunities = {
	{ type = "paralyze", condition = true },
	{ type = "outfit", condition = false },
	{ type = "invisible", condition = true },
	{ type = "bleed", condition = false }
}

mType:register(monster)
