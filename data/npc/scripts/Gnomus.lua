-- Script corrigido do NPC Gnomus com entrega de suspicious devices

local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)
NpcSystem.parseParameters(npcHandler)

function onCreatureAppear(cid) npcHandler:onCreatureAppear(cid) end
function onCreatureDisappear(cid) npcHandler:onCreatureDisappear(cid) end
function onCreatureSay(cid, type, msg) npcHandler:onCreatureSay(cid, type, msg) end
function onThink() npcHandler:onThink() end

local playerTopic = {}
local quantidade = {}

local function greetCallback(cid)
    local player = Player(cid)
    if player then
        npcHandler:setMessage(MESSAGE_GREET, "Greetings, member of the Bigfoot Brigade. We could really use some {status} from you right now. You should prove {suspicious device} to our alliance.")
        playerTopic[cid] = 1
    end
    npcHandler:addFocus(cid)
    return true
end

local function creatureSayCallback(cid, type, msg)
    if not npcHandler:checkInteraction(cid) then
        return false
    end

    local player = Player(cid)
    local message = msg:lower()
    local topic = npcHandler.topic[cid] or 0

    -- Inicia entrega dos devices
    if message:match("suspicious device") then
        npcHandler:say("How many suspicious devices do you want to offer?", cid)
        npcHandler.topic[cid] = 55
        return true
    end

    -- Lê quantidade de devices
    if topic == 55 then
        local amount = tonumber(msg)
        if amount and amount > 0 then
            quantidade[cid] = amount
            local plural = amount > 1 and "s" or ""
            npcHandler:say("You want to offer " .. amount .. " suspicious device" .. plural .. ". Which leader shall have it? {gnomes}, {dwarves}, or {scouts}?", cid)
            npcHandler.topic[cid] = 56
        else
            npcHandler:say("Please enter a valid number.", cid)
        end
        return true
    end

    -- Confirma a entrega para uma faccao
    if topic == 56 then
        local amount = quantidade[cid] or 0
        if amount == 0 or player:getItemCount(27653) < amount then
            npcHandler:say("You don't have enough suspicious devices.", cid)
            npcHandler.topic[cid] = 1
            return true
        end

        local plural = amount > 1 and "s" or ""
        local faction = nil
        local storage = nil

        if message == "gnomes" then
            faction = "gnomes"
            storage = Storage.DangerousDepths.Gnomes.Status
        elseif message == "dwarves" then
            faction = "dwarves"
            storage = Storage.DangerousDepths.Dwarves.Status
        elseif message == "scouts" then
            faction = "scouts"
            storage = Storage.DangerousDepths.Scouts.Status
        end

        if faction and storage then
            player:removeItem(27653, amount)
            player:setStorageValue(storage, player:getStorageValue(storage) + amount)
            player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You earned " .. amount .. " point" .. plural .. " on the " .. faction .. " mission.")
            npcHandler:say("Thank you. Your contribution to the " .. faction .. " has been noted.", cid)
        else
            npcHandler:say("I don't understand which faction you're referring to.", cid)
        end

        npcHandler.topic[cid] = 1
        return true
    end

    -- Consulta status
    if message == "status" then
        npcHandler:say("Which faction's status would you like to know? {gnomes}, {dwarves}, or {scouts}?", cid)
        npcHandler.topic[cid] = 5
        return true
    end

    if topic == 5 then
        local status = 0
        if message == "gnomes" then
            status = math.max(player:getStorageValue(Storage.DangerousDepths.Gnomes.Status), 0)
            npcHandler:say("You have " .. status .. " point(s) with the gnomes.", cid)
        elseif message == "dwarves" then
            status = math.max(player:getStorageValue(Storage.DangerousDepths.Dwarves.Status), 0)
            npcHandler:say("You have " .. status .. " point(s) with the dwarves.", cid)
        elseif message == "scouts" then
            status = math.max(player:getStorageValue(Storage.DangerousDepths.Scouts.Status), 0)
            npcHandler:say("You have " .. status .. " point(s) with the scouts.", cid)
        else
            npcHandler:say("I don't know that faction.", cid)
        end
        npcHandler.topic[cid] = 1
        return true
    end

    return false
end

npcHandler:setCallback(CALLBACK_GREET, greetCallback)
npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, creatureSayCallback)
npcHandler:addModule(FocusModule:new())