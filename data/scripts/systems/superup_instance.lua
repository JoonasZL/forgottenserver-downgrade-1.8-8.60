-- SuperUP: one-player exclusive hunting session.
-- The room is reused through the engine instance ID; no map copies are created.

local CONFIG = {
	-- Configure this Action ID on the lever in the map editor. The lever position
	-- itself is intentionally not fixed, so it can be moved without editing Lua.
	leverActionId = 61010,
	-- Put this Action ID on the exit teleport placed inside the instance room.
	exitTeleportActionId = 61011,
	exitPosition = Position(112, 39, 9),
	playerSpawnPosition = Position(112, 41, 9),
	instanceFrom = Position(99, 40, 9),
	instanceTo = Position(126, 61, 9),
	templePosition = Position(155, 55, 7),
	requiredItemId = 8153, -- Cave Exclusiva access item. Consumed when a new session starts.
	durationSeconds = 4 * 60 * 60,
	-- Applied to the monster's base XP before stages, stamina, Prey and the
	-- regular server rates. It is only active while the player is in a live
	-- SuperUP instance.
	experienceBonusPercent = 25,
	reentryCooldownSeconds = 60,
	postHuntCooldownSeconds = 5 * 60,
	-- Persistent timestamps: a restart must not reset either the paid hunt or cooldown.
	sessionEndsStorage = 458930,
	cooldownEndsStorage = 458931,
	modalId = 91860,
	extendedOpcode = 221, -- Reserved exclusively for the Astra SuperUP interface.
	instanceStartId = 760000,
	maxAlive = 18,
	spawnIntervalSeconds = 5,
}

