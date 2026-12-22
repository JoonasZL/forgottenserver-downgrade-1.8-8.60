local botCommand = TalkAction("/bot")

local BOT_MODAL_EVENT = "ServerPlayerBotsModal"
local BOT_MAIN_MODAL = 96020
local BOT_ROUTE_MODAL = 96021
local BOT_ACTION_MODAL = 96022
local BUTTON_ACTIVATE = 10
local BUTTON_DEACTIVATE = 11
local BUTTON_PAUSE = 12
local BUTTON_RESUME = 13
local BUTTON_ROUTES = 14
local BUTTON_CLOSE = 15
local BUTTON_LOGIN_OFFLINE_DATABASE = 16
local BUTTON_MORE_ACTIONS = 17
local BUTTON_EXECUTE_ACTION = 18
local BUTTON_APPLY_ROUTE = 20
local BUTTON_BACK = 21

local modalState = {}

local function botStatus()
	return ("%d/%d bots com IA online"):format(Game.getServerBotCount(), ServerPlayerBots.getLimit())
end

local function sendLines(player, lines)
	for _, line in ipairs(lines) do
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, line)
	end
end

local function sendResult(player, success, message)
	if success then
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, message)
	else
		player:sendCancelMessage(message)
	end
end

local function executeForTarget(player, target, singleCallback, allCallback, summary)
	if target == "all" then
		local changed, messages = allCallback()
		sendLines(player, messages)
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, summary:format(changed))
		return
	end

	local success, message = singleCallback(target)
	sendResult(player, success, message)
end

local openBotMainModal

local function openBotRouteModal(player, target)
	local routes = ServerPlayerBots.getMenuRoutes()
	local choices = {}
	local window = ModalWindow(
		BOT_ROUTE_MODAL,
		"Rotas dos Bots",
		("Selecione a rota para %s. Castle Arena fica disponivel somente durante o evento."):format(
			target == "all" and "todos os bots" or ("o bot " .. target)
		)
	)

	for choiceId, route in ipairs(routes) do
		choices[choiceId] = route.key
		window:addChoice(choiceId, route.label)
	end

	window:addButton(BUTTON_APPLY_ROUTE, "Aplicar")
	window:addButton(BUTTON_BACK, "Voltar")
	window:setDefaultEnterButton(BUTTON_APPLY_ROUTE)
	window:setDefaultEscapeButton(BUTTON_BACK)
	window:setPriority(false)
	modalState[player:getId()] = { id = BOT_ROUTE_MODAL, target = target, routeChoices = choices }
	player:registerEvent(BOT_MODAL_EVENT)
	window:sendToPlayer(player)
end

local function openBotActionModal(player, target)
	local window = ModalWindow(BOT_ACTION_MODAL, "Acoes dos Bots", "Escolha a acao e confirme.")
	local actions = {
		{ BUTTON_PAUSE, "Pausar rota" },
		{ BUTTON_RESUME, "Retomar rota" },
		{ BUTTON_ROUTES, "Selecionar rota" },
		{ BUTTON_LOGIN_OFFLINE_DATABASE, "Logar 20 offline do banco" },
	}
	local choices = {}
	for _, action in ipairs(actions) do
		choices[action[1]] = true
		window:addChoice(action[1], action[2])
	end
	window:addButton(BUTTON_EXECUTE_ACTION, "Executar")
	window:addButton(BUTTON_BACK, "Voltar")
	window:setDefaultEnterButton(BUTTON_EXECUTE_ACTION)
	window:setDefaultEscapeButton(BUTTON_BACK)
	window:setPriority(false)
	modalState[player:getId()] = { id = BOT_ACTION_MODAL, target = target, actionChoices = choices }
	window:sendToPlayer(player)
end

openBotMainModal = function(player, page)
	local bots, currentPage, pageCount = ServerPlayerBots.getMenuBots(page)
	local choices = { [1] = "all" }
	local window = ModalWindow(
		BOT_MAIN_MODAL,
		"Controle dos Bots",
		botStatus() .. ("\nPagina %d de %d"):format(currentPage, pageCount)
	)

	window:addChoice(1, "Todos os bots")
	for index, bot in ipairs(bots) do
		local choiceId = index + 1
		choices[choiceId] = bot.identifier
		window:addChoice(choiceId, bot.label)
	end
	local navigation = {}
	if currentPage > 1 then
		local id = #choices + 1
		navigation[id] = currentPage - 1
		window:addChoice(id, "Pagina anterior")
	end
	if currentPage < pageCount then
		local id = #choices + (currentPage > 1 and 2 or 1)
		navigation[id] = currentPage + 1
		window:addChoice(id, "Proxima pagina")
	end

	window:addButton(BUTTON_ACTIVATE, "Ativar")
	window:addButton(BUTTON_DEACTIVATE, "Desativar")
	-- The CIP modal packet accepts at most four buttons.
	window:addButton(BUTTON_MORE_ACTIONS, "Mais acoes")
	window:addButton(BUTTON_CLOSE, "Fechar")
	window:setDefaultEnterButton(BUTTON_ACTIVATE)
	window:setDefaultEscapeButton(BUTTON_CLOSE)
	window:setPriority(false)
	modalState[player:getId()] = { id = BOT_MAIN_MODAL, botChoices = choices, navigation = navigation, page = currentPage }
	player:registerEvent(BOT_MODAL_EVENT)
	window:sendToPlayer(player)
