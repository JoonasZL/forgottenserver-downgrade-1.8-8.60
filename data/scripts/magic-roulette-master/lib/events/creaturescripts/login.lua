local Database=require('data/scripts/magic-roulette-master/lib/database/roulette_plays')
local Functions=require('data/scripts/magic-roulette-master/lib/core/functions')
local Constants=require('data/scripts/magic-roulette-master/lib/core/constants')
local Roulette=require('data/scripts/magic-roulette-master/lib/roulette')
local creatureevent=CreatureEvent('Roulette Login')
function creatureevent.onLogin(player)
  player:registerEvent('Roulette Logout')
  if player:getStorageValue(Constants.STORAGE_ROLLING)==1 then
    player:setStorageValue(Constants.STORAGE_ROLLING,-1)
    player:setMovementBlocked(false)
  end
  if not Roulette:isActive(player) then
    for _,reward in ipairs(Database:selectPendingPlayRewardsByPlayerGuid(player:getGuid())) do
      if not Functions:giveReward(player,reward) then break end
    end
  end
  return true
end
creatureevent:register()
