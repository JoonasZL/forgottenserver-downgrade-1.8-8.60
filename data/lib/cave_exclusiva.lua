-- Função utilitária: converte segundos para HH:MM:SS
function getTimeString(seconds)
    local hours = math.floor(seconds / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    local secs = seconds % 60
    return string.format("%02d:%02d:%02d", hours, minutes, secs)
end

local function safeNumber(v)
    v = tonumber(v)
    if not v or v < 0 then return 0 end
    return v
end

caveExclusiva = {
    storages = {
        cave = 55000,
        time = 55001,   -- epoch (expira em)
        inCave = 55002,
    },
    config = {
        caveDuration = 60,   -- tempo em seg por sessão (NÃO acumula) 10800
        shopItemId   = 8153, -- item para comprar/pegar a cave
        buyItemID    = 8913, -- id da alavanca
        consumeItemId= 8153, -- mantido por compat (não usamos extend)
        caveStats = true,
        debugEnabled = false, -- true inicia com debug ligado
        timeLeftMessageInCave = "Seu tempo acabou na cave %s, você foi removido.",
    },
    -- Agora cada cave usa 3 global storages: gStor, gStorName, gStorTime
    caves = {
        [58501] = {gStor=73301, gStorName=73401, gStorTime=73501, caveName="Cave 1",  enterPos=Position(906,1554,15),  signPos=Position(32486,32564,5)},
        [58502] = {gStor=73302, gStorName=73402, gStorTime=73502, caveName="Cave 2",  enterPos=Position(1029,1747,15), signPos=Position(32490,32564,5)},
        [58503] = {gStor=73303, gStorName=73403, gStorTime=73503, caveName="Cave 3",  enterPos=Position(762,1579,15),  signPos=Position(32494,32564,5)},
        [58504] = {gStor=73304, gStorName=73404, gStorTime=73504, caveName="Cave 4",  enterPos=Position(1018,1580,15), signPos=Position(32498,32564,5)},
        [58505] = {gStor=73305, gStorName=73405, gStorTime=73505, caveName="Cave 5",  enterPos=Position(987,1467,15),  signPos=Position(32502,32564,5)},
        [58506] = {gStor=73306, gStorName=73406, gStorTime=73506, caveName="Cave 6",  enterPos=Position(666,1560,15),  signPos=Position(32506,32564,5)},
        [58507] = {gStor=73307, gStorName=73407, gStorTime=73507, caveName="Cave 7",  enterPos=Position(574,1437,15),  signPos=Position(32509,32564,5)},
        [58508] = {gStor=73308, gStorName=73408, gStorTime=73508, caveName="Cave 8",  enterPos=Position(1151,1479,15), signPos=Position(32512,32564,5)},
        [58509] = {gStor=73309, gStorName=73409, gStorTime=73509, caveName="Cave 9",  enterPos=Position(876,1460,15),  signPos=Position(32515,32564,5)},
        [58510] = {gStor=73310, gStorName=73410, gStorTime=73510, caveName="Cave 10", enterPos=Position(894,1684,15),  signPos=Position(32486,32568,5)},
        [58511] = {gStor=73311, gStorName=73411, gStorTime=73511, caveName="Cave 11", enterPos=Position(1157,1716,15), signPos=Position(32490,32568,5)},
        [58512] = {gStor=73312, gStorName=73412, gStorTime=73512, caveName="Cave 12", enterPos=Position(760,1703,15),  signPos=Position(32494,32568,5)},
        [58513] = {gStor=73313, gStorName=73413, gStorTime=73513, caveName="Cave 13", enterPos=Position(1011,1688,15), signPos=Position(32498,32568,5)},
        [58514] = {gStor=73314, gStorName=73414, gStorTime=73514, caveName="Cave 14", enterPos=Position(1166,1640,15), signPos=Position(32502,32568,5)},
        [58515] = {gStor=73315, gStorName=73415, gStorTime=73515, caveName="Cave 15", enterPos=Position(665,1684,15),  signPos=Position(32506,32568,5)},
        [58516] = {gStor=73316, gStorName=73416, gStorTime=73516, caveName="Cave 16", enterPos=Position(529,1564,15),  signPos=Position(32509,32568,5)},
        [58517] = {gStor=73317, gStorName=73417, gStorTime=73517, caveName="Cave 17", enterPos=Position(1107,1602,15), signPos=Position(32512,32568,5)},
        [58518] = {gStor=73318, gStorName=73418, gStorTime=73518, caveName="Cave 18", enterPos=Position(731,1470,15),  signPos=Position(32515,32568,5)},
    }
}



local function caveDebugFormat(message, ...)
    if select("#", ...) == 0 then
        return tostring(message)
    end

    local ok, formatted = pcall(string.format, tostring(message), ...)
    if ok then
        return formatted
    end

    return tostring(message)
end

function caveExclusiva.isDebug()
    return caveExclusiva.config.debugEnabled == true
end

function caveExclusiva.setDebug(enabled)
    caveExclusiva.config.debugEnabled = enabled == true
    print("[CaveExclusiva][DEBUG] " .. (caveExclusiva.config.debugEnabled and "ON" or "OFF"))
end

function caveExclusiva.debug(message, ...)
    if not caveExclusiva.isDebug() then
        return
    end

    print("[CaveExclusiva][DEBUG] " .. caveDebugFormat(message, ...))
end

function caveExclusiva.getOwnerName(guid)
    guid = tonumber(guid) or 0
    if guid <= 0 then
        return "Desconhecido"
    end

    local onlinePlayer = Player(guid)
    if onlinePlayer then
        return onlinePlayer:getName()
    end

    local query = db.storeQuery(
        "SELECT `name` FROM `players` WHERE `id` = " .. math.floor(guid) .. " LIMIT 1"
    )

    if not query then
        return "Desconhecido"
    end

    local name = result.getString(query, "name")
    result.free(query)
    return name ~= "" and name or "Desconhecido"
end

function caveExclusiva.getCavesID()
    local list = {}
    for id, _ in pairs(caveExclusiva.caves) do table.insert(list, id) end
    table.sort(list)
    return list
end

local function scheduleRemoval(guid, caveId, expireAt)
    local now = os.time()
    local delay = math.max(0, (expireAt - now) * 1000)

    caveExclusiva.debug(
        "scheduleRemoval: guid=%s caveId=%s expireAt=%s now=%s delayMs=%s",
        tostring(guid),
        tostring(caveId),
        tostring(expireAt),
        tostring(now),
        tostring(delay)
    )

    addEvent(caveExclusiva.doRemoveCave, delay, guid, caveId)
end

function caveExclusiva.setCaveTo(player, caveId)
    caveExclusiva.debug(
        "setCaveTo: player=%s caveId=%s",
        player and player:getName() or "nil",
        tostring(caveId)
    )

    if not player or not caveExclusiva.caves[caveId] then
        print("[CaveExclusiva] setCaveTo: player/caveId inválido", player and player:getName(), caveId)
        return false
    end

    local cave = caveExclusiva.caves[caveId]

    if not Tile(cave.enterPos) then
        caveExclusiva.debug(
            "setCaveTo: destino nao existe %d,%d,%d",
            cave.enterPos.x,
            cave.enterPos.y,
            cave.enterPos.z
        )
        player:sendCancelMessage("A entrada desta área de caça não está disponível no mapa.")
        return false
    end

    local now  = os.time()
    local guid = player:getGuid()

    local curOwner = safeNumber(Game.getStorageValue(cave.gStor))
    local curExp   = safeNumber(Game.getStorageValue(cave.gStorTime))

    caveExclusiva.debug(
        "setCaveTo estado: guid=%d owner=%d exp=%d now=%d",
        guid,
        curOwner,
        curExp,
        now
    )

    -- ocupada e não expirada?
    if curOwner > 0 and curExp > now then
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Esta cave já está ocupada.")
        return false
    end

    -- já possui outra cave ativa?
    local myCaveId = safeNumber(player:getStorageValue(caveExclusiva.storages.cave))
    local myExp    = safeNumber(player:getStorageValue(caveExclusiva.storages.time))
    if myCaveId > 0 and myExp > now then
        local name = caveExclusiva.caves[myCaveId] and caveExclusiva.caves[myCaveId].caveName or "desconhecida"
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Você já possui a " .. name .. " por mais " .. getTimeString(myExp - now) .. ".")
        return false
    end

    -- reivindicar (NÃO acumula)
    local newExp = now + caveExclusiva.config.caveDuration

    caveExclusiva.debug(
        "setCaveTo gravando: gStor=%d owner=%d gStorTime=%d expireAt=%d",
        cave.gStor,
        guid,
        cave.gStorTime,
        newExp
    )

    Game.setStorageValue(cave.gStor, guid)
    caveExclusiva.debug("Nome do dono sera consultado pelo GUID %d.", guid)
    Game.setStorageValue(cave.gStorTime, newExp)

    player:setStorageValue(caveExclusiva.storages.cave, caveId)
    player:setStorageValue(caveExclusiva.storages.time, newExp)
    player:setStorageValue(caveExclusiva.storages.inCave, 1)

    local teleported = player:teleportTo(cave.enterPos, true)

    caveExclusiva.debug(
        "setCaveTo teleport: resultado=%s destino=%d,%d,%d",
        tostring(teleported),
        cave.enterPos.x,
        cave.enterPos.y,
        cave.enterPos.z
    )

    player:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
    player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Você agora é dono da " .. cave.caveName .. " por " .. getTimeString(caveExclusiva.config.caveDuration) .. ".")

    scheduleRemoval(guid, caveId, newExp)
    caveExclusiva.setSign(guid, caveId, caveExclusiva.config.caveDuration)
    caveExclusiva.debug("setCaveTo concluido com sucesso.")
    return true
end

function caveExclusiva.doRemoveCave(guid, caveId)
    caveExclusiva.debug(
        "doRemoveCave: guid=%s caveId=%s",
        tostring(guid),
        tostring(caveId)
    )

    local cave = caveExclusiva.caves[caveId]
    if not cave then
        print("[CaveExclusiva] doRemoveCave: caveId inválido", caveId)
        return false
    end

    local now = os.time()
    guid = tonumber(guid) or 0
    local curOwner = safeNumber(Game.getStorageValue(cave.gStor))
    local curExp   = safeNumber(Game.getStorageValue(cave.gStorTime))

    caveExclusiva.debug(
        "doRemoveCave estado: guid=%d owner=%d exp=%d now=%d restante=%d",
        guid,
        curOwner,
        curExp,
        now,
        curExp - now
    )

    if curOwner ~= guid then
        caveExclusiva.debug(
            "doRemoveCave ignorado: owner=%d diferente do guid=%d",
            curOwner,
            guid
        )
        return false
    end

    if curExp > now then
        caveExclusiva.debug(
            "doRemoveCave ainda nao expirou: faltam %d segundos",
            curExp - now
        )
        return false
    end

    local player = Player(guid)
    if player then
        caveExclusiva.debug(
            "doRemoveCave player online: %s caveStorage=%d inCave=%d",
            player:getName(),
            safeNumber(player:getStorageValue(caveExclusiva.storages.cave)),
            safeNumber(player:getStorageValue(caveExclusiva.storages.inCave))
        )

        if safeNumber(player:getStorageValue(caveExclusiva.storages.cave)) == caveId then
            player:setStorageValue(caveExclusiva.storages.cave, 0)
            player:setStorageValue(caveExclusiva.storages.time, 0)
            if safeNumber(player:getStorageValue(caveExclusiva.storages.inCave)) > 0 then
                player:setStorageValue(caveExclusiva.storages.inCave, 0)

                local temple = player:getTown():getTemplePosition()
                local teleported = player:teleportTo(temple, true)

                caveExclusiva.debug(
                    "doRemoveCave expulsao: resultado=%s templo=%d,%d,%d",
                    tostring(teleported),
                    temple.x,
                    temple.y,
                    temple.z
                )

                player:sendTextMessage(
                    MESSAGE_EVENT_ADVANCE,
                    caveExclusiva.config.timeLeftMessageInCave:format(cave.caveName)
                )
                player:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
            else
                caveExclusiva.debug(
                    "doRemoveCave: player=%s estava fora da cave; nao foi teleportado.",
                    player:getName()
                )
            end
        end
    else
        caveExclusiva.debug("doRemoveCave: jogador offline; liberando a cave.")
    end

    -- limpar globais SEM nil
    Game.setStorageValue(cave.gStor, 0)

    Game.setStorageValue(cave.gStorTime, 0)
    caveExclusiva.resetSign(caveId)
    caveExclusiva.debug("doRemoveCave concluido: caveId=%d liberada.", caveId)
    return true
end

-- (opcional) marcos visuais
function caveExclusiva.setSign(guid, caveId, duration) end
function caveExclusiva.resetSign(caveId) end
print("[CaveExclusiva] Biblioteca carregada. Use !cavedebug on para ativar os logs.")