local luckyChestId = 51609

-- Pasta de logs (relativa à raiz do server)
local LOG_DIR = "data/logs/baus/"

-- Cria a pasta de logs se necessário (Linux: mkdir -p)
local function ensureLogDir()
    local testPath = LOG_DIR .. ".perm_test"
    local f = io.open(testPath, "a")
    if f then
        f:close()
        os.remove(testPath)
        return true
    end
    -- tenta criar a pasta (em builds Linux)
    os.execute('mkdir -p "' .. LOG_DIR .. '"')
    -- tenta de novo
    f = io.open(testPath, "a")
    if f then
        f:close()
        os.remove(testPath)
        return true
    end
    return false
end

-- Converte nome do jogador para nome de arquivo seguro
local function sanitizeFilename(name)
    -- substitui qualquer coisa que não seja letra/número/_/- por _
    local safe = name:gsub("[^%w%-_]", "_")
    -- limita tamanho exagerado
    if #safe > 64 then
        safe = safe:sub(1, 64)
    end
    return safe
end

-- Escreve uma linha de log no arquivo do jogador
local function writeChestLog(playerName, rewardName)
    if not ensureLogDir() then
        -- se não houver permissão para logar, só retorna silenciosamente
        return
    end
    local fileName = sanitizeFilename(playerName) .. ".log"
    local path = LOG_DIR .. fileName
    local f = io.open(path, "a")
    if not f then return end

    local ts = os.date("%Y-%m-%d %H:%M:%S")
    f:write(string.format("nome: %s\n", playerName))
    f:write(string.format("data e hora: %s\n", ts))
    f:write(string.format("item sorteado: %s\n\n", rewardName))
    f:close()
end

