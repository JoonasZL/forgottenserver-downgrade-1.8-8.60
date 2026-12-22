local AOL_ITEM_ID = 3057
local AOL_PRICE = 50000

local aol = TalkAction("!aol")

function aol.onSay(player, words, param)
    if not player:hasTotalMoney(AOL_PRICE) then
        player:sendCancelMessage("Você precisa de 50.000 moedas de ouro para comprar um Amulet of Loss.")
        return false
    end

    local amulet = player:addItem(AOL_ITEM_ID, 1, false)
    if not amulet then
        player:sendCancelMessage("Não há espaço para receber o Amulet of Loss. Libere espaço e tente novamente.")
        return false
    end

    if not player:removeTotalMoney(AOL_PRICE) then
        amulet:remove()
        player:sendCancelMessage("Não foi possível concluir a compra do Amulet of Loss.")
        return false
    end

    player:sendTextMessage(MESSAGE_INFO_DESCR, "Você comprou um Amulet of Loss por 50.000 moedas de ouro.")
    return false
end

aol:register()
