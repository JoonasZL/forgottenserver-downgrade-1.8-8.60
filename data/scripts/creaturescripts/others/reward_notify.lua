local login = CreatureEvent("RewardCountNotify")

function login.onLogin(player)
	local playerId = player:getGuid()
	if not playerId then return true end

	local query = string.format("SELECT COUNT(*) as total FROM player_rewarditems WHERE player_id = %d", playerId)
	local resultId = db.storeQuery(query)
	if resultId then
		local rewardCount = result.getNumber(resultId, "total")
		result.free(resultId)

		if rewardCount > 0 then
			local msg = string.format("You have %d items%s in your reward chest.",
				rewardCount, rewardCount > 1 and "s" or "")

			--  Mensagem branca padrão, aparece como aviso de sistema no topo da tela
			player:sendTextMessage(MESSAGE_STATUS_DEFAULT, msg)
		end
	end

	return true
end

login:register()