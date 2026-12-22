local config = {
    maxIdleTime = 15 * 60 * 1000, -- 15 minutos em milissegundos
    kickAfterWarn = 1 * 60 * 1000 -- 1 minuto depois do aviso
}

-- Controla quem já recebeu o aviso.
-- Não tenta alterar o idleTime interno do servidor.
local warnedPlayers = {}

-- Registra o evento nos jogadores comuns.
local loginEvent = CreatureEvent("RegisterIdleTime")

function loginEvent.onLogin(player)
    warnedPlayers[player:getId()] = nil

    if not player:getGroup():getAccess() then
        player:registerEvent("IdleTime")
    end

    return true
end

loginEvent:register()

-- Verifica o tempo de inatividade.
local idleEvent = CreatureEvent("IdleTime")

function idleEvent.onThink(player, interval)
    local playerId = player:getId()
    local tile = Tile(player:getPosition())

    -- Mantém o comportamento original: não verifica em tile NOLOGOUT.
    if not tile or tile:hasFlag(TILESTATE_NOLOGOUT) then
        return true
    end

    -- O próprio core atualiza e reinicia esse valor quando o jogador age.
    local idleTime = player:getIdleTime()

    -- Se voltou a realizar ações, permite um novo aviso futuramente.
    if idleTime < config.maxIdleTime then
        warnedPlayers[playerId] = nil
        return true
    end

    -- Expulsa depois do tempo máximo + tolerância.
    if idleTime >= (config.maxIdleTime + config.kickAfterWarn) then
        warnedPlayers[playerId] = nil
        player:remove()
        return true
    end

    -- Envia o aviso apenas uma vez.
    if not warnedPlayers[playerId] then
        warnedPlayers[playerId] = true

        player:sendTextMessage(
            MESSAGE_STATUS_WARNING,
            "There was no variation in your behaviour for "
                .. math.floor(config.maxIdleTime / (60 * 1000))
                .. " minutes. You will be disconnected in one minute if there is no change in your actions until then."
        )
    end

    return true
end

idleEvent:register()