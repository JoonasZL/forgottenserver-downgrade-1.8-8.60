if not configManager.getBoolean(configKeys.SOULPIT_SYSTEM_ENABLED) then return end
if not SoulPit then dofile("data/lib/others/soulpit.lua") end
local action = Action()
function action.onUse(player, item, fromPosition, target, toPosition)
    if fromPosition == SoulPit.obeliskPos and item:getId() == SoulPit.obeliskActiveId then
        player:sendCancelMessage("The Soulpit is occupied.")
        return true
    end
    if item:getId() == SoulPit.obeliskInactiveId and fromPosition == SoulPit.obeliskPos then
        if target and target ~= item and target ~= player then return false end
        return TaskBoardSoulSealHandler and TaskBoardSoulSealHandler.sendSoulSealsData(player) or false
    end
    if not target or not target.isItem or not target:isItem() then return false end
    if target:getId() == SoulPit.obeliskActiveId and toPosition == SoulPit.obeliskPos then
        player:sendCancelMessage("The Soulpit is occupied.")
        return true
    end
    if target:getId() ~= SoulPit.obeliskInactiveId then
        if target:getId() == item:getId() and target ~= item then return SoulPit.onFuseSoulCores(player, item, target) end
        return false
    end
    if toPosition ~= SoulPit.obeliskPos then return false end
    if not SoulPit.ownsItem(player, item) then
        player:sendCancelMessage("Use a Soul Core from your inventory.")
        return true
    end
    local id = item:getId()
    local core = SoulPit.getCatalog().byId[id]
    if not core then player:sendCancelMessage("This Soul Core cannot open an encounter.") return true end
    local ok, message = Game.startSoulPitEncounter(player, core.name, false, id, 0)
    if not ok then player:sendCancelMessage(message) end
    return true
end
for id = SoulPit.soulCoreMinId, SoulPit.soulCoreMaxId do
    if id ~= SoulPit.itemIds.soulPrism and id ~= SoulPit.itemIds.exaltedCore then
        local it = ItemType(id)
        if it and it:getId() ~= 0 and it:getName():lower():find(" soul core", 1, true) then action:id(id) end
    end
end
action:id(SoulPit.obeliskActiveId, SoulPit.obeliskInactiveId)
action:register()
