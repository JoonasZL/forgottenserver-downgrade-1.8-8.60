-- data/monster/dungeon_sparkion.lua

local mType = Game.createMonsterType("Dungeon Sparkion Medium")
local monster = {}

monster.description = "an dungeon sparkion medium"
monster.experience = 15000
monster.outfit = {
  lookType = 877, lookHead = 0, lookBody = 0, lookLegs = 0,
  lookFeet = 0, lookAddons = 0, lookMount = 0
}

-- nível (ok, já validado)
mType:minLevel(8)
mType:maxLevel(12)

-- >>> SKULL via MonsterType (use o enum global) <<<
-- valores: SKULL_NONE, SKULL_YELLOW, SKULL_GREEN, SKULL_WHITE, SKULL_RED, SKULL_BLACK, SKULL_ORANGE
mType:skull(SKULL_YELLOW)

monster.health = 15000
monster.maxHealth = 15000
monster.race = "venom"
monster.corpse = 23388
monster.speed = 151
monster.manaCost = 0

monster.changeTarget = { interval = 2000, chance = 15 }

monster.flags = {
  summonable = false, attackable = true, hostile = true, convinceable = false,
  pushable = false, rewardBoss = false, illusionable = false,
  canPushItems = true, canPushCreatures = true, staticAttackChance = 90,
  targetDistance = 1, runHealth = 0, healthHidden = false, ignoreSpawnBlock = true,
  canWalkOnEnergy = false, canWalkOnFire = false, canWalkOnPoison = false
}

monster.light = { level = 1, color = 0 }

monster.voices = {
  interval = 5000, chance = 10,
  {text = "Zzing!", yell = false},
  {text = "Frizzle!", yell = false}
}

monster.loot = {
  {id = 3043, chance = 100000, maxCount = 1},
  {id = 3043, chance = 75000,  maxCount = 1},
  {id = 3043, chance = 50000,  maxCount = 2},
  {id = 3043, chance = 25000,  maxCount = 4}
}

monster.attacks = {
  {name ="melee",  interval = 2000, chance = 100, minDamage = 0,   maxDamage = -300},
  {name ="combat", interval = 2000, chance = 20,  type = COMBAT_PHYSICALDAMAGE,
    minDamage = -188, maxDamage = -300, length = 6, spread = 3,
    effect = CONST_ME_GROUNDSHAKER, target = false},
  {name ="combat", interval = 2000, chance = 25,  type = COMBAT_ENERGYDAMAGE,
    minDamage = -150, maxDamage = -300, range = 5,
    shootEffect = CONST_ANI_ENERGYBALL, effect = CONST_ME_ENERGYHIT, target = true},
  {name ="condition",
    condition = {type = CONDITION_ENERGY, interval = 2000, chance = 20, minDamage = -225, maxDamage = -450},
    range = 6, radius = 4, shootEffect = CONST_ANI_ENERGY, effect = CONST_ME_PURPLEENERGY, target = true}
}

monster.defenses = {
  defense = 40, armor = 40,
  {name = "speed",  interval = 2000, chance = 10, speedChange = 400,
    effect = CONST_ME_MAGIC_RED, target = false, duration = 6000},
  {name = "combat", interval = 2000, chance = 5,  type = COMBAT_HEALING,
    minDamage = 50, maxDamage = 180, effect = CONST_ME_MAGIC_BLUE, target = false}
}

monster.elements = {
  {type = COMBAT_PHYSICALDAMAGE, percent =  5},
  {type = COMBAT_ENERGYDAMAGE,   percent = 90},
  {type = COMBAT_EARTHDAMAGE,    percent = -15},
  {type = COMBAT_FIREDAMAGE,     percent = 15},
  {type = COMBAT_LIFEDRAIN,      percent =  0},
  {type = COMBAT_MANADRAIN,      percent =  0},
  {type = COMBAT_DROWNDAMAGE,    percent =  0},
  {type = COMBAT_ICEDAMAGE,      percent = 70},
  {type = COMBAT_HOLYDAMAGE,     percent =  5},
  {type = COMBAT_DEATHDAMAGE,    percent =  5}
}

monster.immunities = {
  {type = "paralyze",  condition = true},
  {type = "outfit",    condition = false},
  {type = "invisible", condition = true},
  {type = "bleed",     condition = false}
}

mType:register(monster)
