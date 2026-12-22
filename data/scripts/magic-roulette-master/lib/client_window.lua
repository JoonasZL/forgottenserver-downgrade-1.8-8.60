local Constants = require('data/scripts/magic-roulette-master/lib/core/constants')
local Catalog = require('data/scripts/magic-roulette-master/lib/catalog')
local History = require('data/scripts/magic-roulette-master/lib/database/history')

local Wire = {}
local OPCODE, VERSION, CAPABILITY = 0x56, 3, 0x314C524D -- MRL1
Wire.version = VERSION
local OPEN, CATALOG, ACCEPTED, SETTLED, ERROR = 1, 2, 3, 4, 5
local HELLO, PAGE, SPIN, STATUS = 1, 2, 3, 4
local HISTORY_REQUEST, HISTORY_PAGE, HISTORY_UPDATE = 5, 6, 7
local RELEASED = 8 -- older DLLs reject unknown kinds without side effects
local HISTORY_CAPABILITY = 0x324C524D -- MRL2
local PAGE_SIZE = 24
-- Even the narrow commercial window can show five rewards at rest.
local ITEMS_PER_PAGE = 5
-- Movement stays locked for the reel plus the reveal card. The server alone sets the deadline.
local REVEAL_LOCK = 3000
Wire.revealLock = REVEAL_LOCK
local options = { 17322, 17323, 17324 }
local sessions, clients, locks = {}, {}, {}
local nextSession = 0

local function roulette()
  return require('data/scripts/magic-roulette-master/lib/roulette')
end

function Wire.nearby(player, lever)
  local p = player:getPosition()
  return p.z == lever.z and math.abs(p.x - lever.x) <= 1 and
    math.abs(p.y - lever.y) <= 1 and player:getInstanceId() == 0
end

local leverTypes = { [8911] = true, [8912] = true, [9110] = true, [9111] = true }

function Wire.isLever(item)
  return leverTypes[item:getId()] == true and item:getActionId() == Constants.LEVER_ACTION_ID
end

function Wire.hasLever(position)
  local tile = Tile(position)
  if not tile then return false end
  for _, item in ipairs(tile:getItems() or {}) do
    if Wire.isLever(item) then return true end
  end
  return false
end

local function visual(player, reward)
  local kind, sprite, addons, name
  if reward.kind == 'outfit' then
    kind, sprite, addons = 1, reward.appearance.lookType, 3
  elseif reward.kind == 'mount' then
    kind, sprite, addons = 2, reward.appearance.lookType, 0
  else
    local item = ItemType(reward.appearance.lookTypeEx)
    kind, sprite, addons = 3, item:getClientId(), 0
    name = item:getName()
  end
  return { kind = kind, id = reward.id, sprite = sprite, count = reward.count, addons = addons,
    name = (reward.name or name or ''):sub(1, 80), colors = kind == 1 and player and player:getOutfit() or {} }
end

