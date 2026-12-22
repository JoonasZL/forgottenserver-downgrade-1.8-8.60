local TELEPORT_BOSS_ITEMID = 33313
local TELEPORT_BOSS_MODAL_ID = 333130
local BTN_SELECT = 1
local BTN_CLOSE = 2

local config = {
	{ name = "Count Vlarkorth", position = Position(33456, 31408, 13) },
	{ name = "Lord Azaram", position = Position(33423, 31497, 13) },
	{ name = "Earl Osam", position = Position(33517, 31440, 13) },
	{ name = "Sir Baeloc-Nictros", position = Position(33426, 31408, 13) },
	{ name = "Duke Krule", position = Position(33456, 31497, 13) },
	{ name = "King Zelos", position = Position(33489, 31546, 13) },
	{ name = "Scarlett Etzel", position = Position(33395, 32662, 6) },
	{ name = "Lady Tenebris", position = Position(32902, 31628, 14) },
	{ name = "Lloyd", position = Position(32759, 32873, 14) },
	{ name = "Thorn Knight", position = Position(32657, 32882, 14) },
	{ name = "Timira", position = Position(33804, 32702, 8) },
	{ name = "Drume", position = Position(32458, 32507, 6) },
	{ name = "Urmahlullu", position = Position(33920, 31623, 8) },
}

local teleportBossChoices = {}

local function isPlayerInProtectionZone(player)
	local tile = player:getTile()
	return tile and tile:hasFlag(TILESTATE_PROTECTIONZONE)
end

local function openTeleportBossWindow(player)
	local window = ModalWindow(TELEPORT_BOSS_MODAL_ID, "Teleport Bosses", "Escolha um boss para teleportar:")
	local choices = {}

	for index, info in ipairs(config) do
		window:addChoice(index, info.name)
		choices[index] = info
	end

	window:addButton(BTN_SELECT, "Select")
	window:addButton(BTN_CLOSE, "Close")
	window:setDefaultEnterButton(BTN_SELECT)
	window:setDefaultEscapeButton(BTN_CLOSE)

	teleportBossChoices[player:getId()] = choices
	player:registerEvent("TeleportBossModal")
	window:sendToPlayer(player)
end

local teleportBoss = Action()

function teleportBoss.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	if not isPlayerInProtectionZone(player) then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Você só pode usar o teletransporte de chefes em uma zona de proteção.")
		return true
	end

	openTeleportBossWindow(player)
	return true
end

teleportBoss:id(TELEPORT_BOSS_ITEMID)
teleportBoss:register()

local teleportBossModal = CreatureEvent("TeleportBossModal")

function teleportBossModal.onModalWindow(player, modalWindowId, buttonId, choiceId)
	if modalWindowId ~= TELEPORT_BOSS_MODAL_ID then
		return true
	end

	local choices = teleportBossChoices[player:getId()]
	teleportBossChoices[player:getId()] = nil

	if buttonId ~= BTN_SELECT or not choices then
		return true
	end

	local info = choices[choiceId]
	if not info then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Selecione um boss valido.")
		return true
	end

	if not isPlayerInProtectionZone(player) then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Você só pode usar o teletransporte de chefes em uma zona de proteção.")
		return true
	end

	if not Tile(info.position) then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Destino indisponivel: " .. info.name)
		return true
	end

	player:getPosition():sendMagicEffect(CONST_ME_POFF)
	player:teleportTo(info.position)
	player:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Você foi teletransportado para " .. info.name .. ".")
	return true
end

teleportBossModal:register()