GUILD_LVL_CACHE = GUILD_LVL_CACHE or { ttl = 300, byId = {} } -- 5 min

function getGuildLevelCached(guildId)
  if not guildId then return 0 end
  local now = os.time()
  local rec = GUILD_LVL_CACHE.byId[guildId]
  if rec and rec.expireAt > now then
    return rec.level
  end
  local q = db.storeQuery("SELECT `level` FROM `guilds` WHERE `id` = " .. guildId)
  local lvl = 0
  if q then
    lvl = result.getDataInt(q, "level")
    result.free(q)
  end
  GUILD_LVL_CACHE.byId[guildId] = { level = lvl, expireAt = now + GUILD_LVL_CACHE.ttl }
  return lvl
end
