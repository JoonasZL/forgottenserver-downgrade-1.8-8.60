local PORTAL_AID = 1001

-- Map editor:
-- - coloque este actionid no portal de entrada da forja;
-- - o holy portal de saida e registrado pela posicao abaixo.
local EXIT_PORTAL_POS = Position(32391, 32153, 7)

local INSTANCE_FROM = Position(32386, 32144, 7)
local INSTANCE_TO   = Position(32409, 32162, 7)

local FORGE_CONTAINER_ID    = 37122
local FORGE_CONTAINER_SLOTS = 2
-- Preencha depois que colocar o bau da forja no mapa.
-- A forja modal atual espera o bau 3 SQMs ao norte do glyph.
local FORGE_CONTAINER_POS   = nil -- Position(00000, 00000, 0)

-- Apenas referencia para voce preencher depois.
-- O glyph precisa ficar 3 SQMs ao sul do bau acima.
local FORGE_GLYPH_POS       = nil -- Position(00000, 00000, 0)

local instanceCounter = 20000
local returnPositions = {}

local function isForgeEnabled()
    return configManager.getBoolean(configKeys.FORGE_SYSTEM_ENABLED)
end

local function getInstanceCenter()
    return Position(
        math.floor((INSTANCE_FROM.x + INSTANCE_TO.x) / 2),
        math.floor((INSTANCE_FROM.y + INSTANCE_TO.y) / 2),
        INSTANCE_FROM.z
    )
end

local function isConfiguredPosition(pos)
    return pos and pos.x and pos.y and pos.z
        and pos.x > 0 and pos.y > 0 and pos.z >= 0
end

local function isInsideInstanceArea(pos)
    return pos.x >= INSTANCE_FROM.x and pos.x <= INSTANCE_TO.x
       and pos.y >= INSTANCE_FROM.y and pos.y <= INSTANCE_TO.y
       and pos.z >= INSTANCE_FROM.z and pos.z <= INSTANCE_TO.z
end

local function getForgeContainerByInstance(pos, instanceId)
    local tile = Tile(pos)
    if not tile then return nil end

    local items = tile:getItems()
    if not items then return nil end

    for _, item in ipairs(items) do
        if item:getId() == FORGE_CONTAINER_ID and item:getInstanceId() == instanceId then
            return item
        end
    end
    return nil
end

local function hasInstancedForgeContainer(pos)
    local tile = Tile(pos)
    if not tile then return false end

    local items = tile:getItems()
    if not items then return false end

    for _, item in ipairs(items) do
        if item:getId() == FORGE_CONTAINER_ID and item:getInstanceId() ~= 0 then
            return true
        end
    end
    return false
end

local function ensureForgeContainerAt(pos)
    if hasInstancedForgeContainer(pos) then return end

    local existing = getForgeContainerByInstance(pos, 0)
    if existing then
        local container = Container(existing.uid)
        if not container then
            existing:remove()
            Game.createContainer(FORGE_CONTAINER_ID, FORGE_CONTAINER_SLOTS, pos)
        end
    else
        Game.createContainer(FORGE_CONTAINER_ID, FORGE_CONTAINER_SLOTS, pos)
    end
end

local function createInstanceContent(instanceId)
    if instanceId == 0 then return end
    if not isConfiguredPosition(FORGE_CONTAINER_POS) then return end

    local globalContainer = getForgeContainerByInstance(FORGE_CONTAINER_POS, 0)
    if globalContainer then
        globalContainer:remove()
    end

    if not getForgeContainerByInstance(FORGE_CONTAINER_POS, instanceId) then
        Game.createContainer(FORGE_CONTAINER_ID, FORGE_CONTAINER_SLOTS, FORGE_CONTAINER_POS, instanceId)
    end
end

local function cleanupInstanceContent(instanceId)
    if instanceId == 0 then return end
    if not isConfiguredPosition(FORGE_CONTAINER_POS) then return end

    local item = getForgeContainerByInstance(FORGE_CONTAINER_POS, instanceId)
    if item then
        item:remove()
    end
    ensureForgeContainerAt(FORGE_CONTAINER_POS)
end

