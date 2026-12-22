GuildLevel = {
    maxLevel = 50,
    huntExperiencePerPoint = 10000000,
    pvpLossPercentOfLevel = 2,
    pvpRepeatCooldownSeconds = 3600,
    minLevelBonus = 1,
    antimc = false,

    getNextLevelExperience = function(level)
        if level >= 50 then
            return math.huge
        end
        return 50 * level * level
    end,

    getLevelForExperience = function(experience)
        local level = 1
        while level < 50 and experience >= 50 * level * level do
            level = level + 1
        end
        return level
    end,

    getExpBonus = function(level)
        return math.max(0, math.min(50, tonumber(level) or 0))
    end,

    getLootBonus = function(level)
        return math.max(0, math.min(50, tonumber(level) or 0))
    end,

    text = "Sua guilda recebeu %d XP pela derrota de %s.",
    text_dead = "Sua guilda perdeu %d XP ao ser derrotada por %s.",
    text_guild = "%s recebeu %d XP de guilda pela derrota de %s.",
    text_level = "A guilda avancou para o nivel %d!",
    text_level_lower = "A guilda caiu para o nivel %d."
}
