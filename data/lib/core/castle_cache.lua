CASTLE_CACHE = CASTLE_CACHE or { byGuild = {}, ttl = 60 } -- 60s de cache

local function castleCheckRaw(guildId)
  -- sua lógica atual de CASTLE_BONUS.checkDominantGuild(guildId, "WOE")
  local ok, timeLeft = CASTLE_BONUS.checkDominantGuild(guildId, "WOE")
  return ok, timeLeft
end

function castleCheckCached(guildId)
  if not guildId then return false end
  local now = os.time()
  local rec = CASTLE_CACHE.byGuild[guildId]
  if rec and rec.expireAt > now then
    return table.unpack(rec.value)  -- (ok, timeLeft)
  end
  local ok, tl = castleCheckRaw(guildId)
  CASTLE_CACHE.byGuild[guildId] = { value = {ok, tl}, expireAt = now + CASTLE_CACHE.ttl }
  return ok, tl
end
