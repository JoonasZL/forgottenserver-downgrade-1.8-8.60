-- Healing Status Revscript
-- Talkaction para ativar/desativar o monitoramento de cura e exibir no canal de suporte

local talkAction = TalkAction("/healingstatus")

function talkAction.onSay(player, words, param)
    local playerId = player:getId()
    local storageKey = 10001 -- Storage para verificar se o sistema está ativado
    local isActive = player:getStorageValue(storageKey) == 1

    if isActive then
        player:setStorageValue(storageKey, 0)
        player:sendTextMessage(MESSAGE_INFO_DESCR, "Healing Status desativado.")
    else
        player:setStorageValue(storageKey, 1)
        local channelId = 7 -- Canal de Suporte (substituindo o canal customizado)
        player:openChannel(channelId)
        player:sendTextMessage(MESSAGE_INFO_DESCR, "Healing Status ativado. Veja as informações de cura no canal de suporte.")
    end
    return true
end

talkAction:separator(" ")
talkAction:register()

-- Evento para monitorar cura
local creatureEvent = CreatureEvent("HealingStatus")

function creatureEvent.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
    if not creature:isPlayer() then
        return primaryDamage, primaryType, secondaryDamage, secondaryType
    end

    local player = creature
    local storageKey = 10001
    if player:getStorageValue(storageKey) ~= 1 then
        return primaryDamage, primaryType, secondaryDamage, secondaryType
    end

    if primaryDamage < 0 then
        local healAmount = math.abs(primaryDamage)
        local healSource = "Desconhecido"

        if origin == ORIGIN_SPELL then
            healSource = "Spell"
        elseif origin == ORIGIN_ITEM then
            if primaryType == COMBAT_HEALING then
                healSource = "Runa de Cura"
            else
                healSource = "Poção"
            end
        elseif origin == ORIGIN_CONDITION then
            healSource = "Condição (ex. regeneração)"
        end

        -- Envia mensagem para o canal de suporte (ID 7)
        local channelId = 7
        local message = string.format("Você recuperou %d de vida com %s.", healAmount, healSource)
        player:sendChannelMessage("Healing Status", message, TALKTYPE_CHANNEL_O, channelId)
    end

    return primaryDamage, primaryType, secondaryDamage, secondaryType
end

creatureEvent:register()

-- Registra o evento ao login do jogador
local loginEvent = CreatureEvent("HealingStatusLogin")

function loginEvent.onLogin(player)
    player:registerEvent("HealingStatus")
    return true
end

loginEvent:type("login")
loginEvent:register()
