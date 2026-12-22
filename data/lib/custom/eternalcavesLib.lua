-- data/lib/custom/eternalcavesLib.lua
-- Eternal Caves (SEM cache: lê/grava direto nas storages globais do TFS)

---------------------------------------------------
-- Utilitários
---------------------------------------------------
function getTimeString(seconds)
    local s = math.max(0, tonumber(seconds) or 0)
    local h = math.floor(s / 3600)
    local m = math.floor((s % 3600) / 60)
    local sec = s % 60
    return string.format("%02d:%02d:%02d", h, m, sec)
end

function safeNumber(v)
    v = tonumber(v)
    if not v or v < 0 then return 0 end
    return v
end

---------------------------------------------------
-- Acesso às storages globais (SEM cache)
---------------------------------------------------
function getGlobalStorageCached(key)
    local k = tonumber(key)
    if not k then return -1 end
    return Game.getStorageValue(k)
end

function setGlobalStorageCached(key, value)
    local k = tonumber(key)
    if not k then return false end
    return Game.setStorageValue(k, value)
end

function clearGlobalStorageCache()
    -- no-op (mantido por compatibilidade com !reload)
    print("[EternalCaves] Modo sem cache: nada a limpar.")
end

---------------------------------------------------
-- Eternal Caves principal (config + mapa)
---------------------------------------------------
eternalCaves = {
    storages = {
        cave   = 51500,
        time   = 51501, -- epoch (expira em)
        inCave = 51502,
    },
    config = {
        useCore         = true,
        caveDuration    = 10800, -- 3h = 10800 (no seu teste: 60s)
        shopItemId      = 51606,
        leverItemId     = 9110,
        caveStats       = true,

        timeLeftMessageInCave    = "Seu tempo acabou na %s, você foi removido.",
        timeLeftMessageOutOfCave = "Você está fora da %s e seu tempo acabou.",
    },

    caves = {
        [40501] = {gStor=83501, gStorName=83601, gStorTime=83701, caveName="Eternal Cave 1",  enterPos={x=20674, y=20098, z=5}},
        [40502] = {gStor=83502, gStorName=83602, gStorTime=83702, caveName="Eternal Cave 2",  enterPos={x=20052, y=19984, z=7}},
        [40503] = {gStor=83503, gStorName=83603, gStorTime=83703, caveName="Eternal Cave 3",  enterPos={x=19990, y=19971, z=7}},
        [40504] = {gStor=83504, gStorName=83604, gStorTime=83704, caveName="Eternal Cave 4",  enterPos={x=20298, y=20088, z=7}},
        [40505] = {gStor=83505, gStorName=83605, gStorTime=83705, caveName="Eternal Cave 5",  enterPos={x=20099, y=20030, z=7}},
        [40506] = {gStor=83506, gStorName=83606, gStorTime=83706, caveName="Eternal Cave 6",  enterPos={x=20198, y=19956, z=7}},
        [40507] = {gStor=83507, gStorName=83607, gStorTime=83707, caveName="Eternal Cave 7",  enterPos={x=20422, y=19950, z=7}},
        [40508] = {gStor=83508, gStorName=83608, gStorTime=83708, caveName="Eternal Cave 8",  enterPos={x=20545, y=19964, z=7}},
        [40509] = {gStor=83509, gStorName=83609, gStorTime=83709, caveName="Eternal Cave 9",  enterPos={x=20729, y=19950, z=7}},
        [40510] = {gStor=83510, gStorName=83610, gStorTime=83710, caveName="Eternal Cave 10", enterPos={x=20884, y=19959, z=7}},
        [40511] = {gStor=83511, gStorName=83611, gStorTime=83711, caveName="Eternal Cave 11", enterPos={x=20475, y=20111, z=7}},
        [40512] = {gStor=83512, gStorName=83612, gStorTime=83712, caveName="Eternal Cave 12", enterPos={x=19964, y=20103, z=7}},
        [40513] = {gStor=83513, gStorName=83613, gStorTime=83713, caveName="Eternal Cave 13", enterPos={x=20099, y=20115, z=7}},
        [40514] = {gStor=83514, gStorName=83614, gStorTime=83714, caveName="Eternal Cave 14", enterPos={x=20200, y=20071, z=7}},
        [40515] = {gStor=83515, gStorName=83615, gStorTime=83715, caveName="Eternal Cave 15", enterPos={x=20793, y=20125, z=7}},
        [40516] = {gStor=83516, gStorName=83616, gStorTime=83716, caveName="Eternal Cave 16", enterPos={x=20674, y=20098, z=2}},
        [40517] = {gStor=83517, gStorName=83617, gStorTime=83717, caveName="Eternal Cave 17", enterPos={x=20052, y=19984, z=4}},
        [40518] = {gStor=83518, gStorName=83618, gStorTime=83718, caveName="Eternal Cave 18", enterPos={x=19990, y=19971, z=4}},
        [40519] = {gStor=83519, gStorName=83619, gStorTime=83719, caveName="Eternal Cave 19", enterPos={x=20298, y=20088, z=4}},
        [40520] = {gStor=83520, gStorName=83620, gStorTime=83720, caveName="Eternal Cave 20", enterPos={x=20099, y=20030, z=4}},
        [40521] = {gStor=83521, gStorName=83621, gStorTime=83721, caveName="Eternal Cave 21", enterPos={x=20198, y=19956, z=4}},
        [40522] = {gStor=83522, gStorName=83622, gStorTime=83722, caveName="Eternal Cave 22", enterPos={x=20422, y=19950, z=4}},
        [40523] = {gStor=83523, gStorName=83623, gStorTime=83723, caveName="Eternal Cave 23", enterPos={x=20545, y=19964, z=4}},
        [40524] = {gStor=83524, gStorName=83624, gStorTime=83724, caveName="Eternal Cave 24", enterPos={x=20729, y=19950, z=4}},
        [40525] = {gStor=83525, gStorName=83625, gStorTime=83725, caveName="Eternal Cave 25", enterPos={x=20884, y=19959, z=4}},
        [40526] = {gStor=83526, gStorName=83626, gStorTime=83726, caveName="Eternal Cave 26", enterPos={x=20475, y=20111, z=4}},
        [40527] = {gStor=83527, gStorName=83627, gStorTime=83727, caveName="Eternal Cave 27", enterPos={x=19964, y=20103, z=4}},
        [40528] = {gStor=83528, gStorName=83628, gStorTime=83728, caveName="Eternal Cave 28", enterPos={x=20099, y=20115, z=4}},
        [40529] = {gStor=83529, gStorName=83629, gStorTime=83729, caveName="Eternal Cave 29", enterPos={x=20200, y=20071, z=4}},
        [40530] = {gStor=83530, gStorName=83630, gStorTime=83730, caveName="Eternal Cave 30", enterPos={x=20793, y=20125, z=4}},
    }
}

function eternalCaves.getCavesID()
    local list = {}
    for id, _ in pairs(eternalCaves.caves) do
        table.insert(list, id)
    end
    table.sort(list)
    return list
end

---------------------------------------------------
-- Auxiliares (SEM cache)
---------------------------------------------------
function eternalCaves.getCaveTime(caveId)
    local cave = eternalCaves.caves[caveId]
    if not cave then return 0 end
    return safeNumber(getGlobalStorageCached(cave.gStorTime))
end

function eternalCaves.setCaveTime(caveId, newValue)
    local cave = eternalCaves.caves[caveId]
    if not cave then return false end
    return setGlobalStorageCached(cave.gStorTime, newValue)
end