-- Ordered from the weakest package to the strongest. Every monster name below
-- was checked against this server's registered monster types.
local HUNTS = {
	{
		key = "deathlings", name = "Deathlings", lookType = 1073,
		description = "Deathling Scout e Deathling Spellsinger.",
		monsters = {"Deathling Scout", "Deathling Spellsinger"},
	},
	{
		key = "deeper_banuta", name = "Deeper Banuta -8", lookType = 345,
		description = "Souleater, Eternal Guardian, Hydra, Serpent Spawn e Medusa.",
		monsters = {"Souleater", "Eternal Guardian", "Hydra", "Serpent Spawn", "Medusa"},
	},
	{
		key = "diremaw_task", name = "Diremaw Task Area", lookType = 1033,
		description = "Deepworm e Diremaw.",
		monsters = {"Deepworm", "Diremaw"},
	},
	{
		key = "candia_mines", name = "Candia Mines -2", lookType = 1739,
		description = "Nibblemaw, Honey Elemental e Candy Horror.",
		monsters = {"Nibblemaw", "Honey Elemental", "Candy Horror"},
	},
	{
		key = "norcferatu_east", name = "Norcferatu East", lookType = 1852,
		description = "Norcferatu Minion, Norcferatu Nightweaver, Norcferatu Heartless e Norcferatu Abomination.",
		monsters = {"Norcferatu Minion", "Norcferatu Nightweaver", "Norcferatu Heartless", "Norcferatu Abomination"},
	},
	{
		key = "asura_mirror", name = "Asura Mirror", lookType = 150,
		description = "Midnight Asura, Dawnfire Asura e Frost Flower Asura.",
		monsters = {"Midnight Asura", "Dawnfire Asura", "Frost Flower Asura"},
	},
	{
		key = "zao_draken_walls", name = "Zaoan Draken Walls", lookType = 334,
		description = "Draken Warmaster, Draken Spellweaver, Draken Abomination e Draken Elite.",
		monsters = {"Draken Warmaster", "Draken Spellweaver", "Draken Abomination", "Draken Elite"},
	},
	{
		key = "spike_8", name = "Spike -8", lookType = 55,
		description = "Vulcongra, Lost Husher, Drillworm, Lost Thrower, Wyrm e Behemoth.",
		monsters = {"Vulcongra", "Lost Husher", "Drillworm", "Lost Thrower", "Wyrm", "Behemoth"},
	},
	{
		key = "marapur_nagas", name = "Marapur Nagas", lookType = 1565,
		description = "Naga Archer, Makara e Naga Warrior.",
		monsters = {"Naga Archer", "Makara", "Naga Warrior"},
	},
	{
		key = "summer_court", name = "Elfos de Fogo (Summer Court)", lookType = 1137,
		description = "Arachnophobica, Crazed Summer Rearguard, Crazed Summer Vanguard e Thanatursus.",
		monsters = {"Arachnophobica", "Crazed Summer Rearguard", "Crazed Summer Vanguard", "Thanatursus"},
	},
	{
		key = "winter_court", name = "Elfos de Gelo (Winter Court)", lookType = 1137,
		description = "Arachnophobica, Crazed Winter Rearguard, Crazed Winter Vanguard, Soul-Broken Harbinger e Thanatursus.",
		monsters = {"Arachnophobica", "Crazed Winter Rearguard", "Crazed Winter Vanguard", "Soul-Broken Harbinger", "Thanatursus"},
	},
	{
		key = "golems_catacombs", name = "Golems Catacombs", lookType = 603,
		description = "Worker Golem, Glooth Golem, Rustheap Golem e War Golem.",
		monsters = {"Worker Golem", "Glooth Golem", "Rustheap Golem", "War Golem"},
	},
	{
		key = "oramond_hideout", name = "Oramond Mountain Hideout", lookType = 231,
		description = "Betrayed Wraith, Fury, Lost Soul, Dark Torturer e Undead Dragon.",
		monsters = {"Betrayed Wraith", "Fury", "Lost Soul", "Dark Torturer", "Undead Dragon"},
	},
	{
		key = "roshamuul", name = "Roshamuul", lookType = 594,
		description = "Shock Head, Frazzlemaw, Retching Horror, Choking Fear, Silencer e Guzzlemaw.",
		monsters = {"Shock Head", "Frazzlemaw", "Retching Horror", "Choking Fear", "Silencer", "Guzzlemaw"},
	},
	{
		key = "roshamuul_bones", name = "Roshamuul Bones", lookType = 594,
		description = "Frazzlemaw, Silencer e Guzzlemaw.",
		monsters = {"Frazzlemaw", "Silencer", "Guzzlemaw"},
	},
	{
		key = "upper_roshamuul", name = "Upper Roshamuul", lookType = 586,
		description = "Retching Horror, Choking Fear e Silencer.",
		monsters = {"Retching Horror", "Choking Fear", "Silencer"},
	},
	{
		key = "roshamuul_mines", name = "Roshamuul Mines", lookType = 593,
		description = "Feversleep e Terrorsleep.",
		monsters = {"Feversleep", "Terrorsleep"},
	},
	{
		key = "prison_2", name = "Prison -2", lookType = 233,
		description = "Betrayed Wraith, Plaguesmith, Dark Torturer, Hellhound e Demon.",
		monsters = {"Betrayed Wraith", "Plaguesmith", "Dark Torturer", "Hellhound", "Demon"},
	},
	{
		key = "buried_cathedral", name = "Buried Cathedral", lookType = 1122,
		description = "Ripper Spectre, Gazer Spectre, Arachnophobica e Burster Spectre.",
		monsters = {"Ripper Spectre", "Gazer Spectre", "Arachnophobica", "Burster Spectre"},
	},
	{
		key = "haunted_nexus", name = "Haunted Nexus Temple", lookType = 1135,
		description = "Ripper Spectre e Arachnophobica.",
		monsters = {"Ripper Spectre", "Arachnophobica"},
	},
	{
		key = "warzone_1", name = "Warzone 1", lookType = 499,
		description = "Humongous Fungus, Stone Devourer, Armadile e Hideous Fungus.",
		monsters = {"Humongous Fungus", "Stone Devourer", "Armadile", "Hideous Fungus"},
	},
	{
		key = "warzone_2", name = "Warzone 2", lookType = 496,
		description = "Infected Weeper, Magma Crawler, Lost Berserker, Weeper e Lava Golem.",
		monsters = {"Infected Weeper", "Magma Crawler", "Lost Berserker", "Weeper", "Lava Golem"},
	},
	{
		key = "warzone_3", name = "Warzone 3", lookType = 498,
		description = "Lost Berserker, Ironblight, Orewalker e Cliff Strider.",
		monsters = {"Lost Berserker", "Ironblight", "Orewalker", "Cliff Strider"},
	},
	{
		key = "warzone_4", name = "Warzone 4", lookType = 1037,
		description = "Mole, Drillworm, Elder Wyrm, Chasm Spawn e Lava Lurker.",
		monsters = {"Mole", "Drillworm", "Elder Wyrm", "Chasm Spawn", "Lava Lurker"},
	},
	{
		key = "warzone_5", name = "Warzone 5", lookType = 1036,
		description = "High Voltage Elemental, Cave Devourer e Tunnel Tyrant.",
		monsters = {"High Voltage Elemental", "Cave Devourer", "Tunnel Tyrant"},
	},
	{
		key = "warzone_6", name = "Warzone 6", lookType = 1034,
		description = "Spit Nettle, Deepworm, Diremaw e Humongous Fungus.",
		monsters = {"Spit Nettle", "Deepworm", "Diremaw", "Humongous Fungus"},
	},
	{
		key = "warzone_7", name = "Warzone 7 (Antrum of the Fallen)", lookType = 1403,
		description = "Blemished Spawn, Afflicted Strider e Eyeless Devourer.",
		monsters = {"Blemished Spawn", "Afflicted Strider", "Eyeless Devourer"},
	},
	{
		key = "warzone_8", name = "Warzone 8", lookType = 1405,
		description = "Lavafungus, Streaked Devourer e Lavaworm.",
		monsters = {"Lavafungus", "Streaked Devourer", "Lavaworm"},
	},
	{
		key = "flimsy_lost_souls", name = "Flimsy Lost Souls Venore", lookType = 1268,
		description = "Flimsy Lost Soul, Mean Lost Soul e Freakish Lost Soul.",
		monsters = {"Flimsy Lost Soul", "Mean Lost Soul", "Freakish Lost Soul"},
	},
	{
		key = "cobra_bastion", name = "Cobra Bastion -1", lookType = 1217,
		description = "Cobra Assassin, Cobra Scout e Cobra Vizier.",
		monsters = {"Cobra Assassin", "Cobra Scout", "Cobra Vizier"},
	},
	{
		key = "bashmu", name = "Bashmu", lookType = 1408,
		description = "Juvenile Bashmu e Bashmu.",
		monsters = {"Juvenile Bashmu", "Bashmu"},
	},
	{
		key = "falcon", name = "Falcon", lookType = 1071,
		description = "Falcon Paladin e Falcon Knight.",
		monsters = {"Falcon Paladin", "Falcon Knight"},
	},
	{
		key = "feru_way", name = "Feru Way", lookType = 855,
		description = "Vexclaw, Grimeleech e Hellflayer.",
		monsters = {"Vexclaw", "Grimeleech", "Hellflayer"},
	},
	{
		key = "issavi_puzzle", name = "Issavi Puzzle Chambers", lookType = 1188,
		description = "Burning Gladiator, Sphinx, Crypt Warden e Lamassu.",
		monsters = {"Burning Gladiator", "Sphinx", "Crypt Warden", "Lamassu"},
	},
	{
		key = "issavi_sewers", name = "Issavi Sewers", lookType = 1200,
		description = "Priestess of the Wild Sun, Black Sphinx Acolyte e Burning Gladiator.",
		monsters = {"Priestess of the Wild Sun", "Black Sphinx Acolyte", "Burning Gladiator"},
	},
	{
		key = "ebb_and_flow", name = "Ebb and Flow", lookType = 1294,
		description = "Capricious Phantom, Hazardous Phantom, Turbulent Elemental e Bony Sea Devil.",
		monsters = {"Capricious Phantom", "Hazardous Phantom", "Turbulent Elemental", "Bony Sea Devil"},
	},
	{
		key = "earth_library", name = "Books - Earth Library", lookType = 1066,
		description = "Biting Book, Cursed Book e Rage Squid.",
		monsters = {"Biting Book", "Cursed Book", "Rage Squid"},
	},
	{
		key = "energy_library", name = "Books - Energy Library", lookType = 1061,
		description = "Energetic Book, Deathling Scout e Deathling Spellsinger.",
		monsters = {"Energetic Book", "Deathling Scout", "Deathling Spellsinger"},
	},
	{
		key = "fire_library", name = "Books - Fire Library", lookType = 1061,
		description = "Burning Book, Rage Squid e Squid Warden.",
		monsters = {"Burning Book", "Rage Squid", "Squid Warden"},
	},
	{
		key = "ice_library", name = "Books - Ice Library", lookType = 1061,
		description = "Icecold Book, Brain Squid e Flying Book.",
		monsters = {"Icecold Book", "Brain Squid", "Flying Book"},
	},
	{
		key = "gnomprona_west", name = "Gnomprona - West", lookType = 492,
		description = "Headpecker, Nighthunter, Mercurial Menace, Mantosaurus, Gorerilla, Gore Horn, Hulking Prehemoth, Undertaker, Noxious Ripptor e Sabretooth",
		monsters = {"Headpecker", "Nighthunter", "Mercurial Menace", "Mantosaurus", "Gorerilla", "Gore Horn", "Hulking Prehemoth", "Undertaker", "Noxious Ripptor", "Sabretooth"},
	},
	{
		key = "infernatil_seal", name = "Infernatil Seal", lookType = 1313,
		description = "Infernalist, Sineater Inferniarch, Gorger Inferniarch, Spellreaper Inferniarch, Infernal Phantom e Infernal Demon.",
		monsters = {"Infernalist", "Sineater Inferniarch", "Gorger Inferniarch", "Spellreaper Inferniarch", "Infernal Phantom", "Infernal Demon"},
	},
	{
		key = "jaded_roots", name = "Jaded Roots", lookType = 1762,
		description = "Rootthing Nutshell, Rootthing Bug Tracker, Rootthing Amber Shaper e Nighthunter.",
		monsters = {"Rootthing Nutshell", "Rootthing Bug Tracker", "Rootthing Amber Shaper", "Nighthunter"},
	},
	{
		key = "deeper_ingol", name = "Deeper Ingol", lookType = 1626,
		description = "Oozing Carcass, Meandering Mushroom, Rotten Man-Maggot e Sopping Carcass.",
		monsters = {"Oozing Carcass", "Meandering Mushroom", "Rotten Man-Maggot", "Sopping Carcass"},
	},
	{
		key = "nimmersatt", name = "Nimmersatt's Breeding Ground", lookType = 1315,
		description = "Courage Leech, Cloak of Terror e Brachiodemon.",
		monsters = {"Courage Leech", "Cloak of Terror", "Brachiodemon"},
	},
	{
		key = "podzilla_quara", name = "Podzilla Quara", lookType = 1758,
		description = "Quara Raider, Quara Looter e Quara Plunderer.",
		monsters = {"Quara Raider", "Quara Looter", "Quara Plunderer"},
	},
}

