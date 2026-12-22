local broadCast = GlobalEvent("autobroadcast")

local messages = {
    "[Bônus] Use !bonus para consultar os bônus ativos do seu personagem.",
    "[Tarefas] Use !tasks para consultar as tarefas disponíveis.",
    "[Comandos] Use !comandos para consultar a lista de comandos do servidor.",
    "[Informações] Acompanhe as novidades nos canais oficiais e no histórico de atualizações do site.",
    "[Segurança] Mantenha um e-mail válido na conta para facilitar a recuperação do acesso.",
    "[Transmissão] Use !cast on para receber 10% de bônus de experiência.",
    "[Servidor] O salvamento global e a limpeza do mapa ocorrem a cada hora cheia, no horário de Brasília.",
    "[Bônus de trajes] Alguns complementos de trajes concedem vida, mana e habilidades. Consulte a Loja.",
    "[Comunidade] Participe do grupo oficial: https://chat.whatsapp.com/JpQNwsJdcKBE6HyaDq3Hdo",
}

function broadCast.onThink(interval, lastExecution)

    local message = messages[math.random(#messages)]
    if message and message ~= "" then
        -- No protocolo 8.60, STATUS_DEFAULT vai para a aba Server Log no Astra.
        Game.broadcastMessage(message, MESSAGE_STATUS_DEFAULT)
    end

    return true

end

broadCast:interval(300000)

broadCast:register()

