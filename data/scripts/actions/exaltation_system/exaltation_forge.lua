local MODAL_MAIN = 86010
local MODAL_FUSION = 86011
local MODAL_TRANSFER = 86012
local MODAL_CONVERSION = 86013
local MODAL_HISTORY = 86014
local MODAL_HISTORY_DETAILS = 86015
local MODAL_FUSION_HELP = 86016
local MODAL_IMBUING_PICK_ITEM = 47104

local FORGE_MODAL_DEBUG = true

local FORGE_MODAL_EVENTS = {
	"showForgeOptions",
	"showFusionForge",
	"showTransferForge",
	"showConversionForge",
	"showHistoryOptions",
	"showHistoryDetails",
}

local function posText(pos)
	if not pos then
		return "nil"
	end
	return string.format("%d,%d,%d", pos.x or 0, pos.y or 0, pos.z or 0)
end

local function debugForge(message, ...)
	if not FORGE_MODAL_DEBUG then
		return
	end

	local ok, text = pcall(string.format, "[ForgeModal:debug] " .. tostring(message), ...)
	if ok then
		--print(text)
	else
		--print("[ForgeModal:debug] " .. tostring(message))
	end
end

local ACTION_FUSION_CHOICES = {
	[1] = { convergence = false, boost = false, protect = false, label = "Regular" },
	[2] = { convergence = false, boost = true, protect = false, label = "Regular + Success" },
	[3] = { convergence = false, boost = false, protect = true, label = "Regular + Protect" },
	[4] = { convergence = false, boost = true, protect = true, label = "Regular + Both" },
	[5] = { convergence = true, boost = false, protect = false, label = "Convergence" },
	[6] = { convergence = true, boost = true, protect = false, label = "Convergence + Success" },
	[7] = { convergence = true, boost = false, protect = true, label = "Convergence + Protect" },
	[8] = { convergence = true, boost = true, protect = true, label = "Convergence + Both" },
}

local TRANSFER_CHOICES = {
	[1] = { convergence = false, label = "Regular Transfer" },
	[2] = { convergence = true, label = "Convergence Transfer" },
}

local MAIN_CHOICES = {
	[1] = "Forge",
	[2] = "Transfer",
	[3] = "Conversion",
	[4] = "History",
}

ModalForge = ModalForge or {
	sessions = {},
	locks = {},
}

local function sessionKey(player)
	return player:getGuid()
end

local function storeSession(player, item)
	local pos = item:getPosition()
	debugForge("storeSession player=%s guid=%d itemId=%d itemUid=%s itemPos=%s",
		player:getName(), player:getGuid(), item:getId(), tostring(item.uid), posText(pos))
	pos.y = pos.y - 3
	_G.currentExaltationItem = item
	ModalForge.sessions[sessionKey(player)] = {
		chestPosition = { x = pos.x, y = pos.y, z = pos.z },
		updated = os.time(),
	}
	debugForge("storeSession saved chestPos=%s", posText(pos))
end

local function clearSession(player)
	debugForge("clearSession player=%s guid=%d", player:getName(), player:getGuid())
	ModalForge.sessions[sessionKey(player)] = nil
	ModalForge.locks[sessionKey(player)] = nil
end

local function unregisterForgeModalEvents(player)
	for _, eventName in ipairs(FORGE_MODAL_EVENTS) do
		player:unregisterEvent(eventName)
	end
end

local function prepareForgeModal(player, eventName)
	unregisterForgeModalEvents(player)
	player:unregisterEvent("ImbuingModalWindow")
	player:registerEvent(eventName)
end

local function getSession(player)
	local session = ModalForge.sessions[sessionKey(player)]
	if not session then
		debugForge("getSession MISS player=%s guid=%d", player:getName(), player:getGuid())
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Forge session expired. Use the Astral Glyph again.")
		return nil
	end
	if os.time() - session.updated > 600 then
		debugForge("getSession EXPIRED player=%s guid=%d age=%d", player:getName(), player:getGuid(), os.time() - session.updated)
		clearSession(player)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Forge session expired. Use the Astral Glyph again.")
		return nil
	end
	session.updated = os.time()
	debugForge("getSession OK player=%s guid=%d chestPos=%d,%d,%d",
		player:getName(), player:getGuid(), session.chestPosition.x, session.chestPosition.y, session.chestPosition.z)
	return session
