local mType = Game.createMonsterType("O Emperium do Castelo")
local monster = {}

monster.description = "o Emperium do Castelo"
monster.experience = 0
monster.outfit = { lookTypeEx = 52466 }

monster.health = 1000000
monster.maxHealth = 1000000
monster.race = "undead"
monster.corpse = 0
monster.speed = 0
monster.manaCost = 0

monster.changeTarget = { interval = 2000, chance = 0 }

monster.flags = {
  summonable = false,
  attackable = true,
  hostile = false,
  convinceable = false,
  pushable = false,
  rewardBoss = false,
  illusionable = false,
  canPushItems = false,
  canPushCreatures = false,
  staticAttackChance = 0,
  targetDistance = 0,
  runHealth = 0,
  healthHidden = false,
  isBlockable = false,
  canWalkOnEnergy = true,
  canWalkOnFire = true,
  canWalkOnPoison = true
}

monster.light = { level = 5, color = 30 }

monster.voices = {
  interval = 10000,
  chance = 15,
  {text = "O Emperium pulsa com energia!", yell = false},
  {text = "O poder do castelo se manifesta!", yell = false},
  {text = "Defendam o coração do castelo!", yell = false},
}

monster.loot = {}

monster.defenses = {
  defense = 1000,
  armor = 1000,
}

monster.elements = {
  {type = COMBAT_PHYSICALDAMAGE, percent = 0},
  {type = COMBAT_ENERGYDAMAGE,  percent = 0},
  {type = COMBAT_EARTHDAMAGE,   percent = 0},
  {type = COMBAT_FIREDAMAGE,    percent = 0},
  {type = COMBAT_LIFEDRAIN,     percent = 100},
  {type = COMBAT_MANADRAIN,     percent = 100},
  {type = COMBAT_DROWNDAMAGE,   percent = 100},
  {type = COMBAT_ICEDAMAGE,     percent = 0},
  {type = COMBAT_HOLYDAMAGE,    percent = 0},
  {type = COMBAT_DEATHDAMAGE,   percent = 0}
}

monster.immunities = {
  {type = "paralyze",  condition = true},
  {type = "outfit",    condition = true},
  {type = "invisible", condition = true},
  {type = "bleed",     condition = true},
  {type = "drunk",     condition = true}
}

monster.events = {
    "CastleImperium"
}

mType:register(monster)
