local HISTORY_ACTION_LABELS = {
	[ForgeRules.historyAction.fusion] = "Fusion",
	[ForgeRules.historyAction.transfer] = "Transfer",
	[ForgeRules.historyAction.conversion] = "Conversion",
}

local function getHistoryActionLabel(action)
	return HISTORY_ACTION_LABELS[tonumber(action) or 0] or "Forge"
end

local function addModalButton(window, id, text)
	window:addButton(id, "  " .. text .. "  ")
end

function showHistoryOptions(playerId)
	local player = Player(playerId)
	if not player then
		return false
	end

	if not ForgeRules.ensureHistoryTable() then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "No details found to show in history.")
		return false
	end

	player:registerEvent("showHistoryOptions")

	local windowTitle = "Here it shows all your history as a fusion, transfer as a conversion.\n\n"
	windowTitle = windowTitle .. "To show more click on Details."

	local window = ModalWindow(86014, "History", windowTitle .. "\n")
	local hasHistory = false
	local query = "SELECT `id`, `created_at`, `action`, `details` FROM `player_forge_history` WHERE `player_id` = " ..
		player:getGuid() .. " ORDER BY `created_at` DESC, `id` DESC LIMIT 10"
	local resultId = db.storeQuery(query)

	if resultId then
		repeat
			hasHistory = true
			local recordId = result.getNumber(resultId, "id")
			local action = result.getNumber(resultId, "action")
			local details = result.getString(resultId, "details")
			local timestamp = result.getNumber(resultId, "created_at")
			window:addChoice(recordId, os.date("%Y-%m-%d %H:%M:%S", timestamp) .. ": " ..
				getHistoryActionLabel(action) .. " - " .. details)
		until not result.next(resultId)
		result.free(resultId)
	end

	if not hasHistory then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "No details found to show in history.")
		return false
	end

	addModalButton(window, 1, "Details")
	addModalButton(window, 2, "Back")
	addModalButton(window, 3, "Close")
	window:setDefaultEnterButton(1)
	window:setDefaultEscapeButton(3)
	window:sendToPlayer(player)
	return true
end

function showHistoryDetails(playerId, historyId)
	local player = Player(playerId)
	if not player then
		return false
	end

	local safeHistoryId = tonumber(historyId) or 0
	if safeHistoryId == 0 then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Select a history entry first.")
		return false
	end

	player:registerEvent("showHistoryDetails")

	local query = "SELECT `created_at`, `action`, `details` FROM `player_forge_history` WHERE `player_id` = " ..
		player:getGuid() .. " AND `id` = " .. safeHistoryId
	local resultId = db.storeQuery(query)
	if not resultId then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "No details found for this history entry.")
		return false
	end

	local action = result.getNumber(resultId, "action")
	local details = result.getString(resultId, "details")
	local timestamp = result.getNumber(resultId, "created_at")
	result.free(resultId)

	local windowTitle = "History Details:\n\n"
	windowTitle = windowTitle .. "Date: " .. os.date("%Y-%m-%d %H:%M:%S", timestamp) .. ".\n"
	windowTitle = windowTitle .. "Action: " .. getHistoryActionLabel(action) .. ".\n"
	windowTitle = windowTitle .. "Details: " .. details

	local window = ModalWindow(86015, "History Details", windowTitle .. "\n")
	addModalButton(window, 1, "Back")
	addModalButton(window, 2, "Close")
	window:setDefaultEnterButton(1)
	window:setDefaultEscapeButton(2)
	window:sendToPlayer(player)
	return true
end
