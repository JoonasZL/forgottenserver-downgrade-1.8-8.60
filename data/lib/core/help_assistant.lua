-- Local FAQ: no external API, player secrets or payment access.
local A = {}
local CHANNEL = 9
local members, pending, lastRequest = {}, {}, {}
local generation = 0
local MAX_PENDING = 32
local COOLDOWN = 30
local count = 0
local website = "https://www.baiak-black.online/"

local function normalize(text)
    text = text:lower()
    for _, pair in ipairs({{"á","a"},{"à","a"},{"ã","a"},{"â","a"},
        {"é","e"},{"ê","e"},{"í","i"},{"ó","o"},{"ô","o"},
        {"õ","o"},{"ú","u"},{"ü","u"},{"ç","c"}}) do
        text = text:gsub(pair[1], pair[2])
    end
    return " " .. text:gsub("([?!])", " %1 "):gsub("[^%w%s?!]", " "):gsub("%s+", " ") .. " "
end

local function has(text, words)
    for _, word in ipairs(words) do
        if text:find(" " .. word .. " ", 1, true) then return true end
    end
    return false
end

local function question(text)
    return text:find("?", 1, true) or has(text, {"como", "onde", "qual", "quais",
        "quanto", "quando", "porque", "pq", "duvida", "ajuda", "alguem", "help"})
        or text:find("nao chegou", 1, true) or text:find("nao recebi", 1, true)
        or text:find("nao caiu", 1, true) or text:find("nao cairam", 1, true)
        or text:find("nao chegaram", 1, true) or text:find("nao funciona", 1, true)
        or text == " donate " or text == " pix " or text == " pontos "
end

function A.answer(message)
    local t = normalize(message)
    if not question(t) then return nil end
    local payment = has(t, {"pontos", "ponto", "coins", "coin", "pix", "donate",
        "doacao", "pagamento", "paguei", "doar", "donatar"})
    local purchase = has(t, {"comprar", "compra", "compro", "comprei", "shop", "loja", "site"})
    local problem = has(t, {"problema", "erro", "sumiu", "pendente"})
        or t:find("nao chegou", 1, true) or t:find("nao recebi", 1, true)
        or t:find("nao caiu", 1, true) or t:find("nao cairam", 1, true)
        or t:find("nao chegaram", 1, true)
    if (payment or purchase) and problem then
        return "Se o pagamento ou item nao chegou, confira a conta e o personagem selecionados e procure a staff pelo contato publicado no site oficial. Tenha a referencia do pedido e o comprovante para enviar somente no atendimento privado. Nao publique senha, CPF, dados bancarios ou comprovante no Help. Nao consigo consultar pagamentos ou creditar compras."
    elseif problem then
        return "O que nao chegou: pontos, item comprado ou outra coisa? Informe o sistema e o que aconteceu. Se for uma compra, confira a conta/personagem e procure a staff pelo contato do site oficial; envie comprovantes somente no atendimento privado."
    elseif payment then
        return "Para comprar pontos/Black Coins, acesse " .. website .. "?subtopic=donate, entre na sua conta e siga as opcoes exibidas. Valores, bonus e meios de pagamento validos sao os mostrados no site. Para comprar itens com os pontos, use a Loja/Shop. Nunca envie senha ou faca pagamento para links de terceiros no Help."
    elseif purchase then
        return "A loja do site fica em " .. website .. "?subtopic=shop. Entre na sua conta, escolha a oferta, confira o custo, selecione o personagem correto e confirme o pedido. O cliente tambem possui o botao Store. Confira a descricao da oferta: nao confirmo estoque, preco, entrega ou descontos fora do que a loja exibe."
    elseif has(t, {"autoloot", "loot"}) then
        return "Use !autoloot para acessar o sistema de coleta. No Astra, utilize o painel Auto Loot para configurar itens e moedas. Diga se sua duvida e adicionar um item, coleta de gold ou loot de boss; a staff e os jogadores tambem podem ajudar."
    elseif has(t, {"banco", "bank", "depositar", "sacar"}) then
        return "Use !bank para acessar o banco. O Astra tambem possui o botao Bank. Confira o saldo e a operacao desejada antes de confirmar; nao compartilhe dados da conta no canal."
    elseif has(t, {"bless", "blessings", "bencao"}) then
        return "O comando de bless e !bless. Consulte a mensagem do comando para as condicoes e o custo atuais do seu personagem."
    elseif has(t, {"element", "elemento"}) then
        return "O comando !element / !elemento foi reservado aos administradores por enquanto. Aguarde as orientacoes da staff sobre o outro sistema de elementos."
    elseif has(t, {"comandos", "commands", "comando"}) then
        return "Use !commands para consultar os comandos disponiveis. Para uma orientacao mais precisa, diga qual sistema voce quer utilizar."
    elseif has(t, {"stamina", "trainer", "trainers", "treino", "imbuiment", "imbuement",
        "soulpit", "castle", "castelo", "superup", "proficiencia", "vocacao", "mining", "minning"}) then
        return "Essa duvida depende das regras atuais do sistema e do seu personagem. Informe o nome do sistema, sua vocacao/level e o que tentou fazer, sem enviar dados de acesso. Vou deixar a orientacao especifica para os jogadores e a staff, para nao passar um valor ou regra incorreta."
    end
    return nil
