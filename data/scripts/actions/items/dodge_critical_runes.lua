local config = {
	[22723] = {
		name = "dodge",
		storage = 950100,
	},
	[22724] = {
		name = "critical",
		storage = 950101,
	},
}

local MAX_POINTS = 100
local CHARGE_EFFECT = 356
local SUCCESS_EFFECT = 358
local FAILURE_EFFECT = 359
local CHARGE_TIME = 2000
local pending = {}

local function getPoints(player, storage)
	return math.max(0, math.min(MAX_POINTS, player:getStorageValue(storage)))
end

local function getUpgradeChance(points)
	-- 1-10: 50%, 11-20: 45%, ..., 91-100: 5%.
	return math.max(5, 50 - (math.floor(points / 10) * 5))
end

local function getCombatChance(points)
	if points <= 0 then
		return 0
	end
	return 1 + ((points - 1) * 9 / 99)
end

local runeAction = Action()

function runeAction.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	local rune = config[item:getId()]
	if not rune then
		return false
	end

	local playerId = player:getId()
	if pending[playerId] then
		player:sendTextMessage(MESSAGE_STATUS_DEFAULT, "Aguarde o carregamento da runa atual terminar.")
		return true
	end

	local points = getPoints(player, rune.storage)
	if points >= MAX_POINTS then
		player:sendTextMessage(MESSAGE_STATUS_DEFAULT, "Seu " .. rune.name .. " ja atingiu o limite de 100 pontos.")
		return true
	end

	if not item:remove(1) then
		return true
	end

	pending[playerId] = true
	player:getPosition():sendMagicEffect(CHARGE_EFFECT)
	player:sendTextMessage(MESSAGE_STATUS_DEFAULT,
		string.format("Carregando runa de %s... Chance de sucesso: %d%%.", rune.name, getUpgradeChance(points)))

	addEvent(function(id, storage, runeName, previousPoints)
		pending[id] = nil
		local currentPlayer = Player(id)
		if not currentPlayer then
			return
		end

		local currentPoints = getPoints(currentPlayer, storage)
		-- Recalcula para impedir que usos simultaneos ultrapassem o limite.
		if currentPoints >= MAX_POINTS then
			currentPlayer:sendTextMessage(MESSAGE_STATUS_DEFAULT, "Seu " .. runeName .. " ja atingiu o limite de 100 pontos.")
			return
		end

		local successChance = getUpgradeChance(currentPoints)
		if math.random(100) <= successChance then
			currentPoints = currentPoints + 1
			currentPlayer:setStorageValue(storage, currentPoints)
			if BattlePassSystem and BattlePassSystem.addProgress then
				BattlePassSystem.addProgress(currentPlayer, "critical_dodge", 1, { target = runeName })
			end
			currentPlayer:getPosition():sendMagicEffect(SUCCESS_EFFECT)
			currentPlayer:sendTextMessage(MESSAGE_STATUS_DEFAULT,
				string.format("Sucesso! %s: %d/100 (chance de combate: %.2f%%).",
					runeName, currentPoints, getCombatChance(currentPoints)))
		else
			currentPlayer:getPosition():sendMagicEffect(FAILURE_EFFECT)
			currentPlayer:sendTextMessage(MESSAGE_STATUS_DEFAULT,
				string.format("Falhou! A runa foi consumida. Seu %s permanece em %d/100.", runeName, currentPoints))
		end
	end, CHARGE_TIME, playerId, rune.storage, rune.name, points)

	return true
end

runeAction:id(22723, 22724)
runeAction:register()
