local talkaction = TalkAction("/attr")

local numericAttributes = {
	aid = true, action = true, actionid = true,
	date = true, weight = true, attack = true, defense = true, extradefense = true,
	armor = true, hitchance = true, shootrange = true, owner = true, duration = true,
	decaystate = true, corpseowner = true, charges = true, fluidtype = true, doorid = true,
	wrapid = true, storeitem = true, attackspeed = true, classification = true, tier = true,
}

local aliases = {
	action = "aid", actionid = "aid",
	extraDefense = "extradefense", range = "shootrange", hit = "hitchance",
	attackSpeed = "attackspeed", desc = "description", plural = "pluralname",
}

local inspectAttributes = {
	"aid", "name", "article", "pluralname", "description", "text", "writer", "date",
	"weight", "attack", "defense", "extradefense", "armor", "hitchance", "shootrange",
	"attackspeed", "charges", "duration", "decaystate", "fluidtype", "doorid", "owner",
	"corpseowner", "wrapid", "storeitem", "classification", "tier",
}

local help = {
	"Uso: /attr atributo valor  (virgulas continuam aceitas)",
	"Item: action/aid, name, article, pluralname, description, text, writer, date, weight, attack, defense, extradefense, armor, hitchance, shootrange, attackspeed, charges, duration, decaystate, fluidtype, doorid, owner, corpseowner, wrapid, storeitem, classification e tier.",
	"Item especial: inspect, remove atributo, custom chave valor, removecustom chave, transform id [quantidade], count quantidade, decay e delete.",
	"Criatura: health, maxhealth, speed, outfit, direction, summon, event, unevent, teleport, effect e say.",
	"Jogador: mana, maxmana, experience/exp, level, vocation, maglevel, fist, club, sword, axe, distance, shielding, fishing e storage.",
	"Valores com + ou - alteram o valor atual: /attr health -999, /attr mana +500, /attr exp +100000.",
}

local function send(player, text, ...)
	player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, select("#", ...) > 0 and string.format(text, ...) or text)
end

local function success(player, thing, text, ...)
	send(player, text, ...)
	thing:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
	return true
end

local function parse(param)
	param = param:gsub("^%s+", ""):gsub("%s+$", "")
	local command, rest = param:match("^([^,%s]+)%s*[, ]%s*(.*)$")
	if not command then return param:lower(), "", nil end
	local value, extra = rest:match("^([^,]+)%s*,%s*(.*)$")
	if not value then value, extra = rest:match("^(%S+)%s+(.+)$") end
	return command:lower(), (value or rest):gsub("%s+$", ""), extra
end

local function number(value)
	return tonumber(value)
end

local function isRelative(value)
	return value:sub(1, 1) == "+" or value:sub(1, 1) == "-"
end

