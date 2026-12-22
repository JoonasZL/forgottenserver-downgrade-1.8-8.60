-- Arena de Castelos: WT, WOE e War na mesma area.
local CONFIG = {
	enabled = true,
	minimumLevel = 200,
	maxSameIp = 2,
	bonusPercent = 50,
	rewardItemId = 2972, -- Golden Key
	minimumParticipation = 5 * 60,
	votingLeadTime = 10 * 60,
	eventDuration = 60 * 60,
	modalId = 9512,
	leverActionId = 65101,
	controlBaseActionId = 65102,
	leverItemId = 8911,
	leverUsedItemId = 8912,
	controlBaseItemId = 2317,
	-- O balcao e o objetivo ocupam o mesmo sqm. O balcao nasce primeiro e a
	-- alavanca/Emperium e criada depois, ficando sempre por cima dele.
	controlPosition = Position(1033, 292, 4),
	controlBasePosition = Position(1033, 292, 4),
	areaFrom = Position(1010, 265, 4),
	areaTo = Position(1057, 318, 4),
	entrancePosition = Position(1114, 329, 4),
	entryTilePosition = Position(161, 59, 7),
	exitPosition = Position(155, 55, 7),
	-- Todos os dias: votação às 19:50 e batalha às 20:00.
	schedule = { enabled = true, weekday = nil, hour = 20, minute = 0 },
}

local MODES = {
	WT = { name = "WT - Tempo de Dominio", description = "Uma alavanca aparece no centro. A guilda que a domina soma pontos por minuto. Vence quem acumular mais tempo." },
	WOE = { name = "WOE - Cerco ao Emperium", description = "O Emperium aparece no centro. Cada acerto válido soma 1 ponto para a guilda. Vence quem somar mais hits." },
	WAR = { name = "War - Ultima Conquista", description = "Uma alavanca aparece no centro. A ultima guilda a domina-la antes do fim da guerra vence." },
}

local T = { state = "castle_arena_state", votes = "castle_arena_votes", scores = "castle_arena_scores", participants = "castle_arena_participants", rewards = "castle_arena_rewards" }
local tablesReady, lastVoteSlot = false, nil

local function guildIdOf(player)
	local guild = player and player:getGuild()
	return guild and guild:getId() or 0
end

local function isServerBot(player)
	return player and type(player.isServerControlled) == "function" and player:isServerControlled()
end

local function mapReady()
	return CONFIG.controlPosition and CONFIG.controlBasePosition and CONFIG.areaFrom and CONFIG.areaTo
		and CONFIG.entrancePosition and CONFIG.entryTilePosition and CONFIG.exitPosition
end

local function inArea(position)
	return mapReady() and position.z == CONFIG.areaFrom.z and position.x >= CONFIG.areaFrom.x and position.x <= CONFIG.areaTo.x and position.y >= CONFIG.areaFrom.y and position.y <= CONFIG.areaTo.y
end

local function ensureTables()
	if tablesReady then return true end
	local ddl = {
		("CREATE TABLE IF NOT EXISTS `%s` (`id` TINYINT UNSIGNED NOT NULL PRIMARY KEY, `phase` VARCHAR(12) NOT NULL DEFAULT 'idle', `mode` VARCHAR(4) NOT NULL DEFAULT '', `voting_until` BIGINT UNSIGNED NOT NULL DEFAULT 0, `event_until` BIGINT UNSIGNED NOT NULL DEFAULT 0, `dominant_guild_id` INT UNSIGNED NOT NULL DEFAULT 0, `bonus_guild_id` INT UNSIGNED NOT NULL DEFAULT 0, `bonus_until` BIGINT UNSIGNED NOT NULL DEFAULT 0) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;"):format(T.state),
		("CREATE TABLE IF NOT EXISTS `%s` (`account_id` INT UNSIGNED NOT NULL PRIMARY KEY, `guild_id` INT UNSIGNED NOT NULL, `mode` VARCHAR(4) NOT NULL) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;"):format(T.votes),
		("CREATE TABLE IF NOT EXISTS `%s` (`guild_id` INT UNSIGNED NOT NULL PRIMARY KEY, `points` BIGINT UNSIGNED NOT NULL DEFAULT 0) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;"):format(T.scores),
		("CREATE TABLE IF NOT EXISTS `%s` (`player_id` INT UNSIGNED NOT NULL PRIMARY KEY, `guild_id` INT UNSIGNED NOT NULL, `seconds` INT UNSIGNED NOT NULL DEFAULT 0) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;"):format(T.participants),
		("CREATE TABLE IF NOT EXISTS `%s` (`player_id` INT UNSIGNED NOT NULL PRIMARY KEY, `item_id` INT UNSIGNED NOT NULL, `amount` SMALLINT UNSIGNED NOT NULL DEFAULT 1) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;"):format(T.rewards),
	}
	for _, query in ipairs(ddl) do if db.query(query) == false then return false end end
	if db.query(("INSERT IGNORE INTO `%s` (`id`) VALUES (1)"):format(T.state)) == false then return false end
	tablesReady = true
	return true