local sessions = {}
local nextInstanceId = CONFIG.instanceStartId

-- Public, read-only bridge used by the normal experience callback. Keeping the
-- check here means there is one source of truth for whether the player is
-- actually in a SuperUP room; no persistent storage/rate needs to be added or
-- removed when a session ends.
SuperUp = SuperUp or {}
function SuperUp.getExperienceBonus(player, source)
	if not player or not source or not source:isMonster() then
		return 0
	end

	local session = sessions[player:getGuid()]
	if not session or not session.instanceId or player:getInstanceId() ~= session.instanceId then
		return 0
	end

	return CONFIG.experienceBonusPercent
end

local spawnPositions = {
	Position(101, 42, 9), Position(104, 42, 9), Position(107, 42, 9), Position(110, 42, 9), Position(114, 42, 9), Position(117, 42, 9), Position(120, 42, 9), Position(123, 42, 9),
	Position(101, 45, 9), Position(104, 45, 9), Position(107, 45, 9), Position(110, 45, 9), Position(114, 45, 9), Position(117, 45, 9), Position(120, 45, 9), Position(123, 45, 9),
	Position(101, 48, 9), Position(104, 48, 9), Position(107, 48, 9), Position(110, 48, 9), Position(114, 48, 9), Position(117, 48, 9), Position(120, 48, 9), Position(123, 48, 9),
	Position(101, 51, 9), Position(104, 51, 9), Position(107, 51, 9), Position(110, 51, 9), Position(114, 51, 9), Position(117, 51, 9), Position(120, 51, 9), Position(123, 51, 9),
	Position(101, 54, 9), Position(104, 54, 9), Position(107, 54, 9), Position(110, 54, 9), Position(114, 54, 9), Position(117, 54, 9), Position(120, 54, 9), Position(123, 54, 9),
	Position(101, 57, 9), Position(104, 57, 9), Position(107, 57, 9), Position(110, 57, 9), Position(114, 57, 9), Position(117, 57, 9), Position(120, 57, 9), Position(123, 57, 9),
	Position(101, 60, 9), Position(104, 60, 9), Position(107, 60, 9), Position(110, 60, 9), Position(114, 60, 9), Position(117, 60, 9), Position(120, 60, 9), Position(123, 60, 9),
}

