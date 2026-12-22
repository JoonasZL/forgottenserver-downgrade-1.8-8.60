local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)
NpcSystem.parseParameters(npcHandler)

local count, transfer = {}, {}

-- ===== Denominações suportadas =====
local GOLD_ID, PLAT_ID, CRYSTAL_ID = 3031, 3035, 3043
local DIAMOND_BAR_ID = 51565

-- Valores em gold
local V_GOLD         = 1
local V_PLAT         = 100            -- 1 platinum = 100 gold
local V_CRYSTAL      = 10000          -- 1 crystal  = 10.000 gold
local V_DIAMOND_BAR  = 1000000        -- 1 DB  = 1.000.000 gold (1kk)

-- Mapa id -> valor
local MONEY_VALUE = {
    [DIAMOND_BAR_ID]  = V_DIAMOND_BAR,
    [CRYSTAL_ID]      = V_CRYSTAL,
    [PLAT_ID]         = V_PLAT,
    [GOLD_ID]         = V_GOLD,
}

-- Ordem para remover/quebrar (maior -> menor)
local ORDER_DESC = { DIAMOND_BAR_ID, CRYSTAL_ID, PLAT_ID, GOLD_ID }

-- Regras de quebra: 1 peça -> 100 da imediatamente inferior
local BREAK_MAP = {
    [DIAMOND_BAR_ID]  = { intoId = CRYSTAL_ID, intoCount = 100 }, -- DB -> 100 CC
    [CRYSTAL_ID]      = { intoId = PLAT_ID,    intoCount = 100 }, -- CC -> 100 PC
    [PLAT_ID]         = { intoId = GOLD_ID,    intoCount = 100 }, -- PC -> 100 GC
    -- GOLD não quebra
}

-- ===== UTILIDADES =====

-- Substitui o playerExists bugado do seu functions_customs.lua
local function playerExists(name)
    if not name or name == "" then return false end
    local res = db.storeQuery("SELECT `id` FROM `players` WHERE `name` = " .. db.escapeString(name) .. " LIMIT 1")
    if res then
        result.free(res)
        return true
    end
    return false
end

local function pt(str) return str end -- açúcar sintático

local function formatGold(amount)
    if amount >= 100000000 then
        return string.format("%dKK", math.floor(amount / 1000000)) -- 1KK = 1.000.000
    elseif amount >= 1000000 then
        local s = string.format("%.1fKK", amount / 1000000)
        s = s:gsub("%.0KK","KK")
        return s
    elseif amount >= 1000 then
        return math.floor(amount / 1000) .. "K"
    else
        return tostring(amount) .. " gps"
    end
end

-- Parser de valores: aceita 10, 10k, 10kk, 1m, 2b etc.
local function parseMoneyAmount(s)
    if not s then return 0 end
    s = s:lower()
    local num = s:match("(%d+)")
    if not num then return 0 end
    local n = tonumber(num) or 0
    local suffix = s:match(num .. "%s*([%a]+)") or ""
    if suffix:find("kk", 1, true) then
        n = n * 1000000
    elseif suffix:find("k", 1, true) then
        n = n * 1000
    elseif suffix:find("m", 1, true) then
        n = n * 1000000
    elseif suffix:find("b", 1, true) then
        n = n * 1000000000
    end
    return math.floor(math.max(0, n))
end

-- Soma o valor em gold do que o jogador tem na mochila (todas denominações)
local function getBagValue(player)
    local sum = 0
    for id, worth in pairs(MONEY_VALUE) do
        local cnt = player:getItemCount(id)
        if cnt > 0 then
            sum = sum + cnt * worth
        end
    end
    return sum
end

-- Quebra 1 peça 'id' em 100 da inferior (se existir). Retorna true/false.
local function breakOne(player, id)
    local rule = BREAK_MAP[id]
    if not rule then return false end
    if player:getItemCount(id) < 1 then return false end
    if not player:removeItem(id, 1) then return false end
    player:addItem(rule.intoId, rule.intoCount)
    return true
end

