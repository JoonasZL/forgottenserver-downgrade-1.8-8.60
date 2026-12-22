-- teleport_floor_8650.lua
-- Quando pisa no piso ID 8650 com actionid 10078, teleporta o player para o templo

local teleportTile = MoveEvent()

-- configuração
local TILE_ID = 8650
local ACTION_ID = 10078
local DESTINATION = Position(155, 55, 7)

function teleportTile.onStepIn(creature, item, position, fromPosition)
    local player = creature:getPlayer()
    if not player then
        return true
    end

    if item.itemid == TILE_ID and item.actionid == ACTION_ID then
        player:teleportTo(DESTINATION)
        player:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Você foi teleportado para o templo.")
    end
    return true
end

teleportTile:type("stepin")
teleportTile:aid(ACTION_ID)
teleportTile:register()
