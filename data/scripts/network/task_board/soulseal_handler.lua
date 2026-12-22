-- Soul Seal Network Handler.
--
-- Soulseal data uses Task Board 0x53/subtype 0x03 and fight requests use
-- Task Board action 0x5F/19. Native Task Hunting exclusively owns 0xBA/0xBB.

if not configManager or not configManager.getBoolean
	or not configManager.getBoolean(configKeys.TASK_HUNTING_SYSTEM_ENABLED)
	or not configManager.getBoolean(configKeys.SOULSEALS_SYSTEM_ENABLED) then
	return
end

if not SoulPit then
	dofile("data/lib/others/soulpit.lua")
end

if _TASK_BOARD_SOULSEAL_MODULE then
	return _TASK_BOARD_SOULSEAL_MODULE
end

local protocol
local SoulSealHandler = {}
_TASK_BOARD_SOULSEAL_MODULE = SoulSealHandler

local function isNearSoulpitObelisk(player)
	local playerPosition = player and player:getPosition()
	local obeliskPosition = SoulPit and SoulPit.obeliskPos
	if not playerPosition or not obeliskPosition or playerPosition.z ~= obeliskPosition.z then
		return false
	end

	return math.abs(playerPosition.x - obeliskPosition.x) <= 1
		and math.abs(playerPosition.y - obeliskPosition.y) <= 1
end

local function isAstraPlayer(player)
	if not player then
		return false
	end
	if player.isUsingAstraClient and player:isUsingAstraClient() then
		return true
	end
	return player.isUsingFonticakClient and player:isUsingFonticakClient()
end

local function isCipPlayer(player)
	local client = player and player:getClient()
	return client and client.progression
end

local modalId = 860048
local selections = {}
local pageSize = 20
local lifetime = 60000
local nextSerial = 0
local modalEvent = CreatureEvent("CipSoulPitChoice")
local modalLogout = CreatureEvent("CipSoulPitLogout")

