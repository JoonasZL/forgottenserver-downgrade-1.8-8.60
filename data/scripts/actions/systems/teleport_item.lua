-- Script for items that teleport when giving use
-- Add a new item in the action_unique table at the correct range

local teleportItem = Action()

function teleportItem.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	local setting = TeleportItemUnique[item.uid]
	if setting then
		player:teleportTo(setting.destination, false, CONST_ME_NONE)
		player:getPosition():sendMagicEffect(setting.effect)
	end
	return true
end

local hasTeleportItemUnique = false
for uniqueId, _ in pairs(TeleportItemUnique) do
	teleportItem:uid(uniqueId)
	hasTeleportItemUnique = true
end

if hasTeleportItemUnique then
	teleportItem:register()
end
