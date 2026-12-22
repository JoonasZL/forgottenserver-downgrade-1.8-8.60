ImbuingModal = ImbuingModal or {}

local MODAL_SLOT = 47100
local MODAL_IMBUEMENT = 47101
local MODAL_CONFIRM = 47102
local MODAL_CLEAR = 47103
local MODAL_PICK_ITEM = 47104
local USE_RANGE = 1
local MAX_PICK_ITEMS = 50

local sessions = {}
local cachedDefinitions = nil
local definitionsByTypeBase = {}
local xmlRequirementCache = nil

local function formatMoney(value)
	local text = tostring(value or 0)
	while true do
		local formatted, count = text:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
		text = formatted
		if count == 0 then
			break
		end
	end
	return text
end

local function isEnabled()
	return configManager.getBoolean(configKeys.IMBUEMENT_SYSTEM_ENABLED)
end

local function isOldDllClient(player)
	return player and player.isUsingOldDllClient and player:isUsingOldDllClient()
end

local function copyPosition(position)
	if not position then
		return nil
	end
	return Position(position.x, position.y, position.z)
end

local function getThingPosition(thing)
	if not thing or not thing.getPosition then
		return nil
	end

	local ok, position = pcall(function()
		return thing:getPosition()
	end)
	return ok and copyPosition(position) or nil
end

local function getThingInstanceId(thing)
	if not thing or not thing.getInstanceId then
		return 0
	end

	local ok, instanceId = pcall(function()
		return thing:getInstanceId()
	end)
	return ok and (tonumber(instanceId) or 0) or 0
end

local function definitionKey(imbuementType, baseId)
	return string.format("%d:%d", tonumber(imbuementType) or 0, tonumber(baseId) or 0)
end

local function xmlRequirementKey(name, baseId)
	return string.format("%s:%d", tostring(name or ""), tonumber(baseId) or 0)
end

