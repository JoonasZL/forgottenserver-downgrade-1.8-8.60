local event = Event()

event.onSpawn = function(monster, position, startup, artificial)
    local monsterType = monster:getType()
    if not monsterType or not monsterType:isRewardBoss() then
        return true
    end

    -- Nem todos os cores expõem Monster:setReward().
    -- A consulta protegida evita erro ao tentar indexar userdata
    -- ou chamar um método que não existe neste source.
    local methodOk, setRewardMethod = pcall(function()
        return monster.setReward
    end)

    if methodOk and type(setRewardMethod) == "function" then
        local callOk, callError = pcall(setRewardMethod, monster, true)

        if not callOk then
            print(
                "[MonsterSpawn] Falha ao executar setReward: "
                .. tostring(callError)
            )
        end
    end

    return true
end

event:register()