local function getHunt(key)
	for _, hunt in ipairs(HUNTS) do
		if hunt.key == key then
			return hunt
		end
	end
	return nil
end

-- Store purchases are delivered to the Store Inbox, which is deliberately not
-- searched by Player:getItemCount/removeItem.  The access ticket can therefore
-- be paid from either the normal inventory or the Store Inbox, but never from
-- any unrelated depot/inbox.
local function getStoreInboxAccessItem(player)
	local inbox = player:getStoreInbox()
	if not inbox then
		return nil
	end

	for _, item in ipairs(inbox:getItems(true)) do
		if item:getId() == CONFIG.requiredItemId then
			return item
		end
	end
	return nil
end

local function hasAccessItem(player)
	return player:getItemCount(CONFIG.requiredItemId) > 0 or getStoreInboxAccessItem(player) ~= nil
end

local function consumeAccessItem(player)
	if player:removeItem(CONFIG.requiredItemId, 1) then
		return true
	end

	local storeItem = getStoreInboxAccessItem(player)
	return storeItem and storeItem:remove(1) or false
end

local function sendAstra(player, message)
	if not (player.isUsingAstraClient and player:isUsingAstraClient()) then
		return false
	end
	local packet = NetworkMessage()
	packet:addByte(0x32)
	packet:addByte(CONFIG.extendedOpcode)
	packet:addString(message)
	packet:sendToPlayer(player)
	return true