end

local botModalEvent = CreatureEvent(BOT_MODAL_EVENT)

function botModalEvent.onModalWindow(player, modalWindowId, buttonId, choiceId)
	if modalWindowId ~= BOT_MAIN_MODAL and modalWindowId ~= BOT_ROUTE_MODAL and modalWindowId ~= BOT_ACTION_MODAL then
		return true
	end

	local state = modalState[player:getId()]
	if not state or state.id ~= modalWindowId then
		player:sendCancelMessage("O menu dos bots expirou. Use /bot menu para abrir novamente.")
		return true
	end

	if modalWindowId == BOT_ROUTE_MODAL then
		if buttonId == BUTTON_BACK then
			openBotMainModal(player)
			return true
		end
		if buttonId ~= BUTTON_APPLY_ROUTE then
			modalState[player:getId()] = nil
			return true
		end

		local routeName = state.routeChoices and state.routeChoices[choiceId]
		if not routeName then
			player:sendCancelMessage("Selecione uma rota valida.")
			openBotRouteModal(player, state.target)
			return true
		end

		executeForTarget(
			player,
			state.target,
			function(target) return ServerPlayerBots.setRouteByIdentifier(target, routeName) end,
			function() return ServerPlayerBots.setRouteAll(routeName) end,
			"Rota alterada para %d bot(s)."
		)
		openBotMainModal(player)
		return true
	end

	if buttonId == BUTTON_CLOSE then
		modalState[player:getId()] = nil
		return true
	end

	local target
	if modalWindowId == BOT_ACTION_MODAL then
		if buttonId == BUTTON_BACK then
			openBotMainModal(player)
			return true
		end
		if buttonId ~= BUTTON_EXECUTE_ACTION or not state.actionChoices[choiceId] then
			player:sendCancelMessage("Selecione uma acao valida.")
			openBotActionModal(player, state.target)
			return true
		end
		target = state.target
		buttonId = choiceId
	else
		local page = state.navigation[choiceId]
		if page then
			openBotMainModal(player, page)
			return true
		end
		target = state.botChoices[choiceId]
	end
	if not target then
		player:sendCancelMessage("Selecione um bot ou a opcao Todos os bots.")
		openBotMainModal(player)
		return true
	end

	if buttonId == BUTTON_MORE_ACTIONS then
		openBotActionModal(player, target)
		return true
	elseif buttonId == BUTTON_ROUTES then
		openBotRouteModal(player, target)
		return true
	elseif buttonId == BUTTON_LOGIN_OFFLINE_DATABASE then
		local queued, message = ServerPlayerBots.queueOfflineBots(player:getId())
		sendResult(player, queued, message)
	elseif buttonId == BUTTON_ACTIVATE then
		executeForTarget(
			player, target,
			function(identifier) return ServerPlayerBots.login(tonumber(identifier)) end,
			function() return ServerPlayerBots.loginAll(player:getId()) end,
			"%d novo(s) bot(s) foram ativados."
		)
	elseif buttonId == BUTTON_DEACTIVATE then
		executeForTarget(
			player, target,
			function(identifier) return ServerPlayerBots.logoutByIdentifier(identifier) end,
			function() return ServerPlayerBots.logoutAll() end,
			"%d bot(s) foram desativados."
		)
	elseif buttonId == BUTTON_PAUSE then
		executeForTarget(
			player, target,
			function(identifier) return ServerPlayerBots.setPausedByIdentifier(identifier, true) end,
			function() return ServerPlayerBots.setPausedAll(true) end,
			"Rota pausada para %d bot(s)."
		)
	elseif buttonId == BUTTON_RESUME then
		executeForTarget(
			player, target,
			function(identifier) return ServerPlayerBots.setPausedByIdentifier(identifier, false) end,
			function() return ServerPlayerBots.setPausedAll(false) end,
			"Rota retomada para %d bot(s)."
		)
	else
		player:sendCancelMessage("Opcao invalida no menu dos bots.")
	end

	openBotMainModal(player, state.page)
	return true
