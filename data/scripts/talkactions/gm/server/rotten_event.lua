-- Abertura manual temporaria; reiniciar o servidor cancela a excecao.
local rottenEvent = TalkAction("/rotten")

function rottenEvent.onSay(player, words, param)
	if not player:getGroup():getAccess() then
		return true
	end
	if not RottenBloodDaily then
		player:sendCancelMessage("O evento Rotten Blood não está carregado.")
		return false
	end

	local action, value = (param or ""):lower():match("^%s*(%S+)%s*(%S*)")
	if action == "abrir" or action == "open" then
		local minutes = value == "" and 60 or tonumber(value)
		if not minutes or minutes < 1 or minutes > 240 or minutes % 1 ~= 0 then
			player:sendCancelMessage("Use /rotten abrir 60 (duração de 1 a 240 minutos).")
			return false
		end
		if not RottenBloodDaily.openManually(minutes) then
			player:sendCancelMessage("Não foi possível criar o portal em 155,49,7. Verifique a posição e se já há outro teletransporte na posição.")
			return false
		end
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE,
			string.format("Rotten Blood aberta manualmente por %d minuto(s).", minutes))
		return false
	end
	if action == "fechar" or action == "close" then
		RottenBloodDaily.closeManualOpening()
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE,
			"Abertura manual encerrada. O horário normal do evento continua valendo.")
		return false
	end
	if action == "status" then
		local remaining = math.max(0, RottenBloodDaily.manualOpenUntil - os.time())
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE,
			string.format("Rotten Blood: %s. Abertura manual restante: %d minuto(s).",
				RottenBloodDaily.isEntryOpen() and "entrada aberta" or "entrada fechada",
				math.ceil(remaining / 60)))
		return false
	end
	player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE,
		"Use /rotten abrir [minutos], /rotten fechar ou /rotten status.")
	return false
end

rottenEvent:separator(" ")
rottenEvent:access(true)
rottenEvent:register()
