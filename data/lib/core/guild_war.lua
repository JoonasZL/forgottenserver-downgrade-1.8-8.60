GuildWar = {}

function GuildWar.getEnemyGuildId(guildId)
    local resultId = db.storeQuery("SELECT guild1, guild2 FROM guild_wars WHERE (guild1 = "..guildId.." OR guild2 = "..guildId..") AND status = 1")
    if resultId then
        local guild1 = result.getNumber(resultId, "guild1")
        local guild2 = result.getNumber(resultId, "guild2")
        result.free(resultId)
        return (guild1 == guildId) and guild2 or guild1
    end
    return nil
end

function GuildWar.isInWar(player)
    local guild = player:getGuild()
    if not guild then return false end
    return GuildWar.getEnemyGuildId(guild:getId()) ~= nil
end

function GuildWar.getEmblemColor(myGuildId, otherGuildId)
    return (myGuildId < otherGuildId) and GUILDEMBLEM_RED or GUILDEMBLEM_BLUE
end

function GuildWar.applyEmblems()
    for _, player in ipairs(Game.getPlayers()) do
        local guild = player:getGuild()
        if guild then
            local enemyId = GuildWar.getEnemyGuildId(guild:getId())
            if enemyId then
                local color = GuildWar.getEmblemColor(guild:getId(), enemyId)
                player:setGuildEmblem(color)
            end
        end
    end
end

function GuildWar.clearEmblems()
    for _, player in ipairs(Game.getPlayers()) do
        player:setGuildEmblem(GUILDEMBLEM_NONE)
    end
end
