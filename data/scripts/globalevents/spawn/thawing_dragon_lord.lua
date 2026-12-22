-- Spawn controlado do boss Thawing Dragon Lord (uma instância por vez)
local config = {
    monsterName    = 'Thawing Dragon Lord',
    bossPosition   = Position(33361, 31316, 5),
    centerPosition = Position(33361, 31316, 5),
    rangeX         = 50,
    rangeY         = 50
}

-- trava global simples para não rodar em paralelo se o script for re-carregado
_G.__TDL_LOCK = _G.__TDL_LOCK or false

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

local thawingDragonLord = GlobalEvent("thawing dragon lord")
function thawingDragonLord.onThink(interval, lastExecution)
    if _G.__TDL_LOCK then
        return true
    end
    _G.__TDL_LOCK = true

    -- já existe na área?
    if bossIsAlive(config.centerPosition, config.rangeX, config.rangeY, config.monsterName) then
        _G.__TDL_LOCK = false
        return true
    end

    local boss = Game.createMonster(config.monsterName, config.bossPosition, true, true)
    if boss and boss.setReward then
        boss:setReward(true)
    end

    _G.__TDL_LOCK = false
    return true
end

-- 900.000 ms = 15 minutos (como já usava)
thawingDragonLord:interval(900000)
thawingDragonLord:register()
