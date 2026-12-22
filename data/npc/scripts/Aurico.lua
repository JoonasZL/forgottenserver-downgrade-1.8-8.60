local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)
NpcSystem.parseParameters(npcHandler)

local GOLD_TOKEN = 22721
local mounts = {
    {"Donkey", 13, 50},
    {"Black Sheep", 4, 60}, {"Racing Bird", 2, 60}, {"Tamed Panda", 19, 60},
    {"Walker", 43, 60}, {"War Bear", 3, 60}, {"Water Buffalo", 35, 60},
    {"Kingly Deer", 18, 70}, {"Noble Lion", 40, 70}, {"Widow Queen", 1, 70},
    {"Gloothomotive", 194, 80}, {"Rapid Boar", 10, 80},
    {"Dragonling", 31, 90}, {"Gnarlhound", 32, 90},
    {"Crystal Wolf", 16, 100}, {"Dromedary", 20, 100},
    {"Draptor", 6, 125}, {"Giant Beaver", 201, 125}, {"Hibernal Moth", 131, 125},
    {"Manta Ray", 28, 125}, {"The Hellgrip", 39, 125},
    {"Titanica", 7, 150}, {"Undead Cavebear", 12, 150}, {"Ursagrodon", 38, 150},
    {"War Horse", 17, 150}, {"Scorpion King", 21, 175}, {"Shock Head", 42, 175},
    {"Mole", 119, 200}, {"Sparkion", 94, 200}, {"Stone Rhino", 106, 200},
    {"White Lion", 174, 200}, {"Crimson Ray", 33, 225}, {"Steelbeak", 34, 250},
    {"Fleeting Knowledge", 126, 300}, {"Foxmouse", 218, 300},
    {"Shelldon", 183, 300}, {"Tiger Slug", 14, 300}, {"Tin Lizzard", 8, 300},
    {"Armoured War Horse", 23, 350}, {"Azudocus", 44, 350},
    {"Midnight Panther", 5, 350}
}

local byName = {}
for _, mount in ipairs(mounts) do
    byName[mount[1]:lower()] = mount
end
byName["shellodon"] = byName["shelldon"] -- Nome registrado em mounts.xml.

local pending = {}

function onCreatureAppear(cid) npcHandler:onCreatureAppear(cid) end
function onCreatureDisappear(cid)
    pending[cid] = nil
    npcHandler:onCreatureDisappear(cid)
end
function onCreatureSay(cid, messageType, message) npcHandler:onCreatureSay(cid, messageType, message) end
function onThink() npcHandler:onThink() end

local function creatureSayCallback(cid, messageType, message)
    if not npcHandler:checkInteraction(cid) then
        return false
    end

    local player = Player(cid)
    local request = message:lower():match("^%s*(.-)%s*$")
    if request == "montarias" or request == "lista" or request == "precos" or request == "preços" then
        npcHandler:say("Meu catálogo vai de 50 a 350 Gold Tokens. Diga {50}, {60}, {70}, {80}, {90}, {100}, {125}, {150}, {175}, {200}, {225}, {250}, {300} ou {350} para ver cada faixa. Para comprar, diga o nome da montaria.", cid)
        return true
    end

    local price = tonumber(request)
    if price then
        local names = {}
        for _, mount in ipairs(mounts) do
            if mount[3] == price then
                names[#names + 1] = "{" .. mount[1] .. "}"
            end
        end
        if #names > 0 then
            npcHandler:say(price .. " Gold Tokens: " .. table.concat(names, ", ") .. ". Diga o nome da montaria que deseja.", cid)
        else
            npcHandler:say("Não tenho montarias nessa faixa. Diga {lista} para consultar os preços.", cid)
        end
        return true
    end

    if request == "sim" or request == "yes" then
        local mount = pending[cid]
        pending[cid] = nil
        if not mount then
            npcHandler:say("Primeiro escolha uma montaria. Depois, confirme a compra.", cid)
        elseif player:hasMount(mount[2]) then
            npcHandler:say("Você já tem essa montaria. Escolha outra montaria para continuar.", cid)
        elseif player:getItemCount(GOLD_TOKEN) < mount[3] then
            npcHandler:say("Faltam Gold Tokens: esta montaria custa " .. mount[3] .. ". Volte quando a bolsa estiver mais otimista.", cid)
        elseif not player:removeItem(GOLD_TOKEN, mount[3]) then
            npcHandler:say("Não consegui recolher os Gold Tokens. Confira se estão com você e tente novamente.", cid)
        elseif player:addMount(mount[2]) then
            npcHandler:say("Negocio fechado! " .. mount[1] .. " já é sua. Cuide bem dela. Meu contrato não cobre mordidas.", cid)
            player:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
        else
            player:addItem(GOLD_TOKEN, mount[3])
            npcHandler:say("Não consegui liberar a montaria. Seus Gold Tokens foram devolvidos. Tente novamente.", cid)
        end
        return true
    end

    if request == "nao" or request == "não" or request == "no" then
        pending[cid] = nil
        npcHandler:say("Sem pressa. Escolher montaria e quase tao importante quanto escolher para onde fugir.", cid)
        return true
    end

    local mount = byName[request]
    if mount then
        pending[cid] = nil
        if player:hasMount(mount[2]) then
            npcHandler:say("Você já possui " .. mount[1] .. ". Minha loja vende montarias, não segundas pernas para a mesma.", cid)
        else
            pending[cid] = mount
            npcHandler:say(mount[1] .. " custa " .. mount[3] .. " Gold Tokens. Você confirma a compra? Diga {sim} ou {nao}.", cid)
        end
        return true
    end
    return false
end

npcHandler:setMessage(MESSAGE_GREET, "Olá, |PLAYERNAME|! Sou Aurico, especialista em montarias e péssimas piadas. Diga {montarias} para ver meu catálogo de Gold Tokens.")
npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, creatureSayCallback)
npcHandler:addModule(FocusModule:new())
