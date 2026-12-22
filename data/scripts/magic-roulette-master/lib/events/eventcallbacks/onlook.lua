local ec=Event()
ec.onLook=function(self,thing,position,distance,description)
  if thing:getName()~='Roulette Dummy' then return description end
  local outfit=thing:getOutfit()
  if outfit.lookTypeEx and outfit.lookTypeEx>0 then
    local item=ItemType(outfit.lookTypeEx)
    return 'You see '..item:getName()..'.'
  end
  return 'You see a roulette prize.'
end
ec:register(1)