end

local function state()
	if not ensureTables() then return nil end
	local q = db.storeQuery(("SELECT * FROM `%s` WHERE `id` = 1 LIMIT 1"):format(T.state))
	if not q then return nil end
	local s = { phase = result.getString(q, "phase"), mode = result.getString(q, "mode"), votingUntil = result.getNumber(q, "voting_until"), eventUntil = result.getNumber(q, "event_until"), dominant = result.getNumber(q, "dominant_guild_id"), bonusGuild = result.getNumber(q, "bonus_guild_id"), bonusUntil = result.getNumber(q, "bonus_until") }
	result.free(q)
	return s
end

local function setState(values)
	local fields = {}
	for key, value in pairs(values) do
		if type(value) == "string" then fields[#fields + 1] = ("`%s` = %s"):format(key, db.escapeString(value)) else fields[#fields + 1] = ("`%s` = %d"):format(key, math.max(0, math.floor(tonumber(value) or 0))) end
	end
	return db.query(("UPDATE `%s` SET %s WHERE `id` = 1"):format(T.state, table.concat(fields, ", ")))
end

local function fmt(seconds)
	seconds = math.max(0, math.floor(seconds or 0))
	return ("%dh %02dm"):format(math.floor(seconds / 3600), math.floor(seconds % 3600 / 60))
end

local function nextEventTimestamp(now)
	if not CONFIG.schedule.enabled then return 0 end
	now = now or os.time()
	local date = os.date("*t", now)
	local nextTime = os.time({ year = date.year, month = date.month, day = date.day,
		hour = CONFIG.schedule.hour, min = CONFIG.schedule.minute, sec = 0 })
	if nextTime <= now then nextTime = nextTime + 24 * 60 * 60 end
	return nextTime
end

local function nextEventTime()
	local nextTime = nextEventTimestamp()
	if nextTime == 0 then return "aguardando agendamento" end
	return os.date("%d/%m às %H:%M", nextTime)
end

local function closedEntryMessage(s)
	local guild, dominant = nil, "Nenhuma guilda dominante"
	if s and s.bonusGuild > 0 and s.bonusUntil > os.time() then
		guild = Guild(s.bonusGuild)
		dominant = guild and guild:getName() or ("Guild #" .. s.bonusGuild)
	end
	local bonus = "Nenhum bônus ativo."
	if s and s.bonusGuild > 0 and s.bonusUntil > os.time() then
		bonus = ("Membros da guilda dominante recebem +%d%% de XP por mais %s."):format(CONFIG.bonusPercent, fmt(s.bonusUntil - os.time()))
	end
	return ("[Castle Arena]\n\nO evento está encerrado.\n\nPróximo evento: %s.\nGuilda dominante: %s.\n%s")
		:format(nextEventTime(), dominant, bonus)
end

local function clearControl()
	if not mapReady() then return end
	local tile = Tile(CONFIG.controlPosition)
	if tile then
		for _, item in ipairs(tile:getItems() or {}) do
			if item:getActionId() == CONFIG.leverActionId then item:remove() end
		end
		for _, creature in ipairs(tile:getCreatures() or {}) do
			if creature:isMonster() and creature:getName():lower() == "o emperium do castelo" then creature:remove() end
		end
	end
	local baseTile = Tile(CONFIG.controlBasePosition)
	if baseTile then
		for _, item in ipairs(baseTile:getItems() or {}) do
			if item:getActionId() == CONFIG.controlBaseActionId then item:remove() end
		end
	end
end

-- A area do objetivo e reservada ao Castle. Antes de criar a alavanca ou o
-- Emperium, removemos qualquer decoracao/balcao previamente deixado nesses
-- dois sqm, preservando o piso do mapa.
local function clearControlTilesForEvent()
	for _, position in ipairs({ CONFIG.controlPosition, CONFIG.controlBasePosition }) do
		local tile = Tile(position)
		if tile then
			for _, item in ipairs(tile:getItems() or {}) do
				item:remove()
			end
		end
	end
end

local function createControlBase()
	local base = Game.createItem(CONFIG.controlBaseItemId, 1, CONFIG.controlBasePosition)
	if base then base:setActionId(CONFIG.controlBaseActionId) end
	return base
end

local function addPoints(guildId, points)
	return db.query(("INSERT INTO `%s` (`guild_id`, `points`) VALUES (%d, %d) ON DUPLICATE KEY UPDATE `points` = `points` + VALUES(`points`)"):format(T.scores, guildId, points))
end

local function topScore()
	local q = db.storeQuery(("SELECT `guild_id`, `points` FROM `%s` ORDER BY `points` DESC, `guild_id` ASC LIMIT 1"):format(T.scores))
	if not q then return 0, 0 end
	local guildId, points = result.getNumber(q, "guild_id"), result.getNumber(q, "points")
	result.free(q)
	return guildId, points
end

local function scoreBoard(s)
	if not s or s.phase ~= "event" then return "[Castle Arena] Nenhuma batalha em andamento." end
	local header
	if s.mode == "WOE" then
		header = "[Castle Arena] Placar WOE - hits no Emperium"
	elseif s.mode == "WT" then
		header = "[Castle Arena] Placar WT — tempo de domínio"
	else
		local guild = s.dominant > 0 and Guild(s.dominant) or nil
		return ("[Castle Arena] War em andamento. Controle atual: %s. Restam %s."):format(guild and guild:getName() or "nenhuma guilda", fmt(s.eventUntil - os.time()))
	end

	local q = db.storeQuery(("SELECT `guild_id`, `points` FROM `%s` ORDER BY `points` DESC, `guild_id` ASC LIMIT 10"):format(T.scores))
	local lines = { header }
	if s.mode == "WOE" then
		local leaderId, leaderPoints = topScore()
		local leaderGuild = leaderId > 0 and Guild(leaderId) or nil
		local leaderName = leaderGuild and leaderGuild:getName() or "Nenhuma guilda"
		lines[#lines + 1] = ("Guilda dominante: %s (%d hit%s)."):format(leaderName, leaderPoints, leaderPoints == 1 and "" or "s")
	end
	lines[#lines + 1] = "Restam " .. fmt(s.eventUntil - os.time()) .. "."
	if not q then return table.concat(lines, "\n") .. "\nNenhuma pontuação registrada ainda." end
	local rank = 1
	repeat
		local guildId, points = result.getNumber(q, "guild_id"), result.getNumber(q, "points")
		local guild = Guild(guildId)
		local value = s.mode == "WT" and (fmt(points) .. " de domínio") or (points .. " hit" .. (points == 1 and "" or "s"))
		lines[#lines + 1] = ("%d. %s — %s"):format(rank, guild and guild:getName() or ("Guild #" .. guildId), value)
		rank = rank + 1
	until not result.next(q)
	result.free(q)
	return table.concat(lines, "\n")
end

-- Entrega primeiro na backpack para que a recompensa seja visivel no ato.
-- O Inbox e o destino seguro para quem estiver offline, sem cap ou sem slots.
local function deliverReward(player, itemId, amount)
	if not player or amount <= 0 then return 0, nil end

	local backpack = player:getSlotItem(CONST_SLOT_BACKPACK)
	local itemType = ItemType(itemId)
	local itemWeight = itemType and itemType:getWeight(1) or 0
	if backpack and backpack:getEmptySlots(true) >= amount and player:getFreeCapacity() >= itemWeight * amount then
		local delivered = 0
		for _ = 1, amount do
			if not backpack:addItem(itemId, 1) then break end
			delivered = delivered + 1
		end
		if delivered == amount then return delivered, "backpack" end
		-- Nao duplica itens caso algo mude durante a entrega. O restante vai para o Inbox.
		amount = amount - delivered
		if amount <= 0 then return delivered, "backpack" end
		local inbox = player:getInbox()
		if inbox then
			local inboxDelivered = 0
			for _ = 1, amount do
				if not inbox:addItem(itemId, 1) then break end
				inboxDelivered = inboxDelivered + 1
			end
			return delivered + inboxDelivered, inboxDelivered > 0 and "inbox" or "backpack"
		end
		return delivered, "backpack"
	end

	local inbox = player:getInbox()
	if not inbox then return 0, nil end
	local delivered = 0
	for _ = 1, amount do
		if not inbox:addItem(itemId, 1) then break end
		delivered = delivered + 1
	end
	return delivered, delivered > 0 and "inbox" or nil
end

local function queueRewards(guildId)
	if guildId <= 0 then return 0 end
	local q = db.storeQuery(("SELECT `player_id` FROM `%s` WHERE `guild_id` = %d AND `seconds` >= %d"):format(T.participants, guildId, CONFIG.minimumParticipation))
	if not q then return 0 end
	local count = 0
	repeat
		local guid = result.getNumber(q, "player_id")
		local player = Player(guid)
		local delivered, destination = deliverReward(player, CONFIG.rewardItemId, 1)
		if delivered < 1 then
			db.query(("INSERT INTO `%s` (`player_id`, `item_id`, `amount`) VALUES (%d, %d, 1) ON DUPLICATE KEY UPDATE `amount` = `amount` + 1"):format(T.rewards, guid, CONFIG.rewardItemId))
		elseif destination == "backpack" then
			player:sendTextMessage(MESSAGE_EVENT_ORANGE, "[Castle Arena] Você recebeu 1 Golden Key na sua mochila.")
		else
			player:sendTextMessage(MESSAGE_EVENT_ORANGE, "[Castle Arena] Sua Golden Key foi enviada para o Inbox por falta de espaço ou capacidade na mochila.")
		end
		count = count + 1
	until not result.next(q)
	result.free(q)
	return count
end

local function finishEvent()
	local s = state()
	if not s or s.phase ~= "event" then return end
	local winner, points = s.dominant, 0
	if s.mode == "WT" or s.mode == "WOE" then winner, points = topScore() end
	local now = os.time()
	if winner > 0 then
		for _, onlinePlayer in ipairs(Game.getPlayers()) do
			CastleMountBenefits.revoke(onlinePlayer, 921522)
		end
		-- O dominio vale apenas ate a proxima abertura do Castle. Nunca carregue
		-- bonus acumulado de uma batalha para a seguinte.
		local bonusUntil = nextEventTimestamp(now)
		setState({ phase = "idle", mode = "", voting_until = 0, event_until = 0, dominant_guild_id = 0, bonus_guild_id = winner, bonus_until = bonusUntil })
		local guild, rewards = Guild(winner), queueRewards(winner)
		for _, onlinePlayer in ipairs(Game.getPlayers()) do
			CastleMountBenefits.grant(onlinePlayer, winner, "Cerberus Champion", 921522)
		end
		local bonusMessage = bonusUntil > now
			and ("+50%% XP ate o proximo Castle (%s; %s restantes)"):format(os.date("%d/%m às %H:%M", bonusUntil), fmt(bonusUntil - now))
			or "Bônus de 50% de experiência indisponível. O próximo Castle ainda não foi agendado."
		Game.broadcastMessage(("[Castle Arena] %s venceu o %s%s! %s e %d Golden Key(s) para participantes."):format(guild and guild:getName() or ("Guild #" .. winner), s.mode, points > 0 and (" com " .. points .. " pontos") or "", bonusMessage, rewards), MESSAGE_STATUS_WARNING)
	else
		for _, onlinePlayer in ipairs(Game.getPlayers()) do
			CastleMountBenefits.revoke(onlinePlayer, 921522)
		end
		setState({ phase = "idle", mode = "", voting_until = 0, event_until = 0, dominant_guild_id = 0 })
		Game.broadcastMessage("[Castle Arena] O evento terminou sem guilda vencedora.", MESSAGE_STATUS_WARNING)
	end
	clearControl()
	if mapReady() then for _, player in ipairs(Game.getPlayers()) do if inArea(player:getPosition()) then player:teleportTo(CONFIG.exitPosition, true, CONST_ME_TELEPORT) end end end
	if ServerPlayerBots and type(ServerPlayerBots.finishCastleArena) == "function" then
		ServerPlayerBots.finishCastleArena()
	end
end

local function beginEvent(mode)
	if not CONFIG.enabled or not mapReady() or not MODES[mode] then return false, "Modo ou configuracao invalida." end
	local current = state()
	if not current or current.phase == "event" then return false, "Ja existe uma batalha em andamento." end
	local now = os.time()
	db.query(("TRUNCATE TABLE `%s`"):format(T.scores))
	db.query(("TRUNCATE TABLE `%s`"):format(T.participants))
	setState({ phase = "event", mode = mode, voting_until = 0, event_until = now + CONFIG.eventDuration, dominant_guild_id = 0 })
	clearControl()
	clearControlTilesForEvent()
	if mode == "WOE" then
		Game.createMonster("O Emperium do Castelo", CONFIG.controlPosition, false, true)
	else
		-- O balcão só é necessário para sustentar a alavanca nos modos de controle.
		createControlBase()
		local lever = Game.createItem(CONFIG.leverItemId, 1, CONFIG.controlPosition)
		if lever then lever:setActionId(CONFIG.leverActionId) end
	end
	if ServerPlayerBots and type(ServerPlayerBots.startCastleArena) == "function" then
		-- Participantes controlados pelo servidor entram silenciosamente; a
		-- abertura do evento nao deve revelar quem e bot aos jogadores.
		ServerPlayerBots.startCastleArena(mode)
	end
	Game.broadcastMessage("[Castle Arena] Votação encerrada: " .. MODES[mode].name .. " iniciou por " .. fmt(CONFIG.eventDuration) .. "!", MESSAGE_STATUS_WARNING)
	return true
end

local function resolveVoting()
	local q = db.storeQuery(("SELECT `mode`, COUNT(*) AS `votes` FROM `%s` GROUP BY `mode` ORDER BY `votes` DESC, `mode` ASC LIMIT 1"):format(T.votes))
	local mode = q and result.getString(q, "mode") or "WAR"
	if q then result.free(q) end
	if not MODES[mode] then mode = "WAR" end
	return beginEvent(mode)
end

local function startVoting()
	if not CONFIG.enabled or not mapReady() then return false end
	local s = state()
	if not s or s.phase ~= "idle" then return false end
	db.query(("TRUNCATE TABLE `%s`"):format(T.votes))
	setState({ phase = "vote", mode = "", voting_until = os.time() + CONFIG.votingLeadTime, event_until = 0, dominant_guild_id = 0 })
	Game.broadcastMessage("[Castle Arena] Votação aberta! Use !castle para escolher WT, WOE ou War.", MESSAGE_STATUS_WARNING)
	return true
end

local function ipAllowed(player)
	if isServerBot(player) then return true end
	local count = 0
	for _, other in ipairs(Game.getPlayers()) do
		if other:getId() ~= player:getId() and not isServerBot(other) and inArea(other:getPosition()) and other:getIp() == player:getIp() then count = count + 1 end
	end
	return count < CONFIG.maxSameIp
end

local function tick()
	local s = state()
	if not s then return end
	local now = os.time()
	if s.phase == "vote" and now >= s.votingUntil then resolveVoting() return end
	if s.phase == "event" then
		if now >= s.eventUntil then finishEvent() return end
		if s.mode == "WT" and s.dominant > 0 then addPoints(s.dominant, 60) end
		if mapReady() then for _, player in ipairs(Game.getPlayers()) do if inArea(player:getPosition()) then
			if not ipAllowed(player) then player:teleportTo(CONFIG.exitPosition, true, CONST_ME_POFF); player:sendTextMessage(MESSAGE_EVENT_ORANGE, "[Castle Arena] Limite de 2 jogadores por IP na arena.")
			elseif not isServerBot(player) then db.query(("INSERT INTO `%s` (`player_id`, `guild_id`, `seconds`) VALUES (%d, %d, 60) ON DUPLICATE KEY UPDATE `guild_id` = VALUES(`guild_id`), `seconds` = `seconds` + 60"):format(T.participants, player:getGuid(), guildIdOf(player))) end
		end end end
	end
	if not CONFIG.enabled or not CONFIG.schedule.enabled then return end
	local date, slot = os.date("*t"), os.date("%Y%m%d%H%M")
	local voteMinute = (CONFIG.schedule.minute - math.floor(CONFIG.votingLeadTime / 60)) % 60
	local voteHour = (CONFIG.schedule.hour - (CONFIG.schedule.minute < math.floor(CONFIG.votingLeadTime / 60) and 1 or 0)) % 24
	if date.hour == voteHour and date.min == voteMinute and lastVoteSlot ~= slot and (not CONFIG.schedule.weekday or date.wday == CONFIG.schedule.weekday) then lastVoteSlot = slot; startVoting() end
end

local function status(player)
	local s = state()
	if not s then return "[Castle Arena] Banco de dados indisponível." end
	if s.phase == "vote" then return "[Castle Arena] Votação aberta por mais " .. fmt(s.votingUntil - os.time()) .. ". Use !castle." end
	if s.phase == "event" then return scoreBoard(s) end
	if s.bonusGuild > 0 and s.bonusUntil > os.time() then local guild = Guild(s.bonusGuild); return ("[Castle Arena] %s possui +50%% XP por mais %s."):format(guild and guild:getName() or ("Guild #" .. s.bonusGuild), fmt(s.bonusUntil - os.time())) end
	return "[Castle Arena] Nenhum evento ou bonus ativo."
end

local function showVote(player)
	if guildIdOf(player) == 0 then player:sendTextMessage(MESSAGE_EVENT_ORANGE, "[Castle Arena] Apenas jogadores com guilda podem votar.") return end
	local s = state()
	if not s or s.phase ~= "vote" then player:sendTextMessage(MESSAGE_EVENT_ORANGE, status(player)) return end
	player:registerEvent("CastleArenaVote")
	local window = ModalWindow(CONFIG.modalId, "Votacao - Castle Arena", "Escolha o proximo modo:\n\nWT: some minutos dominando a alavanca.\nWOE: cada hit no Emperium vale 1 ponto.\nWar: seja a ultima guilda na alavanca.\n\nUm voto por conta.")
	window:addChoice(1, MODES.WT.name); window:addChoice(2, MODES.WOE.name); window:addChoice(3, MODES.WAR.name)
	window:addButton(1, "Votar"); window:addButton(2, "Cancelar"); window:setDefaultEnterButton(1); window:setDefaultEscapeButton(2); window:sendToPlayer(player)
end

local claimControl

local function recordHit(guildId)
	local s = state()
	if not CONFIG.enabled or not s or s.phase ~= "event" or s.mode ~= "WOE" or guildId <= 0 then return false end
	return addPoints(guildId, 1)
end

CastleWoe = {
	config = CONFIG, isOpen = function() local s = state() return s and s.phase == "event" or false end, getStatus = status, startVoting = startVoting, tick = tick,
	recordHit = recordHit,
	getBonusGuildId = function() local current = state(); return current and current.bonusGuild or 0 end,
	-- Mantido como alias para scripts antigos: o valor de dano é ignorado.
	recordDamage = function(guildId) return recordHit(guildId) end,
	getExperienceBonus = function(player, source) local s = state(); return source and source:isMonster() and s and s.bonusUntil > os.time() and s.bonusGuild == guildIdOf(player) and CONFIG.bonusPercent or 0 end,
	isInsideArena = function(player) return player and inArea(player:getPosition()) or false end,
	isBotInsideArena = function(player) return isServerBot(player) and inArea(player:getPosition()) end,
	botNeedsControl = function(player)
		local s, guildId = state(), guildIdOf(player)
		return s and s.phase == "event" and (s.mode == "WT" or s.mode == "WAR")
			and guildId > 0 and s.dominant ~= guildId
	end,
	getControlPosition = function() return CONFIG.controlPosition end,
	botTryControl = function(player) return claimControl and claimControl(player, nil, true) or false end,
}

local modal = CreatureEvent("CastleArenaVote")
function modal.onModalWindow(player, modalId, buttonId, choiceId)
	if modalId ~= CONFIG.modalId then return true end
	player:unregisterEvent("CastleArenaVote")
	local mode, s = ({ "WT", "WOE", "WAR" })[choiceId], state()
	if buttonId == 1 and mode and s and s.phase == "vote" and guildIdOf(player) > 0 then db.query(("INSERT INTO `%s` (`account_id`, `guild_id`, `mode`) VALUES (%d, %d, %s) ON DUPLICATE KEY UPDATE `guild_id` = VALUES(`guild_id`), `mode` = VALUES(`mode`)"):format(T.votes, player:getAccountId(), guildIdOf(player), db.escapeString(mode))); player:sendTextMessage(MESSAGE_EVENT_ORANGE, "[Castle Arena] Voto registrado: " .. MODES[mode].name .. ".") end
	return true
end
modal:register()

local function sendCastleLocalChat(player, message)
	-- No Astra, esta classe de mensagem e roteada para a aba Local Chat.
	player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, message)
end

local function arenaObjectiveMessage(s)
	if s.mode == "WOE" then
		return "[Castle Arena] Objetivo WOE: ataque o Emperium. Cada hit válido vale 1 ponto para sua guilda. Vence quem tiver mais hits ao final. Para ver a guilda dominante e o placar, digite !castlestatus."
	elseif s.mode == "WT" then
		return "[Castle Arena] Objetivo WT: domine a alavanca central. Sua guilda soma tempo enquanto mantem o controle. Vence quem acumular mais tempo. Para ver a guilda dominante e o placar, digite !castlestatus."
	end
	return "[Castle Arena] Objetivo War: domine a alavanca central. A guilda que estiver controlando no fim da batalha vence. Para ver a guilda dominante, digite !castlestatus."
end

local talk = TalkAction("!castle", "!castlevote")
function talk.onSay(player, words)
	local s = state()
	if s and s.phase == "vote" then
		showVote(player)
	elseif (words or ""):lower() == "!castle" then
		sendCastleLocalChat(player, status(player))
	else
		sendCastleLocalChat(player, "[Castle Arena] Não há votação aberta. Use !castle para consultar o placar.")
	end
	return false
end
talk:register()

local statusTalk = TalkAction("!castlestatus")
function statusTalk.onSay(player) sendCastleLocalChat(player, status(player)); return false end
statusTalk:register()

local adminTalk = TalkAction("/castlearena")
function adminTalk.onSay(player, words, param)
	local group = player:getGroup()
	if not group or not group:getAccess() then return false end
	param = (param or ""):lower():gsub("^%s*(.-)%s*$", "%1")
	if param == "vote" then
		local ok, message = startVoting()
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_ORANGE, ok and "[Castle Arena] Votação aberta." or ("[Castle Arena] " .. (message or "Não foi possível abrir a votação.")))
	elseif param:match("^start%s+wt$") or param:match("^start%s+woe$") or param:match("^start%s+war$") then
		local mode = param:match("^start%s+(%a+)$"):upper()
		local ok, message = beginEvent(mode)
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_ORANGE, ok and ("[Castle Arena] Teste iniciado: " .. MODES[mode].name .. ".") or ("[Castle Arena] " .. (message or "Não foi possível iniciar.")))
	elseif param == "end" then
		finishEvent()
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_ORANGE, "[Castle Arena] Encerramento solicitado.")
	else
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_ORANGE, "Uso: /castlearena vote | start wt|woe|war | end")
	end
	return false