-- Remove exatamente 'amount' de gold das denominações na mochila, gerando troco quando necessário.
local function removeMoneyFromBag(player, amount)
    if amount <= 0 then return true end
    if getBagValue(player) < amount then return false end

    local guard = 0
    while amount > 0 do
        guard = guard + 1
        if guard > 1000 then return false end

        -- 1) Remoção direta começando pelas maiores
        local removedThisPass = false
        for _, id in ipairs(ORDER_DESC) do
            local worth = MONEY_VALUE[id]
            if worth and worth > 0 and amount >= worth then
                local have = player:getItemCount(id)
                if have > 0 then
                    local need = math.min(have, math.floor(amount / worth))
                    if need > 0 then
                        player:removeItem(id, need)
                        amount = amount - (need * worth)
                        removedThisPass = true
                        if amount <= 0 then return true end
                    end
                end
            end
        end
        if amount <= 0 then return true end
        if removedThisPass then goto continue end

        -- 2) Não havia denominação <= amount; quebra 1 peça maior
        local broke = false
        for _, id in ipairs(ORDER_DESC) do
            local worth = MONEY_VALUE[id]
            if worth and worth > amount and player:getItemCount(id) > 0 then
                if breakOne(player, id) then broke = true break end
            end
        end

        if not broke then
            -- 3) Tenta remover unitariamente das menores pra cima
            for _, id in ipairs(ORDER_DESC) do
                local worth = MONEY_VALUE[id]
                while amount > 0 and worth and worth <= amount and player:getItemCount(id) > 0 do
                    player:removeItem(id, 1)
                    amount = amount - worth
                    removedThisPass = true
                    if amount <= 0 then return true end
                end
            end
            if not removedThisPass then return false end
        end

        ::continue::
    end
    return true
end

-- Quebra o valor total na MENOR quantidade de itens possíveis (para saque/withdraw)
local function breakdownAmount(amount)
    local db = math.floor(amount / V_DIAMOND_BAR); amount = amount % V_DIAMOND_BAR
    local c  = math.floor(amount / V_CRYSTAL);     amount = amount % V_CRYSTAL
    local p  = math.floor(amount / V_PLAT);        amount = amount % V_PLAT
    local g  = amount
    return db, c, p, g
end

-- Peso do pagamento (para checar cap.) — usado no saque
local function payoutWeight(amount)
    local db, c, p, g = breakdownAmount(amount)
    local w = 0
    if db > 0 then w = w + ItemType(DIAMOND_BAR_ID):getWeight(db) end
    if c  > 0 then w = w + ItemType(CRYSTAL_ID):getWeight(c) end
    if p  > 0 then w = w + ItemType(PLAT_ID):getWeight(p) end
    if g  > 0 then w = w + ItemType(GOLD_ID):getWeight(g) end
    return w
end

-- Entrega os itens ao player conforme a quebra (saque)
local function giveAmount(player, amount)
    local db, c, p, g = breakdownAmount(amount)
    if db > 0 then player:addItem(DIAMOND_BAR_ID, db) end
    if c  > 0 then player:addItem(CRYSTAL_ID, c) end
    if p  > 0 then player:addItem(PLAT_ID, p) end
    if g  > 0 then player:addItem(GOLD_ID, g) end
end

-- ===== Handlers básicos =====
function onCreatureAppear(cid) npcHandler:onCreatureAppear(cid) end
function onCreatureDisappear(cid) npcHandler:onCreatureDisappear(cid) end
function onCreatureSay(cid, type, msg) npcHandler:onCreatureSay(cid, type, msg) end
function onThink() npcHandler:onThink() end

local voices = { {text = ''} }
if VoiceModule then
    npcHandler:addModule(VoiceModule:new(voices))
end

-- ===== Recibos (Guild) =====
local receiptFormat = 'Data: %s\nTipo: %s\nValor em gold: %d\nSolicitante: %s\nDestinatário: %s\n\n%s'
local function getReceipt(info)
    local receipt = Game.createItem(info.success and 21932 or 21933)
    local newDescription = receiptFormat:format(os.date('%d/%m/%Y %H:%M:%S'), info.type, info.amount, info.owner, info.recipient, info.message)
    receipt:setAttribute("description", newDescription)
    return receipt
end

local function getGuildIdByName(name, func)
    db.asyncStoreQuery('SELECT `id` FROM `guilds` WHERE `name` = ' .. db.escapeString(name),
        function(resultId)
            if resultId then
                func(result.getNumber(resultId, 'id'))
                result.free(resultId)
            else
                func(nil)
            end
        end
    )
end

local function transferFactory(playerName, amount, fromGuildId, info)
    return function(toGuildId)
        local player = Player(playerName)
        if not toGuildId then
            if player then
                info.success = false
                info.message = 'Não foi possível concluir sua solicitação, pois não encontramos a guild destinatária.'
                player:getInbox():addItemEx(getReceipt(info), INDEX_WHEREEVER, FLAG_NOLIMIT)
            end
            return
        end

        local fromBalance = Guild.getBankBalance(fromGuildId)
        if fromBalance < amount then
            info.success = false
            info.message = 'Não foi possível concluir sua solicitação por falta de saldo na conta da guild.'
        else
            info.success = true
            info.message = 'Sua transferência foi realizada com sucesso.'
            if Guild.setBankBalance(fromGuildId, -amount, playerName, "withdraw") then
                Guild.setBankBalance(toGuildId, amount, playerName, "deposit")
            else
                info.success = false
                info.message = 'Ocorreu um erro ao processar o saque da guild. Tente novamente mais tarde.'
            end
        end

        if player then
            player:getInbox():addItemEx(getReceipt(info), INDEX_WHEREEVER, FLAG_NOLIMIT)
        end
    end
