if not configManager.getBoolean(configKeys.SOULPIT_SYSTEM_ENABLED) then return end
if not SoulPit then dofile("data/lib/others/soulpit.lua") end

local callback = Event()
function callback.onDropLoot(monster, corpse)
    if not monster:isFiendish() or SoulPit.getMonsterStack(monster) > 0 then return end
    local kind = monster:getType()
    local entry = CustomBestiary and CustomBestiary.getMonster(kind:raceId())
    local candidates = entry and SoulPit.getCatalog().byClass[entry.class]
    local drops = SoulPit.config.drops
    Game.dropSoulPitLoot(monster, corpse, SoulPit.findSoulCoreId(kind:getName()) or 0, SoulPit.getCoreIds(candidates),
        drops.soulCore, drops.sameMonster, SoulPit.itemIds.soulPrism, drops.soulPrism)
end
callback:register()
