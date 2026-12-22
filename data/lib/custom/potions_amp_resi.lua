-- data/lib/potions_amp_resi.lua
-- Core/Config + helpers para Potions Amplification/Resilience

-- ======= CONFIG =======
AMP_RESI = AMP_RESI or {}

AMP_RESI.RESETS_ON_DISCONNECT = false  -- zera stacks ao deslogar?
AMP_RESI.RESETS_ON_DEATH      = true   -- zera stacks ao morrer?
AMP_RESI.DURATION_SECONDS     = 60 * 60 -- uma hora, como no Tibia Global

-- cada stack das potions aumenta 1%
AMP_RESI.PERCENT_PER_STACK = 1

-- limite duro de mitigação para evitar “imortalidade” por qualquer bug/acúmulo
-- (com 10 stacks * 1% = 10%; esse cap so e failsafe)
AMP_RESI.MAX_DEFENSE_CAP   = 90  -- %
AMP_RESI.MAX_DAMAGE_BONUS  = 90  -- % (failsafe)

-- ======= STORAGES (garante que existam números estáveis) =======
Storage = Storage or {}
-- se já existirem no seu projeto, estes 'or' não sobrescrevem
Storage.STORAGEVALUE_FIREAMPLIFICATION      = Storage.STORAGEVALUE_FIREAMPLIFICATION      or 62001
Storage.STORAGEVALUE_ICEAMPLIFICATION       = Storage.STORAGEVALUE_ICEAMPLIFICATION       or 62002
Storage.STORAGEVALUE_EARTHAMPLIFICATION     = Storage.STORAGEVALUE_EARTHAMPLIFICATION     or 62003
Storage.STORAGEVALUE_ENERGYAMPLIFICATION    = Storage.STORAGEVALUE_ENERGYAMPLIFICATION    or 62004
Storage.STORAGEVALUE_HOLYAMPLIFICATION      = Storage.STORAGEVALUE_HOLYAMPLIFICATION      or 62005
Storage.STORAGEVALUE_DEATHAMPLIFICATION     = Storage.STORAGEVALUE_DEATHAMPLIFICATION     or 62006
Storage.STORAGEVALUE_PHYSICALAMPLIFICATION  = Storage.STORAGEVALUE_PHYSICALAMPLIFICATION  or 62007

Storage.STORAGEVALUE_FIRERESILIENCE         = Storage.STORAGEVALUE_FIRERESILIENCE         or 62101
Storage.STORAGEVALUE_ICERESILIENCE          = Storage.STORAGEVALUE_ICERESILIENCE          or 62102
Storage.STORAGEVALUE_EARTHRESILIENCE        = Storage.STORAGEVALUE_EARTHRESILIENCE        or 62103
Storage.STORAGEVALUE_ENERGYRESILIENCE       = Storage.STORAGEVALUE_ENERGYRESILIENCE       or 62104
Storage.STORAGEVALUE_HOLYRESILIENCE         = Storage.STORAGEVALUE_HOLYRESILIENCE         or 62105
Storage.STORAGEVALUE_DEATHRESILIENCE        = Storage.STORAGEVALUE_DEATHRESILIENCE        or 62106
Storage.STORAGEVALUE_PHYSICALRESILIENCE     = Storage.STORAGEVALUE_PHYSICALRESILIENCE     or 62107

-- ======= TABELAS (itens, efeitos, nomes) =======
AMP_RESI.POTIONS_AMPLIFICATION = {
    [36736] = {effect = CONST_ME_HITBYFIRE,    storage = Storage.STORAGEVALUE_FIREAMPLIFICATION,     maxIncrease = 1, type = COMBAT_FIREDAMAGE,    name = "Fire Amplification"},
    [36737] = {effect = CONST_ME_ICEAREA,      storage = Storage.STORAGEVALUE_ICEAMPLIFICATION,      maxIncrease = 1, type = COMBAT_ICEDAMAGE,     name = "Ice Amplification"},
    [36738] = {effect = CONST_ME_HITBYPOISON,  storage = Storage.STORAGEVALUE_EARTHAMPLIFICATION,    maxIncrease = 1, type = COMBAT_EARTHDAMAGE,   name = "Earth Amplification"},
    [36739] = {effect = CONST_ME_ENERGYAREA,   storage = Storage.STORAGEVALUE_ENERGYAMPLIFICATION,   maxIncrease = 1, type = COMBAT_ENERGYDAMAGE,  name = "Energy Amplification"},
    [36740] = {effect = CONST_ME_YELLOW_RINGS, storage = Storage.STORAGEVALUE_HOLYAMPLIFICATION,     maxIncrease = 1, type = COMBAT_HOLYDAMAGE,    name = "Holy Amplification"},
    [36741] = {effect = CONST_ME_MORTAREA,     storage = Storage.STORAGEVALUE_DEATHAMPLIFICATION,    maxIncrease = 1, type = COMBAT_DEATHDAMAGE,   name = "Death Amplification"},
    [36742] = {effect = CONST_ME_HITAREA,      storage = Storage.STORAGEVALUE_PHYSICALAMPLIFICATION, maxIncrease = 1, type = COMBAT_PHYSICALDAMAGE, name = "Physical Amplification"},
}

for _, cfg in pairs(AMP_RESI.POTIONS_AMPLIFICATION) do
    cfg.percent = 8
    cfg.duration = AMP_RESI.DURATION_SECONDS
end

