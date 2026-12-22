local ce = CreatureEvent("RegisterPlayerDeath")

function ce.onLogin(player)
    player:registerEvent("PlayerDeath")
    return true
end

ce:register()
