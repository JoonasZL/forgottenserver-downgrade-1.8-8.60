local mType = Game.createMonsterType("Arbaziloth")
local monster = {}

monster.name = "Arbaziloth"
monster.description = "Arbaziloth"
monster.experience = 500000
monster.outfit = {
	lookType = 1798,
	lookHead = 0,
	lookBody = 0,
	lookLegs = 0,
	lookFeet = 0,
	lookAddons = 0,
	lookMount = 0,
}

monster.bosstiary = {
	bossRaceId = 2594,
	bossRace = RARITY_ARCHFOE,
}

monster.health = 1080000
monster.maxHealth = 1080000
monster.race = "undead"
monster.corpse = 50029
monster.speed = 160
monster.manaCost = 0

monster.changeTarget = {
	interval = 4000,
	chance = 10,
}

monster.strategiesTarget = {
	nearest = 80,
	health = 10,
	damage = 10,
}

monster.flags = {
	summonable = false,
	attackable = true,
	hostile = true,
	convinceable = false,
	pushable = false,
	rewardBoss = true,
	illusionable = false,
	canPushItems = true,
	canPushCreatures = true,
	staticAttackChance = 90,
	targetDistance = 1,
	runHealth = 0,
	healthHidden = false,
	isBlockable = false,
	canWalkOnEnergy = true,
	canWalkOnFire = true,
	canWalkOnPoison = true,
}

monster.light = {
	level = 0,
	color = 0,
}

monster.voices = {
	interval = 5000,
	chance = 10,
	{ text = "I am superior!", yell = false },
	{ text = "You are mad to challange a demon prince!", yell = false },
	{ text = "You can't stop me or my plans!", yell = false },
	{ text = "Pesky humans!", yell = false },
	{ text = "This insolence!", yell = false },
	{ text = "Nobody can stop me!", yell = false },
	{ text = "All will have to bow to me!", yell = false },
	{ text = "With this power I can crush everyone!", yell = false },
	{ text = "All that energy is mine!", yell = false },
	{ text = "Face the power of hell!", yell = false },
	{ text = "AHHH! THE POWER!!", yell = true },
}

monster.loot = {
	{ name = "crystal coin", chance = 5000, minCount = 1, maxCount = 3 },
	{ name = "platinum coin", chance = 5000, minCount = 50, maxCount = 100 },
	{ name = "crystal coin", chance = 3500, minCount = 11, maxCount = 20 },
	{ name = "crystal coin", chance = 3000, minCount = 2, maxCount = 15 },
	{ name = "crystal coin", chance = 2900, maxCount = 6 },
	{ name = "crystal coin", chance = 3000, minCount = 20, maxCount = 40 },
	{ name = "crystal coin", chance = 3500, minCount = 10, maxCount = 20 },
	{ name = "crystal coin", chance = 2900, minCount = 5, maxCount = 10 },
	{ name = "crystal coin", chance = 3500, minCount = 2, maxCount = 14 },
	{ name = "blue gem", chance = 2900, maxCount = 2 },
	{ id = 3039, chance = 2500, maxCount = 2 }, -- red gem
	{ name = "yellow gem", chance = 2000, maxCount = 2 },
	{ id = 6299, chance = 1900 }, -- death ring
	{ name = "devil helmet", chance = 1800 },
	{ name = "fire axe", chance = 1700 },
	{ name = "fire sword", chance = 1600 },
	{ name = "giant sword", chance = 1500 },
	{ name = "gold ring", chance = 1400 },
	{ name = "golden sickle", chance = 1300 },
	{ name = "ice rapier", chance = 1200 },
	{ id = 3052, chance = 1150 }, -- life ring
	{ name = "magma legs", chance = 1050 },
	{ id = 3048, chance = 1890 }, -- might ring
	{ name = "platinum amulet", chance = 1000 },
	{ name = "purple tome", chance = 1000 },
	{ id = 3098, chance = 1300 }, -- ring of healing
	{ name = "silver amulet", chance = 1000 },
	{ name = "skull staff", chance = 1000 },
	{ name = "spellweaver's robe", chance = 1300 },
	{ name = "stone skin amulet", chance = 900 },
	{ name = "strange helmet", chance = 1000 },
	{ name = "underworld rod", chance = 1600 },
	{ name = "wand of inferno", chance = 1600 },
	{ name = "arbaziloth shoulder piece", chance = 900 },
	{ name = "demon shield", chance = 900 },
	{ name = "demonbone amulet", chance = 900 },
	{ name = "demonrage sword", chance = 900 },
	{ name = "giant amethyst", chance = 900 },
	{ name = "giant emerald", chance = 900 },
	{ name = "giant ruby", chance = 900 },
	{ name = "giant sapphire", chance = 900 },
	{ name = "golden legs", chance = 900 },
	{ name = "magic plate armor", chance = 900 },
	{ name = "demon claws", chance = 100 }, -- first addon fiend slayer
	{ id = 50061, chance = 100 }, -- demon skull second addon fiend slayer
	{ name = "demon in a green box", chance = 90 }, -- primal demonosaur mount
	{ name = "inferniarch arbalest", chance = 100 },
	{ name = "inferniarch battleaxe", chance = 100 },
	{ name = "inferniarch blade", chance = 100 },
	{ name = "inferniarch bow", chance = 100 },
	-- { name = "inferniarch claws", chance = 100 }, -- monk item, not implemented
	{ name = "inferniarch flail", chance = 100 },
	{ name = "inferniarch greataxe", chance = 100 },
	{ name = "inferniarch rod", chance = 100 },
	{ name = "inferniarch slayer", chance = 100 },
	{ name = "inferniarch wand", chance = 100 },
	{ name = "inferniarch warhammer", chance = 100 },
	{ name = "maliceforged helmet", chance = 100 },
	{ name = "hellstalker visor", chance = 100 },
	{ name = "dreadfire headpiece", chance = 100 },
	{ name = "demonfang mask", chance = 100 },
	-- { name = "demon mengu", chance = 300 }, -- monk item, not implemented
}

