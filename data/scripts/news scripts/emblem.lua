local talkAction = TalkAction("/emblem")

function talkAction.onSay(player, words, param)
    if not player then
        return false
    end

    player:setGuildEmblem(GUILDEMBLEM_RED)
    player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, "[TESTE] Emblema vermelho aplicado.")
    return false
end

talkAction:separator(" ")
talkAction:register()
