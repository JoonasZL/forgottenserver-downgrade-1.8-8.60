local Catalog = require('data/scripts/magic-roulette-master/lib/catalog')
local Constants = require('data/scripts/magic-roulette-master/lib/core/constants')

local History = { previewSize = 3, pageSize = 12, globalSize = 20 }
local columns = 'id, reward_id, reward_count, status, created_at, updated_at'

local function readRow(resultId)
  local time = result.getNumber(resultId, 'created_at')
  return {
    serial = result.getNumber(resultId, 'id'),
    id = result.getNumber(resultId, 'reward_id'),
    count = result.getNumber(resultId, 'reward_count'),
    status = result.getNumber(resultId, 'status'),
    timestamp = time > 0 and time or math.max(0, result.getNumber(resultId, 'updated_at')),
  }
end

-- Reads run on the database worker; `done` runs later on the dispatcher.
local function store(query, read, done)
  db.asyncStoreQuery(query, function(resultId)
    if not resultId then return done(nil) end
    local ok, a, b = pcall(read, resultId)
    result.free(resultId)
    if ok then done(a, b) else done(nil) end
  end)
end

local function categoryCondition(filter, field)
  if filter == 1 then
    return (' AND %s >= %d AND %s < %d'):format(field, Catalog.OUTFIT, field, Catalog.MOUNT)
  elseif filter == 2 then
    return (' AND %s >= %d AND %s < %d'):format(field, Catalog.MOUNT, field, Catalog.BOX)
  elseif filter == 3 then
    return (' AND (%s < %d OR %s >= %d)'):format(field, Catalog.OUTFIT, field, Catalog.BOX)
  end
  return ''
end

local function readPage(query, limit, read, done)
  store(query, function(resultId)
    local rows, nextCursor = {}, 0
    repeat
      if #rows == limit then
        nextCursor = rows[limit].serial
        break
      end
      rows[#rows + 1] = read(resultId)
    until not result.next(resultId)
    return rows, nextCursor
  end, function(rows, nextCursor)
    done(rows or {}, nextCursor or 0)
  end)
end

function History.page(guid, preview, filter, cursor, done)
  local condition = ('player_id = %d AND status BETWEEN 0 AND 2 AND reward_id BETWEEN 1 AND 399999 AND reward_count BETWEEN 1 AND 65535'):format(guid)
  if preview then
    condition = condition .. (' AND status = %d'):format(Constants.PLAY_STATUS_DELIVERED)
  end
  condition = condition .. categoryCondition(filter, 'reward_id')
  if cursor ~= 0 then
    condition = condition .. (' AND id < %d'):format(cursor)
  end
  local limit = preview and History.previewSize or History.pageSize
  local query = ('SELECT %s FROM roulette_plays WHERE %s ORDER BY id DESC LIMIT %d'):format(
    columns, condition, preview and limit or limit + 1)
  readPage(query, limit, readRow, done)
end

function History.globalPage(filter, cursor, done)
  -- Legacy items had no refund path. Legacy cosmetic rows are ambiguous and remain personal.
  -- Group IDs 1 to 3 are the public player and tutor groups in the Baiak groups.xml.
  local publicPlayer = ' STRAIGHT_JOIN players p ON p.id = r.player_id AND p.deletion = 0 AND p.group_id BETWEEN 1 AND 3'
  local eligible = ([[
r.status = %d AND r.updated_at BETWEEN 1 AND 4294967295
  AND r.reward_id BETWEEN 1 AND 399999 AND r.reward_count BETWEEN 1 AND 65535
  AND (r.award_received = 1 OR (r.award_received IS NULL AND (r.reward_id < %d OR r.reward_id >= %d)))
]]):format(Constants.PLAY_STATUS_DELIVERED, Catalog.OUTFIT, Catalog.BOX)
    .. categoryCondition(filter, 'r.reward_id')
  local query = [[
SELECT r.id, r.reward_id, r.reward_count, r.status, r.updated_at AS created_at,
       r.updated_at, p.name AS character_name, p.sex AS character_sex
FROM roulette_plays r FORCE INDEX (roulette_global_delivery)
]] .. publicPlayer .. ' WHERE ' .. eligible
  if cursor ~= 0 then
    local stamp = ('(SELECT r.updated_at FROM roulette_plays r%s WHERE r.id = %d AND %s)'):format(
      publicPlayer, cursor, eligible)
    query = query .. (' AND (r.updated_at < %s OR (r.updated_at = %s AND r.id < %d))'):format(stamp, stamp, cursor)
  end
  query = query .. (' ORDER BY r.updated_at DESC, r.id DESC LIMIT %d'):format(History.globalSize + 1)
  readPage(query, History.globalSize, function(resultId)
    local row = readRow(resultId)
    row.character = result.getString(resultId, 'character_name'):sub(1, 64)
    row.sex = result.getNumber(resultId, 'character_sex')
    return row
  end, done)
end

function History.forSpin(guid, uuid, done)
  store(('SELECT %s FROM roulette_plays WHERE player_id = %d AND uuid = %s ORDER BY id DESC LIMIT 1'):format(
    columns, guid, db.escapeString(uuid)), readRow, done)
end

return History