local function inspectItem(player, item)
	local found = {}
	for _, name in ipairs(inspectAttributes) do
		local id = Game.getItemAttributeByName(name)
		if id ~= ITEM_ATTRIBUTE_NONE and item:hasAttribute(id) then
			found[#found + 1] = string.format("%s=%s", name, tostring(item:getAttribute(id)))
		end
	end
	send(player, "Item %d (%s): %s", item:getId(), ItemType(item:getId()):getName(), #found > 0 and table.concat(found, ", ") or "sem atributos individuais")
	return true
end

local function handleItem(player, item, command, value, extra)
	command = aliases[command] or command
	if command == "help" then for _, line in ipairs(help) do send(player, line) end return true end
	if command == "inspect" or command == "list" then return inspectItem(player, item) end
	if command == "uid" or command == "unique" or command == "uniqueid" or command == "rewardid"
		or command == "reduceskillloss" or command == "dropbonus" then
		return false, "Esse atributo não está disponível na interface Lua atual."
	end
	if command == "action" or command == "aid" then
		local n = number(value); if not n or n < 0 or n > 65535 then return false, "Action ID deve estar entre 0 e 65535." end
		item:setActionId(n); return success(player, item, "Action ID definido como %d.", n)
	end
	if command == "remove" or command == "reset" then
		local attr = aliases[value:lower()] or value:lower()
		if attr == "aid" then item:setActionId(0) else
			local id = Game.getItemAttributeByName(attr)
			if id == ITEM_ATTRIBUTE_NONE or not item:removeAttribute(id) then return false, "Atributo invalido ou protegido." end
		end
		return success(player, item, "Atributo %s removido.", attr)
	end
	if command == "custom" then
		if value == "" or not extra then return false, "Use: /attr custom chave valor" end
		local customValue = tonumber(extra) or extra
		if not item:setCustomAttribute(value, customValue) then return false, "Não foi possível definir o atributo customizado." end
		return success(player, item, "Custom %s=%s.", value, tostring(customValue))
	end
	if command == "removecustom" then
		if not item:removeCustomAttribute(value) then return false, "Custom inexistente." end
		return success(player, item, "Custom %s removido.", value)
	end
	if command == "transform" then
		local id, count = number(value), number(extra or "")
		if not id or id < 1 or ItemType(id):getId() == 0 then return false, "Item ID invalido." end
		item:transform(id, count); return success(player, item, "Item transformado para ID %d.", id)
	end
	if command == "count" then
		local n = number(value); if not n or n < 1 or n > 10000 then return false, "Quantidade invalida." end
		item:transform(item:getId(), n); return success(player, item, "Quantidade definida como %d.", n)
	end
	if command == "decay" then item:decay(); return success(player, item, "Decay iniciado.") end
	if command == "delete" then item:getPosition():sendMagicEffect(CONST_ME_POFF); item:remove(); send(player, "Item removido."); return true end

	local attributeId = Game.getItemAttributeByName(command)
	if attributeId == ITEM_ATTRIBUTE_NONE then return false, "Atributo de item invalido. Use /attr help." end
	local finalValue = value
	if numericAttributes[command] then
		finalValue = number(value); if finalValue == nil then return false, "Este atributo exige um numero." end
	elseif extra then
		finalValue = value .. " " .. extra
	end
	if not item:setAttribute(attributeId, finalValue) then return false, "Não foi possível definir o atributo." end
	return success(player, item, "%s=%s.", command, tostring(item:getAttribute(attributeId)))
end

local function handleCreature(player, creature, command, value, extra)
	if command == "help" then for _, line in ipairs(help) do send(player, line) end return true end
	local n = number(value)
	if command == "health" or command == "hp" then
		if not n then return false, "Health exige um numero." end
		if isRelative(value) then creature:addHealth(n) else creature:setHealth(n, player) end
		return success(player, creature, "Health atual: %d/%d.", creature:getHealth(), creature:getMaxHealth())
	elseif command == "maxhealth" or command == "maxhp" then
		if not n then return false, "MaxHealth exige um numero." end
		local target = isRelative(value) and creature:getMaxHealth() + n or n
		if target < 1 then return false, "MaxHealth deve ser maior que zero." end
		creature:setMaxHealth(target); return success(player, creature, "MaxHealth=%d.", target)
	elseif command == "speed" then
		if not n then return false, "Speed exige um numero." end
		if isRelative(value) then creature:changeSpeed(n) else creature:setSpeed(n) end
		return success(player, creature, "Speed alterado.")
	elseif command == "outfit" or command == "looktype" then
		if not n then return false, "Outfit exige um LookType." end
		creature:setOutfit({ lookType = n }); return success(player, creature, "Outfit LookType=%d.", n)
	elseif command == "direction" or command == "dir" then
		if not n or n < 0 or n > 7 then return false, "Direction deve estar entre 0 e 7." end
		creature:setDirection(n); return success(player, creature, "Direction=%d.", n)
	elseif command == "summon" then
		local summon = Game.createMonster(value .. (extra and " " .. extra or ""), creature:getPosition())
		if not summon then return false, "Monstro inexistente ou sem espaco." end
		creature:addSummon(summon); return success(player, creature, "Summon criado.")
	elseif command == "event" then creature:registerEvent(value); return success(player, creature, "Evento %s registrado.", value)
	elseif command == "unevent" then creature:unregisterEvent(value); return success(player, creature, "Evento %s removido.", value)
	elseif command == "teleport" or command == "tp" then
		local coordinates = value .. (extra and "," .. extra or "")
		local x, y, z = coordinates:match("^(%d+)%s*[,;: ]%s*(%d+)%s*[,;: ]%s*(%d+)$")
		if not x then return false, "Use: /attr teleport x,y,z" end
		creature:teleportTo(Position(tonumber(x), tonumber(y), tonumber(z)), true); return true
	elseif command == "effect" then
		if not n then return false, "Effect exige o numero do efeito." end
		creature:getPosition():sendMagicEffect(n); return true
	elseif command == "say" then creature:say(value .. (extra and " " .. extra or ""), TALKTYPE_MONSTER_SAY); return true end

	local targetPlayer = creature:getPlayer()
	if targetPlayer then
		local skills = {
			fist = SKILL_FIST, club = SKILL_CLUB, sword = SKILL_SWORD, axe = SKILL_AXE,
			distance = SKILL_DISTANCE, shielding = SKILL_SHIELD, fishing = SKILL_FISHING,
		}
		if command == "mana" then
			if not n then return false, "Mana exige um numero." end
			if isRelative(value) then targetPlayer:addMana(n) else targetPlayer:setMana(n) end
			return success(player, targetPlayer, "Mana atual: %d/%d.", targetPlayer:getMana(), targetPlayer:getMaxMana())
		elseif command == "maxmana" then
			if not n then return false, "MaxMana exige um numero." end
			local target = isRelative(value) and targetPlayer:getMaxMana() + n or n
			if target < 0 then return false, "MaxMana não pode ser negativo." end
			targetPlayer:setMaxMana(target); return success(player, targetPlayer, "MaxMana=%d.", target)
		elseif command == "experience" or command == "exp" then
			if not n then return false, "Experience exige um numero." end
			if n >= 0 then targetPlayer:addExperience(n, true) else targetPlayer:removeExperience(math.abs(n)) end
			return success(player, targetPlayer, "Experiencia alterada em %d.", n)
		elseif command == "level" then
			if not n or n == 0 then return false, "Level exige uma diferenca diferente de zero." end
			targetPlayer:addLevel(n); return success(player, targetPlayer, "Level alterado em %d.", n)
		elseif command == "maglevel" or command == "magic" then
			if not n or n == 0 then return false, "MagLevel exige uma diferenca diferente de zero." end
			targetPlayer:addMagicLevel(n); return success(player, targetPlayer, "Magic level alterado em %d.", n)
		elseif skills[command] then
			if not n or n == 0 then return false, "Skill exige uma diferenca diferente de zero." end
			targetPlayer:addSkillLevel(skills[command], n); return success(player, targetPlayer, "%s alterado em %d.", command, n)
		elseif command == "storage" then
			local key, storageValue = n, tonumber(extra or "")
			if not key or not storageValue then return false, "Use: /attr storage chave valor" end
			targetPlayer:setStorageValue(key, storageValue); return success(player, targetPlayer, "Storage %d=%d.", key, storageValue)
		elseif command == "vocation" or command == "voc" then
			local vocation = Vocation(n or value)
			if not vocation then return false, "Vocacao invalida." end
			targetPlayer:setVocation(vocation); return success(player, targetPlayer, "Vocacao=%s.", vocation:getName())
		end
	end
	return false, "Atributo de criatura invalido. Use /attr help."
end

function talkaction.onSay(player, words, param)
	local command, value, extra = parse(param)
	if command == "" or command == "help" then for _, line in ipairs(help) do send(player, line) end return true end
	local position = player:getPosition(); position:getNextPosition(player:getDirection())
	local tile = Tile(position)
	if not tile then send(player, "Não existe tile a sua frente."); return true end
	local thing = tile:getTopVisibleThing(player)
	if not thing then send(player, "Não existe item ou criatura a sua frente."); return true end
	local ok, err
	local item = thing:getItem()
	if item then ok, err = handleItem(player, item, command, value, extra) else
		local creature = thing:getCreature()
		if creature then ok, err = handleCreature(player, creature, command, value, extra) end
	end
	if not ok then send(player, err or "Alvo invalido.") end
	return true
end

talkaction:separator(" ")
talkaction:accountType(6)
talkaction:access(true)
talkaction:register()
