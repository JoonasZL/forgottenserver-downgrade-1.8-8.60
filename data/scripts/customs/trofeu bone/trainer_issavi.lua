local tilesWithSpawns = {
    -- [Piso onde pisa] = { posições onde trainers são criados }
    ["33929:31485:7"] = {
        Position(33928, 31486, 7),
        Position(33930, 31486, 7)
    },
    ["33932:31485:7"] = {
        Position(33931, 31486, 7),
        Position(33933, 31486, 7)
    },
    ["33935:31485:7"] = {
        Position(33934, 31486, 7),
        Position(33936, 31486, 7)
    },
    ["33938:31485:7"] = {
        Position(33937, 31486, 7),
        Position(33939, 31486, 7)
    },
    ["33940:31485:7"] = {
        Position(33941, 31486, 7)
    },
    ["33943:31485:7"] = {
        Position(33942, 31486, 7),
        Position(33944, 31486, 7)
    },
    ["33946:31485:7"] = {
        Position(33945, 31486, 7),
        Position(33947, 31486, 7)
    }
}

local TRAINER_NAME = "Twister Trainer"

local function keyFromPosition(pos)
    return string.format("%d:%d:%d", pos.x, pos.y, pos.z)
end

local function spawnTrainers(positions)
    for _, pos in ipairs(positions) do
        local tile = Tile(pos)
        if tile and not tile:getTopCreature() then
            local trainer = Game.createMonster(TRAINER_NAME, pos)
            if trainer then
                pos:sendMagicEffect(CONST_ME_MAGIC_BLUE)
            end
        end
    end
end

local function removeTrainersFromPositions(positions)
    for _, pos in ipairs(positions) do
        local tile = Tile(pos)
        if tile then
            local creature = tile:getTopCreature()
            if creature and creature:isMonster() then
                creature:getPosition():sendMagicEffect(CONST_ME_POFF)
                creature:remove()
            end
        end
    end
end

-- StepIn event
local trainerStepIn = MoveEvent()
function trainerStepIn.onStepIn(creature, item, position, fromPosition)
    if not creature:isPlayer() then
        return true
    end
    local key = keyFromPosition(position)
    local spawnPositions = tilesWithSpawns[key]
    if spawnPositions then
        spawnTrainers(spawnPositions)
    end
    return true
end

-- StepOut event
local trainerStepOut = MoveEvent()
function trainerStepOut.onStepOut(creature, item, position, toPosition)
    if not creature:isPlayer() then
        return true
    end
    local key = keyFromPosition(position)
    local spawnPositions = tilesWithSpawns[key]
    if spawnPositions then
        removeTrainersFromPositions(spawnPositions)
    end
    return true
end

-- Registrar ambos eventos para cada posição
for tileStr, spawnPositions in pairs(tilesWithSpawns) do
    local x, y, z = tileStr:match("(%d+):(%d+):(%d+)")
    local pos = Position(tonumber(x), tonumber(y), tonumber(z))
   
    trainerStepIn:position(pos)
    trainerStepOut:position(pos)
end

trainerStepIn:type("stepin")
trainerStepIn:register()

trainerStepOut:type("stepout")
trainerStepOut:register()