end

local function getForgeChest(player)
	local session = getSession(player)
	if not session then
		return nil
	end

	local pos = Position(session.chestPosition.x, session.chestPosition.y, session.chestPosition.z)
	local tile = Tile(pos)
	local chest = tile and tile:getItemById(ForgeRules.itemId.exaltationChestID)
	debugForge("getForgeChest player=%s chestPos=%s tile=%s chest=%s isContainer=%s",
		player:getName(), posText(pos), tostring(tile ~= nil), chest and tostring(chest:getId()) or "nil",
		chest and tostring(chest:isContainer()) or "nil")
	if not chest or not chest:isContainer() then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "The Exaltation Chest is not present.")
		player:getPosition():sendMagicEffect(CONST_ME_POFF)
		return nil
	end
	return chest
end

local function withForgeLock(player, callback)
	local key = sessionKey(player)
	if ModalForge.locks[key] then
		debugForge("withForgeLock BUSY player=%s guid=%d", player:getName(), player:getGuid())
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Forge action already in progress.")
		return false
	end

	ModalForge.locks[key] = true
	debugForge("withForgeLock START player=%s guid=%d", player:getName(), player:getGuid())
	local ok, result = pcall(callback)
	ModalForge.locks[key] = nil
	if not ok then
		--print("[ModalForge] " .. tostring(result))
		debugForge("withForgeLock ERROR player=%s error=%s", player:getName(), tostring(result))
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Forge action failed.")
		player:getPosition():sendMagicEffect(CONST_ME_POFF)
		return false
	end
	debugForge("withForgeLock OK player=%s result=%s", player:getName(), tostring(result))
	return result
end

local function balancesText(player)
	return string.format(
		"Balances: %s gold, %d/%d Dust, %d Slivers, %d Exalted Core(s).\n",
		ForgeRules.formatMoney(ForgeRules.getPlayerTotalMoney(player)),
		ForgeRules.getForgeDust(player),
		ForgeRules.getForgeDustLimit(player),
		player:getItemCount(ForgeRules.itemId.sliver),
		player:getItemCount(ForgeRules.itemId.exaltedCore)
	)
end

local function addModalButton(window, id, text)
	window:addButton(id, "  " .. text .. "  ")
end

local function addFusionChoice(window, id, choice)
	local success = ForgeRules.fusionSuccessChance + (choice.boost and ForgeRules.improveSuccessChance or 0)
	local tierLoss = choice.protect and ForgeRules.tierLossReduction or ForgeRules.tierLossChance
	local coreCost = (choice.boost and 1 or 0) + (choice.protect and 1 or 0)
	window:addChoice(id, string.format("%s | S%d L%d C%d", choice.label, success, tierLoss, coreCost))
end

