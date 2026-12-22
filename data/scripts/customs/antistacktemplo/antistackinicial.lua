-- Anti-Stack no Templo (RevScript · TFS 1.5)
-- Quem pisa no tile central SEMPRE é jogado para um dos tiles laterais.
-- Autor: magnun

local AntiStack = {
  DEBUG = false,         -- liga/desliga mensagens de debug
  ONLY_PLAYERS = true,   -- true = só afeta jogadores

  -- CENTRO informado
  CENTRAL_POS = Position(32829, 31450, 8),

  -- DESTINOS possíveis (da sua lista; removido apenas o centro)
  TARGETS = {
    -- y = 31447
    Position(32826,31447,8), Position(32827,31447,8), Position(32828,31447,8),
    Position(32829,31447,8), Position(32830,31447,8), Position(32831,31447,8),

    -- y = 31448
    Position(32826,31448,8), Position(32827,31448,8), Position(32828,31448,8),
    Position(32829,31448,8), Position(32830,31448,8), Position(32831,31448,8),

    -- y = 31449
    Position(32827,31449,8), Position(32828,31449,8), Position(32829,31449,8),
    Position(32830,31449,8), Position(32831,31449,8),

    -- y = 31450 (sem o centro 32829,31450,8)
    Position(32826,31450,8), Position(32827,31450,8), Position(32828,31450,8),
    Position(32830,31450,8), Position(32831,31450,8),

    -- y = 31451
    Position(32827,31451,8), Position(32828,31451,8), Position(32829,31451,8),
    Position(32830,31451,8), Position(32831,31451,8),

    -- y = 31452
    Position(32826,31452,8), Position(32827,31452,8), Position(32828,31452,8),
    Position(32829,31452,8), Position(32830,31452,8), Position(32831,31452,8),

    -- y = 31453
    Position(32826,31453,8), Position(32827,31453,8), Position(32828,31453,8),
    Position(32829,31453,8), Position(32830,31453,8), Position(32831,31453,8),
  },

  FX_OUT = CONST_ME_HOLYAREA,
  FX_IN  = CONST_ME_TELEPORT,
}

local function debug(player, ...)
  if not AntiStack.DEBUG then return end
  local t = {...}; for i,v in ipairs(t) do t[i] = tostring(v) end
  local msg = table.concat(t, " ")
  if player then player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, "[AntiStack] "..msg) end
end

local function shuffle(t)
  for i = #t, 2, -1 do
    local j = math.random(i)
    t[i], t[j] = t[j], t[i]
  end
  return t
end

local function canTeleportTo(player, pos)
  local tile = Tile(pos)
  if not tile then return false end
  local rv = tile:queryAdd(player)
  return rv == RETURNVALUE_NOERROR
end

local function pickFreeTarget(player)
  local pool = {}
  for i=1,#AntiStack.TARGETS do pool[i] = AntiStack.TARGETS[i] end
  shuffle(pool)
  for _,pos in ipairs(pool) do
    if canTeleportTo(player, pos) then
      return pos
    end
  end
  return nil
end

local function forceExitFromCenter(player)
  local pool = {}
  for i=1,#AntiStack.TARGETS do pool[i] = AntiStack.TARGETS[i] end
  shuffle(pool)

  -- tentativa rápida
  player:teleportTo(pool[1], true)
  if player:getPosition() ~= AntiStack.CENTRAL_POS then return true end

  -- varre todas
  for _,pos in ipairs(pool) do
    player:teleportTo(pos, true)
    if player:getPosition() ~= AntiStack.CENTRAL_POS then
      return true
    end
  end

  -- última tentativa (embaralha e tenta de novo)
  shuffle(pool)
  for _,pos in ipairs(pool) do
    player:teleportTo(pos, true)
    if player:getPosition() ~= AntiStack.CENTRAL_POS then
      return true
    end
  end
  return false
end

local move = MoveEvent()

function move.onStepIn(creature, item, position, fromPosition)
  if AntiStack.ONLY_PLAYERS and (not creature or not creature:isPlayer()) then
    return true
  end
  local player = creature:getPlayer() or creature

  if position ~= AntiStack.CENTRAL_POS then
    return true
  end

  local target = pickFreeTarget(player)
  position:sendMagicEffect(AntiStack.FX_OUT)

  if target then
    player:teleportTo(target, true)
    target:sendMagicEffect(AntiStack.FX_IN)
    debug(player, "Livre ->", target.x, target.y, target.z)
    return true
  end

  if forceExitFromCenter(player) then
    player:getPosition():sendMagicEffect(AntiStack.FX_IN)
    debug(player, "Forçado ->", player:getPosition().x, player:getPosition().y, player:getPosition().z)
  else
    addEvent(function(pid)
      local p = Player(pid)
      if not p then return end
      if forceExitFromCenter(p) then
        p:getPosition():sendMagicEffect(AntiStack.FX_IN)
      end
    end, 50, player:getId())
    debug(player, "Retry agendado (tudo lotado).")
  end

  return true
end

move:type("stepin")
move:position(AntiStack.CENTRAL_POS)
move:register()
