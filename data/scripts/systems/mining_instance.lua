-- Sala de mineracao compartilhando o mapa, mas isolada por instance ID.
-- O item de entrada no mapa deve ter Action ID 29955.
local ROOM_FROM = Position(890, 64, 6)
local ROOM_TO = Position(892, 66, 6)
local ENTRY = Position(891, 65, 6)
local CRYSTAL = Position(891, 64, 6)
local EXIT = Position(891, 66, 6)
local TEMPLE = Position(140, 50, 7)
local PICK_ID = 3456
local CRYSTAL_ID = 27506
local INTERVAL = configMining.level.cycleMilliseconds or 5120
local MINING_OPCODE = 224
local sessions = {}
local nextInstanceId = 790000

MiningSession = MiningSession or {}

function MiningSession.isMining(player)
    local session = player and sessions[player:getGuid()]
    return session ~= nil and session.mining == true
        and player:getInstanceId() == session.instanceId
end

local function samePosition(a, b)
    return a and b and a.x == b.x and a.y == b.y and a.z == b.z
end

local function nearCrystal(pos)
    return pos and pos.z == CRYSTAL.z
        and math.abs(pos.x - CRYSTAL.x) <= 1
        and math.abs(pos.y - CRYSTAL.y) <= 1
end

local function insideRoom(pos)
    return pos and pos.x >= ROOM_FROM.x and pos.x <= ROOM_TO.x
        and pos.y >= ROOM_FROM.y and pos.y <= ROOM_TO.y and pos.z == ROOM_FROM.z
end

local function stopMining(session)
    if session.event then
        stopEvent(session.event)
        session.event = nil
    end
    session.mining = false
end

local function removeTemporaryPicks(player)
    local function removeIfTemporary(item)
        if item and item:getId() == PICK_ID
            and item:getCustomAttribute("mining_instance_owner") == player:getGuid() then
            item:remove()
        end
    end
    for slot = 1, 10 do
        local item = player:getSlotItem(slot)
        if item then
            if item:isContainer() then
                for _, child in ipairs(item:getItems(true)) do
                    removeIfTemporary(child)
                end
            else
                removeIfTemporary(item)
            end
        end
    end
    for x = ROOM_FROM.x, ROOM_TO.x do
        for y = ROOM_FROM.y, ROOM_TO.y do
            local tile = Tile(Position(x, y, ROOM_FROM.z))
            if tile then
                for _, item in ipairs(tile:getItems()) do removeIfTemporary(item) end
            end
        end
    end
end

local function finish(player)
    local session = sessions[player:getGuid()]
    if not session then return false end
    if session.mining then
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE,
            "Mineração encerrada: você saiu da instância.")
    end
    stopMining(session)
    removeTemporaryPicks(player)
    if player:getInstanceId() == session.instanceId then
        player:setInstanceIdRaw(0)
        player:teleportTo(TEMPLE, false, CONST_ME_NONE)
        TEMPLE:sendMagicEffect(CONST_ME_TELEPORT)
    end
    Game.unregisterInstanceArea(session.instanceId)
    sessions[player:getGuid()] = nil
    return true
end

local function getMiningState(player)
    -- Migra jogadores da tabela antiga (máximo 4) sem aproveitar um contador
    -- incompatível com a nova curva de Fishing.
    if player:getStorageValue(configMining.level.storageMigration) ~= 1 then
        local oldLevel = player:getStorageValue(configMining.level.storageNivel)
        player:setStorageValue(configMining.level.storageNivel,
            math.max(1, math.min(configMining.level.maxLevel, oldLevel)))
        player:setStorageValue(configMining.level.storageTentativas, 0)
        player:setStorageValue(configMining.level.storageMigration, 1)
    end
    local tries = math.max(0, player:getStorageValue(configMining.level.storageTentativas))
    local level = math.max(1, math.min(configMining.level.maxLevel,
        player:getStorageValue(configMining.level.storageNivel)))
    local required = player:getVocation():getRequiredSkillTries(SKILL_FISHING, level + 9)
    local percent = level >= configMining.level.maxLevel and 100
        or math.min(99, math.floor((tries / math.max(1, required)) * 100))
    return level, tries, required, percent