end
adminTalk:separator(" ")
adminTalk:register()

claimControl = function(player, item, silent)
	local s, guildId = state(), guildIdOf(player)
	if not s or s.phase ~= "event" or (s.mode ~= "WT" and s.mode ~= "WAR") then return false end
	if guildId == 0 then
		if not silent then player:sendTextMessage(MESSAGE_EVENT_ORANGE, "[Castle Arena] Você precisa estar em uma guilda.") end
		return false
	end
	if player:getPosition().z ~= CONFIG.controlPosition.z or player:getPosition():getDistance(CONFIG.controlPosition) > 1 then return false end
	if s.dominant == guildId then
		if not silent then player:sendTextMessage(MESSAGE_EVENT_ORANGE, "[Castle Arena] Sua guilda já controla esta alavanca.") end
		return false
	end
	setState({ dominant_guild_id = guildId })
	if not item then
		local tile = Tile(CONFIG.controlPosition)
		if tile then
			for _, candidate in ipairs(tile:getItems() or {}) do
				if candidate:getActionId() == CONFIG.leverActionId then item = candidate break end
			end
		end
	end
	if item then item:transform(item:getId() == CONFIG.leverItemId and CONFIG.leverUsedItemId or CONFIG.leverItemId) end
	local guild = player:getGuild()
	Game.broadcastMessage("[Castle Arena] " .. guild:getName() .. " assumiu o controle no modo " .. s.mode .. "!", MESSAGE_STATUS_WARNING)
	return true
