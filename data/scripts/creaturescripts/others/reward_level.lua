-- Recompensas de moedas e armas por nivel (TFS 1.x RevScript).

----------------------------------------------------------------
-- Tenta entregar crystal coins na backpack; sem espaco, credita o valor no banco.
----------------------------------------------------------------
local rewardsTable = {
    [50] = {coins = 20, gold = 200000},
    [100] = {coins = 50, gold = 500000},
    [250] = {coins = 100, gold = 1000000},
}

-- Storage que marca o ÚLTIMO nível de recompensa processado
local STORAGE_REWARD_PROGRESS = 673737

----------------------------------------------------------------
-- ARMAS (Reset precisa ser 0)
----------------------------------------------------------------
-- Nova storage: a anterior (673740) pertencia aos tiers 30/80/150/250.
local STORAGE_WEAPON_TIER = 673742
local WEAPON_LEVELS = {25, 45, 80, 100}

-- Indice = 25, 45, 80 e 100, respectivamente.
local VOCATION_WEAPONS = {
    [1] = {3075, 3072, 8094, 16096},  -- Sorcerer
    [2] = {3066, 3070, 8082, 16118},  -- Druid: Underworld Rod e a rod de morte desta base
    [3] = {3287, 25735, 7368, 16163}, -- Paladin: Crystal Crossbow
    [5] = {50182, 50183, 50163, 50160}, -- Monk: Nunchaku, Sai, Crude Umbral Katar, Naga Katar
}

-- Knight recebe a arma conforme o maior skill; empate triplo favorece sword.
-- No nivel 25, o axe tem ataque 34 (o mais proximo do 36 da sword/club).
-- Nos niveis 45 e 80, os tres tipos tem ataque 80 e 94.
local KNIGHT_WEAPONS = {
    {3297, 3329, 3310}, -- Serpent Sword / Daramian Axe / Iron Hammer
    {7404, 7419, 3343}, -- Assassin Dagger / Dreaded Cleaver / Lich Staff
    {7390, 3302, 7414}, -- Justice Seeker / Dragon Lance / Abyss Hammer
    {16175, 16161, 3333}, -- Shiny Blade / Crystalline Axe / Crystal Mace
}

-- Armas iniciais por vocação base (para remoção seletiva)
local STARTER_BY_VOC = {
    [1] = 3074, -- Wand of Vortex (Sorcerer/Master)
    [2] = 3066, -- Snakebite Rod (Druid/Elder)
    [3] = 3347, -- Hunting Spear (Paladin/Royal)
    [4] = 7773, -- Steel Axe (Knight/Elite)
    [5] = 50171, -- Jo Staff (Monk/Exalted/Black)
}

-- Mapeia as vocacoes base, promovidas e Black.
local function toBaseVocationId(vocId)
    if vocId == 1 or vocId == 5 then return 1 end -- Sorcerer
    if vocId == 2 or vocId == 6 then return 2 end -- Druid
    if vocId == 3 or vocId == 7 then return 3 end -- Paladin
    if vocId == 4 or vocId == 8 then return 4 end -- Knight
    if vocId == 9 or vocId == 10 then return 5 end -- Monk
    return 0
end

local function levelToTier(level)
    for tier = #WEAPON_LEVELS, 1, -1 do
        if level >= WEAPON_LEVELS[tier] then return tier end
    end
    return 0
end

-- Lê reset direto da DB (players.reset) usando o GUID (players.id)
local function getResetFromDB(player)
    local guid = player:getGuid()
    if not guid then return 0 end
    local q = string.format("SELECT `reset` FROM `players` WHERE `id` = %d LIMIT 1;", guid)
    local res = db.storeQuery(q)
    if not res then
        return 0
    end
    local value = result.getNumber(res, "reset") or 0
    result.free(res)
    return value
end

-- Se a mão estiver com a ARMA INICIAL da vocação, remove APENAS esse slot.
-- Retorna o slot removido (para equipar no mesmo lugar) ou nil se não removeu nada.
local function removeStarterFromHands(player, starterId)
    local right = player:getSlotItem(CONST_SLOT_RIGHT)
    if right and right:getId() == starterId then
        right:remove()
        return CONST_SLOT_RIGHT
    end
    local left = player:getSlotItem(CONST_SLOT_LEFT)
    if left and left:getId() == starterId then
        left:remove()
        return CONST_SLOT_LEFT
    end
    return nil
end

-- Tenta equipar onde estava a arma inicial; se nao couber, entrega na backpack.
local function giveAndEquip(player, itemId, preferSlot, starterId)
    if preferSlot then
        if player:addItem(itemId, 1, false, 1, preferSlot) then return true end
        player:addItem(starterId, 1, false, 1, preferSlot)
    end
    local backpack = player:getSlotItem(CONST_SLOT_BACKPACK)
    return backpack and backpack:addItem(itemId, 1) ~= nil or false
