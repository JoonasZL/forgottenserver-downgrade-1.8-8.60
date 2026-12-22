local ampResiMonsterSpawn = Event()

local function registerAmpResiMonster(monster)
    if monster and monster:isMonster() then
        monster:registerEvent("AmpResi_DmgHP")
        monster:registerEvent("AmpResi_DmgMP")
    end
end

function ampResiMonsterSpawn.onSpawn(monster, position, startup, artificial)
    registerAmpResiMonster(monster)
    return true
end

ampResiMonsterSpawn:register()

local ampResiMonsterStartup = GlobalEvent("AmpResiMonsterStartup")

function ampResiMonsterStartup.onStartup()
    if not Game or not Game.getMonsters then
        return true
    end

    for _, monster in ipairs(Game.getMonsters()) do
        registerAmpResiMonster(monster)
    end
    return true
end

ampResiMonsterStartup:register()