local function loadXmlRequirementCache()
	if xmlRequirementCache then
		return xmlRequirementCache
	end

	xmlRequirementCache = {}
	local file = io.open("data/XML/imbuements.xml", "r")
	if not file then
		return xmlRequirementCache
	end

	local currentName, currentBase, currentItems
	for line in file:lines() do
		local name, base = line:match('<imbuement%s+[^>]-name="([^"]+)"%s+[^>]-base="(%d+)"')
		if name and base then
			currentName = name
			currentBase = tonumber(base) or 0
			currentItems = {}
		elseif currentName and line:find("</imbuement>", 1, true) then
			xmlRequirementCache[xmlRequirementKey(currentName, currentBase)] = currentItems or {}
			currentName, currentBase, currentItems = nil, nil, nil
		elseif currentItems then
			local itemId, count = line:match('key="item"%s+value="(%d+)"%s+count="(%d+)"')
			if itemId and count then
				currentItems[#currentItems + 1] = { itemId = tonumber(itemId), count = tonumber(count) }
			end
		end
	end
	file:close()
	return xmlRequirementCache
end

local function normalizeDefinitionItems(def)
	if not def then
		return
	end

	local xmlItems = loadXmlRequirementCache()[xmlRequirementKey(def.name, def.baseId)]
	if xmlItems and #xmlItems > #(def.items or {}) then
		def.items = xmlItems
	end
end

local function ensureDefinitions()
	if cachedDefinitions then
		return
	end

	cachedDefinitions = Game.getImbuementDefinitions() or {}
	table.sort(cachedDefinitions, function(a, b)
		if a.name ~= b.name then
			return a.name < b.name
		end
		return (a.baseId or 0) < (b.baseId or 0)
	end)

	for _, def in ipairs(cachedDefinitions) do
		normalizeDefinitionItems(def)
		definitionsByTypeBase[definitionKey(def.imbuementType, def.baseId)] = def
	end
end

local function getDefinitionByImbuement(imbuement)
	if not imbuement then
		return nil
	end

	ensureDefinitions()
	local baseId = imbuement.getBaseId and imbuement:getBaseId() or 1
	return definitionsByTypeBase[definitionKey(imbuement:getType(), baseId)]
end

local function getDefinitionName(def)
	if not def then
	return "Desconhecido"
	end

	local baseName = def.baseName or ({[1] = "Basic", [2] = "Intricate", [3] = "Powerful"})[def.baseId] or ""
	if baseName ~= "" then
		return string.format("%s %s", baseName, def.name or "Imbuement")
	end
	return def.name or "Imbuement"
end

local function getItemName(item)
	if not item then
		return "item"
	end

	local ok, name = pcall(function()
		return item:getName()
	end)
	if ok and name and name ~= "" then
		return name
	end

	local itemType = ItemType(item:getId())
	return itemType and itemType:getName() or "item"
end

local function getActiveImbuements(item)
	local ok, imbuements = pcall(function()
		return item:getImbuements()
	end)
	return ok and imbuements or {}
end

local function getDurationText(seconds)
	seconds = tonumber(seconds) or 0
	local hours = math.floor(seconds / 3600)
	local minutes = math.floor((seconds % 3600) / 60)
	return string.format("%d:%02dh", hours, minutes)
end

local function containerHasItem(container, target)
	if not container or not target then
		return false
	end

	for i = 0, container:getSize() - 1 do
		local item = container:getItem(i)
		if item == target then
			return true
		end

		local childContainer = item and item:getContainer()
		if childContainer and containerHasItem(childContainer, target) then
			return true
		end
	end
	return false
end

local function itemIsInPlayerBackpack(player, item)
	if not player or not item or item:getTopParent() ~= player then
		return false
	end

	if item:getParent() == player then
		return false
	end

	local backpack = player:getSlotItem(CONST_SLOT_BACKPACK)
	local container = backpack and backpack:getContainer()
	return container and containerHasItem(container, item)
end

local function addImbuableItemsFromContainer(container, list)
	if not container then
		return
	end

	for i = 0, container:getSize() - 1 do
		local item = container:getItem(i)
		if item then
			local ok, slots = pcall(function()
				return item:getImbuementSlots()
			end)
			if ok and slots and slots > 0 then
				list[#list + 1] = item
				if #list >= MAX_PICK_ITEMS then
					return
				end
			end

			local childContainer = item:getContainer()
			if childContainer then
				addImbuableItemsFromContainer(childContainer, list)
				if #list >= MAX_PICK_ITEMS then
					return
				end
			end
		end
	end
end

local function getBackpackImbuableItems(player)
	local backpack = player and player:getSlotItem(CONST_SLOT_BACKPACK)
	local container = backpack and backpack:getContainer()
	local list = {}
	addImbuableItemsFromContainer(container, list)
	return list
end

local function clearSession(player)
	if player then
		sessions[player:getId()] = nil
	end
end

local function getSession(player)
	return player and sessions[player:getId()] or nil
end

local function isSessionInRange(player, session)
	if not player or not session or not session.sourcePosition then
		return true
	end

	if player.getInstanceId and player:getInstanceId() ~= (session.sourceInstanceId or 0) then
		return false
	end
	return player:getPosition():getDistance(session.sourcePosition) <= USE_RANGE
end

local function validateSession(player)
	local session = getSession(player)
	if not session or not isOldDllClient(player) or not isSessionInRange(player, session) then
		clearSession(player)
		return nil
	end

	local item = session.item
	local ok, slots = pcall(function()
		return item and item:getImbuementSlots()
	end)
	if not ok or not slots or slots <= 0 or not itemIsInPlayerBackpack(player, item) then
		clearSession(player)
		return nil
	end

	return session, item
end

local function getApplicableDefinitions(item)
	ensureDefinitions()

	local activeTypes = {}
	for _, imbuement in ipairs(getActiveImbuements(item)) do
		activeTypes[imbuement:getType()] = true
	end

	local list = {}
	for _, def in ipairs(cachedDefinitions) do
		if not activeTypes[def.imbuementType] and item:canApplyImbuement(def.categoryId, def.baseId) then
			table.insert(list, def)
		end
	end
	return list
end

local function hasRequiredItems(player, def)
	for _, req in ipairs(def.items or {}) do
		if player:getItemCount(req.itemId, -1, true) < req.count then
			return false
		end
	end
	return true
end

local function getRequiredItemLines(player, def)
	local lines = {}
	for _, req in ipairs(def.items or {}) do
		local itemType = ItemType(req.itemId)
		local name = itemType and (req.count > 1 and itemType:getPluralName() or itemType:getName()) or tostring(req.itemId)
		lines[#lines + 1] = string.format("%s x%d - %d/%d", name, req.count, player:getItemCount(req.itemId, -1, true), req.count)
	end
	if #lines == 0 then
		lines[#lines + 1] = "Nenhum recurso astral necessario."
	end
	return lines
end

local function getMissingItemsText(player, def)
	local missing = {}
	for _, req in ipairs(def.items or {}) do
		local have = player:getItemCount(req.itemId, -1, true)
		if have < req.count then
			local itemType = ItemType(req.itemId)
			local name = itemType and (req.count > 1 and itemType:getPluralName() or itemType:getName()) or tostring(req.itemId)
			missing[#missing + 1] = string.format("%s x%d - %d/%d", name, req.count, have, req.count)
		end
	end

	if #missing == 0 then
		return "Você não possui todos os recursos astrais necessários."
	end
	return "Itens necessarios ausentes:\n" .. table.concat(missing, "\n")
end

local function addModalButton(window, id, text)
	window:addButton(id, "  " .. text .. "  ")
end

local function sendPickItemWindow(player)
	local session = getSession(player)
	if not session or not isOldDllClient(player) or not isSessionInRange(player, session) then
		clearSession(player)
		return false
	end

	local items = getBackpackImbuableItems(player)
	if #items == 0 then
		clearSession(player)
		player:sendTextMessage(MESSAGE_STATUS_SMALL, "Você não possui na mochila um item com slots de imbuement.")
		return true
	end

	session.pickItems = items
	local message = "Selecione um item da mochila para aplicar imbuement:"
	if #items >= MAX_PICK_ITEMS then
		message = message .. "\nApenas os primeiros " .. MAX_PICK_ITEMS .. " itens sao exibidos."
	end

	local window = ModalWindow(MODAL_PICK_ITEM, "Altar de Imbuements", message)
	for index, item in ipairs(items) do
		window:addChoice(index, string.format("%s - %d slot%s", getItemName(item), item:getImbuementSlots(), item:getImbuementSlots() == 1 and "" or "s"))
	end

	player:registerEvent("ImbuingModalWindow")
	addModalButton(window, 1, "Selecionar")
	addModalButton(window, 2, "Cancelar")
	window:setDefaultEnterButton(1)
	window:setDefaultEscapeButton(2)
	window:sendToPlayer(player)
	return true
end

local function sendSlotWindow(player)
	local session, item = validateSession(player)
	if not session then
		player:sendTextMessage(MESSAGE_STATUS_SMALL, "Use um item da sua mochila no altar de imbuement.")
		return false
	end

	local imbuements = getActiveImbuements(item)
	local totalSlots = item:getImbuementSlots()
	local freeSlots = item:getFreeImbuementSlots()
	local title = "Altar de Imbuements"
	local message = string.format(
		"Item: %s\nSlots disponiveis: %d/%d\nBanco: %s gold\n\nSelecione um slot de imbuement:",
		getItemName(item),
		freeSlots,
		totalSlots,
		formatMoney(player:getBankBalance())
	)

	local window = ModalWindow(MODAL_SLOT, title, message)
	for slot = 1, totalSlots do
		local imbuement = imbuements[slot]
		if imbuement then
			local def = getDefinitionByImbuement(imbuement)
			window:addChoice(slot, string.format("%s, %s", getDefinitionName(def), getDurationText(imbuement:getDuration())))
		else
			window:addChoice(slot, "Slot vazio")
		end
	end

	player:registerEvent("ImbuingModalWindow")
	addModalButton(window, 1, "Selecionar")
	addModalButton(window, 2, "Cancelar")
	window:setDefaultEnterButton(1)
	window:setDefaultEscapeButton(2)
	window:sendToPlayer(player)
	return true
end

local function sendImbuementWindow(player, slot)
	local session, item = validateSession(player)
	if not session then
		return false
	end

	local activeImbuements = getActiveImbuements(item)
	if slot > (#activeImbuements + 1) then
		player:sendTextMessage(MESSAGE_STATUS_SMALL, "Selecione o primeiro slot de imbuement vazio.")
		return sendSlotWindow(player)
	end

	local definitions = getApplicableDefinitions(item)
	if #definitions == 0 then
		player:sendTextMessage(MESSAGE_STATUS_SMALL, "Este item não possui imbuements disponíveis.")
		return sendSlotWindow(player)
	end

	session.slot = slot
	session.definitions = definitions

	local window = ModalWindow(MODAL_IMBUEMENT, "Altar de Imbuements", string.format("Selecione um imbuement para %s:", getItemName(item)))
	for index, def in ipairs(definitions) do
		window:addChoice(index, string.format("%s - %s gold", getDefinitionName(def), formatMoney(def.price or 0)))
	end

	player:registerEvent("ImbuingModalWindow")
	addModalButton(window, 1, "Selecionar")
	addModalButton(window, 2, "Voltar")
	window:setDefaultEnterButton(1)
	window:setDefaultEscapeButton(2)
	window:sendToPlayer(player)
	return true
end

local function sendConfirmWindow(player, choiceId)
	local session, item = validateSession(player)
	if not session or not session.definitions then
		return false
	end

	local def = session.definitions[choiceId]
	if not def then
		player:sendCancelMessage(RETURNVALUE_NOTPOSSIBLE)
		return sendSlotWindow(player)
	end

	session.def = def
	local message = string.format(
		"%s\n\nOs itens necessarios estao listados abaixo.\nCusto: %s gold\nBanco: %s gold\n\nDeseja aplicar este imbuement?",
		getDefinitionName(def),
		formatMoney(def.price or 0),
		formatMoney(player:getBankBalance())
	)

	local window = ModalWindow(MODAL_CONFIRM, "Altar de Imbuements", message)
	for index, line in ipairs(getRequiredItemLines(player, def)) do
		window:addChoice(index, line)
	end
	player:registerEvent("ImbuingModalWindow")
	addModalButton(window, 1, "Aceitar")
	addModalButton(window, 2, "Voltar")
	window:setDefaultEnterButton(1)
	window:setDefaultEscapeButton(2)
	window:sendToPlayer(player)
	return true
end

local function applySelectedImbuement(player)
	local session, item = validateSession(player)
	if not session or not session.def then
		return false
	end

	local def = session.def
	if item:hasImbuementType(def.imbuementType) or not item:canApplyImbuement(def.categoryId, def.baseId) then
		player:sendCancelMessage(RETURNVALUE_NOTPOSSIBLE)
		return sendSlotWindow(player)
	end

	if not hasRequiredItems(player, def) then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, getMissingItemsText(player, def))
		return sendConfirmWindow(player, session.choiceId or 1)
	end

	local cost = def.price or 0
	if cost > 0 and not player:hasTotalMoney(cost) then
		player:sendTextMessage(MESSAGE_STATUS_SMALL, "Você não possui ouro suficiente.")
		return sendConfirmWindow(player, session.choiceId or 1)
	end

	local imbuement = Imbuement(def.imbuementType, def.value, def.duration, def.decayType, def.baseId)
	if not item:addImbuement(imbuement) then
		player:sendTextMessage(MESSAGE_STATUS_SMALL, "Não foi possível aplicar o imbuement. Desequipe o item primeiro.")
		return sendSlotWindow(player)
	end

	for _, req in ipairs(def.items or {}) do
		player:removeItem(req.itemId, req.count, -1, true)
	end
	if cost > 0 then
		player:removeTotalMoney(cost)
	end

	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
	player:sendTextMessage(MESSAGE_STATUS_SMALL, "Imbuement aplicado.")
	if BattlePassSystem and BattlePassSystem.addProgress then
		BattlePassSystem.addProgress(player, "imbuement", 1)
	end
	session.def = nil
	session.definitions = nil
	session.choiceId = nil
	return sendSlotWindow(player)
end

local function sendClearWindow(player, slot)
	local session, item = validateSession(player)
	if not session then
		return false
	end

	local imbuement = getActiveImbuements(item)[slot]
	if not imbuement then
		return sendSlotWindow(player)
	end

	local def = getDefinitionByImbuement(imbuement)
	session.slot = slot
	local cost = def and def.removeCost or 0
	local message = string.format(
		"%s\nDuracao: %s\n\nCusto para remover: %s gold\nBanco: %s gold\n\nDeseja remover este imbuement?",
		getDefinitionName(def),
		getDurationText(imbuement:getDuration()),
		formatMoney(cost),
		formatMoney(player:getBankBalance())
	)

	local window = ModalWindow(MODAL_CLEAR, "Altar de Imbuements", message)
	player:registerEvent("ImbuingModalWindow")
	addModalButton(window, 1, "Remover")
	addModalButton(window, 2, "Voltar")
	window:setDefaultEnterButton(1)
	window:setDefaultEscapeButton(2)
	window:sendToPlayer(player)
	return true
end

local function clearSelectedImbuement(player)
	local session, item = validateSession(player)
	if not session or not session.slot then
		return false
	end

	local imbuement = getActiveImbuements(item)[session.slot]
	if not imbuement then
		return sendSlotWindow(player)
	end

	local def = getDefinitionByImbuement(imbuement)
	local cost = def and def.removeCost or 0
	if cost > 0 and not player:hasTotalMoney(cost) then
		player:sendTextMessage(MESSAGE_STATUS_SMALL, "Você não possui ouro suficiente.")
		return sendClearWindow(player, session.slot)
	end

	if not item:removeImbuement(imbuement) then
		player:sendTextMessage(MESSAGE_STATUS_SMALL, "Não foi possível remover o imbuement.")
		return sendSlotWindow(player)
	end
	if cost > 0 then
		player:removeTotalMoney(cost)
	end

	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_RED)
	player:sendTextMessage(MESSAGE_STATUS_SMALL, "Imbuement removido.")
	session.slot = nil
	return sendSlotWindow(player)
end

function ImbuingModal.openItem(player, item, sourcePosition, sourceThing)
	if not isOldDllClient(player) then
		return false
	end

	if not isEnabled() then
		player:sendTextMessage(MESSAGE_STATUS_SMALL, "O sistema de imbuement esta desativado.")
		return true
	end

	if not item or not itemIsInPlayerBackpack(player, item) then
		player:sendTextMessage(MESSAGE_STATUS_SMALL, "Use um item da sua mochila no altar de imbuement.")
		return true
	end

	if item:getImbuementSlots() <= 0 then
		player:sendTextMessage(MESSAGE_STATUS_SMALL, "Use no altar um item da mochila que possua slots de imbuement.")
		return true
	end

	sessions[player:getId()] = {
		item = item,
		sourcePosition = copyPosition(sourcePosition) or getThingPosition(sourceThing) or copyPosition(player:getPosition()),
		sourceInstanceId = sourceThing and getThingInstanceId(sourceThing) or (player.getInstanceId and player:getInstanceId() or 0)
	}
	return sendSlotWindow(player)
end

function ImbuingModal.openChoice(player, sourcePosition, sourceThing)
	if not isOldDllClient(player) then
		return false
	end

	if not isEnabled() then
		player:sendTextMessage(MESSAGE_STATUS_SMALL, "O sistema de imbuement esta desativado.")
		return true
	end

	sessions[player:getId()] = {
		sourcePosition = copyPosition(sourcePosition) or getThingPosition(sourceThing) or copyPosition(player:getPosition()),
		sourceInstanceId = sourceThing and getThingInstanceId(sourceThing) or (player.getInstanceId and player:getInstanceId() or 0)
	}
	return sendPickItemWindow(player)
end

function ImbuingModal.onModalWindow(player, modalWindowId, buttonId, choiceId)
	if not isOldDllClient(player) then
		clearSession(player)
		return true
	end

	if buttonId == 2 then
		if modalWindowId == MODAL_IMBUEMENT or modalWindowId == MODAL_CONFIRM or modalWindowId == MODAL_CLEAR then
			sendSlotWindow(player)
		else
			clearSession(player)
		end
		return true
	end

	if buttonId ~= 1 then
		return true
	end

	if modalWindowId == MODAL_SLOT then
		local session, item = validateSession(player)
		if not session then
			return true
		end

		local activeImbuement = getActiveImbuements(item)[choiceId]
		if activeImbuement then
			return sendClearWindow(player, choiceId)
		end
		return sendImbuementWindow(player, choiceId)
	elseif modalWindowId == MODAL_PICK_ITEM then
		local session = getSession(player)
		if not session or not session.pickItems then
			clearSession(player)
			return true
		end

		local item = session.pickItems[choiceId]
		local ok, slots = pcall(function()
			return item and item:getImbuementSlots()
		end)
		if not ok or not slots or slots <= 0 or not itemIsInPlayerBackpack(player, item) then
		player:sendTextMessage(MESSAGE_STATUS_SMALL, "Selecione na mochila um item com slots de imbuement.")
			return sendPickItemWindow(player)
		end

		session.item = item
		session.pickItems = nil
		return sendSlotWindow(player)
	elseif modalWindowId == MODAL_IMBUEMENT then
		local session = getSession(player)
		if session then
			session.choiceId = choiceId
		end
		return sendConfirmWindow(player, choiceId)
	elseif modalWindowId == MODAL_CONFIRM then
		return applySelectedImbuement(player)
	elseif modalWindowId == MODAL_CLEAR then
		return clearSelectedImbuement(player)
	end
	return true
end