end

local lever = Action()
function lever.onUse(player, item)
	claimControl(player, item, false)
	return true
end
lever:aid(CONFIG.leverActionId)
lever:register()

local entrance = MoveEvent()
function entrance.onStepIn(creature, item, position, fromPosition)
	local player, s = creature:getPlayer(), state()
	if not player then return true end
	if not s or s.phase ~= "event" then
		player:teleportTo(fromPosition, true, CONST_ME_POFF)
		player:popupFYI(closedEntryMessage(s))
		return true
	end
	if ((not isServerBot(player)) and player:getLevel() < CONFIG.minimumLevel) or guildIdOf(player) == 0 or not ipAllowed(player) then
		player:teleportTo(fromPosition, true, CONST_ME_POFF)
		player:sendTextMessage(MESSAGE_EVENT_ORANGE, "[Castle Arena] Exige guilda, level " .. CONFIG.minimumLevel .. " e respeita o limite de 2 IPs.")
		return true
	end
	player:teleportTo(CONFIG.entrancePosition, true, CONST_ME_TELEPORT)
	if not isServerBot(player) then
		sendCastleLocalChat(player, arenaObjectiveMessage(s))
	end
	return true
end
entrance:type("stepin")
entrance:position(CONFIG.entryTilePosition)
entrance:register()

