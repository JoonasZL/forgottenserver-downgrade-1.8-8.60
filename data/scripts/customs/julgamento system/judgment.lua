-- ? O Julgamento – RevScript (TFS 1.5, Modal com compatibilidade)
-- Autor: Magnun Rocha
-- Arquivo: data/scripts/actions/julgamento.lua

---------------------------------------
-- CONFIGURAÇÃO (100% editável)
---------------------------------------
local JULGAMENTO = {
    DEBUG = false,                    -- true = mensagens de debug; false = silencioso

    LEVER_ITEMID = 8911,
    LEVER_AIDS   = {55193, 55194, 55195, 55196, 55197},

    COOLDOWN_SECONDS = 24 * 60 * 60,  -- 24h
    STORAGE_NEXT_USE  = 640012,       -- storage para controlar o cooldown

    -- Chances (sempre somar 100)
    CHANCE_EXP   = 50,  -- %
    CHANCE_DEATH = 50,  -- %

    -- Recompensa de EXP
    EXP_MODE = "flat",         -- "flat" | "per_level"
    EXP_FLAT = 250000,         -- usado se EXP_MODE = "flat"
    -- Fórmula: EXP = (EXP_PER_LEVEL * level + EXP_FLAT_EXTRA)
    EXP_PER_LEVEL   = 5000,    -- usado se EXP_MODE = "per_level"
    EXP_FLAT_EXTRA  = 0,       -- usado se EXP_MODE = "per_level"
    EXP_CAP         = 2500000, -- limite opcional para EXP (evita exageros)

    -- Efeitos / SFX (editáveis)
    FX_PULL  = CONST_ME_HOLYAREA,
    FX_EXP   = CONST_ME_FIREWORK_YELLOW,
    FX_DEATH = CONST_ME_MORTAREA,

    -- Mensagens (pt-BR)
    MSG_COOLDOWN    = "? Você já usou hoje, volte depois.",
    MSG_EXP         = "?? O destino sorriu hoje… você ganhou experiência!",
    MSG_DEATH       = "?? O destino não sorriu hoje… você morreu!",
    MSG_WRONG_ITEM  = "Isto não parece a alavanca do Julgamento.",
    MSG_OK_PULL     = "Você acionou o Julgamento...",

    -- MODAL
    MODAL_ID        = 5519301,              -- id único do modal
    MODAL_TITLE     = "O Julgamento",
    MODAL_TEXT      = "Todos os dias, você pode desafiar o destino.\n\n" ..
                      "50% de chance de ganhar EXP.\n" ..
                      "50% de chance de morte imediata.\n\n" ..
                      "Uso: 1 vez por dia por personagem.",
    MODAL_CHOICE    = "Tentar a Sorte...",
    MODAL_BTN_ACCEPT= "Aceito",
    MODAL_BTN_DECL  = "Recuso",
}

---------------------------------------
-- FUNÇÕES AUXILIARES
---------------------------------------
local function debug(player, ...)
    if not JULGAMENTO.DEBUG then return end
    local parts = {...}
    for i, v in ipairs(parts) do parts[i] = tostring(v) end
    local out = table.concat(parts, " ")
    if player and player.sendTextMessage then
        player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, "[DEBUG] " .. out)
    else
        print("[JULGAMENTO DEBUG] " .. out)
    end
end

local function canUse(player)
    local now = os.time()
    local nextUse = player:getStorageValue(JULGAMENTO.STORAGE_NEXT_USE)
    if type(nextUse) ~= "number" then nextUse = tonumber(nextUse) or -1 end
    if nextUse == -1 or nextUse <= now then
        return true, 0
    end
    return false, math.max(0, nextUse - now)
end

local function setCooldown(player)
    player:setStorageValue(JULGAMENTO.STORAGE_NEXT_USE, os.time() + JULGAMENTO.COOLDOWN_SECONDS)
end

