local Catalog = require('data/scripts/magic-roulette-master/lib/catalog')
local Slot = {}
function Slot:generatePositions()
  self.positions = {}
  local first = self.startOffset or -math.floor(self.tilesPerSlot / 2)
  self.rewardIndex = nil
  for index=1,self.tilesPerSlot do
    local i = first + index - 1
    local p = self.orientation == 'vertical' and Position(self.centerPosition.x,self.centerPosition.y+i,self.centerPosition.z)
      or Position(self.centerPosition.x+i,self.centerPosition.y,self.centerPosition.z)
    self.positions[#self.positions+1] = p
    if p.x==self.centerPosition.x and p.y==self.centerPosition.y and p.z==self.centerPosition.z then
      self.rewardIndex = index
    end
  end
  self.startPosition, self.endPosition = self.positions[1], self.positions[#self.positions]
end
function Slot:positionsAvailable()
  for _, p in ipairs(self.positions) do if not Tile(p) then return false end end
  return #self.positions == self.tilesPerSlot and self.rewardIndex ~= nil
end
function Slot:loadChances() end
function Slot:getPositions() return self.positions end
function Slot:isRolling() return self.rolling end
function Slot:setRolling(value) self.rolling=value end
function Slot:getNeedItem() return self.needItem end
function Slot:generateReward(player)
  if self.kind == 'items' then return Catalog.drawItem() end

  local pool = Catalog.pool(self.kind,player)
  if #pool == 0 then return nil end
  return pool[math.random(#pool)],pool
end
return function(object) return setmetatable(object,{__index=Slot}) end