end

local function sendMiningState(player)
    if not AstraClientSessions or not AstraClientSessions[player:getId()] then return end
    local level, _, _, percent = getMiningState(player)
    player:sendExtendedOpcode(MINING_OPCODE, string.format("%d|%d", level, percent))
end

local function addMiningTry(player)
    local level, tries, required = getMiningState(player)
    if level >= configMining.level.maxLevel then
        sendMiningState(player)
        return level
    end

    -- A progressão é calibrada para Mining 100 em 15 dias contínuos.
    tries = tries + (configMining.level.triesPerCycle or 9)
    if tries >= required then
        level = level + 1
        tries = 0
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE,
            string.format("Você avançou para Mining nível %d!", level))
    end
    player:setStorageValue(configMining.level.storageTentativas, tries)
    player:setStorageValue(configMining.level.storageNivel, level)
    sendMiningState(player)
    return level
end

local function reward(player, level, isSpecialPick)
    local total = 0
    local eligible = {}
    for _, entry in ipairs(configMining.itens) do
        local minimumLevel = entry.level or 1
        if level >= minimumLevel
            and ItemType(entry.itemid):getId() ~= 0 then
            local chance = entry.chance or 0
            if isSpecialPick then
                chance = chance * (configMining.specialPickRewardMultiplier or 1)
            end
            total = total + chance
            eligible[#eligible + 1] = {id = entry.itemid, limit = total}
        end
    end
    local roll = math.random()
    for _, entry in ipairs(eligible) do
        if roll < entry.limit then
            local item = player:addItem(entry.id, 1, true)
            if item then
                player:sendTextMessage(MESSAGE_EVENT_ADVANCE,
                    "Mineração: você encontrou " .. ItemType(entry.id):getName() .. ".")
            end
            break
        end
    end
end

local function miningTick(guid)
    local session = sessions[guid]
    if not session or not session.mining then return end
    local player = Player(session.playerId)
    if not player or player:getInstanceId() ~= session.instanceId then
        stopMining(session)
        return
    end
    if not nearCrystal(player:getPosition()) then
        stopMining(session)
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE,
            "Mineracao interrompida: fique a no maximo 1 SQM do cristal enquanto trabalha.")
        return
    end
    if not configMining._isAnyPick(session.pickId)
        or player:getItemCount(session.pickId) < 1 then
        stopMining(session)
        return
    end
    local tile = Tile(CRYSTAL)
    if not tile or not tile:getItemById(CRYSTAL_ID) then
        stopMining(session)
        return
    end
    player:resetIdleTime()
    local level = addMiningTry(player)
    if configMining.hit.active and math.random() < configMining.hit.chance then
        local damage = math.min(
            math.max(1, math.floor(player:getMaxHealth() * (configMining.hit.healthPercent or 5) / 100)),
            player:getHealth() - 1)
        if damage > 0 then player:addHealth(-damage) end
    else
        reward(player, level, configMining._isSpecialPick(session.pickId))
    end
    -- A pick acerta o cristal apenas na tela do dono desta instancia.
    CRYSTAL:sendMagicEffect(CONST_ME_STONES, player)
    session.event = addEvent(miningTick, INTERVAL, guid)
end

