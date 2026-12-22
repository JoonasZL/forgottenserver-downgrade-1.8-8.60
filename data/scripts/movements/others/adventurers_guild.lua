local adventurersGuild = MoveEvent()

function adventurersGuild.onStepIn(creature, item, position, fromPosition)
    local player = creature:getPlayer()
    if not player then
        return true
    end

    -- destino fixo
    local destination = Position(155, 55, 7)

    -- opcional: limpar storage antigo se existir essa constante no seu servidor
    if Storage and Storage.AdventurersGuild and Storage.AdventurersGuild.Stone then
        player:setStorageValue(Storage.AdventurersGuild.Stone, -1)
    end

    player:teleportTo(destination)
    position:sendMagicEffect(CONST_ME_TELEPORT)
    destination:sendMagicEffect(CONST_ME_TELEPORT)
    return true
end

adventurersGuild:type("stepin")
adventurersGuild:aid(4255)
adventurersGuild:register()