local rewardItems = {
    -- RARE (1% total) - Hierarquia de raridade
    
    -- Grand Sanguine (MAIS RARO) - 0.008% cada (11 itens = 0.088%)
    {id = 43865, name = "Grand Sanguine Blade", rarity = "rare", weight = 0.008},
    {id = 43867, name = "Grand Sanguine Cudgel", rarity = "rare", weight = 0.008},
    {id = 43869, name = "Grand Sanguine Hatchet", rarity = "rare", weight = 0.008},
    {id = 43871, name = "Grand Sanguine Razor", rarity = "rare", weight = 0.008},
    {id = 43873, name = "Grand Sanguine Bludgeon", rarity = "rare", weight = 0.008},
    {id = 43875, name = "Grand Sanguine Battleaxe", rarity = "rare", weight = 0.008},
    {id = 43878, name = "Grand Sanguine Bow", rarity = "rare", weight = 0.008},
    {id = 43880, name = "Grand Sanguine Crossbow", rarity = "rare", weight = 0.008},
    {id = 43883, name = "Grand Sanguine Coil", rarity = "rare", weight = 0.008},
    {id = 43886, name = "Grand Sanguine Rod", rarity = "rare", weight = 0.008},
    {id = 50158, name = "Grand Sanguine Claws", rarity = "rare", weight = 0.008},
    
    -- Sanguine (20% menos raro que Grand Sanguine) - 0.01% cada (10 itens = 0.1%)
    {id = 43864, name = "Sanguine Blade", rarity = "rare", weight = 0.01},
    {id = 43866, name = "Sanguine Cudgel", rarity = "rare", weight = 0.01},
    {id = 43868, name = "Sanguine Hatchet", rarity = "rare", weight = 0.01},
    {id = 43870, name = "Sanguine Razor", rarity = "rare", weight = 0.01},
    {id = 43872, name = "Sanguine Bludgeon", rarity = "rare", weight = 0.01},
    {id = 43874, name = "Sanguine Battleaxe", rarity = "rare", weight = 0.01},
    {id = 43876, name = "Sanguine Legs", rarity = "rare", weight = 0.01},
    {id = 43877, name = "Sanguine Bow", rarity = "rare", weight = 0.01},
    {id = 43879, name = "Sanguine Crossbow", rarity = "rare", weight = 0.01},
    {id = 43881, name = "Sanguine Greaves", rarity = "rare", weight = 0.01},
    
    -- Stamina Infinita (10% menos raro que Sanguine) - 0.011% cada
    {id = 51599, name = "Stamina Infinita", rarity = "rare", weight = 0.011},
    
    -- Falcon/Soul (10% menos raro que Sanguine) - 0.011% cada (16 itens = 0.176%)
    -- Falcon Items
    {id = 51561, name = "Falcon Kina Helmet", rarity = "rare", weight = 0.011},
    {id = 51562, name = "Falcon Kina Armor", rarity = "rare", weight = 0.011},
    {id = 51563, name = "Falcon Kina Legs", rarity = "rare", weight = 0.011},
    {id = 51542, name = "Falcon Kina Boots", rarity = "rare", weight = 0.011},
    {id = 51544, name = "Falcon Kina Backpack", rarity = "rare", weight = 0.011},
    {id = 51543, name = "Falcon Kina Ring", rarity = "rare", weight = 0.011},
    {id = 51541, name = "Falcon Kina Amulet", rarity = "rare", weight = 0.011},
    {id = 51545, name = "Falcon Kina Honour", rarity = "rare", weight = 0.011},
    -- Soul Items
    {id = 51526, name = "Soul Mage Hood", rarity = "rare", weight = 0.011},
    {id = 51534, name = "Soul Pally Helmet", rarity = "rare", weight = 0.011},
    {id = 51595, name = "Soul Mage Mantle", rarity = "rare", weight = 0.011},
    {id = 51556, name = "Soul Pally Armor", rarity = "rare", weight = 0.011},
    {id = 51535, name = "Soul Pally Legs", rarity = "rare", weight = 0.011},
    {id = 51596, name = "Soul Mage Legs", rarity = "rare", weight = 0.011},
    {id = 51557, name = "Soul Pally Boots", rarity = "rare", weight = 0.011},
    {id = 51527, name = "Soul Mage Boots", rarity = "rare", weight = 0.011},
    
    -- SEMI-RARE (29% total) - Agora tratados como comuns
    {id = 51600, name = "Stamina Refil", rarity = "common", weight = 12.0},
    {id = 51604, name = "POT 50%", rarity = "common", weight = 12.0},
    {id = 51601, name = "POT 150%", rarity = "common", weight = 2.5},
    {id = 51606, name = "Elixir Supreme", rarity = "common", weight = 2.5},
    
    -- COMMON (70% total) - 30 itens com 2.33% cada
    {id = 3360, name = "Golden Armor", rarity = "common", weight = 2.33},
    {id = 3370, name = "Knight Armor", rarity = "common", weight = 2.33},
    {id = 3381, name = "Crown Armor", rarity = "common", weight = 2.33},
    {id = 3399, name = "Elven Mail", rarity = "common", weight = 2.33},
    {id = 3356, name = "Devil Helmet", rarity = "common", weight = 2.33},
    {id = 3385, name = "Crown Helmet", rarity = "common", weight = 2.33},
    {id = 3392, name = "Royal Helmet", rarity = "common", weight = 2.33},
    {id = 3396, name = "Dwarven Helmet", rarity = "common", weight = 2.33},
    {id = 3382, name = "Crown Legs", rarity = "common", weight = 2.33},
    {id = 3419, name = "Crown Shield", rarity = "common", weight = 2.33},
    {id = 3420, name = "Demon Shield", rarity = "common", weight = 2.33},
    {id = 3434, name = "Vampire Shield", rarity = "common", weight = 2.33},
    {id = 3280, name = "Fire Sword", rarity = "common", weight = 2.33},
    {id = 3281, name = "Giant Sword", rarity = "common", weight = 2.33},
    {id = 7383, name = "Relic Sword", rarity = "common", weight = 2.33},
    {id = 7386, name = "Mercenary Sword", rarity = "common", weight = 2.33},
    {id = 3323, name = "Dwarven Axe", rarity = "common", weight = 2.33},
    {id = 3328, name = "Daramian Waraxe", rarity = "common", weight = 2.33},
    {id = 3342, name = "War Axe", rarity = "common", weight = 2.33},
    {id = 7456, name = "Noble Axe", rarity = "common", weight = 2.33},
    {id = 3322, name = "Dragon Hammer", rarity = "common", weight = 2.33},
    {id = 3340, name = "Heavy Mace", rarity = "common", weight = 2.33},
    {id = 3302, name = "Dragon Lance", rarity = "common", weight = 2.33},
    {id = 3314, name = "Naginata", rarity = "common", weight = 2.33},
    {id = 7387, name = "Diamond Sceptre", rarity = "common", weight = 2.33},
    {id = 7402, name = "Dragon Slayer", rarity = "common", weight = 2.33},
    {id = 3079, name = "Boots of Haste", rarity = "common", weight = 2.33},
    {id = 3554, name = "Steel Boots", rarity = "common", weight = 2.33},
    {id = 5461, name = "Pirate Boots", rarity = "common", weight = 2.33},
    {id = 31617, name = "Winged Boots", rarity = "common", weight = 2.33}
}

local action = Action()

