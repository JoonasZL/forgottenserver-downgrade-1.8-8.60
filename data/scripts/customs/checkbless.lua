-- Define constants if not already defined
local MESSAGE_STATUS_WARNING = MESSAGE_STATUS_WARNING or 21
local CONST_SLOT_NECKLACE = CONST_SLOT_NECKLACE or 1

local blessWarning = CreatureEvent("BlessWarningOnLogin")

function blessWarning.onLogin(player)
    if not player or not player:isPlayer() then
        --print("[BlessWarningOnLogin] Erro: player é nulo ou não é um jogador")
        return true
    end

--print("[BlessWarningOnLogin] Player " .. player:getName() .. " logged in, hasBlessing(5)=" .. tostring(player:hasBlessing(5)))

    -- Check if player has blessing 5 or Amulet of Loss (ID 3057)
    if not player:hasBlessing(5) then
        if player:getSlotItem(CONST_SLOT_NECKLACE) and player:getSlotItem(CONST_SLOT_NECKLACE):getId() == 3057 then
            --print("[BlessWarningOnLogin] Player " .. player:getName() .. " tem Amulet of Loss, mensagem não enviada")
            return true
        end

        -- Send red warning message
        local message = "[Proteção] Você está sem bênçãos. Use !bless para comprá-las ou equipe um Amulet of Loss para reduzir as perdas em caso de morte."
        player:sendTextMessage(MESSAGE_STATUS_WARNING, message)
        --print("[BlessWarningOnLogin] Mensagem enviada para " .. player:getName() .. ": " .. message)
    end

    return true
end

blessWarning:type("login")
blessWarning:register()