end

-- ===== Helpers de parsing de mensagens =====

local function extractTransferIntent(msg)
    -- aceita: "transfer 10k to Fulano", "transferir 10k para Fulano", "transferir 1.5kk para Fulano"
    local lower = msg:lower()
    if lower:find("transfer") or lower:find("transferir") then
        local amount = parseMoneyAmount(msg)
        local name = msg:match("[Pp]ara%s+(.+)$") or msg:match("[Tt]o%s+(.+)$")
        if amount > 0 and name and name:len() >= 2 then
            name = name:gsub("^%s+", ""):gsub("%s+$","")
            return amount, name
        end
    end
    return nil, nil
end

-- ===== Fluxo de conversa =====
local function greetCallback(cid)
    count[cid], transfer[cid] = nil, nil
    return true
end

local function creatureSayCallback(cid, type, msg)
    if not npcHandler:checkInteraction(cid) then
        return false
    end

    local player = Player(cid)
    local guild = player:getGuild()

    -- ===== Ações rápidas por frase completa =====
    do
        local quickAmount, quickName = extractTransferIntent(msg)
        if quickAmount and quickName then
            if player:getBankBalance() < quickAmount then
                npcHandler:say('Não há ouro suficiente na sua conta bancária.', cid)
                npcHandler.topic[cid] = 0
                return true
            end
            if player:getName() == quickName then
                npcHandler:say('Você não pode transferir para si mesmo.', cid)
                npcHandler.topic[cid] = 0
                return true
            end
            if not playerExists(quickName) then
                npcHandler:say('Este jogador não existe.', cid)
                npcHandler.topic[cid] = 0
                return true
            end
            count[cid], transfer[cid] = quickAmount, quickName
            npcHandler:say('Deseja realmente transferir {' .. count[cid] .. '} gold para {' .. transfer[cid] .. '}? (sim/não)', cid)
            npcHandler.topic[cid] = 13
            return true
        end
    end

    -- ===== Ajuda / informações =====
    if msgcontains(msg, 'conta bancária') or msgcontains(msg, 'banco') or msgcontains(msg, 'bank account') then
        npcHandler:say({
            'Todo cidadão possui uma conta no banco. A vantagem é que você pode acessar seu dinheiro em qualquer agência! ...',
            'Você quer saber sobre as funções {básicas} da sua conta, as {avançadas}, ou já está satisfeito?'
        }, cid)
        npcHandler.topic[cid] = 0
        return true

    -- Saldo da guild
    elseif msgcontains(msg, 'saldo da guild') or msgcontains(msg, 'guild balance') then
        npcHandler.topic[cid] = 0
        if not guild then
            npcHandler:say('Você não faz parte de nenhuma guild.', cid)
            return true
        end
        local balance = Guild.getBankBalance(guild:getId())
        npcHandler:say('O saldo da sua guild é de {' .. balance .. '} gold.', cid)
        return true

    -- Saldo pessoal
    elseif msgcontains(msg, 'saldo') or msgcontains(msg, 'balance') then
        npcHandler.topic[cid] = 0
        local balance = player:getBankBalance()
        npcHandler:say('Seu saldo é de {' .. balance .. '} gold. (Equivalente a: {' .. formatGold(balance) .. '})', cid)
        return true

    -- Depósito na guild (usa saldo bancário do player)
    elseif msgcontains(msg, 'deposito guild') or msgcontains(msg, 'depósito guild') or msgcontains(msg, 'guild deposit') then
        if not guild then
            npcHandler:say('Você não faz parte de nenhuma guild.', cid); npcHandler.topic[cid] = 0; return true
        end
        if string.match(msg, '%d+') then
            count[cid] = parseMoneyAmount(msg)
            if count[cid] < 1 then
                npcHandler:say('Valor inválido.', cid); npcHandler.topic[cid] = 0; return true
            end
            npcHandler:say('Deseja mesmo depositar {' .. count[cid] .. '} gold para a sua {guild}? (sim/não)', cid)
            npcHandler.topic[cid] = 23
        else
            npcHandler:say('Quanto ouro você deseja depositar para a guild?', cid)
            npcHandler.topic[cid] = 22
        end
        return true

    elseif npcHandler.topic[cid] == 22 then
        count[cid] = parseMoneyAmount(msg)
        if count[cid] > 0 then
            npcHandler:say('Deseja mesmo depositar {' .. count[cid] .. '} gold para a sua {guild}? (sim/não)', cid)
            npcHandler.topic[cid] = 23
        else
            npcHandler:say('Valor inválido.', cid); npcHandler.topic[cid] = 0
        end
        return true

    elseif npcHandler.topic[cid] == 23 then
        if msgcontains(msg, 'yes') or msgcontains(msg, 'sim') then
            local g = player:getGuild()
            local info = {
                type = 'Depósito na Guild',
                amount = count[cid],
                owner = player:getName() .. ' de ' .. g:getName(),
                recipient = g:getName()
            }
            local playerBalance = player:getBankBalance()
            if playerBalance < tonumber(count[cid]) then
                npcHandler:say('Saldo insuficiente na sua conta bancária.', cid)
                info.message, info.success = 'Saldo insuficiente na conta bancária.', false
            else
                if db.query("UPDATE guilds SET balance = balance + " .. tonumber(count[cid]) .. " WHERE id = " .. g:getId()) then
                    player:setBankBalance(playerBalance - tonumber(count[cid]))
                    npcHandler:say('Certo. Depositamos {' .. count[cid] .. '} gold na conta da sua {guild}. Confira o {inbox} para o recibo.', cid)
                    info.message, info.success = 'Depósito realizado com sucesso.', true
                else
                    npcHandler:say('Erro ao processar o depósito. Tente novamente mais tarde.', cid)
                    info.message, info.success = 'Erro ao processar o depósito.', false
                end
            end
            player:getInbox():addItemEx(getReceipt(info), INDEX_WHEREEVER, FLAG_NOLIMIT)
        else
            npcHandler:say('Como quiser. Posso ajudar com mais algo?', cid)
        end
        npcHandler.topic[cid] = 0
        return true

    -- Depósito pessoal (usa itens/moedas na mochila com troco)
    elseif msgcontains(msg, 'depositar') or msgcontains(msg, 'deposit') then
        if msgcontains(msg, 'all') or msgcontains(msg, 'tudo') then
            count[cid] = getBagValue(player)
            if count[cid] < 1 then
                npcHandler:say('Você não tem ouro suficiente na mochila.', cid); npcHandler.topic[cid] = 0; return true
            end
            npcHandler:say('Deseja depositar {' .. count[cid] .. '} gold? (sim/não)', cid)
            npcHandler.topic[cid] = 2
            return true
        end

        if string.match(msg, '%d+') then
            count[cid] = parseMoneyAmount(msg)
            if count[cid] < 1 or getBagValue(player) < count[cid] then
                npcHandler:say('Você não tem ouro suficiente na mochila.', cid); npcHandler.topic[cid] = 0; return true
            end
            npcHandler:say('Deseja depositar {' .. count[cid] .. '} gold? (sim/não) (Equivalente a: {' .. formatGold(count[cid]) .. '})', cid)
            npcHandler.topic[cid] = 2
        else
            npcHandler:say('Quanto ouro você deseja depositar?', cid)
            npcHandler.topic[cid] = 1
        end
        return true

    elseif npcHandler.topic[cid] == 1 then
        count[cid] = parseMoneyAmount(msg)
        if count[cid] > 0 and getBagValue(player) >= count[cid] then
            npcHandler:say('Deseja depositar {' .. count[cid] .. '} gold? (sim/não) (Equivalente a: {' .. formatGold(count[cid]) .. '})', cid)
            npcHandler.topic[cid] = 2
        else
            npcHandler:say('Você não tem ouro suficiente na mochila.', cid); npcHandler.topic[cid] = 0
        end
        return true

    elseif npcHandler.topic[cid] == 2 then
        if msgcontains(msg, 'yes') or msgcontains(msg, 'sim') then
            local amt = count[cid]
            if removeMoneyFromBag(player, amt) then
                player:setBankBalance(player:getBankBalance() + amt)
                npcHandler:say('Pronto! Depositei {' .. amt .. '} gold. Você pode {sacar} quando quiser.', cid)
            else
                npcHandler:say('Você não tem ouro suficiente na mochila.', cid)
            end
        else
            npcHandler:say('Como desejar. Posso ajudar com mais algo?', cid)
        end
        npcHandler.topic[cid] = 0
        return true

    -- Saque da guild (credita no banco do player)
    elseif msgcontains(msg, 'saque guild') or msgcontains(msg, 'guild withdraw') then
        if not guild then npcHandler:say('Você não está em nenhuma guild.', cid); npcHandler.topic[cid] = 0; return true end
        if player:getGuildLevel() < 2 then npcHandler:say('Apenas líderes ou vice-líderes podem sacar da conta da guild.', cid); npcHandler.topic[cid] = 0; return true end

        if string.match(msg, '%d+') then
            count[cid] = parseMoneyAmount(msg)
            if count[cid] > 0 then
                npcHandler:say('Deseja sacar {' .. count[cid] .. '} gold da {conta da guild}? (sim/não)', cid)
                npcHandler.topic[cid] = 25
            else
                npcHandler:say('Saldo insuficiente na conta da guild.', cid); npcHandler.topic[cid] = 0
            end
        else
            npcHandler:say('Quanto ouro você deseja sacar da {conta da guild}?', cid)
            npcHandler.topic[cid] = 24
        end
        return true

    elseif npcHandler.topic[cid] == 24 then
        count[cid] = parseMoneyAmount(msg)
        if count[cid] > 0 then
            npcHandler:say('Deseja sacar {' .. count[cid] .. '} gold da {conta da guild}? (sim/não)', cid)
            npcHandler.topic[cid] = 25
        else
            npcHandler:say('Saldo insuficiente na conta da guild.', cid)
            npcHandler.topic[cid] = 0
        end
        return true

    elseif npcHandler.topic[cid] == 25 then
        if msgcontains(msg, 'yes') or msgcontains(msg, 'sim') then
            local g = player:getGuild()
            local balance = Guild.getBankBalance(g:getId())
            local amount = tonumber(count[cid])

            npcHandler:say('Solicitação registrada. Confira seu {inbox} para o recibo.', cid)

            local info = {
                type = 'Saque da Guild',
                amount = count[cid],
                owner = player:getName() .. ' de ' .. g:getName(),
                recipient = player:getName()
            }

            if balance < amount then
                info.message = 'Saldo insuficiente na conta da guild.'
                info.success = false
            else
                info.message = 'Saque realizado com sucesso.'
                info.success = true
                if Guild.setBankBalance(g:getId(), -amount, player:getName(), "withdraw") then
                    player:setBankBalance(player:getBankBalance() + amount)
                else
                    info.message = 'Erro ao processar o saque. Tente novamente mais tarde.'
                    info.success = false
                end
            end
            player:getInbox():addItemEx(getReceipt(info), INDEX_WHEREEVER, FLAG_NOLIMIT)
            npcHandler.topic[cid] = 0
        else
            npcHandler:say('Como desejar. Posso ajudar com mais algo?', cid)
            npcHandler.topic[cid] = 0
        end
        return true

    -- Saque pessoal (entrega moedas/barras)
    elseif msgcontains(msg, 'sacar') or msgcontains(msg, 'withdraw') then
        if string.match(msg, '%d+') then
            count[cid] = parseMoneyAmount(msg)
            if count[cid] > 0 and player:getBankBalance() >= count[cid] then
                npcHandler:say('Deseja sacar {' .. count[cid] .. '} gold da sua conta? (sim/não) (Equivalente a: {' .. formatGold(count[cid]) .. '})', cid)
                npcHandler.topic[cid] = 7
            else
                npcHandler:say('Saldo insuficiente na sua conta.', cid)
                npcHandler.topic[cid] = 0
            end
            return true
        else
            npcHandler:say('Quanto ouro você deseja sacar?', cid)
            npcHandler.topic[cid] = 6
            return true
        end

    elseif npcHandler.topic[cid] == 6 then
        count[cid] = parseMoneyAmount(msg)
        if count[cid] > 0 and player:getBankBalance() >= count[cid] then
            npcHandler:say('Deseja sacar {' .. count[cid] .. '} gold da sua conta? (sim/não)', cid)
            npcHandler.topic[cid] = 7
        else
            npcHandler:say('Saldo insuficiente na sua conta.', cid)
            npcHandler.topic[cid] = 0
        end
        return true

    elseif npcHandler.topic[cid] == 7 then
        if msgcontains(msg, 'yes') or msgcontains(msg, 'sim') then
            local amount = count[cid]
            local balance = player:getBankBalance()
            if balance < amount then
                npcHandler:say('Saldo insuficiente na sua conta.', cid)
            else
                local needWeight = payoutWeight(amount)
                if player:getFreeCapacity() < needWeight then
                    npcHandler:say('Você não tem capacidade suficiente para carregar todas as moedas/barras.', cid)
                else
                    player:setBankBalance(balance - amount)
                    giveAmount(player, amount)
                    local newBal = player:getBankBalance()
                    npcHandler:say('Aqui estão seus {' .. amount .. '} gold. Seu novo saldo é {' .. newBal .. '} gold. (Equivalente a: {' .. formatGold(newBal) .. '})', cid)
                end
            end
            npcHandler.topic[cid] = 0
        else
            npcHandler:say('Tudo bem. Posso ajudar com mais algo?', cid)
            npcHandler.topic[cid] = 0
        end
        return true

    -- Transferência de guild para guild
    elseif msgcontains(msg, 'transferência guild') or msgcontains(msg, 'guild transfer') then
        if not guild then
            npcHandler:say('Você não está em nenhuma guild.', cid)
            npcHandler.topic[cid] = 0
            return true
        elseif player:getGuildLevel() < 2 then
            npcHandler:say('Apenas líderes ou vice-líderes podem transferir da conta da guild.', cid)
            npcHandler.topic[cid] = 0
            return true
        end

        if string.match(msg, '%d+') then
            count[cid] = parseMoneyAmount(msg)
            if count[cid] > 0 then
                transfer[cid] = string.match(msg, '[Pp]ara%s*(.+)$') or string.match(msg, '[Tt]o%s*(.+)$')
                if transfer[cid] then
                    npcHandler:say('Então você deseja transferir {' .. count[cid] .. '} gold da {conta da guild} para a guild {' .. transfer[cid] .. '}? (sim/não)', cid)
                    npcHandler.topic[cid] = 28
                else
                    npcHandler:say('Para qual guild você deseja transferir {' .. count[cid] .. '} gold?', cid)
                    npcHandler.topic[cid] = 27
                end
            else
                npcHandler:say('Saldo insuficiente na conta da guild.', cid)
                npcHandler.topic[cid] = 0
            end
        else
            npcHandler:say('Informe o valor que deseja transferir.', cid)
            npcHandler.topic[cid] = 26
        end
        return true

    elseif npcHandler.topic[cid] == 26 then
        count[cid] = parseMoneyAmount(msg)
        if Guild.getBankBalance(player:getGuild():getId()) < count[cid] then
            npcHandler:say('Saldo insuficiente na conta da guild.', cid)
            npcHandler.topic[cid] = 0
            return true
        end
        if count[cid] > 0 then
            npcHandler:say('Para qual guild você deseja transferir {' .. count[cid] .. '} gold?', cid)
            npcHandler.topic[cid] = 27
        else
            npcHandler:say('Valor inválido.', cid)
            npcHandler.topic[cid] = 0
        end
        return true

    elseif npcHandler.topic[cid] == 27 then
        transfer[cid] = msg
        if player:getGuild():getName() == transfer[cid] then
            npcHandler:say('Informe a guild destinatária correta.', cid)
            npcHandler.topic[cid] = 0
            return true
        end
        npcHandler:say('Deseja transferir {' .. count[cid] .. '} gold da sua {conta da guild} para {' .. transfer[cid] .. '}? (sim/não)', cid)
        npcHandler.topic[cid] = 28
        return true

    elseif npcHandler.topic[cid] == 28 then
        if msgcontains(msg, 'yes') or msgcontains(msg, 'sim') then
            npcHandler:say('Ordem registrada. Confira seu {inbox} para o recibo.', cid)
            local g = player:getGuild()
            local balance = Guild.getBankBalance(g:getId())
            local info = {
                type = 'Transferência: Guild ? Guild',
                amount = count[cid],
                owner = player:getName() .. ' de ' .. g:getName(),
                recipient = transfer[cid]
            }
            if balance < tonumber(count[cid]) then
                info.message = 'Saldo insuficiente na conta da guild.'
                info.success = false
                player:getInbox():addItemEx(getReceipt(info), INDEX_WHEREEVER, FLAG_NOLIMIT)
            else
                getGuildIdByName(transfer[cid], transferFactory(player:getName(), tonumber(count[cid]), g:getId(), info))
            end
            npcHandler.topic[cid] = 0
        else
            npcHandler:say('Certo. Posso ajudar com mais algo?', cid)
            npcHandler.topic[cid] = 0
        end

    -- Transferência player ? player (via saldo bancário)
    elseif msgcontains(msg, 'transferir') or msgcontains(msg, 'transfer') then
        npcHandler:say('Informe o valor que deseja transferir.', cid)
        npcHandler.topic[cid] = 11

    elseif npcHandler.topic[cid] == 11 then
        count[cid] = parseMoneyAmount(msg)
        if player:getBankBalance() < count[cid] or count[cid] <= 0 then
            npcHandler:say('Saldo insuficiente na sua conta.', cid)
            npcHandler.topic[cid] = 0
            return true
        end
        npcHandler:say('Para quem deseja transferir {' .. count[cid] .. '} gold? (Equivalente a: {' .. formatGold(count[cid]) .. '})', cid)
        npcHandler.topic[cid] = 12

    elseif npcHandler.topic[cid] == 12 then
        transfer[cid] = msg:gsub("^%s+", ""):gsub("%s+$","")
        if player:getName() == transfer[cid] then
            npcHandler:say('Preencha com o nome do destinatário (não pode ser você mesmo).', cid)
            npcHandler.topic[cid] = 0
            return true
        end
        local arrayDenied = {"accountmanager", "rooksample", "druidsample", "sorcerersample", "knightsample", "paladinsample"}
        if isInArray(arrayDenied, (transfer[cid]:lower():gsub(" ", ""))) then
            npcHandler:say('Este jogador não existe.', cid)
            npcHandler.topic[cid] = 0
            return true
        end
        if playerExists(transfer[cid]) then
            npcHandler:say('Então deseja transferir {' .. count[cid] .. '} gold para {' .. transfer[cid] .. '}? (sim/não)', cid)
            npcHandler.topic[cid] = 13
        else
            npcHandler:say('Este jogador não existe.', cid)
            npcHandler.topic[cid] = 0
        end

    elseif npcHandler.topic[cid] == 13 then
        if msgcontains(msg, 'yes') or msgcontains(msg, 'sim') then
            if not player:transferMoneyTo(transfer[cid], count[cid]) then
                npcHandler:say('Não é possível transferir dinheiro para esta conta.', cid)
            else
                npcHandler:say('Perfeito! Você transferiu {' .. count[cid] .. '} gold para {' .. transfer[cid] .. '}.', cid)
                transfer[cid] = nil
            end
        else
            npcHandler:say('Certo. Posso ajudar com mais algo?', cid)
        end
        npcHandler.topic[cid] = 0

    -- Câmbio de moedas
    elseif msgcontains(msg, 'trocar gold') or msgcontains(msg, 'change gold') then
        npcHandler:say('Quantas platinum coins você deseja receber?', cid)
        npcHandler.topic[cid] = 14

    elseif npcHandler.topic[cid] == 14 then
        local n = parseMoneyAmount(msg)
        if n < 1 then
            npcHandler:say('Você não tem gold suficiente.', cid)
            npcHandler.topic[cid] = 0
        else
            count[cid] = n
            npcHandler:say('Deseja trocar ' .. (count[cid] * 100) .. ' gold por ' .. count[cid] .. ' platinum? (sim/não)', cid)
            npcHandler.topic[cid] = 15
        end

    elseif npcHandler.topic[cid] == 15 then
        if msgcontains(msg, 'yes') or msgcontains(msg, 'sim') then
            if player:removeItem(GOLD_ID, count[cid] * 100) then
                player:addItem(PLAT_ID, count[cid])
                npcHandler:say('Pronto!', cid)
            else
                npcHandler:say('Você não tem gold suficiente.', cid)
            end
        else
            npcHandler:say('Certo. Posso ajudar com mais algo?', cid)
        end
        npcHandler.topic[cid] = 0

    elseif msgcontains(msg, 'trocar platinum') or msgcontains(msg, 'change platinum') then
        npcHandler:say('Você deseja trocar suas platinum por {gold} ou por {crystal}?', cid)
        npcHandler.topic[cid] = 16

    elseif npcHandler.topic[cid] == 16 then
        if msgcontains(msg, 'gold') or msgcontains(msg, 'ouro') then
            npcHandler:say('Quantas platinum você deseja trocar por gold?', cid)
            npcHandler.topic[cid] = 17
        elseif msgcontains(msg, 'crystal') or msgcontains(msg, 'cristal') then
            npcHandler:say('Quantas crystal coins você deseja receber?', cid)
            npcHandler.topic[cid] = 19
        else
            npcHandler:say('Certo. Posso ajudar com mais algo?', cid)
            npcHandler.topic[cid] = 0
        end

    elseif npcHandler.topic[cid] == 17 then
        local n = parseMoneyAmount(msg)
        if n < 1 then
            npcHandler:say('Você não tem platinum suficiente.', cid)
            npcHandler.topic[cid] = 0
        else
            count[cid] = n
            npcHandler:say('Deseja trocar ' .. count[cid] .. ' platinum por ' .. (count[cid] * 100) .. ' gold? (sim/não)', cid)
            npcHandler.topic[cid] = 18
        end

    elseif npcHandler.topic[cid] == 18 then
        if msgcontains(msg, 'yes') or msgcontains(msg, 'sim') then
            if player:removeItem(PLAT_ID, count[cid]) then
                player:addItem(GOLD_ID, count[cid] * 100)
                npcHandler:say('Pronto!', cid)
            else
                npcHandler:say('Você não tem platinum suficiente.', cid)
            end
        else
            npcHandler:say('Certo. Posso ajudar com mais algo?', cid)
        end
        npcHandler.topic[cid] = 0

    elseif msgcontains(msg, 'trocar platinum') or msgcontains(msg, 'change platinum') then
        -- (mantido acima)

    elseif npcHandler.topic[cid] == 19 then
        local n = parseMoneyAmount(msg)
        if n < 1 then
            npcHandler:say('Você não tem platinum suficiente.', cid)
            npcHandler.topic[cid] = 0
        else
            count[cid] = n
            npcHandler:say('Deseja trocar ' .. (count[cid] * 100) .. ' platinum por ' .. count[cid] .. ' crystal? (sim/não)', cid)
            npcHandler.topic[cid] = 20
        end

    elseif npcHandler.topic[cid] == 20 then
        if msgcontains(msg, 'yes') or msgcontains(msg, 'sim') then
            if player:removeItem(PLAT_ID, count[cid] * 100) then
                player:addItem(CRYSTAL_ID, count[cid])
                npcHandler:say('Pronto!', cid)
            else
                npcHandler:say('Você não tem platinum suficiente.', cid)
            end
        else
            npcHandler:say('Certo. Posso ajudar com mais algo?', cid)
        end
        npcHandler.topic[cid] = 0

    elseif msgcontains(msg, 'trocar crystal') or msgcontains(msg, 'change crystal') then
        npcHandler:say('Quantas crystal coins deseja trocar por platinum?', cid)
        npcHandler.topic[cid] = 21

    elseif npcHandler.topic[cid] == 21 then
        local n = parseMoneyAmount(msg)
        if n < 1 then
            npcHandler:say('Você não tem crystal suficiente.', cid)
            npcHandler.topic[cid] = 0
        else
            count[cid] = n
            npcHandler:say('Deseja trocar ' .. count[cid] .. ' crystal por ' .. (count[cid] * 100) .. ' platinum? (sim/não)', cid)
            npcHandler.topic[cid] = 22
        end

    elseif npcHandler.topic[cid] == 22 then
        if msgcontains(msg, 'yes') or msgcontains(msg, 'sim') then
            if player:removeItem(CRYSTAL_ID, count[cid])  then
                player:addItem(PLAT_ID, count[cid] * 100)
                npcHandler:say('Pronto!', cid)
            else
                npcHandler:say('Você não tem crystal suficiente.', cid)
            end
        else
            npcHandler:say('Certo. Posso ajudar com mais algo?', cid)
        end
        npcHandler.topic[cid] = 0
    end

    return true