-- Weighted random
function getWeightedRandomItem(items)
    local totalWeight = 0
    for _, item in ipairs(items) do
        totalWeight = totalWeight + item.weight
    end
    
    local randomValue = math.random() * totalWeight
    local currentWeight = 0
    
    for _, item in ipairs(items) do
        currentWeight = currentWeight + item.weight
        if randomValue <= currentWeight then
            return item
        end
    end
    
    return items[#items] -- Fallback
end

function action.onUse(player, item, fromPosition, target, toPosition, isHotkey)
    if item:getId() ~= luckyChestId then
        return false
    end

    local reward = getWeightedRandomItem(rewardItems)

    -- remove o baú primeiro
    item:remove(1)

    -- tenta dar o item
    local addedItem = player:addItem(reward.id, 1)
    if addedItem then
        -- LOG do uso (um arquivo por jogador; múltiplas entradas)
        writeChestLog(player:getName(), reward.name)

        if reward.rarity == "rare" then
            player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "EM RITMO DE FESTA! OLHA O AVIAOZINHO - Você abriu o Bau da Sorte e recebeu: " .. reward.name .. "!")
            
            local message = "*** " .. player:getName() .. " encontrou um item RARO no Bau da Sorte: " .. reward.name .. "! ***"
            for _, targetPlayer in pairs(Game.getPlayers()) do
                targetPlayer:sendTextMessage(MESSAGE_STATUS_WARNING, message)
            end
            
            player:say("EM RITMO DE FESTA! OLHA O AVIAOZINHO - " .. reward.name, TALKTYPE_MONSTER_SAY, false, nil, player:getPosition())
            
            player:getPosition():sendMagicEffect(CONST_ME_FIREWORKS_YELLOW)
            addEvent(function(pos) pos:sendMagicEffect(CONST_ME_FIREWORKS_BLUE) end, 500, player:getPosition())
            addEvent(function(pos) pos:sendMagicEffect(CONST_ME_FIREWORKS_RED) end, 1000, player:getPosition())
            
            player:getPosition():sendMagicEffect(CONST_ME_MAGIC_RED)
            addEvent(function(pos) pos:sendMagicEffect(CONST_ME_MAGIC_GREEN) end, 200, player:getPosition())
            addEvent(function(pos) pos:sendMagicEffect(CONST_ME_MAGIC_BLUE) end, 400, player:getPosition())
            addEvent(function(pos) pos:sendMagicEffect(CONST_ME_MAGIC_YELLOW) end, 600, player:getPosition())
            
            addEvent(function(playerId, rewardId)
                local targetPlayer = Player(playerId)
                if targetPlayer then
                    local condition = Condition(CONDITION_OUTFIT)
                    condition:setTicks(5000)
                    condition:setOutfit({lookTypeEx = rewardId})
                    targetPlayer:addCondition(condition)
                    targetPlayer:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
                end
            end, 800, player:getId(), reward.id)
            
            addEvent(function(playerId)
                local targetPlayer = Player(playerId)
                if targetPlayer then
                    targetPlayer:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
                    targetPlayer:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Você voltou ao normal!")
                end
            end, 5800, player:getId())
        else
            player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Você abriu o Bau da Sorte e recebeu: " .. reward.name .. "!")
            player:say("Maaaaarrrrrrrrrrraaaaaaaaaaaeeeeeeeee", TALKTYPE_MONSTER_SAY, false, nil, player:getPosition())
            player:getPosition():sendMagicEffect(CONST_ME_GIFT_WRAPS)
            
            player:getPosition():sendMagicEffect(CONST_ME_MAGIC_RED)
            addEvent(function(pos) pos:sendMagicEffect(CONST_ME_MAGIC_GREEN) end, 150, player:getPosition())
            addEvent(function(pos) pos:sendMagicEffect(CONST_ME_MAGIC_BLUE) end, 300, player:getPosition())
            
            addEvent(function(playerId, rewardId)
                local targetPlayer = Player(playerId)
                if targetPlayer then
                    local condition = Condition(CONDITION_OUTFIT)
                    condition:setTicks(3000)
                    condition:setOutfit({lookTypeEx = rewardId})
                    targetPlayer:addCondition(condition)
                    targetPlayer:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
                end
            end, 500, player:getId(), reward.id)
            
            addEvent(function(playerId)
                local targetPlayer = Player(playerId)
                if targetPlayer then
                    targetPlayer:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
                    targetPlayer:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Você voltou ao normal!")
                end
            end, 3500, player:getId())
        end
    else
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Você não tem espaço no inventário para receber o item!")
        player:getPosition():sendMagicEffect(CONST_ME_POFF)
    end
    return true
end

action:id(luckyChestId)
action:register()
