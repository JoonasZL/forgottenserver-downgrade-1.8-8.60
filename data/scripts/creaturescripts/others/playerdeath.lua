local deathListEnabled = true
local maxDeathRecords = 5
local playerDeathQuery = "INSERT INTO `player_deaths` (`player_id`, `time`, `level`, `killed_by`, `is_player`, `mostdamage_by`, `mostdamage_is_player`, `unjustified`, `mostdamage_unjustified`) VALUES (%d, %d, %d, %s, %d, %s, %d, %d, %d)"
local PVP_DEATH_COUNT_STORAGE = 950102

local function initializeDeathCount(player)
    if player:getStorageValue(PVP_DEATH_COUNT_STORAGE) >= 0 then return end
    -- Legacy death history is capped, so this is only a starting baseline.
    local query = db.storeQuery(string.format(
        "SELECT COUNT(*) AS `deaths` FROM `player_deaths` WHERE `player_id` = %d", player:getGuid()))
    local deaths = 0
    if query then
        deaths = math.max(0, result.getDataInt(query, "deaths"))
        result.free(query)
    end
    player:setStorageValue(PVP_DEATH_COUNT_STORAGE, deaths)
end

local function getKiller(killer)
    if not killer then
        return false, "field item"
    end

    if killer:isPlayer() then
        return true, killer:getName()
    end

    local master = killer:getMaster()
    if master and master ~= killer and master:isPlayer() then
        return true, master:getName()
    end

    return false, killer:getName()
end

local function getPlayerKiller(killer)
    if not killer then
        return nil
    end
    if killer:isPlayer() then
        return killer
    end

    local master = killer:getMaster()
    if master and master ~= killer and master:isPlayer() then
        return master
    end
    return nil
end

-- Permanent public PvP score. This is intentionally independent from skulls,
-- unjustified-frag penalties and the short player_deaths history.
local function registerPvpKillScore(victim, killer)
    local killerPlayer = getPlayerKiller(killer)
    if not killerPlayer or killerPlayer:getGuid() == victim:getGuid() then
        return
    end

    local countCharacter = true
    local countGuild = true
    if killerPlayer:isServerControlled() then
        local victimTypeEnabled = configManager.getBoolean(
            victim:isServerControlled()
                and configKeys.SERVER_PLAYER_BOTS_FRAG_BOT_VICTIMS
                or configKeys.SERVER_PLAYER_BOTS_FRAG_PLAYER_VICTIMS
        )
        countCharacter = victimTypeEnabled and configManager.getBoolean(configKeys.SERVER_PLAYER_BOTS_CHARACTER_FRAGS)
        countGuild = victimTypeEnabled and configManager.getBoolean(configKeys.SERVER_PLAYER_BOTS_GUILD_WAR_FRAGS)
    end

    if countCharacter then
        db.asyncQuery("UPDATE `players` SET `pvp_kills` = `pvp_kills` + 1 WHERE `id` = " .. killerPlayer:getGuid())
    end

    local killerGuild = killerPlayer:getGuild()
    if countGuild and killerGuild then
        db.asyncQuery("UPDATE `guilds` SET `pvp_kills` = `pvp_kills` + 1 WHERE `id` = " .. killerGuild:getId())
    end
end

local function playerDeathSuccess(playerId, playerName, killerId, playerGuid, byPlayer, killerName, playerGuildId, killerGuildId, timeNow)
    local resultId = db.storeQuery("SELECT `player_id` FROM `player_deaths` WHERE `player_id` = " .. playerGuid)
    if not resultId then
        return
    end

    local deathRecords = 0
    local tmpResultId = true
    while tmpResultId do
        tmpResultId = result.next(resultId)
        deathRecords = deathRecords + 1
    end
    result.free(resultId)

    local limit = deathRecords - maxDeathRecords
    if limit > 0 then
        db.asyncQuery(string.format("DELETE FROM `player_deaths` WHERE `player_id` = %d ORDER BY `time` LIMIT %d", playerGuid, limit))
    end

    -- Guild war kills are now handled in C++ (src/player.cpp and src/guild.cpp)
    -- The code below is kept for reference but is no longer used
    --[[
    if byPlayer and playerGuildId ~= 0 and killerGuildId ~= 0 and playerGuildId ~= killerGuildId and isInWar(playerId, killerId) then
        resultId = db.storeQuery(string.format(
            "SELECT `id` FROM `guild_wars` WHERE `status` = 1 AND ((`guild1` = %d AND `guild2` = %d) OR (`guild1` = %d AND `guild2` = %d))",
            killerGuildId, playerGuildId, playerGuildId, killerGuildId
        ))

        if resultId then
            local warId = result.getNumber(resultId, "id")
            result.free(resultId)

            if warId then
                db.asyncQuery(string.format(
                    "INSERT INTO `guild_war_kills` (`war_id`, `killer_guild`, `killer`, `victim`, `time`) VALUES (%d, %d, %d, %d, %d)",
                    warId, killerGuildId, killerId, playerId, timeNow
                ))
            end
        end
    end
    --]]
end

local playerDeath = CreatureEvent("PlayerDeath")
function playerDeath.onDeath(player, corpse, killer, mostDamageKiller, lastHitUnjustified, mostDamageUnjustified)
    local playerId = player:getId()
    nextUseStaminaTime[playerId] = nil

    initializeDeathCount(player)
    player:setStorageValue(PVP_DEATH_COUNT_STORAGE, player:getStorageValue(PVP_DEATH_COUNT_STORAGE) + 1)

    registerPvpKillScore(player, killer)

    -- Server-controlled victims only enter the persistent death history when
    -- the last hit belongs to a genuine connected player (or their summon).
    -- Bot-vs-bot and monster-vs-bot deaths remain ephemeral arena activity.
    if player:isServerControlled() then
        local killerPlayer = getPlayerKiller(killer)
        if not killerPlayer or killerPlayer:isServerControlled() then
            return true
        end
    end

    player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You are dead.")

    if not deathListEnabled then
        return true
    end

    local timeNow = os.time()
    local byPlayer, killerName = getKiller(killer)
    local byPlayerMostDamage, killerNameMostDamage = getKiller(mostDamageKiller)
    local playerGuid = player:getGuid()
    local playerName = player:getName()
    local playerGuild = player:getGuild()
    local playerGuildId = playerGuild and playerGuild:getId() or 0
    
    local realKiller = killer
    if byPlayer and killer and not killer:isPlayer() then
        realKiller = killer:getMaster()
    end

    local killerGuild = byPlayer and realKiller and realKiller:getGuild() or nil
    local killerGuildId = killerGuild and killerGuild:getId() or 0
    local killerId = byPlayer and realKiller and realKiller:getId() or 0

    db.asyncQuery(string.format(
        playerDeathQuery,
        playerGuid, timeNow, player:getLevel(),
        db.escapeString(killerName), byPlayer and 1 or 0,
        db.escapeString(killerNameMostDamage), byPlayerMostDamage and 1 or 0,
        lastHitUnjustified and 1 or 0, mostDamageUnjustified and 1 or 0
    ), function(success)
        if success then
            playerDeathSuccess(playerId, playerName, killerId, playerGuid, byPlayer, killerName, playerGuildId, killerGuildId, timeNow)
        end
    end)

    return true
end
playerDeath:register()

local login = CreatureEvent("PlayerDeathLogin")
function login.onLogin(player)
    player:registerEvent("PlayerDeath")
    initializeDeathCount(player)
    return true
end
login:register()