function MiningSession.handlePick(player, item, target, toPosition)
    local session = sessions[player:getGuid()]
    if not session or player:getInstanceId() ~= session.instanceId
        or not samePosition(toPosition, CRYSTAL) then
        return false
    end
    if not target or not target:isItem() or target:getId() ~= CRYSTAL_ID then
        return false
    end
    if session.mining then
        stopMining(session)
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Mineracao interrompida.")
    else
        if not configMining._isAnyPick(item:getId()) then
            return false
        end
        session.mining = true
        session.playerId = player:getId()
        session.pickId = item:getId()
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE,
            "Mineracao automatica iniciada. Use a pick no cristal novamente para parar.")
        session.event = addEvent(miningTick, INTERVAL, player:getGuid())
    end
    return true
end

local entry = Action()
function entry.onUse(player, item, fromPosition, target, toPosition, isHotkey)
    if player:getInstanceId() ~= 0 then
        player:sendCancelMessage("Saia da instancia atual antes de entrar na mineracao.")
        return true
    end
    nextInstanceId = nextInstanceId + 1
    local instanceId = nextInstanceId
    Game.registerInstanceArea(instanceId, ROOM_FROM, ROOM_TO)
    local session = {instanceId = instanceId, playerId = player:getId()}
    sessions[player:getGuid()] = session
    player:setInstanceIdRaw(instanceId)
    player:teleportTo(ENTRY, false, CONST_ME_NONE)
    ENTRY:sendMagicEffect(CONST_ME_TELEPORT, instanceId)
    if player:getItemCount(PICK_ID) == 0 and player:getItemCount(32711) == 0 then
        local pick = player:addItem(PICK_ID, 1, true, 1, CONST_SLOT_BACKPACK)
        if pick then
            pick:setCustomAttribute("mining_instance_owner", player:getGuid())
            pick:setInstanceId(instanceId)
        else
            player:sendTextMessage(MESSAGE_STATUS_WARNING,
                "Não foi possível entregar a picareta. Libere espaço e entre novamente.")
        end
    end
    player:sendTextMessage(MESSAGE_EVENT_ADVANCE,
        "Use a pick no cristal para iniciar ou parar a mineracao. Pise no portal ao sul para sair.")
    sendMiningState(player)
    return true
end
entry:aid(29955)
entry:register()

local exit = MoveEvent()
function exit.onStepIn(creature, item, position, fromPosition)
    local player = creature:getPlayer()
    if player then finish(player) end
    return true
end
exit:position(EXIT)
exit:type("stepin")
exit:register()

-- Protege a limpeza caso o teleporte nativo do piso execute antes do MoveEvent.
local watchdog = GlobalEvent("MiningInstanceWatchdog")
function watchdog.onThink(interval)
    for guid, session in pairs(sessions) do
        local player = Player(session.playerId)
        if player and (player:getInstanceId() ~= session.instanceId
            or not insideRoom(player:getPosition())) then
            finish(player)
        elseif player and session.mining and not nearCrystal(player:getPosition())
            and not samePosition(player:getPosition(), EXIT) then
            stopMining(session)
            player:sendTextMessage(MESSAGE_EVENT_ADVANCE,
                "Mineracao interrompida: fique a no maximo 1 SQM do cristal enquanto trabalha.")
        end
    end
    return true
end
watchdog:interval(2000)
watchdog:register()

local logout = CreatureEvent("MiningInstanceLogout")
function logout.onLogout(player)
    finish(player)
    return true
end
logout:register()

local login = CreatureEvent("MiningInstanceLogin")
function login.onLogin(player)
    player:registerEvent("MiningInstanceLogout")
    player:registerEvent("MiningInstanceOpcode")
    if insideRoom(player:getPosition()) and not sessions[player:getGuid()] then
        removeTemporaryPicks(player)
        player:setInstanceIdRaw(0)
        player:teleportTo(TEMPLE, false, CONST_ME_NONE)
    end
    return true
end
login:register()

local miningOpcode = CreatureEvent("MiningInstanceOpcode")
function miningOpcode.onExtendedOpcode(player, opcode, buffer)
    if opcode == MINING_OPCODE and buffer == "request" then
        sendMiningState(player)
    end
    return true
end
miningOpcode:register()
