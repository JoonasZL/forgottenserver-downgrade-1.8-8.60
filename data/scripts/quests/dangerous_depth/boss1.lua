local config = {
    [57243] = {
        bossName = 'The Duke Of The Depths', -- Boss name
        bossPos = Position(33711, 32302, 15), -- Boss Position
        centerPos = Position(33711, 32302, 15), -- Center Position
        newPos = Position(33711, 32309, 15), -- Where to teleport player when entering the room
        exitPos = Position(33275, 32318, 15), -- Exit Position
        rangeX = 20, -- Range in X
        rangeY = 20, -- Range in Y
        time = 10, -- Time in minutes to remove the player
        timer = 10002, -- Timer storage key (numeric, for cooldown)
    }
}

local kroazurRoom = MoveEvent()

function kroazurRoom.onStepIn(creature, item, position, fromPosition)
    local player = creature:getPlayer()
    if not player then
        return
    end

    local room = config[item.actionid]
    if not room then
        return
    end

    -- Exit portal handling
    if player:getPosition() == Position(33275, 32318, 15) then
        position:sendMagicEffect(CONST_ME_TELEPORT)
        player:teleportTo(room.exitPos)
        player:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
        return true
    end

    -- Time-based access check (Cooldown timer)
    if player:getStorageValue(room.timer) > os.time() then
        local timeremaining = player:getStorageValue(room.timer) - os.time()

        if timeremaining > 0 then
            local horasRestantes = math.floor(timeremaining / 3600)
            local minutosRestantes = math.floor((timeremaining % 3600) / 60)
            local segundosRestantes = timeremaining % 60
            local message = "You have to wait to challenge this enemy again, wait"
            if horasRestantes > 0 then
                message = message .. string.format(' %d hours', horasRestantes)
            end
            if minutosRestantes > 0 then
                message = message .. string.format(' %d minutes', minutosRestantes)
            end
            if segundosRestantes > 0 then
                message = message .. string.format(' %d seconds', segundosRestantes)
            end

            player:sendCancelMessage(message .. '.')
        end

        position:sendMagicEffect(CONST_ME_TELEPORT)
        player:teleportTo(fromPosition, true)
        player:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
        return true
    end

    -- Room Occupied check (if the boss is already being fought)
    if roomIsOccupied(room.bossPos, room.rangeX, room.rangeY) then
        position:sendMagicEffect(CONST_ME_TELEPORT)
        player:teleportTo(fromPosition, true)
        player:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
        player:say('Someone is fighting against the boss! You need to wait a while.', TALKTYPE_MONSTER_SAY)
        return true
    end

    -- Clear the room and spawn the boss monster
    clearRoom(room.bossPos, room.rangeX, room.rangeY, fromPosition)
    local monster = Game.createMonster(room.bossName, room.bossPos, true, true)
    if not monster then
        return true
    end

    position:sendMagicEffect(CONST_ME_TELEPORT)
    player:teleportTo(room.newPos)
    player:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
    player:say('You have ten minutes to kill and loot this boss, else you will lose that chance and be kicked out.', TALKTYPE_MONSTER_SAY)
    
    -- Set the timer for the next entry
    addEvent(clearBossRoom, 60 * room.time * 1000, player.uid, room.centerPos, room.rangeX, room.rangeY, room.exitPos)
    player:setStorageValue(room.timer, os.time() + 20 * 3600)  -- Set timer for the next available entry (20 hours)

    return true
end

kroazurRoom:type("stepin")
kroazurRoom:aid(57243)
kroazurRoom:register()
