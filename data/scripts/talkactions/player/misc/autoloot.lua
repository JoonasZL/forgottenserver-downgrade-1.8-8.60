local LOOT_POUCH_ID = 23721

local function hasLootPouch(player)
	local backpack = player:getSlotItem(CONST_SLOT_BACKPACK)
	local container = backpack and backpack:getContainer()
	if not container then return false end
	if backpack:getId() == LOOT_POUCH_ID then return true end
	for _, item in ipairs(container:getItems(true)) do
		if item:getId() == LOOT_POUCH_ID then return true end
	end
	return false
end

local talkaction = TalkAction("/autoloot", "!autoloot")

function talkaction.onSay(player, words, param)
	param = param:gsub("^%s*(.-)%s*$", "%1"):lower()
	-- Handshake silencioso enviado somente pelo modulo Astra no login. Ele nao
	-- abre janelas, nao altera configuracao e mantem o guia normal nos demais
	-- clientes.
	if param == "astra" then
		AstraClientSessions = AstraClientSessions or {}
		AstraClientSessions[player:getId()] = true
		return false
	end
	-- O Astra recebe um painel proprio. Clientes comuns permanecem com o guia
	-- textual e com todos os comandos atuais, sem qualquer mudanca de fluxo.
	if AstraClientSessions and AstraClientSessions[player:getId()] and AutoLootSystem then
		return AutoLootSystem.execute(player, param)
	end

	-- Fallback de abertura: clientes comuns ignoram o opcode e continuam vendo
	-- exatamente o guia abaixo. O Astra recebe o mesmo guia primeiro e, 100 ms
	-- depois, abre seu painel local por cima, sem depender de marcador previo.
	-- Ao abrir, o modulo Astra se identifica e as proximas acoes passam a usar
	-- exclusivamente o painel.
	if param == "" and AutoLootSystem and player.sendExtendedOpcode then
		local playerId = player:getId()
		addEvent(function(id)
			local online = Player(id)
			if online then
				online:sendExtendedOpcode(AutoLootSystem.OPCODE, "open")
			end
		end, 100, playerId)
	end

	if param == "list" then
		player:sendAutoLootWindow()
		return false
	elseif param == "on" then
		player:setAutoLootEnabled(true)
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, "Auto Loot ativado.")
		return false
	elseif param == "off" then
		player:setAutoLootEnabled(false)
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, "Auto Loot desativado.")
		return false
	elseif param == "clear" then
		player:clearAutoLoot()
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, "Lista do Auto Loot apagada.")
		return false
	elseif param == "gold" then
		local enabled = not player:isAutoLootGoldEnabled()
		player:setAutoLootGold(enabled)
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, enabled and
			"Loot Bank ativado. Todas as moedas irao diretamente para o banco." or "Loot Bank desativado.")
		return false
	end

	local limitFree = configManager.getNumber(AUTOLOOT_MAXITEMS_FREE) > 0 and
		configManager.getNumber(AUTOLOOT_MAXITEMS_FREE) or 5
	local limitPremium = configManager.getNumber(AUTOLOOT_MAXITEMS_PREMIUM) > 0 and
		configManager.getNumber(AUTOLOOT_MAXITEMS_PREMIUM) or 10
	local usedSlots = player:getAutoLootItemCount()
	local pouchActive = hasLootPouch(player)
	local currentLimit = player:getAutoLootItemLimit()
	local extraSlots = math.min(2, math.max(0, player:getStorageValue(2999996))) * 15

	local text = "AUTO LOOT - GUIA RAPIDO\n\n" ..
		"Status: " .. (player:isAutoLootEnabled() and "Ativado" or "Desativado") .. "\n" ..
		"Loot Bank: " .. (player:isAutoLootGoldEnabled() and "Ativado" or "Desativado") .. "\n" ..
		"Loot Pouch: " .. (pouchActive and "Ativo (+5 slots e +25% loot)" or "Inativo") .. "\n\n" ..
		"COMANDOS\n" ..
		"!autoloot on/off\n" ..
		"!autoloot gold - ativa/desativa o Loot Bank\n" ..
		"!autoloot list - abre o editor de itens\n" ..
		"!autoloot clear - apaga a lista\n\n" ..
		"COMO ADICIONAR\n" ..
		"Escreva um item por linha no editor.\n" ..
		"Exemplo: magic plate armor\n" ..
		"Destino opcional: magic plate armor, backpack\n" ..
		"Use # no inicio para desativar uma linha.\n\n" ..
		"Itens salvos: " .. usedSlots .. " | Itens ativos: ate " .. currentLimit .. "\n" ..
		"Free Account: " .. limitFree .. " slots\n" ..
		"Premium Account: " .. limitPremium .. " slots\n" ..
		"Loot Pouch na backpack: +5 slots\n\n" ..
		"Extra Auto Loot Slots: +" .. extraSlots .. " slots permanentes\n\n" ..
		"LOOT POUCH\n" ..
		"Disponivel na Store, possui paginas de 60 slots sem limite efetivo e concede 25% de bonus de loot apenas contra monstros comuns."

	player:popupFYI(text)
	return false
