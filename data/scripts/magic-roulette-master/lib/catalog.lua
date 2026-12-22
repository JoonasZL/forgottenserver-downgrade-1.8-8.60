-- Reward identifiers above the item-ID range are stored in roulette_plays.
local equipmentIds = require('data/scripts/magic-roulette-master/lib/item_rewards')
local itemWeights = require('data/scripts/magic-roulette-master/lib/item_weights')
local Catalog = {}
Catalog.OUTFIT = 100000
Catalog.MOUNT = 200000
Catalog.BOX = 300000

-- Distinct existing sprites; the action ID identifies only our custom boxes.
Catalog.boxes = {
  {name='Surprise Bag Eldritch', itemId=34109, actionId=61421, items={36656,36657,36659,36661,36663,36664,36666,36667,36668,36670,36671,36672,36673,36674,50169,50266}},
  {name='Surprise Bag Falcon', itemId=39546, actionId=61422, items={28714,28715,28716,28717,28718,28719,28720,28721,28722,28723,28724,28725,50161}},
  {name='Surprise Bag Gnome', itemId=43895, actionId=61423, items={27647,27648,27649,27650,27651}},
  {name='Surprise Bag Lion', itemId=30316, actionId=61424, items={34080,34150,34151,34152,34153,34154,34155,34156,34157,34158,34253,34254,50162}},
  {name='Surprise Bag Cobra', itemId=23488, actionId=61425, items={30393,30394,30395,30396,30397,30398,30399,30400,31631,50167}},
}

local legacyItemIds = {34109, 39546, 43895, 22724, 22723, 8153, 32711}
local itemPool, itemWeightTotal
local function itemRewards()
  if itemPool then return itemPool end

  local rewards, included, skipped = {}, {}, {}
  local total = 0
  local function appendReward(reward, weight)
    assert(math.type(weight) == 'integer' and weight > 0, 'Invalid Roulette weight for reward ' .. reward.id)
    total = total + weight
    reward.cumulativeWeight = total
    rewards[#rewards + 1] = reward
  end

  local function appendItem(id)
    appendReward({id=id, kind='item', appearance={lookTypeEx=id}, count=1},
      itemWeights.byId[id] or itemWeights.common)
    included[id] = true
  end

  for _, id in ipairs(legacyItemIds) do appendItem(id) end
  for index, box in ipairs(Catalog.boxes) do
    appendReward({id=Catalog.BOX+index, kind='box', name=box.name,
      appearance={lookTypeEx=box.itemId}, count=1}, itemWeights.bag)
  end

  for _, id in ipairs(equipmentIds) do
    if not included[id] then
      local item = ItemType(id)
      if item and item:getId() == id and item:getClientId() > 0 and item:isPickupable() then
        appendItem(id)
      else
        skipped[#skipped + 1] = id
      end
    end
  end

  itemPool, itemWeightTotal = rewards, total
  print(('[Roulette] Items catalog ready: %d equipment, %d total, %d rejected.'):format(
    #rewards - #legacyItemIds - #Catalog.boxes, #rewards, #skipped))
  if #skipped > 0 then
    print('[Roulette] Invalid equipment IDs: ' .. table.concat(skipped, ', '))
  end
  return itemPool
end

function Catalog.drawItem()
  local pool = itemRewards()
  if itemWeightTotal == 0 then return nil end

  local roll = math.random(itemWeightTotal)
  local first, last = 1, #pool
  while first < last do
    local middle = (first + last) // 2
    if roll <= pool[middle].cumulativeWeight then
      last = middle
    else
      first = middle + 1
    end
  end
  return pool[first], pool
end

function Catalog.pool(kind, player)
  if kind == 'items' then return itemRewards() end
  local rewards = {}
  if kind == 'outfit' then
    for _, outfit in ipairs(Game.getOutfits(player:getSex()) or {}) do
      local name = outfit.name or ''
      local n = name:lower()
      local monkDisabled = n == 'monk' and not configManager.getBoolean(configKeys.MONK_VOCATION_ENABLED)
      if outfit.lookType and outfit.lookType > 0 and not monkDisabled and not n:find('gamemaster', 1, true)
          and not n:find('game master', 1, true) and not n:find('community manager', 1, true)
          and not n:find('tutor', 1, true) then
        rewards[#rewards+1] = {id=Catalog.OUTFIT + outfit.lookType, kind=kind, name=name,
          appearance={lookType=outfit.lookType, lookAddons=3}, count=1}
      end
    end
  elseif kind == 'mount' then
    for _, mount in ipairs(Game.getMounts() or {}) do
      if mount.id and mount.id > 0 and mount.clientId and mount.clientId > 0 then
        rewards[#rewards+1] = {id=Catalog.MOUNT + mount.id, kind=kind, name=mount.name,
          appearance={lookType=mount.clientId}, count=1}
      end
    end

  end
  return rewards
end

function Catalog.findMount(id)
  for _, mount in ipairs(Game.getMounts() or {}) do if mount.id == id then return mount end end
end

function Catalog.findOutfit(id, sex)
  for _, outfit in ipairs(Game.getOutfits(sex) or {}) do if outfit.lookType == id then return outfit end end
end

return Catalog