end

-- ===== Mensagens e keywords =====
keywordHandler:addKeyword({'dinheiro', 'money'}, StdModule.say, {npcHandler = npcHandler, text = 'Posso {trocar} moedas para você. Você também pode acessar sua {conta bancária} aqui.'})
keywordHandler:addKeyword({'trocar', 'change'}, StdModule.say, {npcHandler = npcHandler, text = 'Temos 3 tipos de moedas: 100 gold = 1 platinum, 100 platinum = 1 crystal. Ex.: diga "{trocar gold}" e depois "1 platinum".'})
keywordHandler:addKeyword({'conta bancária', 'bank'}, StdModule.say, {npcHandler = npcHandler, text = 'Posso {trocar} moedas e ajudar com sua {conta bancária}.'})
keywordHandler:addKeyword({'avançadas', 'advanced'}, StdModule.say, {npcHandler = npcHandler, text = 'Sua conta é usada automaticamente para {alugar} casa ou no {market}. Quer saber mais sobre algum deles?'})
keywordHandler:addKeyword({'ajuda', 'help'}, StdModule.say, {npcHandler = npcHandler, text = 'Você pode ver o {saldo}, {depositar}, {sacar} e {transferir}. Para {guild}, use {saldo da guild}, {depósito guild}, {saque guild} e {transferência guild}.'})
keywordHandler:addKeyword({'básicas', 'basic'}, StdModule.say, {npcHandler = npcHandler, text = 'Trabalho neste banco. Posso trocar moedas e gerenciar sua conta.'})

npcHandler:setMessage(MESSAGE_GREET, "Olá, |PLAYERNAME|. Em que posso ajudar? Diga {saldo}, {depositar}, {sacar} ou {transferir}. Para guild: {saldo da guild}, {depósito guild}, {saque guild}, {transferência guild}.")
npcHandler:setMessage(MESSAGE_FAREWELL, "Tenha um ótimo dia.")
npcHandler:setMessage(MESSAGE_WALKAWAY, "Até logo.")
npcHandler:setCallback(CALLBACK_GREET, greetCallback)
npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, creatureSayCallback)
npcHandler:addModule(FocusModule:new())
