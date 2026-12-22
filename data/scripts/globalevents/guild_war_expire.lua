local guildWarExpire = GlobalEvent("GuildWarExpire")
function guildWarExpire.onThink(interval)
    local now = os.time()
    local resultId = db.storeQuery(string.format(
        "SELECT `id`, `guild1`, `guild2`, `name1`, `name2` FROM `guild_wars`" ..
        " WHERE `status` = 1 AND `ended` > 0 AND `ended` < %d",
        now
    ))

    if not resultId then
        return true
    end

    repeat
        local warId    = result.getNumber(resultId, "id")
        local guild1Id = result.getNumber(resultId, "guild1")
        local guild2Id = result.getNumber(resultId, "guild2")
        local name1    = result.getString(resultId, "name1")
        local name2    = result.getString(resultId, "name2")

        local scoreResult = db.storeQuery(string.format(
            "SELECT " ..
            "(SELECT COUNT(*) FROM `guild_war_kills` WHERE `war_id` = %d AND `killer_guild` = %d) AS kills1, " ..
            "(SELECT COUNT(*) FROM `guild_war_kills` WHERE `war_id` = %d AND `killer_guild` = %d) AS kills2",
            warId, guild1Id, warId, guild2Id
        ))

        local kills1, kills2 = 0, 0
        if scoreResult then
            kills1 = result.getNumber(scoreResult, "kills1")
            kills2 = result.getNumber(scoreResult, "kills2")
            result.free(scoreResult)
        end

        local updated = db.query(string.format(
            "UPDATE `guild_wars` SET `status` = 6, `ended` = %d WHERE `id` = %d AND `status` = 1",
            now, warId
        ))

        if updated then
            local outcome
            if kills1 == kills2 then
                outcome = string.format("[Guild War] A guerra entre %s e %s terminou empatada: %d x %d.", name1, name2, kills1, kills2)
            else
                local winner = kills1 > kills2 and name1 or name2
                outcome = string.format("[Guild War] %s venceu a guerra por tempo! Placar final: %s %d x %d %s.", winner, name1, kills1, kills2, name2)
            end
            Game.broadcastMessage(outcome, MESSAGE_EVENT_ORANGE)

            for _, player in ipairs(Game.getPlayers()) do
                local guild = player:getGuild()
                if guild and (guild:getId() == guild1Id or guild:getId() == guild2Id) then
                    player:reloadWarList()
                end
            end
        end
    until not result.next(resultId)

    result.free(resultId)
    return true
end
guildWarExpire:type("think")
guildWarExpire:interval(10 * 60 * 1000)
guildWarExpire:register()