monster.attacks = {
	{ name = "melee", interval = 2000, chance = 100, minDamage = 500, maxDamage = -790 },
	{ name = "combat", interval = 2000, chance = 20, type = COMBAT_DEATHDAMAGE, minDamage = -400, maxDamage = -750, radius = 7, effect = CONST_ME_MORTAREA, target = false },
	{ name = "combat", interval = 2000, chance = 20, type = COMBAT_DEATHDAMAGE, minDamage = -400, maxDamage = -1150, radius = 3, effect = CONST_ME_SMALLCLOUDS, target = false },
	{ name = "combat", interval = 2000, chance = 10, type = COMBAT_DEATHDAMAGE, minDamage = -400, maxDamage = -750, length = 5, spread = 3, effect = CONST_ME_MORTAREA, target = false },
	{ name = "combat", interval = 2000, chance = 20, type = COMBAT_DEATHDAMAGE, minDamage = -500, maxDamage = -1450, radius = 3, effect = CONST_ME_GROUNDSHAKER, target = false },
	{ name = "combat", interval = 2000, chance = 20, type = COMBAT_ENERGYDAMAGE, minDamage = -1000, maxDamage = -1500, radius = 4, effect = 170, target = false },
	{ name = "combat", interval = 2000, chance = 20, type = COMBAT_ENERGYDAMAGE, minDamage = -700, maxDamage = -1500, radius = 1, effect = 49, target = false },
	{ name = "combat", interval = 2000, chance = 10, type = COMBAT_LIFEDRAIN, minDamage = -1300, maxDamage = -1490, length = 6, spread = 0, effect = 6, target = false }, --CONST_ME_YELLOWSMOKE
}

monster.defenses = {
	defense = 100,
	armor = 100,
	mitigation = 2.18,
	{ name = "combat", interval = 1000, chance = 10, type = COMBAT_HEALING, minDamage = 1100, maxDamage = 2000, effect = CONST_ME_MAGIC_BLUE, target = false },
}

monster.elements = {
	{ type = COMBAT_PHYSICALDAMAGE, percent = 30 },
	{ type = COMBAT_ENERGYDAMAGE, percent = 0 },
	{ type = COMBAT_EARTHDAMAGE, percent = 0 },
	{ type = COMBAT_FIREDAMAGE, percent = 15 },
	{ type = COMBAT_LIFEDRAIN, percent = 0 },
	{ type = COMBAT_MANADRAIN, percent = 0 },
	{ type = COMBAT_DROWNDAMAGE, percent = 0 },
	{ type = COMBAT_ICEDAMAGE, percent = 20 },
	{ type = COMBAT_HOLYDAMAGE, percent = 0 },
	{ type = COMBAT_DEATHDAMAGE, percent = 20 },
}

monster.immunities = {
	{ type = "paralyze", condition = true },
	{ type = "outfit", condition = true },
	{ type = "invisible", condition = true },
	{ type = "bleed", condition = true },
}

mType:register(monster)
