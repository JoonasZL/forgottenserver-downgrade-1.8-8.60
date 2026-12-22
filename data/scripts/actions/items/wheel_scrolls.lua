local wheelSystemConfigKey = configKeys and configKeys.WHEEL_SYSTEM_ENABLED or WHEEL_SYSTEM_ENABLED
if wheelSystemConfigKey and not configManager.getBoolean(wheelSystemConfigKey) then
	return
end

local promotionScrolls = {
	[43946] = { name = "abridged", points = 3, itemName = "abridged promotion scroll" },
	[43947] = { name = "basic", points = 5, itemName = "basic promotion scroll" },
	[43948] = { name = "revised", points = 9, itemName = "revised promotion scroll" },
	[43949] = { name = "extended", points = 13, itemName = "extended promotion scroll" },
	[43950] = { name = "advanced", points = 20, itemName = "advanced promotion scroll" },
}

local function redeemPromotionScroll(player, item, scrollData)
	if player.wheelUnlockScroll then
		return player:wheelUnlockScroll(scrollData.name, item)
	end

	local scrolls = player:kv():scoped("wheel"):scoped("scrolls")
	if scrolls:get(scrollData.name) == true then
		return false
	end

	if not item:remove(1) then
		return false, "The scroll could not be consumed."
	end
	scrolls:set(scrollData.name, true)
	return true
end

local scroll = Action()

function scroll.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	if player:getLevel() < 51 then
		player:sendCancelMessage("Only a hero of level 51 or above can decipher this scroll.")
		return true
	end

	local scrollData = promotionScrolls[item:getId()]
	if not scrollData then
		return true
	end

	local redeemed, failure = redeemPromotionScroll(player, item, scrollData)
	if not redeemed then
		player:sendCancelMessage(failure or "You have already deciphered this scroll.")
		return true
	end

	player:sendTextMessage(MESSAGE_INFO_DESCR, "You have gained " .. scrollData.points .. " promotion points for the Wheel of Destiny by deciphering the " .. scrollData.itemName .. ".")
	return true
end

for id in pairs(promotionScrolls) do
	scroll:id(id)
end

scroll:register()
