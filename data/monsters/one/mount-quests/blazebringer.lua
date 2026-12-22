local mType = Game.createMonsterType("Blazebringer")
local monster = {}

monster.description = "a Blazebringer"
monster.experience = 5
monster.outfit = {
    lookType = 376,
    lookHead = 0,
    lookBody = 0,
    lookLegs = 0,
    lookFeet = 0,
    lookAddons = 0,
    lookMount = 0
}

monster.health = 20
monster.maxHealth = 20
monster.race = "blood"
monster.corpse = 5964
monster.speed = 134
monster.manaCost = 200

monster.changeTarget = {
    interval = 4000,
    chance = 0
}

mType:register(monster)
