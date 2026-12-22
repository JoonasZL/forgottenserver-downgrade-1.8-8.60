local config = {
    bossName = "Sir Nictros",
    bossName2 = "Sir Baeloc",
    requiredLevel = 250, -- 250
    timeToFightAgain = 20, -- hours
    timeToDefeatBoss = 20, -- minutes

    playerPositions = {
        {pos = Position(33424, 31413, 13), teleport = Position(33423, 31448, 13), effect = CONST_ME_TELEPORT},
        {pos = Position(33425, 31413, 13), teleport = Position(33423, 31448, 13), effect = CONST_ME_TELEPORT},
        {pos = Position(33426, 31413, 13), teleport = Position(33423, 31448, 13), effect = CONST_ME_TELEPORT},
        {pos = Position(33427, 31413, 13), teleport = Position(33423, 31448, 13), effect = CONST_ME_TELEPORT},
        {pos = Position(33428, 31413, 13), teleport = Position(33423, 31448, 13), effect = CONST_ME_TELEPORT}
    },

    boss1Position = Position(33427, 31428, 13),
    boss2Position = Position(33422, 31428, 13),

    specPos = {
        from = Position(33414, 31426, 13),
        to   = Position(33433, 31450, 13)
    },

    exit = Position(33290, 32474, 9),
    storage = Storage.Quest.U12_20.GraveDanger.Bosses.BaelocNictrosTimer
}

local baelocNictrosLever = Action()

function baelocNictrosLever.onUse(player, item, fromPosition, target, toPosition, isHotkey)
    -- só o player posicionado no 1º tile pode puxar
    if config.playerPositions[1].pos ~= player:getPosition() then
        return false
    end

    local spec = Spectators()
    spec:setOnlyPlayer(false)
    spec:setRemoveDestination(config.exit)
    spec:setCheckPosition(config.specPos)
    spec:check()
    if LegacyBossRoom.isOccupied(config.specPos) then
        player:say("There's someone fighting with " .. config.bossName .. ".", TALKTYPE_MONSTER_SAY)
        return true
    end

    local lever = Lever()
    lever:setPositions(config.playerPositions)
    lever:setCondition(function(creature)
        if not creature or not creature:isPlayer() then
            return true
        end

        if creature:getLevel() < config.requiredLevel then
            creature:sendTextMessage(MESSAGE_EVENT_ADVANCE,
                "All the players need to be level " .. config.requiredLevel .. " or higher.")
            return false
        end

        if creature:getStorageValue(config.storage) > os.time() then
            local info = lever:getInfoPositions()
            for _, v in pairs(info) do
                local p = v.creature
                if p and p:isPlayer() then
                    p:sendTextMessage(
                        MESSAGE_EVENT_ADVANCE,
                        "You or a member in your team have to wait " .. config.timeToFightAgain ..
                        " hours to face " .. config.bossName .. " again!"
                    )
                    if p:getStorageValue(config.storage) > os.time() then
                        p:getPosition():sendMagicEffect(CONST_ME_POFF)
                    end
                end
            end
            return false
        end
        return true
    end)

    lever:checkPositions()
    if not lever:checkConditions() then
        return true
    end

    -- limpar arena e criar bosses
    spec:removeMonsters()
    local m1 = Game.createMonster(config.bossName,  config.boss1Position, true, true)
    local m2 = Game.createMonster(config.bossName2, config.boss2Position, true, true)
    if m1 then m1:registerEvent("SirNictrosThink") end
    if m2 then m2:registerEvent("SirBaelocThink") end
    -- se algum falhou, aborta
    if not m1 or not m2 then
		if m1 then m1:remove() end
		if m2 then m2:remove() end
        return true
    end

    -- teleportar time e gravar cooldown
    lever:teleportPlayers()
    lever:setStorageAllPlayers(config.storage, os.time() + config.timeToFightAgain * 3600)
    LegacyBossRoom.start(config.specPos, config.exit, { m1, m2 }, config.bossName .. " e " .. config.bossName2)

    -- mover Nictros 5s depois (reobtendo por id)
    local bossId = m1:getId()
    addEvent(function()
        local boss = Monster(bossId)
        if boss then
            boss:teleportTo(Position(33427, 31436, 13))
        end
    end, 5 * 1000)

    -- guardar apenas os IDs do time inicial
    return true
end

baelocNictrosLever:uid(61000)
baelocNictrosLever:register()
