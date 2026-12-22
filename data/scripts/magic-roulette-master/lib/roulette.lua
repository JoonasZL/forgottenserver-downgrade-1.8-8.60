local horizontal=require('data/scripts/magic-roulette-master/configroulette')
local vertical=require('data/scripts/magic-roulette-master/configroulettevertical')
local Animation=require('data/scripts/magic-roulette-master/lib/animation')
local Database=require('data/scripts/magic-roulette-master/lib/database/roulette_plays')
local Functions=require('data/scripts/magic-roulette-master/lib/core/functions')
local Constants=require('data/scripts/magic-roulette-master/lib/core/constants')

local Catalog=require('data/scripts/magic-roulette-master/lib/catalog')
local Roulette={}
local function uuid()
  return ('xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'):gsub('[xy]',function(c)
    return string.format('%x',c=='x' and math.random(0,15) or math.random(8,11))
  end)
end
function Roulette:startup()
  Database:updateAllRollingToPending()
  Catalog.pool('items')
  self.slots={}
  for k,v in pairs(horizontal.slots) do self.slots[k]=v end
  for k,v in pairs(vertical.slots) do self.slots[k]=v end
  for id,slot in pairs(self.slots) do
    slot:generatePositions()
    if not slot:positionsAvailable() then print('[Roulette] Faixa incompleta para '..id..'.') end
  end
end
function Roulette:getSlot(id) return self.slots and self.slots[id] end
function Roulette:isBusy() return self.activeSlot ~= nil end
function Roulette:isActive(player)
  return self.activeGuid == player:getGuid()
end

function Roulette:roll(player, slot, presentation)
  local function reject(message)
    if presentation then presentation.reject(message)
    else player:sendCancelMessage(message) end
    return false
  end
  if self:isBusy() or slot:isRolling() then return reject('Aguarde a roleta terminar.') end
  if player:getInstanceId() ~= 0 then return reject('Esta roleta nao esta disponivel nesta instancia.') end
  if not presentation and not slot:positionsAvailable() then return reject('A area da roleta esta incompleta.') end
  if not player:canPersistRoulette() then return reject('Aguarde o salvamento ou termine a troca antes de girar.') end
  local reward, pool = slot:generateReward(player)
  if not reward then return reject('A roleta nao possui premios disponiveis.') end
  if player:getItemCount(Constants.KEY_ID) < 1 then return reject('Voce precisa de 1 Golden Key.') end

  local dummies
  if not presentation then
    local prepared
    prepared, dummies = pcall(Animation.prepare, Animation, slot)
    if not prepared or not dummies then
      return reject('Nao foi possivel preparar a roleta; sua chave nao foi consumida.')
    end
  end
  if not player:removeItem(Constants.KEY_ID, 1) then
    Animation:cleanup(dummies)
    return reject('Voce precisa de 1 Golden Key.')
  end
  local id = uuid()
  local persisted = player:persistRoulette(id, reward.id, reward.count, false)
  if persisted ~= 1 then
    Animation:cleanup(dummies)
    if persisted == 2 then return false end
    if not Functions:refundKey(player) then
      print('[Roulette] Falha ao devolver Golden Key para GUID '..player:getGuid())
      return reject('Falha ao devolver a chave. Contate a administracao.')
    end
    return reject('Nao foi possivel registrar o giro. Sua Golden Key foi devolvida.')
  end

  local guid, name = player:getGuid(), player:getName()
  slot:setRolling(true)
  self.activeSlot, self.activeGuid, self.activeUuid = slot, guid, id
  if not presentation then
    player:setMovementBlocked(true)
    player:setStorageValue(Constants.STORAGE_ROLLING, 1)
  end

  local function finish()
    if self.activeUuid ~= id then return end
    local recipient = Player(name)
    if recipient and recipient:getGuid() ~= guid then recipient = nil end
    local delivered = false
    if recipient then
      local ok, result = pcall(Functions.giveReward, Functions, recipient, {uuid=id, id=reward.id, count=reward.count})
      delivered = ok and result
      if not presentation then
        recipient:setMovementBlocked(false)
        recipient:setStorageValue(Constants.STORAGE_ROLLING, -1)
      end
      if not delivered then
        recipient:sendTextMessage(MESSAGE_STATUS_CONSOLE_RED, 'Premio pendente. Ele sera recuperado no proximo login.')
      end
    end
    if not delivered then pcall(Database.update, Database, id, Constants.PLAY_STATUS_PENDING) end
    slot:setRolling(false)
    self.activeSlot, self.activeGuid, self.activeUuid = nil, nil, nil
    if presentation then presentation.finish(recipient, delivered) end
  end

  -- Count one accepted spin even if the player logs out during the presentation.
  if BattlePassSystem and BattlePassSystem.addProgress then
    pcall(BattlePassSystem.addProgress, player, 'roulette', 1)
  end
  if presentation then
    local duration = 5000
    if addEvent(finish, duration) then
      presentation.accept(reward, id, duration)
    else
      presentation.accept(reward, id, 0)
      finish()
    end
  else
    local started = pcall(Animation.start, Animation, {slot=slot, reward=reward, pool=pool, dummies=dummies, onFinish=finish})
    if not started then Animation:cleanup(dummies); finish() end
  end
  return true
end
return Roulette