local function sendCipChoices(player, page, entries)
	player:registerEvent("CipSoulPitChoice")
	player:registerEvent("CipSoulPitLogout")
	local first = (page - 1) * pageSize + 1
	local last = math.min(#entries, first + pageSize - 1)
	local modal = ModalWindow(modalId, "Soul Pit", string.format("Soulseals: %d  |  Page %d/%d",
		player:getSoulsealsPoints(), page, math.max(1, math.ceil(#entries / pageSize))))
	local choices = {}
	for i = first, last do
		local entry = entries[i]
		local choice = i - first + 1
		choices[choice] = entry.raceId
		modal:addChoice(choice, string.format("%s  -  %d Soulseals", entry.name, entry.cost))
	end
	modal:addButton(1, "Fight")
	modal:addButton(2, "Close")
	if page > 1 then modal:addButton(3, "Previous") end
	if last < #entries then modal:addButton(4, "Next") end
	modal:setDefaultEnterButton(1)
	modal:setDefaultEscapeButton(2)
	selections[player:getId()] = { page = page, entries = entries, choices = choices }
	modal:sendToPlayer(player)
	return true
end

function modalEvent.onModalWindow(player, id, button, choice)
	if id ~= modalId then return true end
	local selection = selections[player:getId()]
	selections[player:getId()] = nil
	if not selection or not selection.choices or not isCipPlayer(player) or not isNearSoulpitObelisk(player) then return true end
	if button == 1 and selection.choices[choice] then
		SoulSealHandler.startFight(player, selection.choices[choice])
	elseif button == 3 and selection.page > 1 then
		sendCipChoices(player, selection.page - 1, selection.entries)
	elseif button == 4 and selection.page * pageSize < #selection.entries then
		sendCipChoices(player, selection.page + 1, selection.entries)
	end
	return true
end
modalEvent:register()

function modalLogout.onLogout(player)
	selections[player:getId()] = nil
	return true
end
modalLogout:register()

function SoulSealHandler.sendSoulSealsData(player)
	if not protocol or not player then
		return false
	end
	if not isAstraPlayer(player) and not isCipPlayer(player) then return false end
	if not isNearSoulpitObelisk(player) then
		player:sendTextMessage(MESSAGE_INFO_DESCR, "Stand next to the Soulpit obelisk to open Soulseals.")
		return false
	end

	local entries = SoulPit.buildSoulsealEntries(player)
	if #entries == 0 then
		return false
	end

	if isCipPlayer(player) then
		if CipCyclopedia and CipCyclopedia.soulsealsClient(player) then
			player:registerEvent("CipSoulPitLogout")
			nextSerial = nextSerial % 0xFFFFFFFF + 1
			local selection = {serial = nextSerial, expires = os.mtime() + lifetime}
			selections[player:getId()] = selection
			return CipCyclopedia.sendSoulseals(player, entries, selection.serial)
		end
		return sendCipChoices(player, 1, entries)
	end
	TaskBoard.sendResourceBalance(player, TaskBoard.Resources.SOULSEALS_POINTS)
	return protocol.sendSoulSealsData(player, entries, player:getSoulsealsPoints())
end

function SoulSealHandler.startFight(player, raceId)
	if not SoulPit or (not isAstraPlayer(player) and not isCipPlayer(player)) then
		return false
	end
	if not isNearSoulpitObelisk(player) then
		player:sendTextMessage(MESSAGE_INFO_DESCR, "Stand next to the Soulpit obelisk to start a fight.")
		return false
	end

	raceId = tonumber(raceId) or 0
	if raceId <= 0 then
		player:sendTextMessage(MESSAGE_INFO_DESCR, "Invalid creature selected.")
		return false
	end
	if not CustomBestiary or not CustomBestiary.getMonster then
		player:sendTextMessage(MESSAGE_INFO_DESCR, "Bestiary system is not available.")
		return false
	end

	local monster, cost = SoulPit.getSoulsealEntry(raceId)
	if not monster or SoulPit.hasMastery(player, raceId) then
		player:sendCancelMessage("This creature is unavailable for a Soulseal challenge.")
		return false
	end
	local soulsealBalance = player:getSoulsealsPoints()
	if soulsealBalance < cost then
		player:sendTextMessage(MESSAGE_INFO_DESCR, string.format(
			"Você precisa de %d pontos de Soulseal para enfrentar %s. Você possui %d.", cost, monster.name, soulsealBalance))
		return false
	end
	if not MonsterType(monster.name) then
		player:sendTextMessage(MESSAGE_INFO_DESCR, "This creature does not exist: " .. monster.name)
		return false
	end
	local ok, started, err = pcall(SoulPit.startEncounter, player, monster.name, cost)
	if not ok then
		print("[Soulpit] " .. tostring(started))
		started, err = false, "Failed to start Soulpit encounter."
	end

	if not started then
		player:sendTextMessage(MESSAGE_INFO_DESCR, tostring(err or "Failed to start Soulpit encounter."))
		return false
	end

	player:sendTextMessage(MESSAGE_INFO_DESCR, string.format(
		"Encontro no Soulpit iniciado! Você enfrentará %s por %d pontos de Soulseal.", monster.name, cost))
	return true
end

function SoulSealHandler.confirmFight(player, serial, raceId)
	local id = player:getId()
	local selection = selections[id]
	if not selection or selection.serial ~= serial or os.mtime() > selection.expires then
		player:sendCancelMessage("Open the Soulseals window again to choose a creature.")
		return false
	end
	selections[id] = nil
	return SoulSealHandler.startFight(player, raceId)
end

function SoulSealHandler.publishSpentBalance(player)
	if protocol and protocol.sendResourceBalance then
		protocol.sendResourceBalance(player, protocol.RESOURCE_SOULSEALS_POINTS, player:getSoulsealsPoints())
	end
end

function SoulSealHandler.setProtocol(value)
	protocol = value
end

return SoulSealHandler