local login = CreatureEvent("CastleArenaRewardLogin")
function login.onLogin(player)
	if not ensureTables() then return true end
	local q = db.storeQuery(("SELECT `item_id`, `amount` FROM `%s` WHERE `player_id` = %d LIMIT 1"):format(T.rewards, player:getGuid()))
	if not q then return true end
	local itemId, amount = result.getNumber(q, "item_id"), result.getNumber(q, "amount")
	result.free(q)
	local delivered, destination = deliverReward(player, itemId, amount)
	if delivered >= amount then
		db.query(("DELETE FROM `%s` WHERE `player_id` = %d"):format(T.rewards, player:getGuid()))
		local place = destination == "backpack" and "backpack" or "Inbox"
		player:sendTextMessage(MESSAGE_EVENT_ORANGE, "[Castle Arena] Sua recompensa de " .. amount .. " Golden Key(s) foi enviada para a " .. place .. ".")
	elseif delivered > 0 then
		db.query(("UPDATE `%s` SET `amount` = `amount` - %d WHERE `player_id` = %d"):format(T.rewards, delivered, player:getGuid()))
	end
	return true
end
login:register()

-- Compatibilidade com a tela de bonus e com o agendador anterior.
CASTLE_SYSTEM = CASTLE_SYSTEM or {}
CASTLE_SYSTEM.WOE = { IS_OPEN = CastleWoe.isOpen, CONTAB_GUILD_DAMAGE = CastleWoe.recordDamage }
CASTLE_SYSTEM.CHECK_SCHEDULE = tick
CASTLE_BONUS = CASTLE_BONUS or {}
CASTLE_BONUS.EXPERIENCE_BONUS = 1 + CONFIG.bonusPercent / 100
CASTLE_BONUS.checkDominantGuild = function(guildId, castleType)
	if castleType ~= "WOE" then return false, 0 end
	local s = state()
	if not s or s.bonusGuild ~= guildId or s.bonusUntil <= os.time() then return false, 0 end
	return true, s.bonusUntil - os.time()
end