end

talkaction:separator(" ")
talkaction:register()

-- Consultas exclusivas do painel Astra. Elas nao compartilham o comando
-- !autoloot, portanto nunca abrem o guia legado. O catalogo e preenchido
-- pelo carregador de cada arquivo em data/monsters durante o startup.
local function sendMonsterSearch(player, term)
	term = tostring(term or ""):gsub("^%s*(.-)%s*$", "%1"):lower()
	if #term < 2 then return false end
	if type(AutoLootMonsterCatalog) ~= "table" then
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_RED, "[Auto Loot] Catálogo de monstros ainda não foi carregado.")
		return false
	end
	local results = {}
	for _, monster in pairs(AutoLootMonsterCatalog) do
		local name = monster.name
		if name:lower():find(term, 1, true) then
			local outfit = monster.outfit
		local visual = ""
		if outfit and outfit.lookType and outfit.lookType > 0 then
			visual = string.format("~%d,%d,%d,%d,%d,%d", outfit.lookType, outfit.lookHead or 0,
				outfit.lookBody or 0, outfit.lookLegs or 0, outfit.lookFeet or 0, outfit.lookAddons or 0)
		end
		results[#results + 1] = name:gsub("[~\t|\r\n]", " ") .. visual
		end
	end
	table.sort(results, function(a, b) return a:lower() < b:lower() end)
	while #results > 60 do table.remove(results) end
	player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, "[Auto Loot] " .. #results .. " monstros encontrados.")
	return player:sendExtendedOpcode(228, "search|" .. table.concat(results, "\t"))
end

local function sendMonsterLoot(player, name)
	name = tostring(name or ""):gsub("^%s*(.-)%s*$", "%1")
	local monster = type(AutoLootMonsterCatalog) == "table" and AutoLootMonsterCatalog[name:lower()] or nil
	if not monster then return false end
	local loot = type(monster.loot) == "table" and monster.loot or {}
	local ids, seen = {}, {}
	local function append(list)
		for _, entry in pairs(list) do
			if type(entry) == "table" then
				local itemType = ItemType(entry.id or entry.name)
				local itemId = itemType and itemType:getId() or 0
				if itemId > 0 and not seen[itemId] then
					seen[itemId] = true
					local clientId = itemType:getClientId()
					if clientId > 0 then ids[#ids + 1] = itemId .. ":" .. clientId end
				end
				if entry.child then append(entry.child) end
				if entry.childLoot then append(entry.childLoot) end
			end
		end
	end
	append(loot)
	table.sort(ids)
	player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, "[Auto Loot] " .. #ids .. " loots encontrados para " .. name .. ".")
	return player:sendExtendedOpcode(228, "monster|" .. name:gsub("[|\r\n]", " ") .. "|" .. table.concat(ids, ","))
end

local searchAction = TalkAction("!alsearch")
function searchAction.onSay(player, words, param)
	sendMonsterSearch(player, param)
	-- Consulta interna do painel: envia a resposta pelo opcode, sem publicar
	-- "!alsearch ..." no Default.
	return false
end
searchAction:separator(" ")
searchAction:register()

local monsterAction = TalkAction("!almonster")
function monsterAction.onSay(player, words, param)
	sendMonsterLoot(player, param)
	return false
end
monsterAction:separator(" ")
monsterAction:register()

-- Resposta de estado do painel. Usa os mesmos dados internos que o loot do
-- personagem usa no core; nao sao slots locais de demonstracao.
local function sendPanelState(player)
	local free = configManager.getNumber(AUTOLOOT_MAXITEMS_FREE)
	local premium = configManager.getNumber(AUTOLOOT_MAXITEMS_PREMIUM)
	free = free > 0 and free or 5
	premium = premium > 0 and premium or 10
	local pouch = type(player.hasLootPouchInBackpack) == "function" and player:hasLootPouchInBackpack() or hasLootPouch(player)
	local limit = type(player.getAutoLootItemLimit) == "function" and player:getAutoLootItemLimit()
		or ((player:isPremium() and premium or free) + (pouch and 5 or 0))
	local entries = type(player.getAutoLootItems) == "function" and player:getAutoLootItems() or nil
	if type(entries) ~= "table" then
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_RED, "[Auto Loot] A lista de Auto Loot está indisponível. Informe a administração.")
		return false
	end
	local byId = {}
	for _, entry in ipairs(entries) do byId[entry.id] = entry end
	-- itemList e um map, portanto sua iteracao nao preserva a ordem. A ordem
	-- oficial do Auto Loot e o texto salvo pelo !autoloot list, que tambem e a
	-- ordem usada pelo core ao montar a lista ativa.
	local ordered, seen = {}, {}
	if type(player.getAutoLootText) == "function" then
		for line in tostring(player:getAutoLootText() or ""):gmatch("[^\r\n]+") do
			local name = line:gsub("^%s*#?%s*", ""):match("^(.-)%s*,") or line:gsub("^%s*#?%s*", "")
			local item = ItemType(name)
			local id = item and item:getId() or 0
			if id > 0 and byId[id] and not seen[id] then
				ordered[#ordered + 1], seen[id] = byId[id], true
			end
		end
	end
	for _, entry in ipairs(entries) do if not seen[entry.id] then ordered[#ordered + 1] = entry end end
	local data, active = {}, 0
	for _, entry in ipairs(ordered) do
		if entry.enabled then active = active + 1 end
		local itemType = ItemType(entry.id)
		local clientId = itemType and itemType:getClientId() or entry.id
		local destinationType = entry.destinationId and entry.destinationId > 0 and ItemType(entry.destinationId) or nil
		local destinationClientId = destinationType and destinationType:getClientId() or 0
		data[#data + 1] = string.format("%d,%d,%d,%d,%d,%s", entry.id, clientId, entry.enabled and 1 or 0,
			entry.destinationId or 0, destinationClientId, tostring(entry.destination or ""):gsub("[;,|\r\n]", " "))
	end
	return player:sendExtendedOpcode(228, string.format("state|%d|%d|%d|%d|%d|%d|%d|%d|%d||%s",
		player:isAutoLootEnabled() and 1 or 0, player:isAutoLootGoldEnabled() and 1 or 0,
		#data, active, limit, free, premium, pouch and 1 or 0, player:isPremium() and 1 or 0, table.concat(data, ";")))
end

local stateAction = TalkAction("!autolootstate")
function stateAction.onSay(player, words, param)
	sendPanelState(player)
	return false
end
stateAction:separator(" ")
stateAction:register()

-- Manipula exclusivamente o texto oficial lido/escrito pelo !autoloot list.
-- Nenhuma lista paralela e criada para o painel Astra.
local function mutateAutoLootText(player, callback)
	if type(player.getAutoLootText) ~= "function" or type(player.setAutoLootText) ~= "function" then return false end
	local output = {}
	for line in tostring(player:getAutoLootText() or ""):gmatch("[^\r\n]+") do
		local result = callback(line)
		if result ~= false then output[#output + 1] = result or line end
	end
	player:setAutoLootText(table.concat(output, "\n"))
	return true
end

local function uiAction(player, action, value)
	if action == "add" then
		local item = ItemType(value)
		if not item or item:getId() == 0 then return sendPanelState(player) end
		local current = tostring(player:getAutoLootText() or "")
		player:setAutoLootText(current == "" and value or current .. "\n" .. value)
	elseif action == "remove" then
		local id = tonumber(value)
		if id then mutateAutoLootText(player, function(line)
			local name = line:gsub("^%s*#?%s*", ""):match("^(.-)%s*,") or line:gsub("^%s*#?%s*", "")
			-- `matched and false or line` nunca retorna false em Lua; o `or`
			-- devolve line. Use um retorno explicito para remover a entrada.
			if ItemType(name):getId() == id then
				return false
			end
			return line
		end) end
	elseif action == "toggleitem" then
		local id = tonumber(value)
		if id then mutateAutoLootText(player, function(line)
			local clean = line:gsub("^%s*#%s*", "")
			local name = clean:match("^(.-)%s*,") or clean
			if ItemType(name):getId() ~= id then return line end
			return line:match("^%s*#") and clean or "#" .. line
		end) end
	elseif action == "destination" then
		local id, destination = value:match("^(%d+)|?(.*)$")
		id, destination = tonumber(id), tostring(destination or ""):gsub("^%s*(.-)%s*$", "%1")
		local destinationType = destination ~= "" and ItemType(destination) or nil
		if destination ~= "" and (not destinationType or destinationType:getId() == 0 or not destinationType:isContainer()) then
			return sendPanelState(player)
		end
		if id then mutateAutoLootText(player, function(line)
			local enabled = not line:match("^%s*#")
			local clean = line:gsub("^%s*#%s*", "")
			local name = clean:match("^(.-)%s*,") or clean
			if ItemType(name):getId() ~= id then return line end
			return (enabled and "" or "#") .. name .. (destination ~= "" and ", " .. destination or "")
		end) end
	elseif action == "clear" then player:clearAutoLoot()
	elseif action == "toggle" then player:setAutoLootEnabled(not player:isAutoLootEnabled())
	elseif action == "gold" then player:setAutoLootGold(not player:isAutoLootGoldEnabled()) end
	return sendPanelState(player)
end

-- Nao use prefixo !autoloot aqui: o parser de talkactions desta distribuicao
-- pode casar o comando legado antes do nome completo.
local uiActionTalk = TalkAction("!alui")
function uiActionTalk.onSay(player, words, param)
	local action, value = tostring(param or ""):match("^([^|]+)|?(.*)$")
	uiAction(player, (action or "refresh"):lower(), value or "")
	-- A acao ja respondeu pelo opcode 228; false impede o eco do comando no
	-- canal Default sem alterar a lista oficial de Auto Loot.
	return false
end
uiActionTalk:separator(" ")
uiActionTalk:register()