AMP_RESI.POTIONS_RESILIENCE = {
    [36729] = {effect = CONST_ME_HITBYFIRE,    storage = Storage.STORAGEVALUE_FIRERESILIENCE,     maxIncrease = 10, type = COMBAT_FIREDAMAGE,    name = "Fire Resilience"},
    [36730] = {effect = CONST_ME_ICEAREA,      storage = Storage.STORAGEVALUE_ICERESILIENCE,      maxIncrease = 10, type = COMBAT_ICEDAMAGE,     name = "Ice Resilience"},
    [36731] = {effect = CONST_ME_HITBYPOISON,  storage = Storage.STORAGEVALUE_EARTHRESILIENCE,    maxIncrease = 10, type = COMBAT_EARTHDAMAGE,   name = "Earth Resilience"},
    [36732] = {effect = CONST_ME_ENERGYAREA,   storage = Storage.STORAGEVALUE_ENERGYRESILIENCE,   maxIncrease = 10, type = COMBAT_ENERGYDAMAGE,  name = "Energy Resilience"},
    [36733] = {effect = CONST_ME_YELLOW_RINGS, storage = Storage.STORAGEVALUE_HOLYRESILIENCE,     maxIncrease = 10, type = COMBAT_HOLYDAMAGE,    name = "Holy Resilience"},
    [36734] = {effect = CONST_ME_MORTAREA,     storage = Storage.STORAGEVALUE_DEATHRESILIENCE,    maxIncrease = 10, type = COMBAT_DEATHDAMAGE,   name = "Death Resilience"},
    [36735] = {effect = CONST_ME_HITAREA,      storage = Storage.STORAGEVALUE_PHYSICALRESILIENCE, maxIncrease = 10, type = COMBAT_PHYSICALDAMAGE, name = "Physical Resilience"},
}

-- ======= HELPERS =======
function AMP_RESI.getCombatName(combatType)
    local t = {
        [COMBAT_PHYSICALDAMAGE]='physical', [COMBAT_ENERGYDAMAGE]='energy',
        [COMBAT_EARTHDAMAGE]='earth',       [COMBAT_FIREDAMAGE]='fire',
        [COMBAT_ICEDAMAGE]='ice',           [COMBAT_HOLYDAMAGE]='holy',
        [COMBAT_DEATHDAMAGE]='death'
    }
    return t[combatType] or "unknown"
end

local function clamp(n, min, max)
    if n ~= n then return min end
    return (n < min) and min or ((n > max) and max or n)
end

function AMP_RESI.getStacks(player, storage)
    if not player or not storage then
        return 0
    end

    local expiresStorage = storage + 1000
    local expiresAt = player:getStorageValue(expiresStorage)
    if expiresAt > 0 and expiresAt <= os.time() then
        player:setStorageValue(storage, 0)
        player:setStorageValue(expiresStorage, 0)
        return 0
    end

    local v = player:getStorageValue(storage)
    if v < 0 then v = 0 end
    return math.floor(v)
end

function AMP_RESI.addStack(player, storage, maxIncrease, duration)
    if not player or not storage then
        return 0, false
    end

    local cur = AMP_RESI.getStacks(player, storage)
    if not duration then
        if cur >= maxIncrease then return cur, false end
        cur = cur + 1
        player:setStorageValue(storage, cur)
        return cur, true
    end

    local expiresStorage = storage + 1000
    local expiresAt = player:getStorageValue(expiresStorage)
    if cur >= maxIncrease and expiresAt > os.time() then
        return cur, false, expiresAt - os.time()
    end

    cur = 1
    expiresAt = os.time() + duration
    player:setStorageValue(storage, cur)
    player:setStorageValue(expiresStorage, expiresAt)
    return cur, true, duration
end

function AMP_RESI.clearAll(player)
    if not player then
        return
    end

    for _, cfg in pairs(AMP_RESI.POTIONS_AMPLIFICATION) do
        player:setStorageValue(cfg.storage, 0)
        player:setStorageValue(cfg.storage + 1000, 0)
    end
    for _, cfg in pairs(AMP_RESI.POTIONS_RESILIENCE) do
        player:setStorageValue(cfg.storage, 0)
        player:setStorageValue(cfg.storage + 1000, 0)
    end
end

function AMP_RESI.getDamageBonusPercent(attacker, primaryType)
    if not attacker then
        return 0
    end

    local total = 0
    for _, cfg in pairs(AMP_RESI.POTIONS_AMPLIFICATION) do
        if cfg.type == primaryType then
            local stacks = AMP_RESI.getStacks(attacker, cfg.storage)
            total = total + stacks * (cfg.percent or AMP_RESI.PERCENT_PER_STACK)
            break
        end
    end
    return clamp(total, 0, AMP_RESI.MAX_DAMAGE_BONUS)
end

function AMP_RESI.getDefenseReductionPercent(target, primaryType)
    if not target then
        return 0
    end

    local total = 0
    for _, cfg in pairs(AMP_RESI.POTIONS_RESILIENCE) do
        if cfg.type == primaryType then
            local stacks = AMP_RESI.getStacks(target, cfg.storage)
            total = total + stacks * AMP_RESI.PERCENT_PER_STACK
            break
        end
    end
    return clamp(total, 0, AMP_RESI.MAX_DEFENSE_CAP)
end

potions_amplification = AMP_RESI.POTIONS_AMPLIFICATION
potions_resilience = AMP_RESI.POTIONS_RESILIENCE
