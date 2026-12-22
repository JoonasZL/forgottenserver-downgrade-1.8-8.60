local mType = Game.createMonsterType("Quest Ice Dragon")

local monster = {}

monster.description = "a quest ice dragon"
monster.experience = 5000
monster.outfit = {
    lookType = 248,
    lookHead = 0,
    lookBody = 94,
    lookLegs = 82,
    lookFeet = 79,
    lookAddons = 0,
    lookMount = 0
}

monster.health = 6000
monster.maxHealth = 6000
monster.race = "undead"
monster.speed = 250
monster.manaCost = 0
monster.corpse = 7342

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
    staticAttackChance = 90,
    targetDistance = 1,
    runHealth = 0,
    healthHidden = false,
    canWalkOnEnergy = true,
    canWalkOnFire = true,
    canWalkOnPoison = true
}

monster.light = {
    level = 0,
    color = 0
}

monster.voices = {
    interval = 5000,
    chance = 10,
    voices = {
        {text = "GRRRRR!", yell = true}
    }
}

monster.immunities = {
    {type = "paralyze", condition = true},
    {type = "invisible", condition = true},
    {type = "outfit", condition = false},
    {type = "drunk", condition = true},
    {type = "bleed", condition = false}
}

monster.elements = {
    {type = COMBAT_PHYSICALDAMAGE, percent = 0},
    {type = COMBAT_ICEDAMAGE, percent = -50}, -- Fraco a gelo
    {type = COMBAT_FIREDAMAGE, percent = 50}, -- Forte contra fogo
    {type = COMBAT_DEATHDAMAGE, percent = 20}
}

monster.attacks = {
	{name ="melee", interval = 2000, chance = 100, skill = 78, attack = 50},
	{name = "speed", chance = 18, interval = 2000, speed = -400, range = 7, length = 7, radius = 4, effect = CONST_ME_ICETORNADO, target = true, duration = 20000},
	{name ="combat", interval = 2000, chance = 15, type = COMBAT_ICEDAMAGE, minDamage = -50, maxDamage = -120, range = 7, radius = 3, effect = CONST_ME_ICETORNADO, target = false},
	{name = "speed", chance = 12, interval = 2000, speed = -400, length = 7, spread = 3, effect = CONST_ME_ICEATTACK, target = false, duration = 20000},
	{name ="combat", interval = 2000, chance = 12, type = COMBAT_LIFEDRAIN, minDamage = -150, maxDamage = -380, length = 8, spread = 3, effect = CONST_ME_POFF, target = false}
}

monster.defenses = {
	defense = 35,
	armor = 22,
	{name ="combat", interval = 2000, chance = 16, type = COMBAT_HEALING, minDamage = 150, maxDamage = 200, effect = CONST_ME_MAGIC_BLUE, target = false}
}

monster.loot = {
    {id = 2148, chance = 100000, maxCount = 100}, -- gold
    {id = 7588, chance = 3000}, -- strong health potion
    {id = 7402, chance = 1200}, -- icy war hammer
    {id = 2497, chance = 800} -- dragon scale mail
}

mType:register(monster)
