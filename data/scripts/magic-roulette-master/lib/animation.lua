local Animation={}

-- Only manage creatures created by this particular spin; never remove other
-- players, monsters or unrelated creatures occupying the roulette tiles.
function Animation:cleanup(ids)
  for _,id in ipairs(ids or {}) do
    local dummy=Monster(id)
    if dummy then dummy:remove() end
  end
end
function Animation:prepare(slot)
  local ids={}
  for _,p in ipairs(slot:getPositions()) do
    local ok,dummy=pcall(Game.createMonster,'Roulette Dummy',p,false,true,CONST_ME_NONE)
    if not ok or not dummy then self:cleanup(ids); return nil end
    ids[#ids+1]=dummy:getId()
  end
  return ids
end
function Animation:start(args)
  local ids=args.dummies
  local reel={}
  for i=1,#ids do reel[i]=args.pool[math.random(#args.pool)] end
  local frame=0
  local advance
  local function protectedAdvance()
    local ok,err=pcall(advance)
    if not ok then
      print('[Roulette] Erro na animacao: '..tostring(err))
      pcall(self.cleanup,self,ids)
      args.onFinish()
    end
  end
  advance=function()
    frame=frame+1
    table.remove(reel,1)
    reel[#reel+1]=args.pool[math.random(#args.pool)]
    if frame==35 then reel[args.slot.rewardIndex]=args.reward end
    for i,id in ipairs(ids) do
      local dummy=id and Monster(id)
      if dummy then
        dummy:setOutfit(reel[i].appearance)
      end
    end
    if frame<35 then
      addEvent(protectedAdvance, frame<22 and 95 or (95+(frame-21)*35))
      return
    end
    args.slot.centerPosition:sendMagicEffect(7)
    addEvent(function()
      pcall(self.cleanup,self,ids)
      args.onFinish()
    end,700)
  end
  protectedAdvance()
end
return Animation