end

local function getSpectators(instanceId)
	local area = Game.getInstanceArea(instanceId)
	if not area then return {} end
	local center = Position(math.floor((area.fromPos.x + area.toPos.x) / 2), math.floor((area.fromPos.y + area.toPos.y) / 2), area.fromPos.z)
	return Game.getSpectators(center, false, false, 20, 20, 20, 20)
end

local function cleanupRuntime(session)
	if not session or not session.instanceId then return end
	for _, creature in ipairs(getSpectators(session.instanceId)) do
		if creature:isMonster() and creature:getInstanceId() == session.instanceId then
			creature:remove()
		end
	end
	Game.unregisterInstanceArea(session.instanceId)
	session.instanceId = nil
	session.huntKey = nil
end

local function endSession(guid, expired)
	local session = sessions[guid]
	if not session then return end
	local player = session.playerId and Player(session.playerId) or nil
	if player and session.instanceId and player:getInstanceId() == session.instanceId then
		player:setInstanceIdRaw(0)
		if expired then
			player:teleportTo(CONFIG.templePosition, false, CONST_ME_NONE)
			player:sendTextMessage(MESSAGE_EVENT_ORANGE, "[SuperUP] O tempo na sua área de caça terminou. Você foi enviado ao templo.")
		end
	end
	cleanupRuntime(session)
	sessions[guid] = nil
	if player then
		player:setStorageValue(CONFIG.sessionEndsStorage, 0)
		sendAstra(player, "bonus|0")
		sendAstra(player, "close")
	end
end

