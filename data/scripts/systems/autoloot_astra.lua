-- Painel Astra do Auto Loot. A logica de loot continua integralmente no servidor.
AutoLootSystem = AutoLootSystem or {}

AutoLootSystem.OPCODE = 228
AutoLootSystem.COOLDOWN_MS = 1000
AutoLootSystem.QUERY_COOLDOWN_MS = 500
AutoLootSystem.cooldowns = AutoLootSystem.cooldowns or {}
AutoLootSystem.searchCooldowns = AutoLootSystem.searchCooldowns or {}

local LOOT_POUCH_ID = 23721

local function callPlayer(player, method, ...)
	local fn = player[method]
	if type(fn) ~= "function" then return nil, false end
	local ok, result = pcall(fn, player, ...)
	return result, ok
end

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

local function limits(player)
	local free = configManager.getNumber(AUTOLOOT_MAXITEMS_FREE)
	local premium = configManager.getNumber(AUTOLOOT_MAXITEMS_PREMIUM)
	free = free > 0 and free or 5
	premium = premium > 0 and premium or 10
	-- A fonte do limite deve ser a mesma usada pelo core C++ no momento do loot.
	-- Assim Premium, Loot Pouch e futuras regras nunca ficam divergentes no painel.
	local pouch, pouchAvailable = callPlayer(player, "hasLootPouchInBackpack")
	if not pouchAvailable then pouch = hasLootPouch(player) end
	local nativeLimit, limitAvailable = callPlayer(player, "getAutoLootItemLimit")
	local limit = limitAvailable and nativeLimit or ((player:isPremium() and premium or free) + (pouch and 5 or 0))
	return free, premium, limit, pouch
end

local function getEntries(player)
	local entries, available = callPlayer(player, "getAutoLootItems")
	if available and type(entries) == "table" then
		return entries, true
	end

	-- Compatibilidade com o core anterior: a configuracao textual ja e a fonte
	-- persistida do Auto Loot. Assim a interface ainda consegue refletir os
	-- slots sem depender exclusivamente do novo metodo de leitura estruturada.
	local text, textAvailable = callPlayer(player, "getAutoLootText")
	if not textAvailable or type(text) ~= "string" then return {}, false end
	local parsed = {}
	for rawLine in text:gmatch("[^\r\n]+") do
		local line = rawLine
		line = line:gsub("^%s*(.-)%s*$", "%1")
		local enabled = line:sub(1, 1) ~= "#"
		if not enabled then line = line:sub(2):gsub("^%s*(.-)%s*$", "%1") end
		local name, destination = line:match("^(.-)%s*,%s*(.-)%s*$")
		name = name or line
		destination = destination or ""
		local itemType = ItemType(name)
		local itemId = itemType and itemType:getId() or 0
		if itemId > 0 then
			local destinationType = destination ~= "" and ItemType(destination) or nil
			parsed[#parsed + 1] = {
				id = itemId, name = name, enabled = enabled,
				destinationId = destinationType and destinationType:getId() or 0,
				destination = destination,
			}
		end
	end
	return parsed, true
end

