-- pvpreward_unified.lua
-- Entrega 1 bar of gold quando um player mata outro (>= minLevel).
-- Recompensa PvP temporária: 1 bar of gold por kill elegível.

local config = {
    rewardItemId = 14112, -- bar of gold para novas kills PvP
    itemAmt  = 1,

    -- Regras de PVP
    minLevel = 100,       -- nível mínimo da vítima para gerar a recompensa
    checkSameIP = false,  -- true bloqueia se killer e vítima têm o mesmo IP
    antiDupeWindowSec = 2,
}

local DEBUG = false
local function log(fmt, ...)
    if DEBUG then
        print(("[PVPReward] " .. fmt):format(...))
    end
end

local function nameOf(c) return (c and c.getName and c:getName()) or tostring(c) end
local function idOf(c)   return (c and c.getId   and c:getId())   or -1 end
local function lvlOf(c)
    if not c or not c.getLevel then return -1 end
    local ok, lv = pcall(function() return c:getLevel() end)
    return ok and lv or -1
end
local function ipOf(p)
    if not p or not p.getIp then return -1 end
    local ok, ip = pcall(function() return p:getIp() end)
    return ok and ip or -1
end

-- Anti-dupe por par (killerGUID, victimGUID)
local recent = {}  -- key = "kGuid#vGuid" -> expiresAt
local function shouldPay(kGuid, vGuid)
    local key = tostring(kGuid) .. "#" .. tostring(vGuid)
    local now = os.time()
    local exp = recent[key]
    if exp and exp > now then
        log("anti-dupe: já pago recentemente para %s, ignora", key)
        return false
    end
    recent[key] = now + (config.antiDupeWindowSec or 2)
    return true
end

local function resolveKillerPlayer(creature)
    if not creature then return nil, "nil" end
    if creature.isPlayer and creature:isPlayer() then
        return creature, "direct"
    end
    if creature.isMonster and creature:isMonster() and creature.getMaster then
        local m = creature:getMaster()
        if m and m.isPlayer and m:isPlayer() then
            return m, "master"
        end
        return nil, "monster-no-master"
    end
    return nil, "not-player-nor-monster"
end

local function passBasicFilters(killerPl, victimPl)
    if not killerPl or not victimPl then
        log("filtro: killer/victim inválidos")
        return false
    end
    -- staff/GM sem loot
    if victimPl.hasFlag and victimPl:hasFlag(PlayerFlag_NotGenerateLoot) then
        log("filtro: vítima tem PlayerFlag_NotGenerateLoot")
        return false
    end
    -- nível mínimo
    local vLevel = lvlOf(victimPl)
    if vLevel < (config.minLevel or 100) then
        log("filtro: nível vítima %d < minLevel %d", vLevel, config.minLevel or 100)
        return false
    end
    -- IP check
    if config.checkSameIP then
        local kip, vip = ipOf(killerPl), ipOf(victimPl)
        log("IPs: killer=%s victim=%s", tostring(kip), tostring(vip))
        if kip ~= -1 and vip ~= -1 and kip == vip then
            killerPl:sendTextMessage(MESSAGE_STATUS_WARNING, "Você não recebe recompensa por matar alguém com o mesmo IP.")
            log("filtro: mesmo IP; bloqueado")
            return false
        end
    end
    return true
end

local function giveSkull(killerPl, victimPl, originTag)
    if not killerPl then return false end
    local kGuid = killerPl.getGuid and killerPl:getGuid() or 0
    local vGuid = victimPl and victimPl.getGuid and victimPl:getGuid() or 0
    if not shouldPay(kGuid, vGuid) then
        log("(%s) pagamento bloqueado por anti-dupe (k=%d v=%d)", originTag, kGuid, vGuid)
        return false
    end

    log("(%s) dando item %d x%d para %s; vítima=%s",
        originTag, config.rewardItemId, config.itemAmt, nameOf(killerPl), nameOf(victimPl))
    local it = killerPl:addItem(config.rewardItemId, config.itemAmt)
    if it then
        killerPl:sendTextMessage(MESSAGE_EVENT_ADVANCE,
            "Você recebeu 1 bar of gold por matar " .. nameOf(victimPl) .. "!")
        log("(%s) OK: item entregue", originTag)
        return true
    else
        log("(%s) FALHA ao adicionar item (sem espaço?)", originTag)
        return false
    end
end

--==================================================
-- 1) CreatureEvent onKill (killer)
--==================================================
local CE_Kill = CreatureEvent("PVPReward_onKill")

-- Assinatura padrão TFS 1.x: onKill(killer, target)
function CE_Kill.onKill(killer, target)
    log("CE:onKill killer=%s(id=%d,lvl=%d) target=%s(id=%d,lvl=%d)",
        nameOf(killer), idOf(killer), lvlOf(killer),
        nameOf(target), idOf(target), lvlOf(target))

    if not target or not target.isPlayer or not target:isPlayer() then
        log("CE:onKill sai: target não é player")
        return true
    end

    local killerPl, how = resolveKillerPlayer(killer)
    log("CE:onKill killer resolve: %s (%s)", nameOf(killerPl), how)
    if not killerPl then return true end

    if not passBasicFilters(killerPl, target) then
        return true
    end

    giveSkull(killerPl, target, "CE:KILL")
    return true
end

CE_Kill:type("kill")
CE_Kill:register()

--==================================================
-- 2) CreatureEvent onDeath (vítima) fallback
--==================================================
local CE_Death = CreatureEvent("PVPReward_onDeath")

-- Assinatura TFS 1.x: onDeath(player, corpse, killer, mostDamageKiller, lastHitUnjustified, mostDamageUnjustified)
function CE_Death.onDeath(victim, corpse, killer, mostDamageKiller, lastHitUnjustified, mostDamageUnjustified)
    log("CE:onDeath victim=%s(id=%d,lvl=%d) killer=%s(id=%d) md=%s(id=%d)",
        nameOf(victim), idOf(victim), lvlOf(victim),
        nameOf(killer), idOf(killer),
        nameOf(mostDamageKiller), idOf(mostDamageKiller))

    if not victim or not victim.isPlayer or not victim:isPlayer() then
        log("CE:onDeath sai: victim não é player")
        return true
    end

    -- resolver killer player (killer ou seu master)
    local killerPl
    if killer then
        if killer.isPlayer and killer:isPlayer() then
            killerPl = killer
        elseif killer.isMonster and killer:isMonster() and killer.getMaster then
            local m = killer:getMaster()
            if m and m.isPlayer and m:isPlayer() then killerPl = m end
        end
    end

    log("CE:onDeath killer resolve: %s", nameOf(killerPl))
    if not killerPl then return true end

    if not passBasicFilters(killerPl, victim) then
        return true
    end

    giveSkull(killerPl, victim, "CE:DEATH")
    return true
end

CE_Death:type("death")
CE_Death:register()

--==================================================
-- Registro no login (garantia)
--==================================================
local Login = CreatureEvent("PVPReward_Login")
function Login.onLogin(player)
    local ok1 = player:registerEvent("PVPReward_onKill")
    local ok2 = player:registerEvent("PVPReward_onDeath")
    log("onLogin %s: reg CE:KILL=%s CE:DEATH=%s", nameOf(player), tostring(ok1), tostring(ok2))
    return true
end
Login:type("login")
Login:register()
