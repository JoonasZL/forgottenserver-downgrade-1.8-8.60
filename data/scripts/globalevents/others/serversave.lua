-- data/scripts/system/serversave.lua
-- Server Save diário com contagem regressiva, sem webhook e anti-reload
-- TFS 1.5 RevScript

---------------------------------------
-- HORÁRIO DO SERVER SAVE (HH:MM:SS)
---------------------------------------
local SERVERSAVE_TIME = "00:00:00" -- legado desativado; ver serversave_midnight.lua

---------------------------------------
-- HELPERS
---------------------------------------
local function isExactServerSaveTime()
  -- evita iniciar fora de hora após /reload
  return os.date("%H:%M:%S") == SERVERSAVE_TIME
end

local function cfgBool(key, default)
  local ok, v = pcall(function() return configManager.getBoolean(key) end)
  if ok and v ~= nil then return v end
  return default
end

local function cfgNum(key, default)
  local ok, v = pcall(function() return configManager.getNumber(key) end)
  if ok and v ~= nil then return v end
  return default
end

---------------------------------------
-- ROTINAS
---------------------------------------
local function doServerSave()
  -- Limpa mapa, se habilitado
  if cfgBool(configKeys.SERVER_SAVE_CLEAN_MAP, true) then
    cleanMap() -- Game.cleanMap() também funciona
  end

  -- Fecha login durante o save, se habilitado
  local closeAtServerSave = cfgBool(configKeys.SERVER_SAVE_CLOSE, false)
  if closeAtServerSave then
    Game.setGameState(GAME_STATE_CLOSED)
  end

  -- Salva o mundo
  saveServer()

  -- Reabre login se tinha fechado
  if closeAtServerSave then
    Game.setGameState(GAME_STATE_NORMAL)
  end

  -- Desliga o servidor, se configurado
  if cfgBool(configKeys.SERVER_SAVE_SHUTDOWN, false) then
    Game.setGameState(GAME_STATE_SHUTDOWN)
  end
end

local function warnAndCountdown(remainingMs)
  local nextRemaining = remainingMs - 60000
  if cfgBool(configKeys.SERVER_SAVE_NOTIFY_MESSAGE, true) then
    Game.broadcastMessage(
      string.format("Server is saving game in %d minute(s). Please logout.",
                    math.max(1, math.floor(nextRemaining / 60000))),
      MESSAGE_STATUS_WARNING
    )
  end

  if nextRemaining > 60000 then
    addEvent(warnAndCountdown, 60000, nextRemaining)
  else
    addEvent(doServerSave, 60000)
  end
end

---------------------------------------
-- EVENTO TEMPORIZADO
---------------------------------------
local serversave = GlobalEvent("serversave")

function serversave.onTime(interval)
  -- Anti-reload: só inicia se o relógio REAL estiver exatamente no horário
  if not isExactServerSaveTime() then
    return true
  end

  local durationMin = math.max(1, cfgNum(configKeys.SERVER_SAVE_NOTIFY_DURATION, 5))
  local remainingMs = durationMin * 60 * 1000

  if cfgBool(configKeys.SERVER_SAVE_NOTIFY_MESSAGE, true) then
    Game.broadcastMessage(
      string.format("Server is saving game in %d minute(s). Please logout.", durationMin),
      MESSAGE_STATUS_WARNING
    )
  end

  addEvent(warnAndCountdown, 60000, remainingMs)
  return not cfgBool(configKeys.SERVER_SAVE_SHUTDOWN, false)
end

-- Programa o horário diário (deve casar com SERVERSAVE_TIME)
serversave:time(SERVERSAVE_TIME)
-- Registro desativado para evitar dois saves simultaneos.
