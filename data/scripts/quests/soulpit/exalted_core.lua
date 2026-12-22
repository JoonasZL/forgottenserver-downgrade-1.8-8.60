if not configManager.getBoolean(configKeys.SOULPIT_SYSTEM_ENABLED) then return end
if not SoulPit then dofile("data/lib/others/soulpit.lua") end

local action = Action()
function action.onUse(player, item, fromPosition, target)
    return SoulPit.onTransformCore(player, item, target, -1)
end
action:id(SoulPit.itemIds.exaltedCore)
action:register()
