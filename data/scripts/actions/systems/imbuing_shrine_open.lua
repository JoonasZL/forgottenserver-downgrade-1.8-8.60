local function hasImbuementSlots(item)
	if not item then
		return false
	end

	local ok, slots = pcall(function()
		return item:getImbuementSlots()
	end)
	return ok and slots and slots > 0
end

local function isItem(thing)
	if not thing then
		return false
	end

	local ok, isItem = pcall(function()
		return thing:isItem()
	end)
	return ok and isItem
end

local function containerHasItem(container, target)
	for _, item in ipairs(container:getItems()) do
		if item == target then
			return true
		end

		local childContainer = item:getContainer()
		if childContainer and containerHasItem(childContainer, target) then
			return true
		end
	end
	return false
end

local function isPlayerBackpackItem(player, thing)
	if not isItem(thing) or thing:getTopParent() ~= player then
		return false
	end

	local backpack = player:getSlotItem(CONST_SLOT_BACKPACK)
	local container = backpack and backpack:getContainer()
	return container and containerHasItem(container, thing)
end

local action = Action()

function action.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	if CipImbuingWindow and player:supportsDllImbuement() then
		CipImbuingWindow.open(player, item, target)
		return true
	end

	local selectedItem = nil

	if isItem(target) then
		if not isPlayerBackpackItem(player, target) then
		player:sendTextMessage(MESSAGE_STATUS_SMALL, "Use um item da sua mochila no altar de imbuement.")
			return true
		end

		if not hasImbuementSlots(target) then
		player:sendTextMessage(MESSAGE_STATUS_SMALL, "Use no altar um item da mochila que possua slots de imbuement.")
			return true
		end
		selectedItem = target
	end

	if player.isUsingOldDllClient and player:isUsingOldDllClient() then
		if not selectedItem then
			return ImbuingModal.openChoice(player, item:getPosition(), item)
		end

		return ImbuingModal.openItem(player, selectedItem, item:getPosition(), item)
	end

	if not selectedItem then
		ImbuingWindow.openChoice(player, nil, item:getPosition(), item)
		return true
	end

	ImbuingWindow.openItem(player, selectedItem, nil, item:getPosition(), item)
	return true
end

action:id(25060, 25061, 25101, 25102, 25103, 25104, 25174, 25175, 25182, 25183, 25201, 25202)
action:register()