end

local function cancel(id)
    local job = pending[id]
    if job then
        pending[id] = nil
        count = count - 1
        stopEvent(job.event)
    end
end

function A.join(player)
    local id = player:getId()
    generation = generation + 1
    local token = generation
    members[id] = {token = token, guid = player:getGuid()}
    -- Defer until the client has received the channel-open packet.
    addEvent(function()
        local member = members[id]
        local current = Player(id)
        if member and member.token == token and current and current:getGuid() == member.guid then
            current:sendChannelMessage("Help", "Este canal e exclusivo para duvidas e orientacoes. Explique sua pergunta com clareza e aguarde: jogadores e staff costumam responder. O Assistente Black (automatico) pode complementar algumas perguntas apos 10 segundos. Evite comercio, spam e dados pessoais. Para compras, use apenas o site oficial.", TALKTYPE_CHANNEL_O, CHANNEL)
        end
    end, 100)
end

function A.leave(player)
    local id = player:getId()
    cancel(id)
    members[id], lastRequest[id] = nil, nil
end

function A.speak(player, message)
    local id = player:getId()
    if #message > 500 then return end
    local reply = A.answer(message)
    -- A staff reply mentioning the asker (or the only pending question) takes priority.
    -- The automatic attendant does not answer staff characters.
    if player:getAccountType() >= ACCOUNT_TYPE_TUTOR then
        local t = normalize(message)
        local ids = {}
        for asker, job in pairs(pending) do
            if not reply and asker ~= id and (count == 1 or t:find(normalize(job.name), 1, true)) then ids[#ids + 1] = asker end
        end
        for _, asker in ipairs(ids) do cancel(asker) end
        return
    end
    if not members[id] then return end
    if not reply then return end
    local now = os.time()
    if pending[id] or count >= MAX_PENDING or (lastRequest[id] and now - lastRequest[id] < COOLDOWN) then return end
    lastRequest[id] = now
    local member = members[id]
    local token, guid, name = member.token, member.guid, player:getName()
    local event = addEvent(function()
        local job = pending[id]
        if not job or job.token ~= token then return end
        pending[id], count = nil, count - 1
        local current = Player(id)
        local present = members[id]
        if not current or current:getGuid() ~= guid or not present or present.token ~= token then return end
        sendChannelMessage(CHANNEL, TALKTYPE_CHANNEL_O, "[Assistente Black - automatico] " .. name .. ": " .. reply)
    end, 10000)
    pending[id] = {event = event, token = token, name = name}
    count = count + 1
end

return A
