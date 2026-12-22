-- Spawn controlado do boss Mawhawk (uma instância por vez)
local config = {
    monsterName    = 'Mawhawk',
    bossPosition   = Position(33703, 32461, 7),
    centerPosition = Position(33703, 32461, 7),
    rangeX         = 50,
    rangeY         = 50
}

-- trava global simples para não rodar em paralelo se o script for re-carregado
_G.__MAWHAWK_LOCK = _G.__MAWHAWK_LOCK or false

local function bossIsAlive(centerPosition, rangeX, rangeY, bossName)
    local spectators = Game.getSpectators(centerPosition, false, false, rangeX, rangeX, rangeY, rangeY)
    for i = 1, #spectators do
        local spec = spectators[i]
        if spec:isMonster() and spec:getName() == bossName then
            return true
        end
    end
    return false
end

local mawhawk = GlobalEvent("mawhawk")
function mawhawk.onThink(interval, lastExecution)
    if _G.__MAWHAWK_LOCK then
        return true
    end
    _G.__MAWHAWK_LOCK = true

    -- já existe na área?
    if bossIsAlive(config.centerPosition, config.rangeX, config.rangeY, config.monsterName) then
        _G.__MAWHAWK_LOCK = false
        return true
    end

    -- cria boss (sem addEvent; broadcast direto é suficiente)
    Game.broadcastMessage('Beware! Mawhawk!', MESSAGE_EVENT_ADVANCE)
    local boss = Game.createMonster(config.monsterName, config.bossPosition, true, true)
    if boss and boss.setReward then
        boss:setReward(true)
    end

    _G.__MAWHAWK_LOCK = false
    return true
end

-- 14.399.999 ms ~ 4 horas (como já usava)
mawhawk:interval(14399999)
mawhawk:register()
