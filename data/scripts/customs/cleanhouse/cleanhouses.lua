-- Evict Inactive Houses (intervalo em minutos + limiar em minutos) - TFS 1.5 / 8.6 (NekiRo)
-- - A cada N minutos, percorre todas as casas:
--   * se o dono não loga há "inactive_minutes" (se > 0) OU há "inactive_days",
--     envia TODOS os itens da casa para o depot do dono (house:transferToDepot),
--     remove a posse (setOwnerGuid(0)) e limpa as listas (house_lists).
-- - Talkaction !cleanhouses para rodar manualmente (apenas GOD).

local CONFIG = {
    -- Limiar de inatividade:
    inactive_minutes = 0,  -- coloque > 0 para usar minutos (ex.: 30 p/ meia hora). Se 0, usa inactive_days.
    inactive_days    = 7,  -- usado quando inactive_minutes == 0

    -- Intervalo do job (em minutos) -> 6 horas
    run_every_minutes = 360,

    -- Opções de log
    log_to_file = true,
    log_file = "data/logs/evict_houses.log",

    -- Teste a seco (não altera nada; só loga o que faria)
    test_mode = false,

    -- Pular guild halls (se sua base diferencia)
    skip_guild_halls = false,
}

-- ========= Utils =========
local function now() return os.time() end

local function cutoffTimestamp()
    if CONFIG.inactive_minutes and CONFIG.inactive_minutes > 0 then
        return now() - (CONFIG.inactive_minutes * 60)
    end
    return now() - (CONFIG.inactive_days * 24 * 60 * 60)
end

-- somente arquivo; sem prints no console
local function logln(msg)
    if not CONFIG.log_to_file then return end
    local f = io.open(CONFIG.log_file, "a")
    if f then
        f:write(os.date("%Y-%m-%d %H:%M:%S") .. " " .. msg .. "\n")
        f:close()
    end
end

-- Tenta obter lastlogin; algumas bases usam `lastlogin`, outras `last_login`
local function getLastLogin(guid)
    guid = tonumber(guid)
    if not guid or guid <= 0 then
        return 0
    end

    local rid = db.storeQuery("SELECT `lastlogin` FROM `players` WHERE `id`=" .. guid .. " AND `deleted`=0 LIMIT 1;")
    if rid then
        local v = result.getNumber(rid, "lastlogin")
        result.free(rid)
        return tonumber(v) or 0
    end
    local rid2 = db.storeQuery("SELECT `last_login` FROM `players` WHERE `id`=" .. guid .. " AND `deleted`=0 LIMIT 1;")
    if rid2 then
        local v = result.getNumber(rid2, "last_login")
        result.free(rid2)
        return tonumber(v) or 0
    end
    return 0
end

-- Usa a função nativa quando existir
local function safeTransferToDepot(house)
    if house.transferToDepot then
        local ok, ret = pcall(function() return house:transferToDepot() end)
        return ok and ret or false
    end
    return false
end

local function evictHouse(house)
    local hid   = house:getId()
    local owner = tonumber(house:getOwnerGuid()) or 0
    local hname = house:getName() or ("House#" .. tostring(hid))

    if owner == 0 then
        return false, "no_owner"
    end

    if CONFIG.test_mode then
        logln(("TEST: Evict house '%s' (id=%d) from owner=%d"):format(hname, hid, owner))
        return true, "test_only"
    end

    if CONFIG.skip_guild_halls and house.isGuildHall and house:isGuildHall() then
        logln(("SKIP guild hall '%s' (id=%d)"):format(hname, hid))
        return false, "guild_hall_skipped"
    end

    -- 1) Move itens para o depot do dono
    local moved = safeTransferToDepot(house)
    if not moved then
        logln(("WARN: transferToDepot indisponível/falhou para '%s' (id=%d, owner=%d). Itens podem ficar no chão.")
            :format(hname, hid, owner))
    end

    -- 2) Remove posse
    house:setOwnerGuid(0)

    -- 3) Limpa listas de acesso
    db.query("DELETE FROM `house_lists` WHERE `house_id`=" .. hid .. ";")

    logln(("OK: '%s' (id=%d) despejada. Itens->depot=%s | owner=%d")
        :format(hname, hid, tostring(moved), owner))
    return true, "done"
end

-- ========= Runner =========
local __evict_mutex = false
local function processAllInactive()
    if __evict_mutex then
        logln("Skip: execução já em andamento (mutex).")
        return
    end
    __evict_mutex = true

    local start  = now()
    local cutoff = cutoffTimestamp()
    local houses = Game.getHouses() or {}

    local scanned, eligible, evicted = 0, 0, 0
    local modeStr = (CONFIG.inactive_minutes and CONFIG.inactive_minutes > 0)
        and (CONFIG.inactive_minutes .. "min")
        or (CONFIG.inactive_days .. "d")

    logln(("Iniciando varredura (limiar=%s, test_mode=%s)"):format(modeStr, tostring(CONFIG.test_mode)))

    for i = 1, #houses do
        local house  = houses[i]
        scanned = scanned + 1

        local owner = tonumber(house:getOwnerGuid()) or 0
        if owner > 0 then
            local last = getLastLogin(owner)
            if last == 0 or last <= cutoff then
                eligible = eligible + 1
                local ok = evictHouse(house)
                if ok then evicted = evicted + 1 end
            end
        end
    end

    logln(("Resumo: analisadas=%d | inativas=%d | despejadas=%d | tempo=%ds")
        :format(scanned, eligible, evicted, (now() - start)))

    __evict_mutex = false
end

-- ========= GlobalEvent por intervalo (minutos) =========
local ge = GlobalEvent("EvictInactiveHousesInterval")
function ge.onThink(_interval)
    processAllInactive()
    return true
end
ge:interval(CONFIG.run_every_minutes * 60 * 1000) -- em ms
ge:register()

-- ========= Talkaction (GOD) para disparar manualmente =========
local ta = TalkAction("!cleanhouses")
function ta.onSay(player, words, param)
    if player:getGroup():getAccess() then
        processAllInactive()
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "[EvictHouses] Varredura concluída. Veja o log em arquivo.")
        return false
    end
    return true
end
ta:register()
