-- Anti-Stack no Templo (RevScript · TFS 1.5)
-- Quem pisa no tile central SEMPRE é jogado para um dos tiles laterais.
-- Autor: magnun

local AntiStack = {
  DEBUG = false,               -- liga/desliga mensagens de debug
  ONLY_PLAYERS = true,         -- true = só afeta jogadores

  -- CENTRO: primeira posição que você enviou
  CENTRAL_POS = Position(155, 55, 7),

  -- 8 tiles ao redor do centro (sem o centro):
  TARGETS = {
    Position(154, 54, 7),
    Position(155, 54, 7),
    Position(156, 54, 7),

    Position(154, 55, 7),
    Position(154, 56, 7),

    Position(155, 56, 7),
    Position(156, 56, 7),
    Position(156, 55, 7),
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

  local randPos = pool[1]
  player:teleportTo(randPos, true)
  if player:getPosition() ~= AntiStack.CENTRAL_POS then return true end

  for _,pos in ipairs(pool) do
    player:teleportTo(pos, true)
    if player:getPosition() ~= AntiStack.CENTRAL_POS then
      return true
    end
  end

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
  local fromPos = player:getPosition()
  fromPos:sendMagicEffect(AntiStack.FX_OUT)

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
      forceExitFromCenter(p)
      p:getPosition():sendMagicEffect(AntiStack.FX_IN)
    end, 50, player:getId())
    debug(player, "Retry agendado (tudo lotado).")
  end

  return true
end

move:type("stepin")
move:position(AntiStack.CENTRAL_POS)
move:register()