end

local function itemNameById(itemId)
    local t = ItemType(itemId)
    local n = t and t:getName() or nil
    if n and n ~= "" then return n end
    return "item "..itemId
end

local function knightWeapon(player, tier)
    local sword = player:getSkillLevel(SKILL_SWORD) or 0
    local axe = player:getSkillLevel(SKILL_AXE) or 0
    local club = player:getSkillLevel(SKILL_CLUB) or 0
    local weaponIndex = 1
    if axe > sword and axe >= club then
        weaponIndex = 2
    elseif club > sword and club > axe then
        weaponIndex = 3
    end
    return KNIGHT_WEAPONS[tier][weaponIndex]
end

local function tryAutoSwapWeapon(player, oldLevel, newLevel)
    -- Bloqueio total se reset > 0
    if getResetFromDB(player) > 0 then
        return
    end

    local tier = levelToTier(newLevel)
    if tier == 0 then return end

    local lastTier = player:getStorageValue(STORAGE_WEAPON_TIER)
    if lastTier < 0 then
        -- Nao concede retroativamente todos os tiers a personagens antigos.
        lastTier = levelToTier(oldLevel)
        player:setStorageValue(STORAGE_WEAPON_TIER, lastTier)
    end

    local vocId = player:getVocation():getId()
    local vocBase = toBaseVocationId(vocId)
    local weapons = VOCATION_WEAPONS[vocBase]
    if not weapons and vocBase ~= 4 then return end

    for nextTier = lastTier + 1, tier do
        local newWeaponId = vocBase == 4 and knightWeapon(player, nextTier) or weapons[nextTier]
        if not newWeaponId then return end
        local starterId = STARTER_BY_VOC[vocBase]
        local preferredSlot = starterId and removeStarterFromHands(player, starterId) or nil
        if not giveAndEquip(player, newWeaponId, preferredSlot, starterId) then
            player:sendTextMessage(MESSAGE_STATUS_CONSOLE_ORANGE,
                "[Reward Level] Libere espaço na mochila para receber a arma que aguarda entrega.")
            return
        end
        player:setStorageValue(STORAGE_WEAPON_TIER, nextTier)
        player:sendTextMessage(MESSAGE_STATUS_CONSOLE_ORANGE,
            string.format("[Reward Level] Nível %d: você recebeu %s.", WEAPON_LEVELS[nextTier], itemNameById(newWeaponId)))
    end
end

----------------------------------------------------------------
-- REWARD: processamento de gold ao upar (mensagem única no console)
----------------------------------------------------------------
local function processLevelGoldRewards(player, oldLevel, newLevel)
	local levels = {}
	for level in pairs(rewardsTable) do levels[#levels + 1] = level end
	table.sort(levels)
	for _, level in ipairs(levels) do
		local reward = rewardsTable[level]
        if newLevel >= level and player:getStorageValue(STORAGE_REWARD_PROGRESS) < level then
            local backpack = player:getSlotItem(CONST_SLOT_BACKPACK)
            if backpack and backpack:addItem(3043, reward.coins) then
                player:sendTextMessage(MESSAGE_STATUS_CONSOLE_ORANGE,
                    string.format("[Reward Level] Você recebeu %d moedas de ouro (%d crystal coins) na mochila por alcançar o nível %d.",
                        reward.gold, reward.coins, level))
            elseif player:creditBankBalance(reward.gold) then
                player:sendTextMessage(MESSAGE_STATUS_CONSOLE_ORANGE,
                    string.format("[Reward Level] Você recebeu %d moedas de ouro por alcançar o nível %d, mas a recompensa foi enviada ao banco por falta de espaço na mochila.",
                        reward.gold, level))
            else
                player:sendTextMessage(MESSAGE_STATUS_CONSOLE_ORANGE,
                    "[Reward Level] Libere espaço na mochila ou no banco para receber sua recompensa.")
                return
            end
            player:setStorageValue(STORAGE_REWARD_PROGRESS, level)
        end
    end
end

----------------------------------------------------------------
-- EVENTS (login + advance) no MESMO ARQUIVO
----------------------------------------------------------------
local Login = CreatureEvent("rewards_weapon_login")
function Login.onLogin(player)
    player:registerEvent("rewards_weapon_on_advance")
    return true
end
Login:register()

local OnAdvance = CreatureEvent("rewards_weapon_on_advance")
function OnAdvance.onAdvance(player, skill, oldLevel, newLevel)
    if skill ~= SKILL_LEVEL or newLevel <= oldLevel then
        return true
    end

    -- 1) Gold das recompensas (mensagem única no console)
    processLevelGoldRewards(player, oldLevel, newLevel)

    -- 2) Auto-swap de arma (apenas se reset == 0; consulta DB)
    tryAutoSwapWeapon(player, oldLevel, newLevel)

    return true
end
OnAdvance:register()
