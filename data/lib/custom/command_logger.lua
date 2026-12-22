-- command_logger.lua (compat) — loga comandos via revscriptsys quando possível.
-- Se EventCallback não existir, ainda intercepta talkactions criadas via TalkAction.create.

local LOG_ROOT = "data/logs/talkactions/"
local GROUP_DIR = LOG_ROOT .. "groups/"

-- ===== util =====
local function ensureDir(path)
  if not path:match("[/\\]$") then path = path .. "/" end
  -- cria um arquivo “.keep” para forçar a criação e validar permissão
  local f = io.open(path .. ".keep", "a")
  if f then f:close() end
end

local function now() return os.date("%Y-%m-%d %H:%M:%S") end

local function writeLine(file, line)
  local f = io.open(file, "a")
  if not f then
    local dir = file:gsub("[^/\\]+$", "")
    ensureDir(dir)
    f = io.open(file, "a")
  end
  if f then f:write(line, "\n"); f:close() end
end

local function posStr(p) return (p and (p.x .. "," .. p.y .. "," .. p.z)) or "?, ?, ?" end
local function accId(player) return tostring((player.getAccountId and player:getAccountId()) or 0) end
local function isCommand(s) if not s or s == "" then return false end local c = s:sub(1,1); return c=="!" or c=="/" end

local function groupName(player)
  local g = player:getGroup(); local n = (g and g:getName():lower()) or "player"
  if n:find("god",1,true) then return "god" end
  if n:find("admin",1,true) or n=="administrator" or n=="adm" then return "adm" end
  if n:find("gm",1,true) then return "gm" end
  if n:find("community",1,true) or n=="cm" then return "cm" end
  if n:find("tutor",1,true) then return "tutor" end
  return "player"
end

local function logLine(player, text)
  local group = groupName(player)
  local line = string.format("[%s][%s] %s(Acc:%s) on %s: %s",
    now(), group, player:getName(), accId(player), posStr(player:getPosition()), text)
  writeLine(LOG_ROOT .. player:getName() .. ".log", line)
  writeLine(GROUP_DIR .. group .. ".log", line)
end

-- ===== init =====
ensureDir(LOG_ROOT)
ensureDir(GROUP_DIR)

-- ===== 1) Hook opcional via EventCallback (se disponível nesta build) =====
local EC = rawget(_G, "EventCallback")    -- evita “attempt to index local 'ec' (a nil value)”
if EC then
  -- alguns forks expõem EC como tabela global diretamente
  function EC.onSay(player, words, t, channel)
    if isCommand(words) then logLine(player, words) end
  end
  -- fallback (nomes variam entre forks)
  function EC.onSpeak(player, t, message, channel)
    if isCommand(message) then logLine(player, message) end
  end
  if EC.register then EC:register() end
else
  -- (opcional) avisa no console para diagnóstico
  print("[command_logger] EventCallback indisponível; usando apenas wrapper de TalkAction.")
end

-- ===== 2) Wrapper de TalkAction.create (cobre talkactions criadas via revscriptsys) =====
do
  local TA = rawget(_G, "TalkAction")
  if TA and TA.create then
    local _create = TA.create
    TA.create = function(...)
      local ta = _create(...)
      -- wrap do onSay da talkaction
      local _onSay = ta.onSay
      ta.onSay = function(self, player, words, param)
        if isCommand(words) then logLine(player, words) end
        if _onSay then return _onSay(self, player, words, param) end
      end
      return ta
    end
  else
    print("[command_logger] TalkAction.create indisponível; não será possível interceptar talkactions via script.")
  end
end

-- (Removido o metatable hardening para evitar interferir com loaders)