function showForgeOptions(playerId)
	debugForge("showForgeOptions START playerId=%s", tostring(playerId))
	local player = Player(playerId)
	if not player then
		debugForge("showForgeOptions ABORT player not found")
		return false
	end

	prepareForgeModal(player, "showForgeOptions")
	debugForge("showForgeOptions registerEvent done player=%s", player:getName())

	local windowTitle = "Upgrade the tier level of your equipment.\n\n"
	windowTitle = windowTitle .. "Forge details:\n"
	windowTitle = windowTitle .. "- Success: 50% / 65% with Core.\n"
	windowTitle = windowTitle .. "- Tier loss: 100% / 50% with Core.\n\n"
	windowTitle = windowTitle .. balancesText(player) .. "\n"
	windowTitle = windowTitle .. "Select an option:"

	local window = ModalWindow(MODAL_MAIN, "Exaltation Forge", windowTitle .. "\n")
	for id, label in ipairs(MAIN_CHOICES) do
		window:addChoice(id, label)
	end
	addModalButton(window, 1, "Select")
	addModalButton(window, 2, "Cancel")
	window:setDefaultEnterButton(1)
	window:setDefaultEscapeButton(2)
	debugForge("showForgeOptions sending modal player=%s modal=%d messageLen=%d buttons=2 choices=%d",
		player:getName(), MODAL_MAIN, #windowTitle, #MAIN_CHOICES)
	if not window:sendToPlayer(player) then
		debugForge("showForgeOptions sendToPlayer returned false player=%s", player:getName())
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Could not open the forge window for this client.")
		return false
	end
	debugForge("showForgeOptions sendToPlayer OK player=%s", player:getName())
	return true
end

function showFusionForge(playerId)
	local player = Player(playerId)
	if not player then
		return false
	end

	local chest = getForgeChest(player)
	if not chest then
		return false
	end

	prepareForgeModal(player, "showFusionForge")

	local itemsText = ForgeRules.describeChest(chest)
	local regularInfo = ForgeRules.getFusionInfo(chest, false, false, false)
	local convergenceInfo = ForgeRules.getFusionInfo(chest, true, false, false)

	local windowTitle = "Fusion Details:\n\n"
	windowTitle = windowTitle .. "Items included in the exaltation chest:\n"
	windowTitle = windowTitle .. itemsText .. "\n\n"
	windowTitle = windowTitle .. balancesText(player) .. "\n"
	if regularInfo then
		windowTitle = windowTitle .. string.format("Regular Cost: %s gold, %d Dust.\n",
			ForgeRules.formatMoney(regularInfo.goldCost), regularInfo.dustCost)
	end
	if convergenceInfo then
		windowTitle = windowTitle .. string.format("Convergence Cost: %s gold, %d Dust.\n",
			ForgeRules.formatMoney(convergenceInfo.goldCost), convergenceInfo.dustCost)
	end
	windowTitle = windowTitle .. "\nSelect a fusion option.\n"
	windowTitle = windowTitle .. "S = success %, L = tier loss %, C = Exalted Core cost.\n"
	windowTitle = windowTitle .. "Both = Success + Protect."

	local window = ModalWindow(MODAL_FUSION, "Forge Confirmation", windowTitle .. "\n")
	for id, choice in ipairs(ACTION_FUSION_CHOICES) do
		addFusionChoice(window, id, choice)
	end
	addModalButton(window, 1, "Start")
	addModalButton(window, 2, "Help")
	addModalButton(window, 3, "Back")
	window:setDefaultEnterButton(1)
	window:setDefaultEscapeButton(3)
	window:sendToPlayer(player)
	return true
end

function showFusionHelp(playerId)
	local player = Player(playerId)
	if not player then
		return false
	end

	prepareForgeModal(player, "showFusionForge")

	local window = ModalWindow(MODAL_FUSION_HELP, "Forge Help", "Fusion option help:")
	window:addChoice(1, "S = Success chance to upgrade tier")
	window:addChoice(2, "L = Tier loss chance on failure")
	window:addChoice(3, "C = Exalted Core cost")
	window:addChoice(4, "Success = adds +15% success")
	window:addChoice(5, "Protect = reduces tier loss to 50%")
	window:addChoice(6, "Both = Success + Protect")
	addModalButton(window, 1, "Back")
	addModalButton(window, 2, "Close")
	window:setDefaultEnterButton(1)
	window:setDefaultEscapeButton(2)
	window:sendToPlayer(player)
	return true
end

function showTransferForge(playerId)
	local player = Player(playerId)
	if not player then
		return false
	end

	local chest = getForgeChest(player)
	if not chest then
		return false
	end

	prepareForgeModal(player, "showTransferForge")

	local regularInfo = ForgeRules.getTransferInfo(chest, false)
	local convergenceInfo = ForgeRules.getTransferInfo(chest, true)
	local windowTitle = "Transfer Details:\n\n"
	windowTitle = windowTitle .. "Items included in the exaltation chest:\n"
	windowTitle = windowTitle .. ForgeRules.describeChest(chest) .. "\n\n"
	windowTitle = windowTitle .. balancesText(player) .. "\n"
	if regularInfo then
		windowTitle = windowTitle .. string.format("Regular Cost: %s gold, %d Dust, %d Exalted Core(s).\n",
			ForgeRules.formatMoney(regularInfo.goldCost), regularInfo.dustCost, regularInfo.coreCost)
	end
	if convergenceInfo then
		windowTitle = windowTitle .. string.format("Convergence Cost: %s gold, %d Dust, %d Exalted Core(s).\n",
			ForgeRules.formatMoney(convergenceInfo.goldCost), convergenceInfo.dustCost, convergenceInfo.coreCost)
	end
	windowTitle = windowTitle .. "\nSelect a transfer option."

	local window = ModalWindow(MODAL_TRANSFER, "Transfer Confirmation", windowTitle .. "\n")
	for id, choice in ipairs(TRANSFER_CHOICES) do
		window:addChoice(id, choice.label)
	end
	addModalButton(window, 1, "Start")
	addModalButton(window, 2, "Back")
	window:setDefaultEnterButton(1)
	window:setDefaultEscapeButton(2)
	window:sendToPlayer(player)
	return true
end

function showConversionForge(playerId)
	local player = Player(playerId)
	if not player then
		return false
	end

	prepareForgeModal(player, "showConversionForge")

	local windowTitle = "Conversion Details:\n\n"
	windowTitle = windowTitle .. balancesText(player) .. "\n"
	windowTitle = windowTitle .. string.format("- %d Dust generate %d Slivers.\n", ForgeRules.dustToSlivers, ForgeRules.sliversGenerated)
	windowTitle = windowTitle .. string.format("- %d Slivers generate 1 Exalted Core.\n", ForgeRules.sliversToCore)
	windowTitle = windowTitle .. string.format("- Increasing Dust limit costs %d Dust.\n\n", ForgeRules.getDustLimitIncreaseCost(player))
	windowTitle = windowTitle .. "Click on one of the conversions."

	local window = ModalWindow(MODAL_CONVERSION, "Conversion", windowTitle .. "\n")
	addModalButton(window, 1, "Dust")
	addModalButton(window, 2, "Slivers")
	addModalButton(window, 3, "Limit")
	addModalButton(window, 4, "Back")
	window:setDefaultEnterButton(1)
	window:setDefaultEscapeButton(4)
	window:sendToPlayer(player)
	return true
end

local showForgeOptionsEvent = CreatureEvent("showForgeOptions")
function showForgeOptionsEvent.onModalWindow(player, modalWindowId, buttonId, choiceId)
	debugForge("onModal showForgeOptions player=%s modal=%d button=%d choice=%d",
		player:getName(), modalWindowId, buttonId, choiceId)
	if modalWindowId ~= MODAL_MAIN then
		debugForge("onModal showForgeOptions ignored wrong modal=%d expected=%d", modalWindowId, MODAL_MAIN)
		if modalWindowId == MODAL_IMBUING_PICK_ITEM then
			debugForge("onModal showForgeOptions scheduling resend after stale imbuing modal")
			addEvent(showForgeOptions, 100, player:getId())
		end
		return true
	end
	player:unregisterEvent("showForgeOptions")

	if buttonId ~= 1 then
		debugForge("onModal showForgeOptions close/cancel button=%d", buttonId)
	elseif choiceId == 1 then
		debugForge("onModal showForgeOptions -> Fusion")
		showFusionForge(player:getId())
	elseif choiceId == 2 then
		debugForge("onModal showForgeOptions -> Transfer")
		showTransferForge(player:getId())
	elseif choiceId == 3 then
		debugForge("onModal showForgeOptions -> Conversion")
		showConversionForge(player:getId())
	elseif choiceId == 4 then
		debugForge("onModal showForgeOptions -> History")
		showHistoryOptions(player:getId())
	else
		debugForge("onModal showForgeOptions ignored unknown choice=%d", choiceId)
	end
	return true
end
showForgeOptionsEvent:register()

local showFusionForgeEvent = CreatureEvent("showFusionForge")
function showFusionForgeEvent.onModalWindow(player, modalWindowId, buttonId, choiceId)
	debugForge("onModal showFusionForge player=%s modal=%d button=%d choice=%d",
		player:getName(), modalWindowId, buttonId, choiceId)
	if modalWindowId == MODAL_FUSION_HELP then
		player:unregisterEvent("showFusionForge")
		if buttonId == 1 then
			showFusionForge(player:getId())
		end
		return true
	end
	if modalWindowId ~= MODAL_FUSION then
		debugForge("onModal showFusionForge ignored wrong modal=%d expected=%d", modalWindowId, MODAL_FUSION)
		return true
	end
	player:unregisterEvent("showFusionForge")

	if buttonId == 1 then
		local choice = ACTION_FUSION_CHOICES[choiceId] or ACTION_FUSION_CHOICES[1]
		local chest = getForgeChest(player)
		if chest then
			withForgeLock(player, function()
				return ForgeRules.performFusion(player, chest, choice.convergence, choice.boost, choice.protect)
			end)
		end
	elseif buttonId == 2 then
		showFusionHelp(player:getId())
	else
		showForgeOptions(player:getId())
	end
	return true
end
showFusionForgeEvent:register()

local showTransferForgeEvent = CreatureEvent("showTransferForge")
function showTransferForgeEvent.onModalWindow(player, modalWindowId, buttonId, choiceId)
	debugForge("onModal showTransferForge player=%s modal=%d button=%d choice=%d",
		player:getName(), modalWindowId, buttonId, choiceId)
	if modalWindowId ~= MODAL_TRANSFER then
		debugForge("onModal showTransferForge ignored wrong modal=%d expected=%d", modalWindowId, MODAL_TRANSFER)
		return true
	end
	player:unregisterEvent("showTransferForge")

	if buttonId == 1 then
		local choice = TRANSFER_CHOICES[choiceId] or TRANSFER_CHOICES[1]
		local chest = getForgeChest(player)
		if chest then
			withForgeLock(player, function()
				return ForgeRules.performTransfer(player, chest, choice.convergence)
			end)
		end
	else
		showForgeOptions(player:getId())
	end
	return true
end
showTransferForgeEvent:register()

local showConversionForgeEvent = CreatureEvent("showConversionForge")
function showConversionForgeEvent.onModalWindow(player, modalWindowId, buttonId, choiceId)
	debugForge("onModal showConversionForge player=%s modal=%d button=%d choice=%d",
		player:getName(), modalWindowId, buttonId, choiceId)
	if modalWindowId ~= MODAL_CONVERSION then
		debugForge("onModal showConversionForge ignored wrong modal=%d expected=%d", modalWindowId, MODAL_CONVERSION)
		return true
	end
	player:unregisterEvent("showConversionForge")

	if buttonId == 1 then
		ForgeRules.convertDustToSlivers(player)
	elseif buttonId == 2 then
		ForgeRules.convertSliversToCore(player)
	elseif buttonId == 3 then
		ForgeRules.increaseDustLimit(player)
	else
		showForgeOptions(player:getId())
	end
	return true
end
showConversionForgeEvent:register()

local showHistoryForgeEvent = CreatureEvent("showHistoryOptions")
function showHistoryForgeEvent.onModalWindow(player, modalWindowId, buttonId, choiceId)
	debugForge("onModal showHistoryOptions player=%s modal=%d button=%d choice=%d",
		player:getName(), modalWindowId, buttonId, choiceId)
	if modalWindowId ~= MODAL_HISTORY then
		debugForge("onModal showHistoryOptions ignored wrong modal=%d expected=%d", modalWindowId, MODAL_HISTORY)
		return true
	end
	player:unregisterEvent("showHistoryOptions")

	if buttonId == 1 then
		showHistoryDetails(player:getId(), choiceId)
	elseif buttonId == 2 then
		showForgeOptions(player:getId())
	end
	return true
end
showHistoryForgeEvent:register()

local showHistoryDetailsForgeEvent = CreatureEvent("showHistoryDetails")
function showHistoryDetailsForgeEvent.onModalWindow(player, modalWindowId, buttonId, choiceId)
	debugForge("onModal showHistoryDetails player=%s modal=%d button=%d choice=%d",
		player:getName(), modalWindowId, buttonId, choiceId)
	if modalWindowId ~= MODAL_HISTORY_DETAILS then
		debugForge("onModal showHistoryDetails ignored wrong modal=%d expected=%d", modalWindowId, MODAL_HISTORY_DETAILS)
		return true
	end
	player:unregisterEvent("showHistoryDetails")

	if buttonId == 1 then
		showHistoryOptions(player:getId())
	end
	return true
end
showHistoryDetailsForgeEvent:register()

local moveEvent = Event()
function moveEvent.onMoveItem(player, item, count, fromPosition, toPosition, fromCylinder, toCylinder)
	if toPosition.x == CONTAINER_POSITION and toCylinder and toCylinder:getId() == ForgeRules.itemId.exaltationChestID then
		debugForge("onMoveItem to forge chest player=%s itemId=%d count=%d from=%s toContainer=%s",
			player:getName(), item:getId(), count or 0, posText(fromPosition), tostring(toCylinder:getId()))
	end
	if toPosition.x == CONTAINER_POSITION and toCylinder and toCylinder:getId() == ForgeRules.itemId.exaltationChestID then
		local result = ForgeRules.validateChestMove(player, item, count, toCylinder)
		debugForge("onMoveItem validate result=%s player=%s itemId=%d", tostring(result), player:getName(), item:getId())
		return result
	end
	return true
end
moveEvent:register()

local forgeAction = Action()
function forgeAction.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	debugForge("forgeAction.onUse START player=%s guid=%d itemId=%d uid=%s from=%s to=%s hotkey=%s enabled=%s",
		player:getName(), player:getGuid(), item:getId(), tostring(item.uid), posText(fromPosition),
		posText(toPosition), tostring(isHotkey), tostring(ForgeRules.isEnabled()))
	if not ForgeRules.isEnabled() then
		debugForge("forgeAction.onUse ABORT forge disabled")
		player:sendCancelMessage(RETURNVALUE_NOTPOSSIBLE)
		player:getPosition():sendMagicEffect(CONST_ME_POFF)
		return true
	end

	storeSession(player, item)
	local result = showForgeOptions(player:getId())
	debugForge("forgeAction.onUse END player=%s showForgeOptions=%s", player:getName(), tostring(result))
	return true
end
forgeAction:id(24225, 24976)
forgeAction:position(Position(32773, 32279, 8))
forgeAction:register()
debugForge("registered forgeAction ids=24225,24976 position=32773,32279,8")

local cleanupEvent = CreatureEvent("ModalForgeSessionCleanup")
function cleanupEvent.onLogout(player)
	clearSession(player)
	return true
end
cleanupEvent:register()

local loginEvent = CreatureEvent("ModalForgeSessionLogin")
function loginEvent.onLogin(player)
	player:registerEvent("ModalForgeSessionCleanup")
	return true
end
loginEvent:register()

local enterRoom = MoveEvent()
local rooms = {
	Position(32173, 32274, 8),
	Position(32173, 32257, 8),
	Position(32173, 32240, 8),
}

local roomRangeX = 6
local roomRangeY = 6

function enterRoom.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if not player then
		return true
	end

	for _, roomPosition in ipairs(rooms) do
		local spectators = Game.getSpectators(roomPosition, false, false, roomRangeX, roomRangeX, roomRangeY, roomRangeY)
		if #spectators == 0 then
			player:teleportTo(roomPosition)
			player:setDirection(DIRECTION_SOUTH)
			player:say("Entered the Exaltation Forge!")
			return true
		end
	end

	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "The forge rooms are busy, come back another time.")
	player:teleportTo(Position(32208, 32284, 7), true)
	return true
end
enterRoom:type("stepin")
enterRoom:aid(65021)
enterRoom:register()

local exitRoom = Action()
function exitRoom.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	clearSession(player)
	player:teleportTo(Position(32370, 32208, 7))
	player:getPosition():sendMagicEffect(CONST_ME_PURPLETELEPORT)
	player:setDirection(DIRECTION_SOUTH)
	player:say("Exit the Exaltation Forge!")
	return true
end
exitRoom:id(44701, 44700, 44702)
exitRoom:register()