local function cleanupInstanceMonsters(instanceId)
    if instanceId == 0 then return end

    local area = Game.getInstanceArea(instanceId)
    if not area then return end

    local cx = math.floor((area.fromPos.x + area.toPos.x) / 2)
    local cy = math.floor((area.fromPos.y + area.toPos.y) / 2)
    local searchCenter = Position(cx, cy, area.fromPos.z)
    local rangeX = math.floor(math.abs(area.toPos.x - area.fromPos.x) / 2)
    local rangeY = math.floor(math.abs(area.toPos.y - area.fromPos.y) / 2)

    local spectators = Game.getSpectators(searchCenter, false, false, rangeX, rangeX, rangeY, rangeY)
    for _, spec in ipairs(spectators) do
        if spec:isMonster() and spec:getInstanceId() == instanceId then
            local summons = spec:getSummons()
            if summons then
                for _, summon in ipairs(summons) do
                    summon:remove()
                end
            end
            spec:remove()
        end
    end
end
local function cleanupInstance(player)
    local instanceId = player:getInstanceId()
    if instanceId == 0 then return end

    cleanupInstanceMonsters(instanceId)
    cleanupInstanceContent(instanceId)
    Game.unregisterInstanceArea(instanceId)

    returnPositions[player:getGuid()] = nil
end


local ENTRY_DEST = Position(32388, 32147, 7)

local function enterInstance(player, fromPosition)
    if not isForgeEnabled() then
        player:sendCancelMessage(RETURNVALUE_NOTPOSSIBLE)
        player:teleportTo(fromPosition, false, CONST_ME_NONE)
        fromPosition:sendMagicEffect(CONST_ME_POFF)
        return true
    end

    if player:getInstanceId() ~= 0 then
        player:sendTextMessage(MESSAGE_STATUS_CONSOLE_RED, "You are already inside an instance.")
        player:teleportTo(fromPosition, false, CONST_ME_NONE)
        return true
    end

    instanceCounter = instanceCounter + 1
    local newId = instanceCounter

    returnPositions[player:getGuid()] = fromPosition
    player:setInstanceIdRaw(newId)
    Game.registerInstanceArea(newId, INSTANCE_FROM, INSTANCE_TO)

    createInstanceContent(newId)

    player:teleportTo(ENTRY_DEST)
    return true
end

local function exitInstance(player)
    local instanceId = player:getInstanceId()
    if instanceId == 0 then
        return true
    end

    local returnPos = returnPositions[player:getGuid()]
    cleanupInstance(player)

    if returnPos then
        player:teleportTo(returnPos)
    else
        local temple = player:getTown():getTemplePosition()
        player:teleportTo(temple)
    end
    player:setInstanceId(0)
    return true
end

local entryMovement = MoveEvent()
function entryMovement.onStepIn(creature, item, position, fromPosition)
    local player = creature:getPlayer()
    if not player then return true end

    return enterInstance(player, fromPosition)
end
entryMovement:aid(PORTAL_AID)
entryMovement:type("stepin")
entryMovement:register()

local exitMovement = MoveEvent()
function exitMovement.onStepIn(creature, item, position, fromPosition)
    local player = creature:getPlayer()
    if not player then return true end

    return exitInstance(player)
end
exitMovement:position(EXIT_PORTAL_POS)
exitMovement:type("stepin")
exitMovement:register()

local logoutEvent = CreatureEvent("ForgeInstanceLogout")
function logoutEvent.onLogout(player)
    local instanceId = player:getInstanceId()
    if instanceId ~= 0 and isInsideInstanceArea(player:getPosition()) then
        cleanupInstance(player)
        local temple = player:getTown():getTemplePosition()
        player:teleportTo(temple)
        player:setInstanceId(0)
    end
    return true
end
logoutEvent:type("logout")
logoutEvent:register()

local loginEvent = CreatureEvent("ForgeInstanceLogin")
function loginEvent.onLogin(player)
    player:registerEvent("ForgeInstanceLogout")

    local pos = player:getPosition()
    if isInsideInstanceArea(pos) then
        local temple = player:getTown():getTemplePosition()
        if player:getInstanceId() ~= 0 then
            player:teleportTo(temple)
            player:setInstanceId(0)
        else
            player:setInstanceIdRaw(0)
            player:teleportTo(temple)
        end

    end

    return true
end
loginEvent:type("login")
loginEvent:register()
