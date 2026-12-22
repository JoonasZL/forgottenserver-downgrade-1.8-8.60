local mType = Game.createMonsterType("Ferumbras Vip")
local monster = {}

monster.description = "ferumbras vip"
monster.experience = 10000
monster.outfit = {
	lookType = 229,
	lookHead = 0,
	lookBody = 0,
	lookLegs = 0,
	lookFeet = 0,
	lookAddons = 0,
	lookMount = 0
}

monster.health = 10000
monster.maxHealth = 10000
monster.race = "venom"
monster.corpse = 6078
monster.speed = 460
monster.manaCost = 0

monster.changeTarget = {
	interval = 5000,
	chance = 8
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
	runHealth = 2500,
	healthHidden = false,
	ignoreSpawnBlock = true,
	canWalkOnEnergy = false,
	canWalkOnFire = false,
	canWalkOnPoison = false
}

monster.light = {
	level = 0,
	color = 0
}

monster.summon = {
	maxSummons = 0,
	summons = {
		{name = "Demon", chance = 12, interval = 3000, count = 4}
	}
}

monster.voices = {
	interval = 5000,
	chance = 10,
	{text = "NO ONE WILL STOP ME THIS TIME!", yell = true},
	{text = "THE POWER IS MINE!", yell = true},
	{text = "I returned from death and you dream about defeating me?", yell = false},
	{text = "Witness the first seconds of my eternal world domination!", yell = false},
	{text = "Even in my weakened state I will crush you all!", yell = false}
}

monster.loot = {
	{id = 5903, chance = 1000}, -- ferumbras' hat
	{id = 3031, chance = 98000, maxCount = 184}, -- gold coin
	{id = 9058, chance = 7500, maxCount = 2}, -- gold ingot
	{id = 3422, chance = 200}, -- great shield
	{id = 8075, chance = 200}, -- spellbook of lost souls
	{id = 3360, chance = 2400}, -- golden armor
	{id = 3364, chance = 200}, -- golden legs
	{id = 8074, chance = 2200}, -- spellbook of mind control
	{id = 8040, chance = 2200}, -- velvet mantle
	{id = 821, chance = 20000}, -- magma legs
	{id = 3010, chance = 1800}, -- emerald bangle
	{id = 823, chance = 1800}, -- glacier kilt
	{id = 8090, chance = 1800}, -- spellbook of dark mysteries
	{id = 812, chance = 1800}, -- terra legs
	{id = 8102, chance = 1600}, -- emerald sword
	{id = 7405, chance = 1600}, -- havoc blade
	{id = 7451, chance = 16000}, -- shadow sceptre
	{id = 3032, chance = 16000, maxCount = 100}, -- small emerald
	{id = 281, chance = 1400, maxCount = 5}, -- giant shimmering pearl (green)
	{id = 282, chance = 1400, maxCount = 5}, -- giant shimmering pearl (brown)
	{id = 3366, chance = 1400}, -- magic plate armor
	{id = 3414, chance = 1400}, -- mastermind shield
	
}

monster.attacks = {
	{name ="melee", interval = 2000, chance = 100, minDamage = 0, maxDamage = -350},
	{name ="combat", interval = 2000, chance = 20, type = COMBAT_MANADRAIN, minDamage = -500, maxDamage = -700, range = 7, effect = CONST_ME_MAGIC_RED, target = false},
	-- fire
	{name ="condition", condition = {type = CONDITION_FIRE, interval = 3000, chance = 20, minDamage = -500, maxDamage = -600}, range = 7, radius = 7, shootEffect = CONST_ANI_FIRE, effect = CONST_ME_FIREAREA, target = true}
}

monster.defenses = {
	defense = 120,
	armor = 100,
	{name ="combat", interval = 2000, chance = 10, type = COMBAT_HEALING, minDamage = 900, maxDamage = 1500, effect = CONST_ME_MAGIC_GREEN, target = false},
	{name ="invisible", interval = 4000, chance = 20, effect = CONST_ME_MAGIC_BLUE}
}

monster.elements = {
	{type = COMBAT_PHYSICALDAMAGE, percent = 0},
	{type = COMBAT_ENERGYDAMAGE, percent = 100},
	{type = COMBAT_EARTHDAMAGE, percent = 100},
	{type = COMBAT_FIREDAMAGE, percent = 90},
	{type = COMBAT_LIFEDRAIN, percent = 100},
	{type = COMBAT_MANADRAIN, percent = 0},
	{type = COMBAT_DROWNDAMAGE, percent = 0},
	{type = COMBAT_ICEDAMAGE, percent = 0},
	{type = COMBAT_HOLYDAMAGE , percent = 20},
	{type = COMBAT_DEATHDAMAGE , percent = 0}
}

monster.immunities = {
	{type = "paralyze", condition = true},
	{type = "outfit", condition = false},
	{type = "invisible", condition = true},
	{type = "bleed", condition = false}
}

mType:register(monster)