local function leaveRuntime(player, reason, destination)
	local session = sessions[player:getGuid()]
	if not session or not session.instanceId then return false end
	local instanceId = session.instanceId
	if player:getInstanceId() == instanceId then
		player:setInstanceIdRaw(0)
		player:teleportTo(destination or CONFIG.templePosition, false, CONST_ME_NONE)
	end
	cleanupRuntime(session)
	session.reenterAt = os.time() + CONFIG.reentryCooldownSeconds
	player:sendTextMessage(MESSAGE_EVENT_ORANGE, string.format("[SuperUP] Instância encerrada. Aguarde 1 minuto para escolher outra área de caça (%s).", reason or "saida"))
	sendAstra(player, "bonus|0")
	sendAstra(player, "close")
	return true
end

local function sendSelection(player)
	local session = sessions[player:getGuid()]
	if not session then return end
	local remaining = session.endsAt and math.max(0, session.endsAt - os.time()) or CONFIG.durationSeconds
	if session.endsAt and remaining <= 0 then
		endSession(player:getGuid(), true)
		return
	end
	if player.isUsingAstraClient and player:isUsingAstraClient() then
		local rows = {}
		for _, hunt in ipairs(HUNTS) do
			rows[#rows + 1] = table.concat({hunt.key, hunt.name, hunt.description, hunt.lookType or 0}, "~")
		end
		sendAstra(player, "open|" .. remaining .. "|" .. table.concat(rows, "|"))
		return
	end

	player:registerEvent("SuperUpModal")
	local window = ModalWindow(CONFIG.modalId, "Cave Exclusiva - SuperUP", "Escolha a hunt. O tempo restante continua correndo fora da instancia.")
	for choiceId, hunt in ipairs(HUNTS) do
		window:addChoice(choiceId, hunt.name)
	end
	window:addButton(1, "Entrar")
	window:addButton(2, "Cancelar")
	window:setDefaultEnterButton(1)
	window:setDefaultEscapeButton(2)
	window:sendToPlayer(player)
end

local function spawnMonsters(session)
	local hunt = getHunt(session.huntKey)
	if not hunt or not session.instanceId then return end
	local alive = 0
	for _, creature in ipairs(getSpectators(session.instanceId)) do
		if creature:isMonster() and creature:getInstanceId() == session.instanceId then alive = alive + 1 end
	end
	for attempts = 1, #spawnPositions * 2 do
		if alive >= CONFIG.maxAlive then break end
		local monsterName = hunt.monsters[math.random(#hunt.monsters)]
		local position = spawnPositions[math.random(#spawnPositions)]
		local monster = Game.createMonster(monsterName, position, true, false, CONST_ME_NONE, session.instanceId)
		if monster then alive = alive + 1 end
	end
end

local function enterHunt(player, huntKey)
	local guid = player:getGuid()
	local session = sessions[guid]
	if not session or player:getInstanceId() ~= 0 or session.instanceId then return false end
	if session.endsAt and os.time() >= session.endsAt then endSession(guid, true) return false end
	if session.reenterAt and os.time() < session.reenterAt then
		player:sendTextMessage(MESSAGE_EVENT_ORANGE, "[SuperUP] Aguarde 1 minuto antes de criar novamente sua instância.")
		return false
	end
	if not session.endsAt and not hasAccessItem(player) then
		player:sendTextMessage(MESSAGE_EVENT_ORANGE, "[SuperUP] Você precisa ter o item Cave Exclusiva (ID " .. CONFIG.requiredItemId .. ") na mochila ou na Store Inbox para entrar.")
		return false
	end
	local hunt = getHunt(huntKey)
	if not hunt then return false end
	if not session.endsAt then
		-- The item is charged only when the player confirms a valid hunt, never for
		-- merely opening or cancelling the selection window.
		if not consumeAccessItem(player) then
			player:sendTextMessage(MESSAGE_EVENT_ORANGE, "[SuperUP] Não foi possível consumir o item Cave Exclusiva da mochila ou da Store Inbox.")
			return false
		end
		session.endsAt = os.time() + CONFIG.durationSeconds
		player:setStorageValue(CONFIG.sessionEndsStorage, session.endsAt)
		player:setStorageValue(CONFIG.cooldownEndsStorage, session.endsAt + CONFIG.postHuntCooldownSeconds)
	end
	nextInstanceId = nextInstanceId + 1
	session.instanceId = nextInstanceId
	session.huntKey = hunt.key
	Game.registerInstanceArea(session.instanceId, CONFIG.instanceFrom, CONFIG.instanceTo, 3) -- contain creatures + no death loss
	player:setInstanceIdRaw(session.instanceId)
	player:teleportTo(CONFIG.playerSpawnPosition, false, CONST_ME_NONE)
	CONFIG.playerSpawnPosition:sendMagicEffect(CONST_ME_TELEPORT, session.instanceId)
	spawnMonsters(session)
	player:sendTextMessage(MESSAGE_EVENT_ORANGE, "[SuperUP] Hunt iniciada: " .. hunt.name .. ". Bonus ativo: +" .. CONFIG.experienceBonusPercent .. "% de XP base. Use !superup sair para encerrar a instancia.")
	sendAstra(player, "bonus|" .. CONFIG.experienceBonusPercent)
	sendAstra(player, "active|" .. math.max(0, session.endsAt - os.time()) .. "|" .. hunt.name)
	return true
end

local entry = Action()
function entry.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	if player:getInstanceId() ~= 0 then return true end
	local now = os.time()
	local guid = player:getGuid()
	local session = sessions[guid]
	print(string.format("[SuperUP] Lever activated by %s at %d, %d, %d.", player:getName(), fromPosition.x, fromPosition.y, fromPosition.z))

	if not session then
		local storedEnd = player:getStorageValue(CONFIG.sessionEndsStorage)
		if storedEnd > now then
			session = {endsAt = storedEnd, playerId = player:getId()}
			sessions[guid] = session
		else
			if storedEnd > 0 then player:setStorageValue(CONFIG.sessionEndsStorage, 0) end
			local cooldownEnd = player:getStorageValue(CONFIG.cooldownEndsStorage)
			if cooldownEnd > now then
				local minutes = math.ceil((cooldownEnd - now) / 60)
				player:sendTextMessage(MESSAGE_EVENT_ORANGE, string.format("[SuperUP] Sua próxima Cave Exclusiva estará disponível em %d minuto(s).", minutes))
				return true
			end
			if not hasAccessItem(player) then
				player:sendTextMessage(MESSAGE_EVENT_ORANGE, "[SuperUP] Você precisa ter o item Cave Exclusiva (ID " .. CONFIG.requiredItemId .. ") na mochila ou na Store Inbox para acessar esta área de caça.")
				return true
			end
			session = {playerId = player:getId()}
			sessions[guid] = session
		end
	elseif session.endsAt and now >= session.endsAt then
		endSession(guid, true)
		return entry.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	elseif session.reenterAt and now < session.reenterAt then
		player:sendTextMessage(MESSAGE_EVENT_ORANGE, "[SuperUP] Aguarde 1 minuto para criar novamente sua instância com o tempo restante.")
		return true
	end

	session.playerId = player:getId()
	player:sendTextMessage(MESSAGE_STATUS_SMALL, "[SuperUP] Selecione a hunt para entrar.")
	sendSelection(player)
	return true
end
entry:aid(CONFIG.leverActionId)
entry:register()

local modal = CreatureEvent("SuperUpModal")
function modal.onModalWindow(player, modalWindowId, buttonId, choiceId)
	if modalWindowId == CONFIG.modalId and buttonId == 1 then
		local hunt = HUNTS[choiceId]
		if hunt then enterHunt(player, hunt.key) end
	end
	return true
end
modal:register()

local opcode = CreatureEvent("SuperUpOpcode")
function opcode.onExtendedOpcode(player, opcodeNumber, buffer)
	if opcodeNumber ~= CONFIG.extendedOpcode or not (player.isUsingAstraClient and player:isUsingAstraClient()) then return true end
	local huntKey = buffer:match("^select:([%w_%-]+)$")
	if huntKey then enterHunt(player, huntKey) end
	if buffer == "leave" then leaveRuntime(player, "saida solicitada") end
	return true
end
opcode:register()

local death = CreatureEvent("SuperUpDeath")
function death.onDeath(player)
	local session = sessions[player:getGuid()]
	if session and session.instanceId then
		-- At this point the core has already reset the player's instance ID and is
		-- finishing its normal death/respawn transaction. Teleporting from here
		-- races that transaction and can leave the client frozen at the temple.
		-- Only release the room; the core performs the temple respawn naturally.
		cleanupRuntime(session)
		session.reenterAt = os.time() + CONFIG.reentryCooldownSeconds
		player:sendTextMessage(MESSAGE_EVENT_ORANGE, "[SuperUP] Instância encerrada por morte. Aguarde 1 minuto para entrar novamente.")
		sendAstra(player, "bonus|0")
		sendAstra(player, "close")
	end
	return true
end
death:register()

local function ejectAtOneHealth(guid)
	local session = sessions[guid]
	if not session then return end
	session.ejecting = nil
	local player = session.playerId and Player(session.playerId) or nil
	if not player or not session.instanceId or player:getInstanceId() ~= session.instanceId then return end
	-- The fatal damage was capped below; keep the player alive even if another
	-- source attempted damage during the same game tick.
	if player:getHealth() < 1 then player:setHealth(1) end
	leaveRuntime(player, "vida esgotada")
	player:sendTextMessage(MESSAGE_EVENT_ORANGE, "[SuperUP] Sua vida chegou ao limite. Você foi levado ao templo com 1 de vida.")
end

local fatalGuard = CreatureEvent("SuperUpFatalGuard")
function fatalGuard.onHealthChange(player, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	local session = sessions[player:getGuid()]
	if not session or not session.instanceId or player:getInstanceId() ~= session.instanceId then
		return primaryDamage, primaryType, secondaryDamage, secondaryType
	end
	if session.ejecting then
		return 0, COMBAT_NONE, 0, COMBAT_NONE
	end

	local incomingDamage = math.max(0, -primaryDamage) + math.max(0, -secondaryDamage)
	if incomingDamage < player:getHealth() then
		return primaryDamage, primaryType, secondaryDamage, secondaryType
	end

	-- Keep exactly one hit point and move the player after the combat pipeline
	-- completes. This prevents Player::death() from ever starting in SuperUP.
	session.ejecting = true
	addEvent(ejectAtOneHealth, 1, player:getGuid())
	local damageType = primaryDamage < 0 and primaryType or secondaryType
	return -(player:getHealth() - 1), damageType, 0, COMBAT_NONE
end
fatalGuard:register()

local login = CreatureEvent("SuperUpLogin")
function login.onLogin(player)
	player:registerEvent("SuperUpDeath")
	player:registerEvent("SuperUpOpcode")
	player:registerEvent("SuperUpFatalGuard")
	return true
end
login:register()

local logout = CreatureEvent("SuperUpLogout")
function logout.onLogout(player)
	if sessions[player:getGuid()] and sessions[player:getGuid()].instanceId then leaveRuntime(player, "desconexao") end
	return true
end
logout:register()

local exitTeleport = MoveEvent()
function exitTeleport.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if player then
		leaveRuntime(player, "teleport de saida", CONFIG.exitPosition)
	end
	return true
end
exitTeleport:type("stepin")
exitTeleport:aid(CONFIG.exitTeleportActionId)
exitTeleport:register()

local command = TalkAction("!superup")
function command.onSay(player, words, param)
	if param:lower() == "sair" then
		leaveRuntime(player, "saida solicitada", CONFIG.exitPosition)
	else
		player:sendTextMessage(MESSAGE_STATUS_SMALL, "Use !superup sair para encerrar sua instancia atual.")
	end
	return false
end
command:separator(" ")
command:register()

local tick = GlobalEvent("SuperUpTick")
function tick.onThink(interval)
	local now = os.time()
	for guid, session in pairs(sessions) do
		if session.endsAt and now >= session.endsAt then
			endSession(guid, true)
		elseif session.instanceId then
			spawnMonsters(session)
		end
	end
	return true
end
tick:interval(CONFIG.spawnIntervalSeconds * 1000)
tick:register()