end

botModalEvent:register()

function botCommand.onSay(player, words, param)
	if not ServerPlayerBots then
		player:sendCancelMessage("O controlador dos bots não está carregado.")
		return false
	end

	local rawOption = tostring(param or ""):gsub("^%s*(.-)%s*$", "%1")
	local option = rawOption:lower()
	if option == "aqui" or option:match("^aqui%s") then
		local count = tonumber(option:match("^aqui%s+(%d+)$"))
		local success, message = ServerPlayerBots.patrolHere(player, count)
		sendResult(player, success, message)
		return false
	end
	if option == "status" then
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, botStatus())
		return false
	end
	if option == "" or option == "menu" then
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, botStatus())
		openBotMainModal(player)
		return false
	end
	local page = option:match("^list%s+(%d+)$")
	if option == "list" or page then
		local lines, currentPage, pageCount = ServerPlayerBots.getList(tonumber(page))
		sendLines(player, lines)
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, ("Pagina %d de %d."):format(currentPage, pageCount))
		return false
	end

	if option == "routes" then
		sendLines(player, ServerPlayerBots.getRoutes())
		return false
	end

	if option == "cache" then
		local message = ServerPlayerBots.rebuildNavigationCache()
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, message)
		return false
	end

	local pauseTarget = rawOption:match("^[Pp][Aa][Uu][Ss][Ee]%s+(.+)$")
	local paused = pauseTarget ~= nil
	if not pauseTarget then
		pauseTarget = rawOption:match("^[Rr][Ee][Ss][Uu][Mm][Ee]%s+(.+)$")
	end
	if pauseTarget then
		pauseTarget = pauseTarget:gsub("^%s*(.-)%s*$", "%1")
		if pauseTarget:lower() == "all" then
			local changed, messages = ServerPlayerBots.setPausedAll(paused)
			sendLines(player, messages)
			player:sendTextMessage(
				MESSAGE_STATUS_CONSOLE_BLUE,
				("Rota %s para %d bot(s)."):format(paused and "pausada" or "retomada", changed)
			)
			return false
		end

		local success, message = ServerPlayerBots.setPausedByIdentifier(pauseTarget, paused)
		sendResult(player, success, message)
		return false
	end

	local offTarget = option == "off" and "all" or rawOption:match("^[Oo][Ff][Ff]%s+(.+)$")
	if offTarget then
		if offTarget:lower() == "all" then
			local loggedOut, messages = ServerPlayerBots.logoutAll()
			sendLines(player, messages)
			player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, ("%d bot(s) retornaram ao templo e foram desligados."):format(loggedOut))
			return false
		end

		local success, message = ServerPlayerBots.logoutByIdentifier(offTarget)
		sendResult(player, success, message)
		return false
	end

	local routeArguments = rawOption:match("^[Rr][Oo][Uu][Tt][Ee]%s+(.+)$")
	if routeArguments then
		local target, routeName = routeArguments:match("^%s*([^,]+)%s*,%s*(.-)%s*$")
		if not target or routeName == "" then
			player:sendCancelMessage("Uso: /bot route <numero|nome|all>, <nome da rota>.")
			return false
		end

		target = target:gsub("^%s*(.-)%s*$", "%1")
		if target:lower() == "all" then
			local changed, messages = ServerPlayerBots.setRouteAll(routeName)
			sendLines(player, messages)
			player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, ("Rota alterada para %d bot(s)."):format(changed))
			return false
		end

		local success, message = ServerPlayerBots.setRouteByIdentifier(target, routeName)
		sendResult(player, success, message)
		return false
	end

	if option == "all" then
		local logged, messages = ServerPlayerBots.loginAll(player:getId())
		sendLines(player, messages)
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, ("%d novo(s) bot(s) foram logados."):format(logged))
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, botStatus())
		return false
	end

	local offlineTarget = option:match("^offline%s+(%d+)$") or option:match("^database%s+(%d+)$")
	if option == "offline" or option == "database" or offlineTarget then
		local queued, message = ServerPlayerBots.queueOfflineBots(player:getId(), tonumber(offlineTarget))
		sendResult(player, queued, message)
		return false
	end

	local number = tonumber(option)
	local success, message
	if number and number % 1 == 0 then
		success, message = ServerPlayerBots.login(number)
	else
		success, message = ServerPlayerBots.loginByName(rawOption)
	end
	sendResult(player, success, message)
	return false
end

botCommand:separator(" ")
botCommand:accountType(6)
botCommand:access(true)
botCommand:register()
