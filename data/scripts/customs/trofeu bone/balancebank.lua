-- Função para formatar o número com pontos como separador de milhar
local function formatNumber(amount)
    local formatted = tostring(amount)
    local k
    while true do
        formatted, k = string.gsub(formatted, "^(-?%d+)(%d%d%d)", '%1.%2')
        if k == 0 then
            break
        end
    end
    return formatted
end

-- Talkaction !balance
local balanceTalk = TalkAction("!balance")
function balanceTalk.onSay(player, words, param, type)
    local balance = player:getBankBalance()
    local formattedBalance = formatNumber(balance)
    player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, "Your Bank Balance is: $" .. formattedBalance .. ".")
    return false
end
balanceTalk:separator(" ")
balanceTalk:register()