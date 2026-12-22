local HOUR_SECONDS = 60 * 60
local BRAZIL_OFFSET_SECONDS = 3 * HOUR_SECONDS
local LAST_MIDNIGHT_SAVE_STORAGE = 90753

local lastHour = math.floor(os.time() / HOUR_SECONDS)
local lastWarning

local function cleanIfEnabled()
	if configManager.getBoolean(configKeys.SERVER_SAVE_CLEAN_MAP) then
		return cleanMap()
	end
end

local function runSave(hour, midnight)
	if midnight then
		local today = tonumber(os.date("!%Y%m%d", hour * HOUR_SECONDS - BRAZIL_OFFSET_SECONDS))
		if Game.getStorageValue(LAST_MIDNIGHT_SAVE_STORAGE) == today then
			return
		end
		Game.setStorageValue(LAST_MIDNIGHT_SAVE_STORAGE, today)
		if CustomMarket and CustomMarket.updateStatistics then
			local ok, message = pcall(CustomMarket.updateStatistics)
			if not ok then
				logError("[Salvamento global] Falha ao atualizar as estatísticas do Mercado: " .. tostring(message))
			end
		end

		if configManager.getBoolean(configKeys.SERVER_SAVE_SHUTDOWN) then
			cleanIfEnabled()
			Game.setGameState(GAME_STATE_SHUTDOWN)
			return
		end
	end

	local removed
	if midnight and configManager.getBoolean(configKeys.SERVER_SAVE_CLOSE) then
		removed = cleanIfEnabled()
		-- Entrar no estado CLOSED já aciona o save nativo.
		Game.setGameState(GAME_STATE_CLOSED)
		Game.setGameState(GAME_STATE_NORMAL)
	elseif saveServer(midnight and "scheduled-midnight" or "scheduled-hourly") then
		removed = cleanIfEnabled()
	else
		logError("[Salvamento global] A engine recusou a solicitação de salvamento.")
		Game.broadcastMessage("[Servidor] Não foi possível iniciar o salvamento global.", MESSAGE_STATUS_WARNING)
		return
	end

	local message = "[Servidor] A rotina de salvamento global foi executada."
	if removed ~= nil then
		local items = removed == 1 and "1 item removido" or ("%d itens removidos"):format(removed)
		message = message .. (" Limpeza do mapa concluída (%s)."):format(items)
	end
	Game.broadcastMessage(message .. " O próximo ciclo será na próxima hora cheia.", MESSAGE_STATUS_DEFAULT)
end

local hourlySave = GlobalEvent("BaiakHourlySave")
function hourlySave.onThink()
	if Game.getGameState() ~= GAME_STATE_NORMAL then
		return true
	end

	local now = os.time()
	local hour = math.floor(now / HOUR_SECONDS)
	if hour > lastHour then
		lastHour = hour
		runSave(hour, (hour - 3) % 24 == 0)
		return true
	end
	if hour < lastHour or not configManager.getBoolean(configKeys.SERVER_SAVE_NOTIFY_MESSAGE) then
		return true
	end

	local nextHour = hour + 1
	local midnight = (nextHour - 3) % 24 == 0
	local warningMinutes = midnight and configManager.getNumber(configKeys.SERVER_SAVE_NOTIFY_DURATION) or 1
	local remaining = math.ceil((nextHour * HOUR_SECONDS - now) / 60)
	local warning = nextHour * 60 + remaining
	if remaining > warningMinutes or lastWarning == warning then
		return true
	end

	lastWarning = warning
	local duration = remaining == 1 and "1 minuto" or ("%d minutos"):format(remaining)
	local action = "O salvamento global será iniciado"
	if midnight and configManager.getBoolean(configKeys.SERVER_SAVE_SHUTDOWN) then
		action = "O servidor será desligado"
	elseif midnight and configManager.getBoolean(configKeys.SERVER_SAVE_CLOSE) then
		action = "O servidor será fechado temporariamente para o salvamento global"
	end

	local message = ("[Servidor] %s em até %s."):format(action, duration)
	if configManager.getBoolean(configKeys.SERVER_SAVE_CLEAN_MAP) then
		message = message .. " Recolha os itens deixados no chão antes da limpeza do mapa."
	end
	Game.broadcastMessage(message, MESSAGE_STATUS_WARNING)
	return true
end
hourlySave:interval(1000)
hourlySave:register()
