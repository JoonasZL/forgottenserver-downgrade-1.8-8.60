local guild_level = CreatureEvent("Guild Level")

-- Astra-only visual sync for the XP gain tooltip. It deliberately does not
-- change the XP calculation; GuildLevel.getExpBonus remains the source of truth.
local GUILD_XP_BONUS_OPCODE = 222
local progressionSchemaReady
local guildHuntRemainders = {}

local function isProgressionSchemaReady()
    if progressionSchemaReady ~= nil then
        return progressionSchemaReady
    end
    local query = db.storeQuery([[SELECT
        (SELECT COUNT(*) FROM `information_schema`.`COLUMNS`
         WHERE `TABLE_SCHEMA` = DATABASE() AND `TABLE_NAME` = 'guilds'
           AND `COLUMN_NAME` = 'hunt_xp_remainder') AS `has_remainder`,
        (SELECT COUNT(*) FROM `information_schema`.`TABLES`
         WHERE `TABLE_SCHEMA` = DATABASE()
           AND `TABLE_NAME` = 'guild_level_pvp_cooldowns') AS `has_cooldowns`]])
    progressionSchemaReady = query ~= nil
    if query then
        progressionSchemaReady = result.getNumber(query, "has_remainder") > 0
            and result.getNumber(query, "has_cooldowns") > 0
        result.free(query)
    end
    if not progressionSchemaReady then
        print("[Guild Level] Schema incompleto; aplique guild_level_50.sql e reinicie o servidor.")
    end
    return progressionSchemaReady
end

local function getGuildXpBonus(guild)
    if not guild then
        return 0, 0
    end

    local level = math.max(1, tonumber(guild:getLevel()) or 1)
    local bonus = GuildLevel.getExpBonus(level)
    return level, math.max(0, math.floor(tonumber(bonus) or 0))
end

local function syncGuildXpBonus(player)
    if not player or not player.sendExtendedOpcode
        or not player.isUsingAstraClient or not player:isUsingAstraClient() then
        return
    end

    local level, bonus = getGuildXpBonus(player:getGuild())
    player:sendExtendedOpcode(GUILD_XP_BONUS_OPCODE, string.format("%d|%d", level, bonus))
end

local function syncGuildXpBonusForMembers(guild)
    if not guild or not Game or not Game.getPlayers then
        return
    end

    local guildId = guild:getId()
    for _, onlinePlayer in ipairs(Game.getPlayers()) do
        local playerGuild = onlinePlayer:getGuild()
        if playerGuild and playerGuild:getId() == guildId then
            syncGuildXpBonus(onlinePlayer)
        end
    end
end

local function syncGuildLevel(guild)
    local currentLevel = guild:getLevel()
    local newLevel = GuildLevel.getLevelForExperience(guild:getExperience())
    if newLevel ~= currentLevel and db.query(string.format(
        "UPDATE `guilds` SET `level` = %d WHERE `id` = %d",
        newLevel, guild:getId())) then
        local message = (newLevel > currentLevel and GuildLevel.text_level
            or GuildLevel.text_level_lower):format(newLevel)
        sendGuildChannelMessage(guild:getId(), TALKTYPE_CHANNEL_O, message)
        syncGuildXpBonusForMembers(guild)
    end
end

local function addHuntExperience(player, guild, earnedExperience)
    if player:isServerControlled() or earnedExperience <= 0
        or guild:getLevel() >= GuildLevel.maxLevel
        or not isProgressionSchemaReady() then
        return
    end
    local guildId = guild:getId()
    local remainder = guildHuntRemainders[guildId]
    if remainder == nil then
        local query = db.storeQuery(string.format(
            "SELECT `hunt_xp_remainder` FROM `guilds` WHERE `id` = %d", guildId))
        if not query then
            return
        end
        remainder = result.getNumber(query, "hunt_xp_remainder")
        result.free(query)
    end
    local total = remainder + math.floor(earnedExperience)
    local divisor = GuildLevel.huntExperiencePerPoint
    local points = math.floor(total / divisor)
    local newRemainder = total % divisor
    if not db.query(string.format(
        "UPDATE `guilds` SET `hunt_xp_remainder` = %d, `experience` = `experience` + %d WHERE `id` = %d",
        newRemainder, points, guildId)) then
        return
    end
    guildHuntRemainders[guildId] = newRemainder
    if points > 0 then
        syncGuildLevel(guild)
    end
