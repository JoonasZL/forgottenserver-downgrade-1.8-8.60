local tilesPositions = {
    {x = 32810, y = 31594, z = 5},
    {x = 32810, y = 31595, z = 5}
}

local wallsPositions = {
    {x = 32796, y = 31595, z = 5},
}

local wallId = 1270

local function removeWalls()
    for _, pos in pairs(wallsPositions) do
        local wall = Tile(pos):getItemById(wallId)
        if wall then
            wall:remove()
        end
    end
end

local function createWalls()
    for _, pos in pairs(wallsPositions) do
        if not Tile(pos):getItemById(wallId) then
            Game.createItem(wallId, 1, pos)
        end
    end
end

local function checkPlayersOnTiles()
    for _, pos in pairs(tilesPositions) do
        local tileCreature = Tile(pos):getTopCreature()
        if tileCreature and tileCreature:isPlayer() then
            return true
        end
    end
    return false
end

local wallsStepIn = MoveEvent()
wallsStepIn:type("stepin")

function wallsStepIn.onStepIn(creature, item, position, fromPosition)
    local player = creature:getPlayer()
    if not player then
        return true
    end

    if checkPlayersOnTiles() then
        player:say("The walls have been removed.")
        removeWalls()
    end

    return true
end

for _, pos in pairs(tilesPositions) do
    wallsStepIn:position(pos)
end

wallsStepIn:register()

local wallsStepOut = MoveEvent()
wallsStepOut:type("stepout")

function wallsStepOut.onStepOut(creature, item, position, fromPosition)
    local player = creature:getPlayer()
    if not player then
        return true
    end

    if not checkPlayersOnTiles() then
        player:say("The walls have been created again.")
        createWalls()
    end

    return true
end

for _, pos in pairs(tilesPositions) do
    wallsStepOut:position(pos)
end

wallsStepOut:register()

local tilesPositions2 = {
    {x = 32794, y = 31595, z = 5},
}

local wallsPositions2 = {
    {x = 32796, y = 31576, z = 5},
}

local function removeWalls2()
    for _, pos in pairs(wallsPositions2) do
        local wall = Tile(pos):getItemById(wallId)
        if wall then
            wall:remove()
        end
    end
end

local function createWalls2()
    for _, pos in pairs(wallsPositions2) do
        if not Tile(pos):getItemById(wallId) then
            Game.createItem(wallId, 1, pos)
        end
    end
end

local function checkPlayersOnTiles2()
    for _, pos in pairs(tilesPositions2) do
        local tileCreature = Tile(pos):getTopCreature()
        if tileCreature and tileCreature:isPlayer() then
            return true
        end
    end
    return false
end

local wallsStepIn = MoveEvent()
wallsStepIn:type("stepin")

function wallsStepIn.onStepIn(creature, item, position, fromPosition)
    local player = creature:getPlayer()
    if not player then
        return true
    end

    if checkPlayersOnTiles2() then
        player:say("The walls have been removed.")
        removeWalls2()
    end

    return true
end

for _, pos in pairs(tilesPositions2) do
    wallsStepIn:position(pos)
end

wallsStepIn:register()

local wallsStepOut = MoveEvent()
wallsStepOut:type("stepout")

function wallsStepOut.onStepOut(creature, item, position, fromPosition)
    local player = creature:getPlayer()
    if not player then
        return true
    end

    if not checkPlayersOnTiles2() then
        player:say("The walls have been created again.")
        createWalls2()
    end

    return true
end

for _, pos in pairs(tilesPositions2) do
    wallsStepOut:position(pos)
end

wallsStepOut:register()