-- itemList e um map no core e, por isso, sua iteracao e ordenada por id e nao
-- pela sequencia do editor !autoloot list. O texto e a fonte persistida da
-- ordem; o map confirma quais entradas o core realmente aceitou.
local function getOrderedEntries(player)
	local entries, available = getEntries(player)
	if not available then return entries, false end
	local byId, ordered, seen = {}, {}, {}
	for _, entry in ipairs(entries) do byId[entry.id] = entry end
	local text = player:getAutoLootText() or ""
	for line in tostring(text):gmatch("[^\r\n]+") do
		local clean = line:gsub("^%s*#?%s*", "")
		local name = clean:match("^(.-)%s*,") or clean
		local itemType = ItemType(name)
		local itemId = itemType and itemType:getId() or 0
		if itemId > 0 and byId[itemId] and not seen[itemId] then
			ordered[#ordered + 1], seen[itemId] = byId[itemId], true
		end
	end
	for _, entry in ipairs(entries) do
		if not seen[entry.id] then ordered[#ordered + 1] = entry end
	end
	return ordered, true
end

local function sendState(player, message)
	if not player.sendExtendedOpcode then return end
	local free, premium, limit, pouch = limits(player)
	message = tostring(message or ""):gsub("[|\r\n]", " ")
	local entries = {}
	local active = 0
	local playerEntries, entriesAvailable = getOrderedEntries(player)
	for _, entry in ipairs(playerEntries) do
		if entry.enabled then active = active + 1 end
		local destination = tostring(entry.destination or ""):gsub("[;,|\r\n]", " ")
		local clientId = ItemType(entry.id):getClientId()
		entries[#entries + 1] = string.format("%d,%d,%d,%d,%s", entry.id, clientId, entry.enabled and 1 or 0, entry.destinationId, destination)
	end
	if not entriesAvailable then message = "Servidor sem suporte para ler a lista. Recompile e reinicie a VPS." end
	player:sendExtendedOpcode(AutoLootSystem.OPCODE, string.format("state|%d|%d|%d|%d|%d|%d|%d|%d|%d|%s|%s",
		player:isAutoLootEnabled() and 1 or 0,
		player:isAutoLootGoldEnabled() and 1 or 0,
		player:getAutoLootItemCount(), active, limit, free, premium, pouch and 1 or 0, player:isPremium() and 1 or 0, message, table.concat(entries, ";")))
end

local function saveEntries(player, mutate)
	local lines = {}
	local playerEntries, entriesAvailable = getOrderedEntries(player)
	if not entriesAvailable then return false end
	for _, entry in ipairs(playerEntries) do
		local changed = mutate(entry)
		if changed == nil then changed = entry end
		if changed ~= false then
			local line = (changed.enabled and "" or "#") .. changed.name
			if changed.destination and changed.destination ~= "" then line = line .. ", " .. changed.destination end
			lines[#lines + 1] = line
		end
	end
	player:setAutoLootText(table.concat(lines, "\n"))
	return true
end

local function notify(player, message)
	player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, "[Auto Loot] " .. message)
	sendState(player, message)
	return false
end

local function isOnCooldown(player)
	local now = os.mtime and os.mtime() or (os.time() * 1000)
	local key = player:getGuid()
	if (AutoLootSystem.cooldowns[key] or 0) > now then return true end
	AutoLootSystem.cooldowns[key] = now + AutoLootSystem.COOLDOWN_MS
	return false
end

-- Protocolo estruturado do painel Astra. Ele segue a mesma separacao usada
-- pelo cliente de referencia: estado, busca de monstro e loot sao respostas
-- distintas e correlacionadas pelo rid enviado pelo cliente.
local function jsonReply(player, payload)
	return player:sendExtendedOpcode(AutoLootSystem.OPCODE, json.encode(payload))
end

local function itemVisual(itemId)
	local itemType = ItemType(itemId)
	if not itemType or itemType:getId() == 0 then return 0, "" end
	return itemType:getClientId() or 0, itemType:getName() or ""
end

local function jsonSlots(player)
	local _, _, limit = limits(player)
	local entries = getOrderedEntries(player)
	local slots, active = {}, 0
	for index = 1, 50 do
		local entry = entries[index]
		local serverId = entry and entry.id or 0
		local clientId, defaultName = serverId > 0 and itemVisual(serverId) or 0, ""
		if entry and entry.enabled and index <= limit then active = active + 1 end
		slots[index] = {
			slot = index, serverId = serverId, clientId = clientId,
			name = entry and (entry.name or defaultName) or "",
			enabled = entry and entry.enabled or false,
			eligible = index <= limit,
		}
	end
	return slots, #entries, active, limit
end

local function jsonState(player, request, message, ok)
	local slots, saved, active, capacity = jsonSlots(player)
	return jsonReply(player, {
		v = 1, a = "snapshot", rid = tonumber(request.rid) or 0,
		session = tonumber(request.session) or 0, ok = ok ~= false,
		message = message or "", itemsOn = player:isAutoLootEnabled(),
		goldOn = player:isAutoLootGoldEnabled(), capacity = capacity,
		saved = saved, active = active, slots = slots,
	})
end

local function jsonMonsterSearch(player, request)
	local term = tostring(request.term or ""):lower():gsub("^%s*(.-)%s*$", "%1")
	local offset = math.max(0, tonumber(request.offset) or 0)
	if term == "" then
		return jsonReply(player, {v = 1, a = "monsterSearch", rid = request.rid, session = request.session,
			ok = true, term = term, offset = offset, total = 0, results = {}})
	end
	if type(getMonsterTypesMatching) ~= "function" then
		return jsonReply(player, {v = 1, a = "monsterSearch", rid = request.rid, session = request.session,
			ok = false, code = "catalogmissing", message = "A VPS precisa usar o servidor recompilado.", term = term, offset = offset, total = 0, results = {}})
	end
	local valid, names = pcall(getMonsterTypesMatching, term, 200)
	if not valid or type(names) ~= "table" then
		return jsonReply(player, {v = 1, a = "monsterSearch", rid = request.rid, session = request.session,
			ok = false, code = "searchfailed", message = "Falha ao consultar monstros na VPS.", term = term, offset = offset, total = 0, results = {}})
	end
	local results, last = {}, math.min(#names, offset + 40)
	for index = offset + 1, last do
		local name = names[index]
		local monster = MonsterType(name)
		local outfit = monster and monster:outfit() or {}
		results[#results + 1] = {name = name, lookup = name, outfit = outfit}
	end
	return jsonReply(player, {v = 1, a = "monsterSearch", rid = request.rid, session = request.session,
		ok = true, term = term, offset = offset, total = #names, results = results})
end

local function jsonMonsterInfo(player, request)
	local lookup = tostring(request.monster or "")
	local offset = math.max(0, tonumber(request.offset) or 0)
	local monster = MonsterType(lookup)
	if not monster then
		return jsonReply(player, {v = 1, a = "monsterInfo", rid = request.rid, session = request.session,
			ok = false, code = "invalidmonster", message = "Monstro não encontrado.", offset = offset, total = 0, items = {}})
	end
	local valid, loot = pcall(function() return monster:getLoot() end)
	if not valid or type(loot) ~= "table" then loot = {} end
	local all, seen = {}, {}
	local function append(list)
		for _, entry in pairs(list) do
			if entry.itemId and not seen[entry.itemId] then
				seen[entry.itemId] = true
				local clientId, name = itemVisual(entry.itemId)
				if clientId > 0 then all[#all + 1] = {serverId = entry.itemId, clientId = clientId, name = name, addable = true} end
			end
			if entry.childLoot then append(entry.childLoot) end
		end
	end
	append(loot)
	local items, last = {}, math.min(#all, offset + 40)
	for index = offset + 1, last do items[#items + 1] = all[index] end
	local outfit = monster:outfit() or {}
	return jsonReply(player, {v = 1, a = "monsterInfo", rid = request.rid, session = request.session,
		ok = true, offset = offset, total = #all, monster = {name = lookup, lookup = lookup, outfit = outfit}, items = items})
end

local function jsonAddLoot(player, request)
	if isOnCooldown(player) then return jsonState(player, request, "Aguarde 1 segundo antes de alterar o Auto Loot.", false) end
	local name = tostring(request.name or ""):gsub("^%s*(.-)%s*$", "%1")
	local itemType = ItemType(name)
	if name == "" or not itemType or itemType:getId() == 0 then
		return jsonState(player, request, "Item invalido.", false)
	end
	local entries, available = getOrderedEntries(player)
	if not available then return jsonState(player, request, "Servidor sem suporte para salvar a lista.", false) end
	for _, entry in ipairs(entries) do
		if entry.id == itemType:getId() then return jsonState(player, request, "Este item ja esta registrado.", false) end
	end
	if #entries >= 50 then return jsonState(player, request, "A lista ja possui 50 itens salvos.", false) end
	local lines = {}
	for _, entry in ipairs(entries) do
		local line = (entry.enabled and "" or "#") .. entry.name
		if entry.destination and entry.destination ~= "" then line = line .. ", " .. entry.destination end
		lines[#lines + 1] = line
	end
	-- O drop em qualquer slot sempre acrescenta ao fim da lista oficial.
	-- A posicao visual jamais e uma posicao persistida.
	table.insert(lines, name)
	player:setAutoLootText(table.concat(lines, "\n"))
	return jsonState(player, request, "Item adicionado.", true)
end

function AutoLootSystem.handleJson(player, request)
	if type(request) ~= "table" or request.v ~= 1 or type(request.a) ~= "string" then return false end
	local action = request.a
	if action == "hello" or action == "open" or action == "refresh" then
		return jsonState(player, request, "", true)
	elseif action == "monsterSearch" then
		return jsonMonsterSearch(player, request)
	elseif action == "monsterInfo" then
		return jsonMonsterInfo(player, request)
	elseif action == "addLoot" then
		return jsonAddLoot(player, request)
	end
	return jsonState(player, request, "Acao invalida.", false)
end

function AutoLootSystem.execute(player, command, skipCooldown)
	command = tostring(command or ""):gsub("^%s*(.-)%s*$", "%1"):lower()
	-- Abrir/consultar o painel nao altera o personagem e nao deve bloquear a
	-- primeira acao valida feita nele. O delay permanece em toda mutacao.
	if command ~= "" and command ~= "open" and command ~= "refresh" and not skipCooldown and isOnCooldown(player) then
		return notify(player, "Aguarde 1 segundo antes de alterar o Auto Loot novamente.")
	end

	if command == "" or command == "open" then
		sendState(player, "Painel atualizado.")
		player:sendExtendedOpcode(AutoLootSystem.OPCODE, "open")
		return false
	elseif command == "refresh" then
		sendState(player, "Painel atualizado.")
		return false
	elseif command == "list" then
		player:sendAutoLootWindow()
		return notify(player, "Editor de itens aberto.")
	elseif command == "on" then
		player:setAutoLootEnabled(true)
		return notify(player, "Coleta automatica ativada.")
	elseif command == "off" then
		player:setAutoLootEnabled(false)
		return notify(player, "Coleta automatica desativada.")
	elseif command == "toggle" then
		player:setAutoLootEnabled(not player:isAutoLootEnabled())
		return notify(player, player:isAutoLootEnabled() and "Coleta automatica ativada." or "Coleta automatica desativada.")
	elseif command == "gold" then
		local enabled = not player:isAutoLootGoldEnabled()
		player:setAutoLootGold(enabled)
		return notify(player, enabled and "Loot Bank ativado." or "Loot Bank desativado.")
	elseif command == "clear" then
		player:clearAutoLoot()
		return notify(player, "Lista do Auto Loot apagada.")
	end

	return notify(player, "Use os botoes do painel para configurar o Auto Loot.")
end

local spanishCountries = {ar=true, bo=true, cl=true, co=true, cr=true, cu=true, ["do"]=true,
	ec=true, es=true, gq=true, gt=true, hn=true, mx=true, ni=true, pa=true, pe=true,
	pr=true, py=true, sv=true, uy=true, ve=true}

local function autolootLanguage(player)
	local row = db.storeQuery("SELECT `country` FROM `accounts` WHERE `id` = " .. player:getAccountId())
	if not row then return "pt" end
	local country = result.getString(row, "country"):lower():match("^%s*(%a%a)%s*$")
	result.free(row)
	if not country or country == "br" or country == "pt" or country == "ao" or country == "mz" then return "pt" end
	if country == "pl" then return "pl" end
	if spanishCountries[country] then return "es" end
	return "en"
end

local defaultsLogin = CreatureEvent("BaiakAutoLootFirstLogin")
function defaultsLogin.onLogin(player)
	if player:getLastLoginSaved() <= 0 then
		player:setAutoLootEnabled(true)
		player:setAutoLootGold(true)
	end
	return true
end
defaultsLogin:register()

function AutoLootSystem.handleOpcode(player, buffer)
	-- Se este opcode chegou, ele veio do painel Astra. Marcar a sessao aqui
	-- evita que busca/addicao sejam descartadas por uma corrida no login.
	AstraClientSessions = AstraClientSessions or {}
	AstraClientSessions[player:getId()] = true
	local action, value = tostring(buffer or ""):match("^([^|]+)|?(.*)$")
	action = (action or ""):lower()
	if action == "search" or action == "monster" then
		local now = os.mtime and os.mtime() or (os.time() * 1000)
		local key = player:getGuid() .. ":" .. action
		if (AutoLootSystem.searchCooldowns[key] or 0) > now then return false end
		AutoLootSystem.searchCooldowns[key] = now + AutoLootSystem.QUERY_COOLDOWN_MS
	elseif isOnCooldown(player) then
		return notify(player, "Aguarde 1 segundo antes de alterar o Auto Loot novamente.")
	end
	if action == "refresh" then
		player:sendExtendedOpcode(AutoLootSystem.OPCODE, "locale|" .. autolootLanguage(player))
		return AutoLootSystem.execute(player, "refresh", true)
	elseif action == "toggle" or action == "gold" or action == "list" or action == "clear" then
		return AutoLootSystem.execute(player, action, true)
	elseif action == "add" then
		value = value:gsub("^%s*(.-)%s*$", "%1")
		if value == "" then return notify(player, "Informe o nome do item.") end
		local oldCount = player:getAutoLootItemCount()
		local text = player:getAutoLootText()
		player:setAutoLootText(text == "" and value or text .. "\n" .. value)
		return notify(player, player:getAutoLootItemCount() > oldCount and "Item adicionado." or "Item invalido, repetido ou limite atingido.")
	elseif action == "remove" then
		local id = tonumber(value)
		if not id then return notify(player, "Selecione um item valido.") end
		if not saveEntries(player, function(entry) return entry.id == id and false or entry end) then
			return notify(player, "Servidor sem suporte atualizado para editar a lista visual.")
		end
		return notify(player, "Item removido da lista.")
	elseif action == "toggleitem" then
		local id = tonumber(value)
		if not id then return notify(player, "Selecione um item valido.") end
		if not saveEntries(player, function(entry)
			if entry.id == id then entry.enabled = not entry.enabled end
			return entry
		end) then return notify(player, "Servidor sem suporte atualizado para editar a lista visual.") end
		return notify(player, "Estado do item atualizado.")
	elseif action == "destination" then
		local id, destination = value:match("^(%d+)|?(.*)$")
		id = tonumber(id)
		destination = tostring(destination or ""):gsub("^%s*(.-)%s*$", "%1")
		if not id then return notify(player, "Selecione um item valido.") end
		if destination ~= "" and ItemType(destination):getId() == 0 then
			return notify(player, "Backpack invalida. Informe o nome exato do item.")
		end
		if not saveEntries(player, function(entry)
			if entry.id == id then entry.destination = destination end
			return entry
		end) then return notify(player, "Servidor sem suporte atualizado para editar a lista visual.") end
		return notify(player, destination == "" and "Destino restaurado para a backpack principal." or "Backpack de destino atualizada.")
	elseif action == "search" then
		-- Diagnostico temporario: confirma pelo canal normal que o opcode do
		-- cliente realmente chegou a esta rotina, independente da resposta UI.
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, "[Auto Loot] Consulta de monstro recebida: " .. value)
		-- Esta funcao e registrada pelo core. Nunca deixe uma VPS que ainda
		-- esta com o binario anterior falhar em silencio e deixar o painel vazio.
		if type(getMonsterTypesMatching) ~= "function" then
			print("[Auto Loot] Busca de monstros indisponivel: a VPS precisa iniciar o binario recompilado.")
			return player:sendExtendedOpcode(AutoLootSystem.OPCODE, "searcherror|Servidor sem catalogo de monstros. Recompile e reinicie a VPS.")
		end
		local ok, names = pcall(getMonsterTypesMatching, value:lower())
		if not ok or type(names) ~= "table" then
			print("[Auto Loot] Falha ao consultar monstros: " .. tostring(names))
			return player:sendExtendedOpcode(AutoLootSystem.OPCODE, "searcherror|Falha ao consultar o catalogo de monstros. Veja o console da VPS.")
		end
		local results = {}
		for _, name in ipairs(names) do
			local monster = MonsterType(name)
			local outfit = monster and monster:outfit() or nil
			local visual = ""
			if outfit and outfit.lookType and outfit.lookType > 0 then
				visual = string.format("~%d,%d,%d,%d,%d,%d", outfit.lookType, outfit.lookHead or 0,
					outfit.lookBody or 0, outfit.lookLegs or 0, outfit.lookFeet or 0, outfit.lookAddons or 0)
			end
			results[#results + 1] = name:gsub("[~\t|\r\n]", " ") .. visual
		end
		return player:sendExtendedOpcode(AutoLootSystem.OPCODE, "search|" .. table.concat(results, "\t"))
	elseif action == "monster" then
		local mType = MonsterType(value)
		if not mType then return notify(player, "Monstro não encontrado.") end
		local items = {}
		local seen = {}
		local function appendLoot(lootList)
			for _, loot in pairs(lootList) do
				if loot.itemId and not seen[loot.itemId] then
					seen[loot.itemId] = true
					local clientId = ItemType(loot.itemId):getClientId()
					if clientId > 0 then items[#items + 1] = loot.itemId .. ":" .. clientId end
				end
				if loot.childLoot then appendLoot(loot.childLoot) end
			end
		end
		-- Nunca deixe o cliente preso em "Carregando loot": mesmo que uma
		-- definicao de monstro esteja corrompida, responda com uma lista vazia.
		local ok, lootList = pcall(function() return mType:getLoot() end)
		if not ok or type(lootList) ~= "table" then
			lootList = {}
			print("[Auto Loot] Nao foi possivel ler o loot de " .. value .. ".")
		end
		appendLoot(lootList)
		return player:sendExtendedOpcode(AutoLootSystem.OPCODE, "monster|" .. value .. "|" .. table.concat(items, ","))
	end
	return AutoLootSystem.execute(player, "refresh", true)
end
