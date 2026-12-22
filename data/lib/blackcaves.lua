-- data/lib/blackcaves.lua
-- Sistema Black Caves: configuração e funções principais.

blackCaves = {
    storages = {
        cave   = 51500,
        time   = 51501, -- epoch de expiração
        inCave = 51502,
    },

    config = {
        useCore      = true,
        caveDuration    = 10800, -- cada elixir adiciona 3 horas
        maxCaveDuration = 43200, -- limite acumulado: 12 horas
        shopItemId   = 51606,
        leverItemId  = 9110,

        -- Entrada por fogo azul, igual ao Cave Exclusiva.
        entranceItemId = 54133, -- mystic flame usada no mapa

        caveStats   = true,
        debugEnabled = false,

        timeLeftMessageInCave =
            "Seu tempo na %s terminou e você foi retirado da área.",

        timeLeftMessageOutOfCave =
            "Seu tempo na %s terminou enquanto você estava fora.",
    },

    caves = {
        [40501] = {gStor=83501, gStorName=83601, gStorTime=83701, caveName="Black Cave 1",  enterPos=Position(20674,20098,5)},
        [40502] = {gStor=83502, gStorName=83602, gStorTime=83702, caveName="Black Cave 2",  enterPos=Position(20052,19984,7)},
        [40503] = {gStor=83503, gStorName=83603, gStorTime=83703, caveName="Black Cave 3",  enterPos=Position(19990,19971,7)},
        [40504] = {gStor=83504, gStorName=83604, gStorTime=83704, caveName="Black Cave 4",  enterPos=Position(20298,20088,7)},
        [40505] = {gStor=83505, gStorName=83605, gStorTime=83705, caveName="Black Cave 5",  enterPos=Position(20099,20030,7)},
        [40506] = {gStor=83506, gStorName=83606, gStorTime=83706, caveName="Black Cave 6",  enterPos=Position(20198,19956,7)},
        [40507] = {gStor=83507, gStorName=83607, gStorTime=83707, caveName="Black Cave 7",  enterPos=Position(20422,19950,7)},
        [40508] = {gStor=83508, gStorName=83608, gStorTime=83708, caveName="Black Cave 8",  enterPos=Position(20545,19964,7)},
        [40509] = {gStor=83509, gStorName=83609, gStorTime=83709, caveName="Black Cave 9",  enterPos=Position(20729,19950,7)},
        [40510] = {gStor=83510, gStorName=83610, gStorTime=83710, caveName="Black Cave 10", enterPos=Position(20884,19959,7)},
        [40511] = {gStor=83511, gStorName=83611, gStorTime=83711, caveName="Black Cave 11", enterPos=Position(20475,20111,7)},
        [40512] = {gStor=83512, gStorName=83612, gStorTime=83712, caveName="Black Cave 12", enterPos=Position(19964,20103,7)},
        [40513] = {gStor=83513, gStorName=83613, gStorTime=83713, caveName="Black Cave 13", enterPos=Position(20099,20115,7)},
        [40514] = {gStor=83514, gStorName=83614, gStorTime=83714, caveName="Black Cave 14", enterPos=Position(20200,20071,7)},
        [40515] = {gStor=83515, gStorName=83615, gStorTime=83715, caveName="Black Cave 15", enterPos=Position(20793,20125,7)},
        [40516] = {gStor=83516, gStorName=83616, gStorTime=83716, caveName="Black Cave 16", enterPos=Position(20674,20098,2)},
        [40517] = {gStor=83517, gStorName=83617, gStorTime=83717, caveName="Black Cave 17", enterPos=Position(20052,19984,4)},
        [40518] = {gStor=83518, gStorName=83618, gStorTime=83718, caveName="Black Cave 18", enterPos=Position(19990,19971,4)},
        [40519] = {gStor=83519, gStorName=83619, gStorTime=83719, caveName="Black Cave 19", enterPos=Position(20298,20088,4)},
        [40520] = {gStor=83520, gStorName=83620, gStorTime=83720, caveName="Black Cave 20", enterPos=Position(20099,20030,4)},
        [40521] = {gStor=83521, gStorName=83621, gStorTime=83721, caveName="Black Cave 21", enterPos=Position(20198,19956,4)},
        [40522] = {gStor=83522, gStorName=83622, gStorTime=83722, caveName="Black Cave 22", enterPos=Position(20422,19950,4)},
        [40523] = {gStor=83523, gStorName=83623, gStorTime=83723, caveName="Black Cave 23", enterPos=Position(20545,19964,4)},
        [40524] = {gStor=83524, gStorName=83624, gStorTime=83724, caveName="Black Cave 24", enterPos=Position(20729,19950,4)},
        [40525] = {gStor=83525, gStorName=83625, gStorTime=83725, caveName="Black Cave 25", enterPos=Position(20884,19959,4)},
        [40526] = {gStor=83526, gStorName=83626, gStorTime=83726, caveName="Black Cave 26", enterPos=Position(20475,20111,4)},
        [40527] = {gStor=83527, gStorName=83627, gStorTime=83727, caveName="Black Cave 27", enterPos=Position(19964,20103,4)},
        [40528] = {gStor=83528, gStorName=83628, gStorTime=83728, caveName="Black Cave 28", enterPos=Position(20099,20115,4)},
        [40529] = {gStor=83529, gStorName=83629, gStorTime=83729, caveName="Black Cave 29", enterPos=Position(20200,20071,4)},
        [40530] = {gStor=83530, gStorName=83630, gStorTime=83730, caveName="Black Cave 30", enterPos=Position(20793,20125,4)},
    }
}

