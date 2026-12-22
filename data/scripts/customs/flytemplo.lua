local fly = TalkAction("!fly")

-- Requisitos
local MIN_LEVEL = 200

-- Exaust (cooldown)
local EXHAUST_STORAGE = 90001
local EXHAUST_TIME = 5 -- segundos

local DESTINATIONS = {
    templo = Position(155, 55, 7),
    vip = Position(635, 91, 7),
    roullet = Position(32531, 32198, 7),
    trainer = Position(32678, 32436, 6),
    quests = Position(32370, 32129, 9),
    depot = Position(116, 54, 5),
    castle = Position(231, 118, 7),
    -- Leva ao portal de entrada, sem contornar a instancia privada.
    minning = Position(139, 50, 7),
}

local USAGE = "Uso: !fly templo, vip, roullet, trainer, quests, depot, castle ou minning."

function fly.onSay(player, words, param)
    param = (param or ""):lower():match("^%s*(.-)%s*$")

    -- nível mínimo
    if player:getLevel() < MIN_LEVEL then
        player:sendCancelMessage("Você precisa ser level " .. MIN_LEVEL .. " ou superior para usar este comando.")
        return false
    end

    local target = DESTINATIONS[param]
    if not target then
        player:sendCancelMessage(USAGE)
        return false
    end

    if param == "vip" and not player:isPremium() then
        player:sendCancelMessage("A área VIP é exclusiva para jogadores Premium.")
        return false
    end

    -- checa PZ
    local tile = player:getTile()
    if not tile or not tile:hasFlag(TILESTATE_PROTECTIONZONE) then
        player:sendCancelMessage("Você só pode usar este comando em área PZ.")
        return false
    end

    -- checa exaust
    local now = os.time()
    local nextUse = player:getStorageValue(EXHAUST_STORAGE)
    if nextUse ~= -1 and nextUse > now then
        local restante = nextUse - now
        player:sendCancelMessage("Aguarde " .. restante .. "s para usar novamente.")
        return false
    end

    -- efeitos
    local fromPosition = player:getPosition()
    if not player:teleportTo(target) then
        player:sendCancelMessage("Não foi possível teleportar para este destino agora.")
        return false
    end
    fromPosition:sendMagicEffect(CONST_ME_TELEPORT)
    target:sendMagicEffect(CONST_ME_TELEPORT)

    -- aplica exaust
    player:setStorageValue(EXHAUST_STORAGE, now + EXHAUST_TIME)

    return false
end

fly:separator(" ")
fly:register()
