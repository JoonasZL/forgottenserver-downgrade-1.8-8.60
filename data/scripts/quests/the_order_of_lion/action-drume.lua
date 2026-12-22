-- Drume Battle Script (Drume spawns with commanders)

local config = {
    lionPosition = {
        Position(32444, 32512, 7),
        Position(32449, 32516, 7),
        Position(32444, 32520, 7),
        Position(32445, 32522, 7),
        Position(32446, 32524, 7),
    },
    usurperPosition = {
        Position(32450, 32520, 7),
        Position(32444, 32516, 7),
        Position(32445, 32518, 7),
        Position(32447, 32517, 7),
        Position(32448, 32512, 7)
    },
    firstPlayerPosition = Position(32457, 32508, 6),
    centerPosition = Position(32439, 32523, 7),
    exitPosition = Position(32453, 32503, 7),
    newPosition = Position(32453, 32510, 7),
    drumeSpawnPosition = Position(32439, 32523, 7),
    rangeX = 22,
    rangeY = 16,
    timeToKill = 15 -- minutos
}

local currentEvent = nil

local function RoomIsOccupied(centerPosition, rangeX, rangeY)
    local spectators = Game.getSpectators(centerPosition, false, true, rangeX, rangeX, rangeY, rangeY)
    return #spectators ~= 0
end

local function clearRoomDrume(centerPosition, rangeX, rangeY, resetGlobalStorage)
    local spectators = Game.getSpectators(centerPosition, false, false, rangeX, rangeX, rangeY, rangeY)
    for _, spectator in ipairs(spectators) do
        if spectator:isMonster() then
            spectator:remove()
        elseif spectator:isPlayer() then
            spectator:teleportTo(config.exitPosition)
            spectator:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Seu tempo acabou.")
        end
    end
    if Game.getStorageValue(resetGlobalStorage) == 1 then
        Game.setStorageValue(resetGlobalStorage, -1)
    end
    Game.setStorageValue(Storage.TheOrderOfTheLion.Drume.TotalLionCommanders, 0)
    Game.setStorageValue(Storage.TheOrderOfTheLion.Drume.TotalUsurperCommanders, 0)
    currentEvent = nil
end

local drumeAction = Action()
function drumeAction.onUse(player, item, fromPosition, target, toPosition, isHotkey)
    if player:getPosition() ~= config.firstPlayerPosition then
        return false
    end
    if RoomIsOccupied(config.centerPosition, config.rangeX, config.rangeY) then
        player:sendCancelMessage("Já há alguém na batalha.")
        player:getPosition():sendMagicEffect(CONST_ME_POFF)
        return true
    end

    local players = {}
    for x = config.firstPlayerPosition.x, config.firstPlayerPosition.x + 4 do
        local tempPos = Position(x, config.firstPlayerPosition.y, config.firstPlayerPosition.z)
        local tempTile = Tile(tempPos)
        if tempTile then
            local tempCreature = tempTile:getTopCreature()
            if tempCreature and tempCreature:isPlayer() then
                table.insert(players, tempCreature)
            end
        end
    end
    if #players == 0 then
        return false
    end

    for _, pi in ipairs(players) do
        local timer = pi:getStorageValue(Storage.TheOrderOfTheLion.Drume.Timer)
        if timer > os.time() then
            player:sendCancelMessage("Alguém do seu time já lutou na batalha nas últimas 20 horas.")
            player:getPosition():sendMagicEffect(CONST_ME_POFF)
            return true
        end
    end

    local spectators = Game.getSpectators(config.centerPosition, false, false, config.rangeX, config.rangeX, config.rangeY, config.rangeY)
    for _, creature in ipairs(spectators) do
        if creature:isMonster() then
            creature:remove()
        end
    end

    local totalLion, totalUsurper = 0, 0
    for _, pos in ipairs(config.lionPosition) do
        if Game.createMonster("lion commander", pos) then
            totalLion = totalLion + 1
        end
    end
    for _, pos in ipairs(config.usurperPosition) do
        if Game.createMonster("usurper commander", pos) then
            totalUsurper = totalUsurper + 1
        end
    end

    local drume = Game.createMonster("Drume", config.drumeSpawnPosition)
    if drume then
        config.drumeSpawnPosition:sendMagicEffect(CONST_ME_TELEPORT)
        for _, pi in ipairs(players) do
            pi:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Drume, o líder, apareceu! Derrote-o!")
        end
    else
        player:sendCancelMessage("Erro ao criar o monstro Drume.")
        return true
    end

    for _, pi in ipairs(players) do
        pi:setStorageValue(Storage.TheOrderOfTheLion.Drume.Timer, os.time() + (20 * 60 * 60))
        pi:teleportTo(config.newPosition)
        pi:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Vocês têm " .. config.timeToKill .. " minutos para derrotar os comandantes e o Drume.")
    end

    if currentEvent then
        stopEvent(currentEvent)
    end
    currentEvent = addEvent(clearRoomDrume, config.timeToKill * 60 * 1000, config.centerPosition, config.rangeX, config.rangeY, Storage.TheOrderOfTheLion.Drume.Timer)
    config.newPosition:sendMagicEffect(CONST_ME_TELEPORT)
    toPosition:sendMagicEffect(CONST_ME_POFF)
    Game.setStorageValue(Storage.TheOrderOfTheLion.Drume.TotalLionCommanders, totalLion)
    Game.setStorageValue(Storage.TheOrderOfTheLion.Drume.TotalUsurperCommanders, totalUsurper)
    return true
end
drumeAction:aid(59601)
drumeAction:register()
