-- Auto Sell uses the existing Auto Loot slots. It never keeps a second loot list.
local UNLOCK_STORAGE = 2999999
local EXPIRES_STORAGE = 2999997
local PAUSED_STORAGE = 2999995
local MAX_AUTO_LOOT_TEXT = 4096

local function accessStatus(player)
	if player:getStorageValue(UNLOCK_STORAGE) == 1 then return true, "Permanente" end
	local remaining = player:getStorageValue(EXPIRES_STORAGE) - os.time()
	if remaining > 0 then return true, string.format("%d h %d min restantes", math.floor(remaining / 3600), math.floor(remaining % 3600 / 60)) end
	return false, "Inativo"
end

local function tell(player, message)
	player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, "[Auto Sell] " .. message)
	return false
end

local function trim(value)
	return value:gsub("^%s*(.-)%s*$", "%1")
end

local function listedItems(player)
	local result = {}
	for _, entry in ipairs(player:getAutoLootItems() or {}) do
		result[entry.id] = entry
	end
	return result
end

local function sellableType(name)
	if type(name) ~= "string" and type(name) ~= "number" then return nil end
	local itemType = ItemType(name)
	if not itemType or itemType:getId() == 0 or itemType:getSellPrice() <= 0 or itemType:isContainer() or itemType:isFluidContainer()
		or not itemType:isMovable() or not itemType:isPickupable() or itemType:getWorth() > 0 then
		return nil
	end
	return itemType
end

local function showList(player)
	local entries, names = listedItems(player), {}
	for id, entry in pairs(entries) do
		if entry.enabled then
			local itemType = sellableType(id)
			if itemType then
				names[#names + 1] = string.format("%s (%d gold)", itemType:getName(), itemType:getSellPrice())
			end
		end
	end
	table.sort(names)
	local limit = player:getAutoLootItemLimit()
	local _, status = accessStatus(player)
	if player:getStorageValue(PAUSED_STORAGE) == 1 then status = status .. " (pausado)" end
	player:popupFYI("AUTO SELL\n\nStatus: " .. status ..
		"\n\nVende loot comum selecionado e deposita o gold no banco. Itens especiais seguem o Auto Loot normal." ..
		"\n\nItens vendaveis: " .. #names .. " | Limite compartilhado do Auto Loot: " .. limit .. "\n\n" ..
		(#names > 0 and table.concat(names, "\n") or "Nenhum item vendavel na lista do Auto Loot.") ..
		"\n\n!autosell on / off - ativa ou pausa as vendas\n!autoloot - configure a lista" ..
		"\n!autosell nome do monstro - adiciona o loot vendavel ate o limite")
	return false
end

local function monsterLoot(monster)
	local result, seen = {}, {}
	local function append(items)
		for _, entry in pairs(items or {}) do
			if type(entry) == "table" then
				local itemType = sellableType(entry.id or entry.name)
				if itemType and not seen[itemType:getId()] then
					seen[itemType:getId()] = true
					result[#result + 1] = itemType
				end
				append(entry.child)
				append(entry.childLoot)
			end
		end
	end
	append(monster.loot)
	table.sort(result, function(a, b) return a:getName() < b:getName() end)
	return result
end

local action = TalkAction("!autosell", "/autosell")

function action.onSay(player, words, param)
	if not accessStatus(player) then
		player:popupFYI("AUTO SELL\n\nNao esta ativo neste personagem. Adquira Auto Sell por 24 horas ou permanente na Store. A lista compartilha os slots do Auto Loot.")
		return false
	end

	param = trim(param or ""):lower()
	if param == "on" or param == "off" then
		local paused = param == "off"
		if player:setStorageValue(PAUSED_STORAGE, paused and 1 or nil) ~= true then
			return tell(player, "Nao foi possivel atualizar a configuracao.")
		end
		return tell(player, paused and "Vendas pausadas." or "Vendas ativadas para os itens selecionados.")
	end
	if param == "" or param == "list" then
		return showList(player)
	end

	local monster = type(AutoLootMonsterCatalog) == "table" and AutoLootMonsterCatalog[param] or nil
	if not monster then return tell(player, "Use !autoloot para configurar a lista ou !autosell nome do monstro.") end
	local text = player:getAutoLootText() or ""
	if text:match("^%s*%*") or text:match("\n%s*%*") then
		return tell(player, "Desative Loot All e configure a lista de Auto Loot antes de usar Auto Sell.")
	end
	local candidates = monsterLoot(monster)
	local entries = listedItems(player)
	local count, limit = player:getAutoLootItemCount(), player:getAutoLootItemLimit()
	local pending, length = {}, #text
	for _, itemType in ipairs(candidates) do
		local name = itemType:getName()
		local required = #name + (length > 0 and 1 or 0)
		if not entries[itemType:getId()] and count < limit and length + required <= MAX_AUTO_LOOT_TEXT then
			pending[#pending + 1] = name
			length = length + required
			count = count + 1
		end
	end
	if #pending > 0 then
		player:setAutoLootText(text .. (text ~= "" and "\n" or "") .. table.concat(pending, "\n"))
	end
	entries = listedItems(player)
	local added = 0
	for _, name in ipairs(pending) do
		local entry = entries[ItemType(name):getId()]
		if entry and entry.enabled then
			added = added + 1
		end
	end
	return tell(player, added .. " itens vendaveis adicionados de " .. monster.name .. ". Slots usados: " .. player:getAutoLootItemCount() .. "/" .. limit .. ".")
end

action:separator(" ")
action:register()
