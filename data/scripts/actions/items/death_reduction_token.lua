local TOKEN_ID = 54827
local MAX_REDUCTION = 30

local function getReduction(player)
	return math.max(0, math.min(MAX_REDUCTION, player:getStorageValue(PlayerStorageKeys.deathReduction)))
end

local deathReductionToken = Action()

function deathReductionToken.onUse(player, item)
	local currentReduction = getReduction(player)
	if currentReduction >= MAX_REDUCTION then
		player:sendCancelMessage("Sua Death Reduction ja esta no maximo de 30%.")
		player:getPosition():sendMagicEffect(CONST_ME_POFF)
		return true
	end

	if not item:remove(1) then
		player:sendCancelMessage("Não foi possível consumir este item.")
		return true
	end

	local newReduction = currentReduction + 1
	player:setStorageValue(PlayerStorageKeys.deathReduction, newReduction)
	player:sendTextMessage(MESSAGE_INFO_DESCR, string.format("Death Reduction aumentada para %d%%. Suas perdas de XP e skills ao morrer foram reduzidas.", newReduction))
	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
	return true
end

deathReductionToken:id(TOKEN_ID)
deathReductionToken:register()