local function formatTime(seconds)
    local h = math.floor(seconds / 3600)
    local m = math.floor((seconds % 3600) / 60)
    local s = math.floor(seconds % 60)
    local t = {}
    if h > 0 then table.insert(t, h .. "h") end
    if m > 0 then table.insert(t, m .. "m") end
    if s > 0 or (#t == 0) then table.insert(t, s .. "s") end
    return table.concat(t, " ")
end

local function computeExp(player)
    local exp = 0
    if JULGAMENTO.EXP_MODE == "per_level" then
        exp = (JULGAMENTO.EXP_PER_LEVEL * player:getLevel()) + JULGAMENTO.EXP_FLAT_EXTRA
    else
        exp = JULGAMENTO.EXP_FLAT
    end
    if JULGAMENTO.EXP_CAP and exp > JULGAMENTO.EXP_CAP then
        exp = JULGAMENTO.EXP_CAP
    end
    return math.max(0, math.floor(exp))
end

local function doDeath(player)
    local hp = player:getHealth()
    if hp > 0 then
        player:addHealth(-hp)
    end
end

local function playEffect(pos, effect)
    if effect then
        pos:sendMagicEffect(effect)
    end
end

---------------------------------------
-- MODAL WINDOW (compat: sendToPlayer / sendModalWindow)
---------------------------------------
local function sendModalCompat(player, mw)
    -- Algumas builds expõem Player:sendModalWindow; outras, ModalWindow:sendToPlayer
    if mw.sendToPlayer then
        mw:sendToPlayer(player)
        return true
    elseif player.sendModalWindow then
        player:sendModalWindow(mw)
        return true
    end
    -- Fallback (sem modal): mostra texto básico
    player:sendTextMessage(MESSAGE_STATUS_CONSOLE_ORANGE, "Seu cliente/servidor não suporta janela modal.")
    return false
end

local function showJulgamentoModal(player)
    local ok, left = canUse(player)
    local text = JULGAMENTO.MODAL_TEXT
    if not ok then
        text = text .. "\n\n? Tempo restante do cooldown: " .. formatTime(left)
    end

    local mw = ModalWindow(JULGAMENTO.MODAL_ID, JULGAMENTO.MODAL_TITLE, text)
    mw:addChoice(1, JULGAMENTO.MODAL_CHOICE)
    mw:addButton(1, JULGAMENTO.MODAL_BTN_ACCEPT)
    mw:addButton(2, JULGAMENTO.MODAL_BTN_DECL)
    mw:setDefaultEnterButton(1)
    mw:setDefaultEscapeButton(2)

    sendModalCompat(player, mw)
end

-- Handler do modal
local modalCE = CreatureEvent("JulgamentoModal")
function modalCE.onModalWindow(player, modalWindowId, buttonId, choiceId)
    if modalWindowId ~= JULGAMENTO.MODAL_ID then
        return false
    end

    debug(player, "Modal recebido. buttonId=", buttonId, "choiceId=", choiceId)

    -- Apenas processa quando clicar "Aceito" e tiver escolhido a opção
    if buttonId ~= 1 or choiceId ~= 1 then
        player:sendTextMessage(MESSAGE_STATUS_DEFAULT, "Você recusou o Julgamento.")
        return true
    end

    -- Verifica cooldown novamente (evita race)
    local ok, left = canUse(player)
    if not ok then
        player:sendTextMessage(MESSAGE_STATUS_CONSOLE_ORANGE, JULGAMENTO.MSG_COOLDOWN .. " (falta: " .. formatTime(left) .. ")")
        playEffect(player:getPosition(), CONST_ME_BLOCKHIT)
        return true
    end

    -- Confirmação visual
    player:sendTextMessage(MESSAGE_INFO_DESCR, JULGAMENTO.MSG_OK_PULL)
    playEffect(player:getPosition(), JULGAMENTO.FX_PULL)

    -- Sorteio
    local roll = math.random(1, 100)
    debug(player, "Roll:", roll, "| CHANCE_EXP:", JULGAMENTO.CHANCE_EXP, "CHANCE_DEATH:", JULGAMENTO.CHANCE_DEATH)

    local outcome = (roll <= JULGAMENTO.CHANCE_EXP) and "EXP" or "DEATH"

    if outcome == "EXP" then
        local exp = computeExp(player)
        debug(player, "EXP calculada:", exp)
        if exp > 0 then
            player:addExperience(exp)
        end
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, JULGAMENTO.MSG_EXP)
        playEffect(player:getPosition(), JULGAMENTO.FX_EXP)
    else
        player:sendTextMessage(MESSAGE_STATUS_WARNING, JULGAMENTO.MSG_DEATH)
        playEffect(player:getPosition(), JULGAMENTO.FX_DEATH)
        doDeath(player)   -- mortes por script NÃO disparam troféu do bonesystem (killer=nil)
    end

    -- Cooldown só quando o jogador ACEITA participar
    setCooldown(player)
    return true
end
modalCE:type("modalwindow")  -- garante compat
modalCE:register()

-- Registrar o handler do modal no login
local loginCE = CreatureEvent("JulgamentoModalLogin")
function loginCE.onLogin(player)
    player:registerEvent("JulgamentoModal")
    return true
end
loginCE:type("login")
loginCE:register()

---------------------------------------
-- CORE (ACTION nas alavancas)
---------------------------------------
local action = Action()

function action.onUse(player, item, fromPosition, target, toPosition, isHotkey)
    if not player or not player:isPlayer() then
        return false
    end

    if item.itemid ~= JULGAMENTO.LEVER_ITEMID then
        player:sendCancelMessage(JULGAMENTO.MSG_WRONG_ITEM)
        debug(player, "ItemID inválido:", item.itemid)
        return true
    end

    -- Verifica se a alavanca tem um AID permitido
    local aid = item.actionid
    local aidOk = false
    for _, allowed in ipairs(JULGAMENTO.LEVER_AIDS) do
        if allowed == aid then aidOk = true break end
    end
    if not aidOk then
        player:sendCancelMessage(JULGAMENTO.MSG_WRONG_ITEM)
        debug(player, "AID inválido:", aid)
        return true
    end

    -- Abre o modal (não aplica cooldown aqui; só quando aceitar no modal)
    showJulgamentoModal(player)
    return true
end

-- Registro nos AIDs configurados
for _, aid in ipairs(JULGAMENTO.LEVER_AIDS) do
    action:aid(aid)
end
action:register()
