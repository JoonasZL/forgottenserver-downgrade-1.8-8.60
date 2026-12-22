local staminaRefill = Action()

function staminaRefill.onUse(player, item, fromPosition, target, toPosition, isHotkey)
    -- Verifica se o jogador é válido
    if not player:isPlayer() then
        return false
    end

    -- ID do item de stamina refil: 51600
    if item:getId() == 51600 then
        -- Restaura stamina completa (2520 minutos = 42 horas em milissegundos)
        player:setStamina(2520)
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Sua stamina foi completamente restaurada!")
        item:remove(1) -- Remove 1 item após o uso
        return true
    end

    return false
end

staminaRefill:id(51600)
staminaRefill:register()

local staminaInfinite = Action()

function staminaInfinite.onUse(player, item, fromPosition, target, toPosition, isHotkey)
    -- Verifica se o jogador é válido
    if not player:isPlayer() then
        return false
    end

    -- ID do item de stamina infinita: 51599
    if item:getId() == 51599 then
        -- Restaura stamina completa (2520 minutos = 42 horas em milissegundos)
        player:setStamina(2520)
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Sua stamina foi completamente restaurada!")
        -- Item não é removido após o uso
        return true
    end

    return false
end

staminaInfinite:id(51599)
staminaInfinite:register()