end

function guild_level.onKill(player, target)
    if not target:isPlayer() or player:isServerControlled()
        or target:isServerControlled() then
        return false
    end
    
    if not player:getGuild() or not target:getGuild() then
        return false
    end

    if player:getAccountId() == target:getAccountId() then
        return false
    end
    
    if GuildLevel.antimc and player:getIp() == target:getIp() then
        return false
    end

    if player:getLevel() < GuildLevel.minLevelBonus or target:getLevel() < GuildLevel.minLevelBonus then
        return false
    end
    
    local guild = player:getGuild()
    local guild_target = target:getGuild()
    
    if guild:getId() == guild_target:getId() then
        return false
    end

    if not isProgressionSchemaReady() then
        return false
    end
    
    local now = os.time()
    local victimGuid = target:getGuid()
    local query = db.storeQuery(string.format(
        "SELECT `cooldown_until` FROM `guild_level_pvp_cooldowns` WHERE `victim_guid` = %d",
        victimGuid))
    if query then
        local cooldownUntil = result.getNumber(query, "cooldown_until")
        result.free(query)
        if cooldownUntil > now then
            return true
        end
    end

    local victimExperience = guild_target:getExperience()
    local victimLevel = guild_target:getLevel()
    local levelFloor = victimLevel > 1 and 50 * (victimLevel - 1) ^ 2 or 0
    local levelSpan = victimLevel < GuildLevel.maxLevel
        and GuildLevel.getNextLevelExperience(victimLevel) - levelFloor
        or levelFloor - 50 * (victimLevel - 2) ^ 2
    local loss = math.max(2,
        math.floor(levelSpan * GuildLevel.pvpLossPercentOfLevel / 200) * 2)
    loss = math.min(loss, math.floor(victimExperience / 2) * 2)
    if loss < 2 or not guild_target:addExperience(-loss) then
        return true
    end

    local reward = loss / 2
    if not guild:addExperience(reward) then
        guild_target:addExperience(loss)
        return true
    end
    if not db.query(string.format(
        "INSERT INTO `guild_level_pvp_cooldowns` (`victim_guid`, `cooldown_until`) VALUES (%d, %d) " ..
        "ON DUPLICATE KEY UPDATE `cooldown_until` = VALUES(`cooldown_until`)",
        victimGuid, now + GuildLevel.pvpRepeatCooldownSeconds)) then
        guild:addExperience(-reward)
        guild_target:addExperience(loss)
        return true
    end
    syncGuildLevel(guild_target)
    syncGuildLevel(guild)
    target:sendTextMessage(MESSAGE_EVENT_ADVANCE,
        GuildLevel.text_dead:format(loss, player:getName()))
    player:sendTextMessage(MESSAGE_STATUS_CONSOLE_ORANGE,
        GuildLevel.text:format(reward, target:getName()))
    sendGuildChannelMessage(guild_target:getId(), TALKTYPE_CHANNEL_O,
        GuildLevel.text_dead:format(loss, player:getName()))
    sendGuildChannelMessage(guild:getId(), TALKTYPE_CHANNEL_O,
        GuildLevel.text_guild:format(player:getName(), reward, target:getName()))
    return true
end

guild_level:register()

-- Login --
local guild_login = CreatureEvent("GuildLogin")

function guild_login.onLogin(player)
    player:registerEvent("Guild Level")
    syncGuildXpBonus(player)
    return true
end 
guild_login:register()

local ec = Event()
ec.onGainExperience = function(self, source, exp, rawExp)
    exp = tonumber(exp)
    if not exp then
        return nil
    end

    local guild = self:getGuild()
    if guild and source and source:isMonster() then
        local level = guild:getLevel()
        if GuildLevel.getExpBonus(level) > 0 then
            local expBonusPercent = GuildLevel.getExpBonus(level)
            exp = exp + exp * (expBonusPercent / 100)
        end
        addHuntExperience(self, guild, exp)
    end
    return exp
end

-- Run after the normal XP modifiers so guild progress follows XP actually earned.
ec:register(1000)
