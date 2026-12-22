local Catalog = require('data/scripts/magic-roulette-master/lib/catalog')
local boxes={}
local action=Action()
for _,box in ipairs(Catalog.boxes) do boxes[box.actionId]=box; action:aid(box.actionId) end
function action.onUse(player,item)
  local box=boxes[item:getActionId()]
  if not box or item:getId()~=box.itemId then return false end
  if item:getTopParent()~=player then
    player:sendCancelMessage('Coloque a bag no seu inventario para abri-la.'); return true
  end
  local id=box.items[math.random(#box.items)]
  local prize=Game.createItem(id,1)
  if not prize then player:sendCancelMessage('Não foi possível criar o prêmio.'); return true end
  if player:addItemEx(prize,false)~=RETURNVALUE_NOERROR then
    player:sendCancelMessage('Sem espaço ou capacidade para receber o prêmio.'); return true
  end
  if not item:remove(1) then
    prize:remove(1)
    player:sendCancelMessage('Não foi possível consumir o saco.'); return true
  end
  player:sendTextMessage(MESSAGE_INFO_DESCR,'Você recebeu '..ItemType(id):getName()..' de '..box.name..'.')
  return true
end
action:register()
