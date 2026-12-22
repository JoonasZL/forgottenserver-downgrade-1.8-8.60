local action = Action()

local storage = 987655

function action.onUse(player, item, fromPosition, target, toPosition, isHotkey)

    if player:getStorageValue(storage) == 1 then
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Você já utilizou este item!")
        return true
    end

    player:setStorageValue(Storage.FirstDragon.Questline, 1)
    player:setStorageValue(Storage.FirstDragon.DragonCounter, 200)
    player:setStorageValue(Storage.FirstDragon.ChestCounter, 5)
    player:setStorageValue(Storage.FirstDragon.SecretsCounter, 3)
    player:setStorageValue(Storage.FirstDragon.GelidrazahAccess, 1)

    player:setStorageValue(storage, 1)

    player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Todas as permissoes First Dragon foram liberadas!")
    player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)

    item:remove(1)

    return true
end

action:id(10477)
action:register()