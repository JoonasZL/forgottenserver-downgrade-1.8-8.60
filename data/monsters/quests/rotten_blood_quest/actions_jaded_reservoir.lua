-- O reservatorio so concede cargas em Jaded Roots. Cada personagem pode
-- utilizar cada posicao uma vez a cada tres minutos.
local chargesPerUse = 10
local cooldown = 3 * 60
local usedAt = {}

local function positionKey(pos)
	return pos.x .. ":" .. pos.y .. ":" .. pos.z
end

local jadedReservoir = Action()
function jadedReservoir.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	if not RottenBloodJadedCharges or not RottenBloodJadedCharges.contains(toPosition)
		or not RottenBloodJadedCharges.contains(player:getPosition()) then
		return false
	end

	local key = player:getGuid() .. ":" .. positionKey(toPosition)
	local now = os.time()
	if (usedAt[key] or 0) > now then
		player:sendCancelMessage("Este reservatório ainda precisa se recuperar.")
		return true
	end

	if RottenBloodJadedCharges.add(player, chargesPerUse) then
		usedAt[key] = now + cooldown
		toPosition:sendMagicEffect(CONST_ME_GREEN_RINGS)
	else
		player:sendCancelMessage("Suas cargas de Jaded Roots ja estao no maximo.")
	end
	return true
end
jadedReservoir:id(43786, 43787, 43788, 43789, 43790)
jadedReservoir:register()
