local chest = Action()

local rewardItem = 10477 -- ID do item
local rewardCount = 1 -- Quantidade
local storage = 987654

function chest.onUse(player, item, fromPosition, target, toPosition, isHotkey)

    if player:getStorageValue(storage) == 1 then
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Você já resgatou este item.")
        return true
    end

    local reward = player:addItem(rewardItem, rewardCount)

    if not reward then
        player:sendTextMessage(MESSAGE_STATUS_SMALL, "You don't have enough space!")
        return true
    end

    player:setStorageValue(storage, 1)

    player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Use o item para Ter acesso bosses first dragon")
    player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)

    return true
end

chest:aid(35010)
chest:register()