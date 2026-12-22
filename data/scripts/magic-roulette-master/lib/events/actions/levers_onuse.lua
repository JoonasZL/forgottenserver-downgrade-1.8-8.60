local Roulette=require('data/scripts/magic-roulette-master/lib/roulette')
local Constants=require('data/scripts/magic-roulette-master/lib/core/constants')
local Wire=require('data/scripts/magic-roulette-master/lib/client_window')
local MODAL_ID=86732
local EVENT_NAME='Roulette Selection'
local pending={}
local options={
  {slot=17322,name='Outfits (com os dois addons)'},
  {slot=17323,name='Montarias'},
  {slot=17324,name='Itens e Surprise Bags'},
}
local modalEvent=CreatureEvent(EVENT_NAME)
function modalEvent.onModalWindow(player,modalId,buttonId,choiceId)
  if modalId~=MODAL_ID then return true end
  local request=pending[player:getId()]
  pending[player:getId()]=nil
  player:unregisterEvent(EVENT_NAME)
  if buttonId~=100 then return true end
  if not request or request.guid~=player:getGuid() or request.expires<os.time() then
    player:sendCancelMessage('Abra a seleção novamente pela alavanca.')
    return true
  end
  if not Wire.nearby(player,request.leverPosition) or not Wire.hasLever(request.leverPosition) then
    player:sendCancelMessage('Fique ao lado da alavanca para girar a roleta.')
    return true
  end
  local option=options[choiceId]
  local slot=option and Roulette:getSlot(option.slot)
  if not slot then return true end
  -- roll() rechecks the shared lock, arena and payment when confirming.
  Roulette:roll(player,slot)
  return true
end
modalEvent:register()
local logout=CreatureEvent('Roulette Selection Logout')
function logout.onLogout(player)
  Wire.forget(player)
  pending[player:getId()]=nil
  return true
end
logout:register()
local action=Action()
function action.onUse(player,item)
  if not Wire.isLever(item) then return false end
  local leverPosition=item:getPosition()
  if not Wire.nearby(player,leverPosition) then
    player:sendCancelMessage('Fique ao lado da alavanca para escolher a roleta.')
    return true
  end
  if Wire.open(player,leverPosition) then return true end
  if Roulette:isBusy() or player:getStorageValue(Constants.STORAGE_ROLLING)==1 then
    player:sendCancelMessage('Aguarde a roleta terminar.')
    return true
  end
  local window=ModalWindow(MODAL_ID,'Roletas','Escolha a roleta. Custo por giro: 1 Golden Key. A chave so sera consumida ao confirmar.')
  for choice,option in ipairs(options) do window:addChoice(choice,option.name) end
  window:addButton(100,'Girar')
  window:addButton(101,'Cancelar')
  window:setDefaultEnterButton(100)
  window:setDefaultEscapeButton(101)
  window:setPriority(false)
  pending[player:getId()]={guid=player:getGuid(),expires=os.time()+60,leverPosition=leverPosition}
  player:registerEvent(EVENT_NAME)
  player:registerEvent('Roulette Selection Logout')
  window:sendToPlayer(player)
  return true
end
action:aid(Constants.LEVER_ACTION_ID)
action:register()