local function encodeVisual(item)
  local colors = {}
  for _, channel in ipairs({'lookHead', 'lookBody', 'lookLegs', 'lookFeet'}) do
    colors[#colors + 1] = math.max(0, math.min(132, item.colors[channel] or 0))
  end
  return string.pack('<BI4I2I2BBBBBs2', item.kind, item.id, item.sprite, item.count, item.addons,
    colors[1], colors[2], colors[3], colors[4], item.name)
end

local function send(player, session, request, kind, category, payload)
  local header = string.pack('<BBI4I4I4B', VERSION, kind, session.id, request, player:getItemCount(Constants.KEY_ID), category)
  local packet = NetworkMessage()
  packet:addBytes(string.pack('<BI2', OPCODE, #header + #payload) .. header .. payload)
  packet:sendToPlayer(player)
end

-- The roulette owns its lock only when it set the native flag itself. A flag that another
-- system had already set (account manager, persistence quarantine, scripts) is left alone.
local function releaseLock(playerId, uuid)
  local lock = locks[playerId]
  if not lock or (uuid and lock.uuid ~= uuid) then return end
  locks[playerId] = nil
  if lock.event then stopEvent(lock.event) end
  local player = Player(playerId)
  if not player or player:getGuid() ~= lock.guid then return end
  if lock.owned and player:isMovementBlocked() then player:setMovementBlocked(false) end
  local session = sessions[playerId]
  if session and session.id == lock.session then
    send(player, session, 0, RELEASED, lock.category, string.pack('<s2', lock.uuid))
  end
end

local function acquireLock(player, session, uuid, category, milliseconds)
  local id = player:getId()
  releaseLock(id)
  local owned = not player:isMovementBlocked()
  -- setMovementBlocked also cancels the queued auto-walk path.
  if owned then player:setMovementBlocked(true) end
  local lock = { guid = player:getGuid(), uuid = uuid, owned = owned, session = session.id, category = category }
  locks[id] = lock
  -- The timeout releases the player even if the presentation, Lua or the client fails.
  lock.event = addEvent(function() lock.event = nil; releaseLock(id, uuid) end, milliseconds)
  if not lock.event then releaseLock(id, uuid) end
end

function Wire.isLocked(player)
  return locks[player:getId()] ~= nil
end

local function historyReward(sex, row)
  local id = row.id
  if id >= Catalog.OUTFIT and id < Catalog.MOUNT then
    local look = id - Catalog.OUTFIT
    local outfit = Catalog.findOutfit(look, sex) or Catalog.findOutfit(look, sex == 0 and 1 or 0)
    return { id = id, count = row.count, kind = 'outfit', name = outfit and outfit.name or ('Outfit #' .. look),
      appearance = { lookType = outfit and outfit.lookType or 0 } }
  end
  if id >= Catalog.MOUNT and id < Catalog.BOX then
    local mountId = id - Catalog.MOUNT
    local mount = Catalog.findMount(mountId)
    return { id = id, count = row.count, kind = 'mount', name = mount and mount.name or ('Mount #' .. mountId),
      appearance = { lookType = mount and mount.clientId or 0 } }
  end
  local box = Catalog.boxes[id - Catalog.BOX]
  if id >= Catalog.BOX and not box then
    return { id = id, count = row.count, kind = 'unknown', name = 'Surprise Bag #' .. (id - Catalog.BOX) }
  end
  if not box and id > 65535 then
    return { id = id, count = row.count, kind = 'unknown', name = 'Item #' .. id }
  end
  return { id = id, count = row.count, kind = 'item', name = box and box.name,
    appearance = { lookTypeEx = box and box.itemId or id } }
end

local function encodeHistory(player, row)
  local reward = historyReward(player and player:getSex() or row.sex, row)
  local art = reward.kind == 'unknown' and { kind = 3, id = reward.id, sprite = 0, count = reward.count,
    addons = 0, name = reward.name, colors = {} } or visual(player, reward)
  if art.name == '' then art.name = 'Item #' .. reward.id end
  return string.pack('<I4I4B', row.serial, row.timestamp, row.status) .. encodeVisual(art)
end

local function receiveHistory(player, msg)
  local action, token, request = msg:getByte(), msg:getU32(), msg:getU32()
  local mode, filter, cursor, tag = msg:getByte(), msg:getByte(), msg:getU32(), msg:getU32()
  if action ~= HISTORY_REQUEST or tag ~= HISTORY_CAPABILITY or mode > 2 or filter > 3 or
      (mode == 0 and (filter ~= 0 or cursor ~= 0)) then return end
  local id, guid = player:getId(), player:getGuid()
  local session = sessions[id]
  if clients[id] ~= guid or not session or session.id ~= token or request <= (session.historyRequest or 0) then return end
  local now = os.mtime()
  if mode == 2 then
    if now - (session.globalHistoryRead or -1000) < 500 then return end
    session.globalHistoryRead = now
  else
    if now - (session.historyRead or -1000) < 180 then return end
    session.historyRead = now
  end
  session.historyRequest = request
  local function reply(rows, nextCursor)
    -- The reply may arrive after logout, a new session or a newer request.
    local current = Player(id)
    local active = sessions[id]
    if not current or current:getGuid() ~= guid or not active or active.id ~= token or
        active.historyRequest ~= request then return end
    local parts = {string.pack('<BBI4I4I2B', mode, filter, cursor, nextCursor,
      ItemType(Constants.KEY_ID):getClientId(), #rows)}
    for _, row in ipairs(rows) do
      if mode == 2 then
        parts[#parts + 1] = encodeHistory(nil, row) .. string.pack('<s2', row.character)
      else
        parts[#parts + 1] = encodeHistory(current, row)
      end
    end
    send(current, active, request, HISTORY_PAGE, math.max(1, filter), table.concat(parts))
  end
  if mode == 2 then History.globalPage(filter, cursor, reply)
  else History.page(guid, mode == 0, filter, cursor, reply) end
end

local function catalog(player, session, request, kind, category, page)
  local list, pageSize
  if category == 3 then
    -- The item pool is shared. Only resolve the sprites for this page.
    local slot = roulette():getSlot(options[category])
    list, pageSize = slot and Catalog.pool(slot.kind, player) or {}, ITEMS_PER_PAGE
  else
    if not session.catalog[category] then
      local slot = roulette():getSlot(options[category])
      local visuals = {}
      if slot then
        for _, reward in ipairs(Catalog.pool(slot.kind, player)) do
          visuals[#visuals + 1] = visual(player, reward)
        end
      end
      session.catalog[category] = visuals
    end
    list, pageSize = session.catalog[category], PAGE_SIZE
  end
  local pages = math.max(1, math.ceil(#list / pageSize))
  page = math.min(page, pages - 1)
  local first = page * pageSize + 1
  local count = math.min(pageSize, #list - first + 1)
  local parts = {string.pack('<I2I2B', page, pages, count)}
  for i = first, first + count - 1 do
    local reward = category == 3 and visual(player, list[i]) or list[i]
    parts[#parts + 1] = encodeVisual(reward)
  end
  send(player, session, request, kind, category, table.concat(parts))
end

local function report(player, session, request, kind, spin, milliseconds, outcome)
  send(player, session, request, kind, spin.category,
    string.pack('<I4s2B', milliseconds, spin.uuid, outcome) .. encodeVisual(spin.visual))
end

local function reject(player, session, request, category, message)
  send(player, session, request, ERROR, category, string.pack('<s2', message:sub(1, 160)))
end

function Wire.forget(player)
  local id = player:getId()
  clients[id], sessions[id] = nil, nil
  releaseLock(id)
end

function Wire.open(player, leverPosition)
  if clients[player:getId()] ~= player:getGuid() then return false end
  local id = player:getId()
  local session = sessions[id]
  if not session or session.expires < os.time() then
    nextSession = nextSession % 4294967295 + 1
    session = { id = nextSession, expires = 0, lastRequest = 0, lastRead = 0, catalog = {} }
    sessions[id] = session
  end
  session.leverPosition = leverPosition
  session.expires = os.time() + 60
  local spin = roulette().visualSpin
  if spin and spin.guid == player:getGuid() then
    catalog(player, session, 0, OPEN, spin.category, 0)
    report(player, session, 0, ACCEPTED, spin, math.max(0, spin.ends - os.mtime()), 0)
  else
    catalog(player, session, 0, OPEN, session.settled and session.settled.category or 1, 0)
    if session.settled then report(player, session, 0, SETTLED, session.settled, 0, session.settled.outcome) end
  end
  return true
end

function Wire.receive(player, msg, remaining)
  if remaining == 19 then return receiveHistory(player, msg) end
  if remaining ~= 16 then return end
  local action, token, request = msg:getByte(), msg:getU32(), msg:getU32()
  local category, page, tag = msg:getByte(), msg:getU16(), msg:getU32()
  if tag ~= CAPABILITY then return end
  local id, guid = player:getId(), player:getGuid()
  if action == HELLO and token == 0 and request == 0 and category == 1 and page == 0 then
    if clients[id] ~= guid then
      clients[id], sessions[id] = guid, nil
      player:registerEvent('Roulette Selection Logout')
    end
    return
  end
  local session = sessions[id]
  if clients[id] ~= guid or not session or token ~= session.id or request <= session.lastRequest or not options[category] then
    return
  end
  if action ~= PAGE and action ~= SPIN and action ~= STATUS then return end
  session.lastRequest = request
  local now = os.mtime()
  if now - session.lastRead < 125 then
    reject(player, session, request, category, 'Aguarde um instante.')
    return
  end
  session.lastRead = now
  if action == STATUS then
    local spin = roulette().visualSpin
    if spin and spin.guid == guid then
      report(player, session, request, ACCEPTED, spin, math.max(0, spin.ends - now), 0)
    elseif session.settled then
      report(player, session, request, SETTLED, session.settled, 0, session.settled.outcome)
    else
      reject(player, session, request, category, 'Nenhum giro aceito. Use a alavanca novamente.')
    end
    return
  end
  if session.expires < os.time() or not Wire.nearby(player, session.leverPosition) then
    reject(player, session, request, category, 'Use a alavanca de perto para abrir a roleta novamente.')
    return
  end
  if action == PAGE then
    if category == 3 then session.expires = os.time() + 60 end
    catalog(player, session, request, CATALOG, category, page)
    return
  end
  if not Wire.hasLever(session.leverPosition) then
    reject(player, session, request, category, 'A alavanca da roleta esta indisponivel.')
    return
  end
  local controller = roulette()
  local slot = controller:getSlot(options[category])
  if not slot then
    reject(player, session, request, category, 'Categoria indisponivel.')
    return
  end
  controller:roll(player, slot, {
    accept = function(reward, uuid, duration)
      local spin = { guid = guid, category = category, uuid = uuid, ends = os.mtime() + duration,
        visual = visual(player, reward) }
      session.settled = nil
      controller.visualSpin = spin
      acquireLock(player, session, uuid, category, duration + REVEAL_LOCK)
      report(player, session, request, ACCEPTED, spin, duration, 0)
    end,
    finish = function(recipient, delivered)
      local spin = controller.visualSpin
      controller.visualSpin = nil
      if not recipient or not spin then return end
      local recipientId = recipient:getId()
      -- A pending reward has no reveal card, so the lock ends with the settlement.
      if not delivered then releaseLock(recipientId, spin.uuid) end
      local current = sessions[recipientId]
      if not current then return end
      spin.outcome = delivered and 1 or 2
      current.settled = spin
      report(recipient, current, 0, SETTLED, spin, 0, spin.outcome)
      if current.historyRead then
        local guid, token = recipient:getGuid(), current.id
        History.forSpin(guid, spin.uuid, function(row)
          local target = Player(recipientId)
          local active = sessions[recipientId]
          if row and target and target:getGuid() == guid and active and active.id == token then
            send(target, active, 0, HISTORY_UPDATE, spin.category, encodeHistory(target, row))
          end
        end)
      end
    end,
    reject = function(message)
      reject(player, session, request, category, message)
    end,
  })
end

return Wire