local function safeNumber(value)
    value = tonumber(value)
    if not value or value < 0 then
        return 0
    end
    return value
end

local function debugFormat(message, ...)
    if select("#", ...) == 0 then
        return tostring(message)
    end

    local ok, formatted = pcall(string.format, tostring(message), ...)
    if ok then
        return formatted
    end

    return tostring(message)
end

function blackCaves.getTimeString(seconds)
    seconds = math.max(0, math.floor(tonumber(seconds) or 0))

    local hours = math.floor(seconds / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    local secs = seconds % 60

    return string.format("%02d:%02d:%02d", hours, minutes, secs)
end

function blackCaves.isDebug()
    return blackCaves.config.debugEnabled == true
end

function blackCaves.setDebug(enabled)
    blackCaves.config.debugEnabled = enabled == true

    print(
        "[BlackCaves][DEBUG] "
        .. (blackCaves.config.debugEnabled and "ON" or "OFF")
    )
end

function blackCaves.debug(message, ...)
    if not blackCaves.isDebug() then
        return
    end

    print("[BlackCaves][DEBUG] " .. debugFormat(message, ...))
end

function blackCaves.getCavesID()
    local ids = {}

    for caveId in pairs(blackCaves.caves) do
        ids[#ids + 1] = caveId
    end

    table.sort(ids)
    return ids
end

function blackCaves.getOwnerName(guid)
    guid = safeNumber(guid)
    if guid <= 0 then
        return "Desconhecido"
    end

    for _, onlinePlayer in ipairs(Game.getPlayers()) do
        if onlinePlayer:getGuid() == guid then
            return onlinePlayer:getName()
        end
    end

    local query = db.storeQuery(
        "SELECT `name` FROM `players` WHERE `id` = "
        .. math.floor(guid)
        .. " LIMIT 1"
    )

    if not query then
        return "Desconhecido"
    end

    local name = result.getString(query, "name")
    result.free(query)

    if not name or name == "" then
        return "Desconhecido"
    end

    return name
end

function blackCaves.findOwnedCave(player)
    if not player then
        return 0, 0
    end

    local now = os.time()
    local guid = player:getGuid()

    for _, caveId in ipairs(blackCaves.getCavesID()) do
        local cave = blackCaves.caves[caveId]
        local owner = safeNumber(Game.getStorageValue(cave.gStor))
        local expireAt = safeNumber(Game.getStorageValue(cave.gStorTime))

        if owner == guid and expireAt > now then
            return caveId, expireAt
        end
    end

    local storedCaveId = safeNumber(
        player:getStorageValue(blackCaves.storages.cave)
    )
    local storedExpireAt = safeNumber(
        player:getStorageValue(blackCaves.storages.time)
    )

    if storedCaveId > 0
        and blackCaves.caves[storedCaveId]
        and storedExpireAt > now then
        return storedCaveId, storedExpireAt
    end

    return 0, 0
end

function blackCaves.clearGlobalCave(caveId)
    local cave = blackCaves.caves[caveId]
    if not cave then
        return false
    end

    Game.setStorageValue(cave.gStor, 0)
    Game.setStorageValue(cave.gStorName, 0)
    Game.setStorageValue(cave.gStorTime, 0)
    return true
end

function blackCaves.clearPlayerCave(player)
    if not player then
        return false
    end

    player:setStorageValue(blackCaves.storages.cave, 0)
    player:setStorageValue(blackCaves.storages.time, 0)
    player:setStorageValue(blackCaves.storages.inCave, 0)
    return true
end

function blackCaves.scheduleRemoval(guid, caveId, expireAt)
    local delay = math.max(0, (safeNumber(expireAt) - os.time()) * 1000)

    blackCaves.debug(
        "scheduleRemoval: guid=%d caveId=%d expireAt=%d delayMs=%d",
        safeNumber(guid),
        safeNumber(caveId),
        safeNumber(expireAt),
        delay
    )

    addEvent(blackCaves.doRemoveCave, delay, guid, caveId)
end

function blackCaves.setCaveTo(player, caveId)
    local cave = blackCaves.caves[caveId]
    if not player or not cave then
        blackCaves.debug(
            "setCaveTo invalido: player=%s caveId=%s",
            player and player:getName() or "nil",
            tostring(caveId)
        )
        return false
    end

    if not Tile(cave.enterPos) then
        player:sendCancelMessage(
            "A entrada interna desta Black Cave não existe no mapa."
        )

        blackCaves.debug(
            "Destino inexistente: caveId=%d pos=%d,%d,%d",
            caveId,
            cave.enterPos.x,
            cave.enterPos.y,
            cave.enterPos.z
        )
        return false
    end

    local now = os.time()
    local guid = player:getGuid()

    local ownedCaveId, ownedExpireAt = blackCaves.findOwnedCave(player)
    if ownedCaveId > 0 and ownedExpireAt > now then
        local ownedCave = blackCaves.caves[ownedCaveId]

        player:sendTextMessage(
            MESSAGE_EVENT_ADVANCE,
            "Você já possui a "
            .. ownedCave.caveName
            .. ". Ela acaba em "
            .. blackCaves.getTimeString(ownedExpireAt - now)
            .. "."
        )
        return false
    end

    local owner = safeNumber(Game.getStorageValue(cave.gStor))
    local expireAt = safeNumber(Game.getStorageValue(cave.gStorTime))

    if owner > 0 and expireAt > now then
        player:sendTextMessage(
            MESSAGE_EVENT_ADVANCE,
            "Esta Black Cave ja esta ocupada por "
            .. blackCaves.getOwnerName(owner)
            .. " por mais "
            .. blackCaves.getTimeString(expireAt - now)
            .. "."
        )
        return false
    end

    -- Limpa uma ocupação expirada antes de reutilizar a cave.
    if owner > 0 or expireAt > 0 then
        blackCaves.clearGlobalCave(caveId)
    end

    local newExpireAt = now + blackCaves.config.caveDuration

    Game.setStorageValue(cave.gStor, guid)
    -- gStorName permanece numérica para compatibilidade com este core.
    Game.setStorageValue(cave.gStorName, 0)
    Game.setStorageValue(cave.gStorTime, newExpireAt)

    player:setStorageValue(blackCaves.storages.cave, caveId)
    player:setStorageValue(blackCaves.storages.time, newExpireAt)
    player:setStorageValue(blackCaves.storages.inCave, 1)

    local teleported = player:teleportTo(cave.enterPos, true)
    if not teleported then
        blackCaves.clearGlobalCave(caveId)
        blackCaves.clearPlayerCave(player)

        player:sendCancelMessage(
            "Não foi possível entrar nesta Black Cave."
        )
        return false
    end

    player:getPosition():sendMagicEffect(CONST_ME_TELEPORT)

    player:sendTextMessage(
        MESSAGE_EVENT_ADVANCE,
        "Você agora tem acesso à "
        .. cave.caveName
        .. " por "
        .. blackCaves.getTimeString(blackCaves.config.caveDuration)
        .. "."
    )

    blackCaves.scheduleRemoval(guid, caveId, newExpireAt)

    blackCaves.debug(
        "Cave concedida: player=%s guid=%d caveId=%d expireAt=%d",
        player:getName(),
        guid,
        caveId,
        newExpireAt
    )

    return true
end


function blackCaves.extendCaveTime(player, caveId)
    local cave = blackCaves.caves[caveId]
    if not player or not cave then
        blackCaves.debug(
            "extendCaveTime invalido: player=%s caveId=%s",
            player and player:getName() or "nil",
            tostring(caveId)
        )
        return false
    end

    local now = os.time()
    local guid = player:getGuid()
    local owner = safeNumber(Game.getStorageValue(cave.gStor))
    local expireAt = safeNumber(Game.getStorageValue(cave.gStorTime))

    if owner ~= guid or expireAt <= now then
        player:sendCancelMessage(
            "Você não possui esta Black Cave ativa."
        )

        blackCaves.debug(
            "Extensao negada: player=%s guid=%d caveId=%d owner=%d expireAt=%d now=%d",
            player:getName(),
            guid,
            caveId,
            owner,
            expireAt,
            now
        )
        return false
    end

    local remaining = math.max(0, expireAt - now)
    local addTime = blackCaves.config.caveDuration
    local maxTime = blackCaves.config.maxCaveDuration

    -- Cada elixir precisa adicionar as 3 horas completas.
    -- Se ultrapassar 12 horas, ele não é consumido.
    if remaining + addTime > maxTime then
        local availableAfter = math.max(0, maxTime - addTime)

        player:sendTextMessage(
            MESSAGE_EVENT_ADVANCE,
            "Esta cave pode acumular no maximo "
            .. blackCaves.getTimeString(maxTime)
            .. ". Tempo atual: "
            .. blackCaves.getTimeString(remaining)
            .. ". Use outro elixir quando o tempo estiver em "
            .. blackCaves.getTimeString(availableAfter)
            .. " ou menos."
        )

        blackCaves.debug(
            "Extensao bloqueada pelo limite: player=%s caveId=%d restante=%d adicionar=%d maximo=%d",
            player:getName(),
            caveId,
            remaining,
            addTime,
            maxTime
        )
        return false
    end

    local newExpireAt = expireAt + addTime
    local newRemaining = newExpireAt - now

    Game.setStorageValue(cave.gStorTime, newExpireAt)

    player:setStorageValue(blackCaves.storages.cave, caveId)
    player:setStorageValue(blackCaves.storages.time, newExpireAt)

    player:sendTextMessage(
        MESSAGE_EVENT_ADVANCE,
        "Foram adicionadas "
        .. blackCaves.getTimeString(addTime)
        .. " a "
        .. cave.caveName
        .. ". Novo tempo restante: "
        .. blackCaves.getTimeString(newRemaining)
        .. "."
    )

    player:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)

    blackCaves.debug(
        "Tempo estendido: player=%s guid=%d caveId=%d expireAtAntigo=%d expireAtNovo=%d restanteNovo=%d",
        player:getName(),
        guid,
        caveId,
        expireAt,
        newExpireAt,
        newRemaining
    )

    -- Não cria outro evento aqui.
    -- O evento já agendado no tempo antigo executará e, ao detectar
    -- que a expiração foi ampliada, reagendará para o novo horário.
    return true
end

function blackCaves.doRemoveCave(guid, caveId)
    guid = safeNumber(guid)

    local cave = blackCaves.caves[caveId]
    if not cave then
        blackCaves.debug(
            "doRemoveCave: caveId invalido %s",
            tostring(caveId)
        )
        return false
    end

    local now = os.time()
    local owner = safeNumber(Game.getStorageValue(cave.gStor))
    local expireAt = safeNumber(Game.getStorageValue(cave.gStorTime))

    blackCaves.debug(
        "doRemoveCave: guid=%d caveId=%d owner=%d expireAt=%d now=%d",
        guid,
        caveId,
        owner,
        expireAt,
        now
    )

    if owner ~= guid then
        return false
    end

    if expireAt > now then
        blackCaves.scheduleRemoval(guid, caveId, expireAt)
        return false
    end

    local player = nil

    for _, onlinePlayer in ipairs(Game.getPlayers()) do
        if onlinePlayer:getGuid() == guid then
            player = onlinePlayer
            break
        end
    end

    if player then
        local playerCaveId = safeNumber(
            player:getStorageValue(blackCaves.storages.cave)
        )
        local inCave = safeNumber(
            player:getStorageValue(blackCaves.storages.inCave)
        )

        if playerCaveId == caveId then
            player:setStorageValue(blackCaves.storages.cave, 0)
            player:setStorageValue(blackCaves.storages.time, 0)

            if inCave > 0 then
                player:setStorageValue(blackCaves.storages.inCave, 0)

                local temple = player:getTown():getTemplePosition()
                player:teleportTo(temple, true)
                player:getPosition():sendMagicEffect(CONST_ME_TELEPORT)

                player:sendTextMessage(
                    MESSAGE_EVENT_ADVANCE,
                    string.format(
                        blackCaves.config.timeLeftMessageInCave,
                        cave.caveName
                    )
                )
            else
                blackCaves.debug(
                    "doRemoveCave: player=%s estava fora da cave; nao foi teleportado.",
                    player:getName()
                )
            end
        end
    end

    blackCaves.clearGlobalCave(caveId)

    blackCaves.debug(
        "Cave liberada: caveId=%d guid=%d",
        caveId,
        guid
    )

    return true
end

print(
    "[BlackCaves] Biblioteca carregada. "
    .. "Use !blackcavedebug on para ativar os logs."
)