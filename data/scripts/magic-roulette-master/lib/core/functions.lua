local Constants = require('data/scripts/magic-roulette-master/lib/core/constants')
local Catalog = require('data/scripts/magic-roulette-master/lib/catalog')
local Functions = {}

local function deliverItem(player, item)
  local flags = FLAG_IGNOREAUTOSTACK
  if player:addItemEx(item, false, INDEX_WHEREEVER, flags) == RETURNVALUE_NOERROR then return true end
  local inbox = player:getInbox()
  return inbox and inbox:addItemEx(item, INDEX_WHEREEVER, FLAG_NOLIMIT | flags) == RETURNVALUE_NOERROR
end

function Functions:refundKey(player)
  local key = Game.createItem(Constants.KEY_ID, 1)
  return key and deliverItem(player, key)
end

function Functions:giveReward(player, reward)
  if not player:canPersistRoulette() then return false end
  local id, name, undo, duplicate = reward.id
  if id >= Catalog.OUTFIT and id < Catalog.MOUNT then
    local look = id - Catalog.OUTFIT
    local outfit = Catalog.findOutfit(look, player:getSex())
    if not outfit then return false end
    name = outfit.name
    duplicate = player:hasOutfit(look, 3)
    if not duplicate then
      local hadOutfit = player:hasOutfit(look, 0)
      local missing = (player:hasOutfit(look, 1) and 0 or 1) | (player:hasOutfit(look, 2) and 0 or 2)
      if not player:addOutfitAddon(look, 3) or not player:hasOutfit(look, 3) then return false end
      undo = function()
        if hadOutfit then player:removeOutfitAddon(look, missing)
        else player:removeOutfit(look) end
      end
    end
  elseif id >= Catalog.MOUNT and id < Catalog.BOX then
    local mountId = id - Catalog.MOUNT
    local mount = Catalog.findMount(mountId)
    if not mount then return false end
    name = mount.name
    duplicate = player:hasMount(mountId)
    if not duplicate then
      if not player:addMount(mountId) then return false end
      undo = function() player:removeMount(mountId) end
    end
  else
    local box = id > Catalog.BOX and Catalog.boxes[id - Catalog.BOX] or nil
    local itemId = box and box.itemId or id
    local item = Game.createItem(itemId, reward.count)
    if not item then return false end
    if box then
      if not item:setActionId(box.actionId) or not item:setAttribute(ITEM_ATTRIBUTE_NAME, box.name)
          or not item:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, 'Use para receber um equipamento aleatorio desta colecao.') then
        return false
      end
      name = box.name
    else name = ItemType(itemId):getName() end
    if not deliverItem(player, item) then return false end
    undo = function() item:remove() end
  end
  if duplicate then
    local key = Game.createItem(Constants.KEY_ID, 1)
    if not key or not deliverItem(player, key) then return false end
    undo = function() key:remove() end
  end

  local persisted = player:persistRoulette(reward.uuid, id, reward.count, true, not duplicate)
  if persisted ~= 1 then
    -- Commit outcome 2 quarantines the player. Reversing RAM could overwrite a real commit.
    if persisted == 0 then undo() end
    return false
  end
  local message = duplicate and ('Voce ja possui '..name..'. Sua Golden Key foi devolvida.')
    or ('Parabens! Voce recebeu: '..name..'.')
  player:sendTextMessage(MESSAGE_INFO_DESCR, message)
  return true
end

return Functions
