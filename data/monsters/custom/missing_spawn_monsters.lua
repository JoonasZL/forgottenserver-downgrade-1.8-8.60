local missingSpawns = {
	["Magician Mage"] = { lookType = 130, health = 900, experience = 650, race = "blood", corpse = 6080, distance = 4, damage = 160 },
	["Coronavirus"] = { lookType = 284, health = 700, experience = 500, race = "venom", corpse = 5963, distance = 1, damage = 120 },
	["Gosma"] = { lookType = 105, health = 650, experience = 450, race = "venom", corpse = 5963, distance = 1, damage = 115 },
	["Dungeon Sparkion"] = { lookType = 877, health = 1200, experience = 900, race = "energy", corpse = 8967, distance = 1, damage = 180 },
	["Gama Bunta"] = { lookType = 73, health = 1000, experience = 750, race = "blood", corpse = 6080, distance = 1, damage = 170 },
	["Abobora Demoniaca"] = { lookType = 292, health = 850, experience = 650, race = "undead", corpse = 8968, distance = 1, damage = 150 },
	["Unholy Soul"] = { lookType = 48, health = 1000, experience = 800, race = "undead", corpse = 5993, distance = 1, damage = 170 },
	["Bill Gates"] = { lookType = 128, health = 750, experience = 550, race = "blood", corpse = 6080, distance = 4, damage = 130 },
	["Armenius"] = { lookType = 68, health = 550, experience = 500, race = "undead", corpse = 6006, distance = 1, damage = 110 },
	["Rei Ragnar"] = { lookType = 134, health = 1800, experience = 1200, race = "blood", corpse = 6080, distance = 1, damage = 230 },
	["The Headsplitter"] = { lookType = 68, health = 2200, experience = 1800, race = "blood", corpse = 6006, distance = 1, damage = 260 },
}

for name, data in pairs(missingSpawns) do
	local mType = Game.createMonsterType(name)
	local monster = {}

	monster.name = name
	monster.description = "a " .. name:lower()
	monster.experience = data.experience
	monster.outfit = {
		lookType = data.lookType,
		lookHead = 0,
		lookBody = 0,
		lookLegs = 0,
		lookFeet = 0,
		lookAddons = 0,
		lookMount = 0,
	}

	monster.health = data.health
	monster.maxHealth = data.health
	monster.race = data.race
	monster.corpse = data.corpse
	monster.speed = 120
	monster.manaCost = 0

	monster.changeTarget = {
		interval = 4000,
		chance = 10,
	}

	monster.strategiesTarget = {
		nearest = 100,
	}

	monster.flags = {
		summonable = false,
		attackable = true,
		hostile = true,
		convinceable = false,
		pushable = false,
		rewardBoss = false,
		illusionable = true,
		canPushItems = true,
		canPushCreatures = true,
		staticAttackChance = 90,
		targetDistance = data.distance,
		runHealth = 0,
		healthHidden = false,
		isBlockable = false,
		canWalkOnEnergy = false,
		canWalkOnFire = false,
		canWalkOnPoison = data.race == "venom",
	}

	monster.light = {
		level = 0,
		color = 0,
	}

	monster.voices = {
		interval = 5000,
		chance = 8,
		{ text = name .. "!", yell = false },
	}

	monster.loot = {
		{ name = "gold coin", chance = 80000, maxCount = 70 },
		{ name = "platinum coin", chance = 18000, maxCount = 6 },
	}

	monster.attacks = {
		{ name = "melee", interval = 2000, chance = 100, minDamage = 0, maxDamage = -data.damage },
	}

	if data.distance > 1 then
		monster.attacks[#monster.attacks + 1] = { name = "combat", interval = 2000, chance = 35, type = COMBAT_ENERGYDAMAGE, minDamage = 0, maxDamage = -math.floor(data.damage * 0.8), range = data.distance, shootEffect = CONST_ANI_ENERGY, target = true }
	end

	monster.defenses = {
		defense = 25,
		armor = 18,
		mitigation = 0.30,
	}

	monster.elements = {
		{ type = COMBAT_PHYSICALDAMAGE, percent = 0 },
		{ type = COMBAT_ENERGYDAMAGE, percent = 0 },
		{ type = COMBAT_EARTHDAMAGE, percent = data.race == "venom" and 40 or 0 },
		{ type = COMBAT_FIREDAMAGE, percent = data.race == "undead" and -10 or 0 },
		{ type = COMBAT_LIFEDRAIN, percent = 0 },
		{ type = COMBAT_MANADRAIN, percent = 0 },
		{ type = COMBAT_DROWNDAMAGE, percent = 0 },
		{ type = COMBAT_ICEDAMAGE, percent = 0 },
		{ type = COMBAT_HOLYDAMAGE, percent = data.race == "undead" and -10 or 0 },
		{ type = COMBAT_DEATHDAMAGE, percent = data.race == "undead" and 30 or 0 },
	}

	monster.immunities = {
		{ type = "paralyze", condition = false },
		{ type = "outfit", condition = false },
		{ type = "invisible", condition = false },
		{ type = "bleed", condition = false },
	}

	mType:register(monster)
end
