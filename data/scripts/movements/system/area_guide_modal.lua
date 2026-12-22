-- Modal informativo exibido apenas uma vez por personagem e por area.
-- Defina diretamente abaixo as coordenadas {x, y, z} dos tiles de entrada de cada area.
-- Enquanto positions estiver vazio, aquela mensagem permanecera desativada.

local MODAL_ID = 86120
local EVENT_NAME = "AreaGuideModalWindow"

-- Controle temporario: existe apenas enquanto o servidor estiver ligado.
-- Ao reiniciar o servidor (ou recarregar movements), as mensagens voltam a aparecer.
local viewedGuides = {}

-- Idioma salvo pelo site na tabela accounts. A coluna e detectada automaticamente.
local nationalityColumn
local languageByAccount = {}

local function normalizeLanguage(value)
	value = tostring(value or ""):lower():gsub("%s+", "")
	if value == "" or value == "--" then return "pt" end
	local portuguese = { br = true, bra = true, brazil = true, brasil = true, pt = true, ptbr = true, ["pt-br"] = true, portuguese = true, portugues = true, ao = true, mz = true }
	local spanish = { es = true, esp = true, spain = true, ["españa"] = true, espana = true, spanish = true, espanhol = true, ar = true, bo = true, cl = true, co = true, cr = true, cu = true, ["do"] = true, ec = true, sv = true, gt = true, hn = true, mx = true, ni = true, pa = true, py = true, pe = true, pr = true, uy = true, ve = true }
	local english = { en = true, eng = true, us = true, usa = true, gb = true, uk = true, english = true, ingles = true, ca = true, au = true, nz = true, ie = true }
	if spanish[value] then return "es" end
	if english[value] then return "en" end
	if portuguese[value] then return "pt" end
	-- Para os demais paises disponibilizados pelo MyAAC, ingles e o fallback internacional.
	return "en"
end

local function detectNationalityColumn()
	if nationalityColumn ~= nil then return nationalityColumn or nil end
	local query = db.storeQuery([[SELECT `COLUMN_NAME` FROM `INFORMATION_SCHEMA`.`COLUMNS`
		WHERE `TABLE_SCHEMA` = DATABASE() AND `TABLE_NAME` = 'accounts'
		AND `COLUMN_NAME` IN ('country', 'nationality', 'language', 'locale')
		ORDER BY FIELD(`COLUMN_NAME`, 'country', 'nationality', 'language', 'locale') LIMIT 1]])
	if not query then nationalityColumn = false return nil end
	nationalityColumn = result.getString(query, "COLUMN_NAME")
	result.free(query)
	return nationalityColumn
end

local function getPlayerLanguage(player)
	local accountId = player:getAccountId()
	if languageByAccount[accountId] then return languageByAccount[accountId] end
	local column = detectNationalityColumn()
	if not column then languageByAccount[accountId] = "pt" return "pt" end
	local query = db.storeQuery(string.format("SELECT `%s` AS `guide_language` FROM `accounts` WHERE `id` = %d LIMIT 1", column, accountId))
	local language = "pt"
	if query then
		language = normalizeLanguage(result.getString(query, "guide_language"))
		result.free(query)
	end
	languageByAccount[accountId] = language
	return language
end

local function formatTime(seconds, language)
	seconds = math.max(0, tonumber(seconds) or 0)
	local days = math.floor(seconds / 86400)
	local hours = math.floor((seconds % 86400) / 3600)
	local minutes = math.floor((seconds % 3600) / 60)
	if days > 0 then
		return string.format("%dd %dh %dmin", days, hours, minutes)
	end
	return string.format("%dh %dmin", hours, minutes)
end

local function getGuildName(guildId)
	guildId = tonumber(guildId) or 0
	if guildId <= 0 then
		return nil
	end

	local ok, guild = pcall(Guild, guildId)
	if ok and guild then
		return guild:getName()
	end
	return nil
end

local function getCastle24Message(_, language)
	language = language or "pt"
	local guildId
	if CASTLE_SYSTEM and CASTLE_SYSTEM.WOE and CASTLE_SYSTEM.WOE.GET_DOMINANT then
		local ok, value = pcall(CASTLE_SYSTEM.WOE.GET_DOMINANT)
		if ok then
			guildId = tonumber(value)
		end
	end

	local guildName = getGuildName(guildId)
	if not guildName then
		if language == "en" then return "Castle24H\n\nNo guild currently dominates this castle. Conquer the area with your guild to claim control." end
		if language == "es" then return "Castle24H\n\nActualmente ninguna guild domina este castillo. Conquista el area con tu guild para asumir el control." end
		return "Castle24H\n\nNo momento, nenhuma guilda controla este castelo. Conquiste a área com sua guilda para assumir o controle."
	end

	local timeText = "Tempo de domínio: não informado"
	if CASTLE_BONUS and CASTLE_BONUS.checkDominantGuild then
		local ok, active, timeLeft = pcall(CASTLE_BONUS.checkDominantGuild, guildId, "WOE")
		if ok and active and tonumber(timeLeft) then
			timeLeft = math.max(0, tonumber(timeLeft))
			local castle24Duration = 24 * 60 * 60
			if timeLeft <= castle24Duration then
				timeText = string.format(
					"Tempo dominando: %s\nTempo restante: %s",
					formatTime(castle24Duration - timeLeft, language),
					formatTime(timeLeft, language)
				)
			else
				timeText = "Tempo restante: " .. formatTime(timeLeft, language)
			end
		end
	end

	if language == "en" then
		return string.format("Castle24H\n\nDominant guild: %s\n%s\n\nDefend the castle to keep control of the area.", guildName, timeText:gsub("Tempo dominando", "Time in control"):gsub("Tempo restante", "Time remaining"):gsub("Tempo de domínio: não informado", "Time in control: not available"))
	end
	if language == "es" then
		return string.format("Castle24H\n\nGuild dominante: %s\n%s\n\nDefiende el castillo para mantener el control del area.", guildName, timeText:gsub("Tempo dominando", "Tiempo dominando"):gsub("Tempo restante", "Tiempo restante"):gsub("Tempo de domínio: não informado", "Tiempo de dominio: no informado"))
	end
	return string.format(
		"Castle24H\n\nGuilda dominante: %s\n%s\n\nDefenda o castelo para manter o controle da área.",
		guildName,
		timeText
	)
end

local function getCastleWarMessage(_, language)
	language = language or "pt"
	local guildId
	local query = db.storeQuery("SELECT `guild_id` FROM `castle_war` WHERE `active` = 1 LIMIT 1")
	if query then
		guildId = result.getNumber(query, "guild_id")
		result.free(query)
	end

	local guildName = getGuildName(guildId)
	if not guildName then
		if language == "en" then return "CastleWar\n\nNo guild currently dominates CastleWar.\n\nDominant guild benefit: +30% experience." end
		if language == "es" then return "CastleWar\n\nActualmente ninguna guild domina CastleWar.\n\nBeneficio de la guild dominante: +30% de experiencia." end
		return "CastleWar\n\nNo momento, nenhuma guilda controla o CastleWar.\n\nBenefício da guilda dominante: +30% de experiência."
	end
	if language == "en" then return string.format("CastleWar\n\nDominant guild: %s\nCurrent benefit: +30%% experience for members of the dominant guild.", guildName) end
	if language == "es" then return string.format("CastleWar\n\nGuild dominante: %s\nBeneficio actual: +30%% de experiencia para los miembros de la guild dominante.", guildName) end

	return string.format(
		"CastleWar\n\nGuilda dominante: %s\nBenefício atual: +30%% de experiência para os membros da guilda dominante.",
		guildName
	)
end

local function getCompletedQuestsMessage(player, language)
	language = language or "pt"
	local completed = {}
	for _, quest in pairs(Game.getQuests() or {}) do
		local ok, isCompleted = pcall(function()
			return quest:isCompleted(player)
		end)
		if ok and isCompleted then
			completed[#completed + 1] = quest.name or "Quest sem nome"
		end
	end

	table.sort(completed)
	if #completed == 0 then
		if language == "en" then return "Quest Area\n\nYou have not completed any quest registered in the Quest Log yet. Explore the area and complete challenges to expand your list." end
		if language == "es" then return "Area de Quests\n\nTodavia no completaste ninguna quest registrada en el Quest Log. Explora el area y completa desafios para ampliar tu lista." end
		return "Área de Quests\n\nVocê ainda não concluiu nenhuma quest registrada no Quest Log. Explore a área e complete desafios para aumentar sua lista."
	end

	local heading = language == "en" and "Completed quests" or language == "es" and "Quests completadas" or "Missões concluídas"
	local lines = { string.format("%s: %d\n", heading, #completed) }
	local displayLimit = math.min(#completed, 30)
	for index = 1, displayLimit do
		lines[#lines + 1] = string.format("- %s", completed[index])
	end
	if #completed > displayLimit then
		local remainder = language == "en" and "\n... and %d more completed quest(s)." or language == "es" and "\n... y %d quest(s) completada(s) mas." or "\n... e mais %d quest(s) concluida(s)."
		lines[#lines + 1] = string.format(remainder, #completed - displayLimit)
	end
	return table.concat(lines, "\n")
end

local guides = {
	{
		key = "forge",
		positions = {32392, 32153, 7},
		title = "Sistema de Forja",
		message = "Bem-vindo a Forja!\n\nUtilize este local para aprimorar seus equipamentos. Confira os materiais, custos e a chance de sucesso antes de confirmar cada operacao. Itens e recursos utilizados podem ser consumidos durante o processo.",
	},
	{
		key = "exclusive_cave",
		positions = {32114, 32371, 5},
		title = "Cave Exclusiva",
		message = "Bem-vindo à Cave Exclusiva!\n\nEsta área de caça é reservada. Confira o tempo disponível antes de entrar e retire seus itens antes que o acesso expire.",
	},
	{
		key = "boss_rooms",
		positions = {194, 187, 6},
		title = "Sala de Bosses",
		message = "Bem-vindo à Sala de Bosses!\n\nMonte seu grupo antes de acionar a alavanca. A sala possui limite de tempo e não permite a entrada de outro grupo enquanto estiver ocupada. Ao derrotar o chefe, recolha os itens obtidos e deixe a área dentro do prazo informado.",
	},
	{
		key = "soul_pit",
		positions = {32351, 31035, 4},
		title = "Soul Pit",
		message = "Bem-vindo ao Soul Pit!\n\nPosicione até 5 jogadores nos pisos de entrada e use um Soul Core no obelisco. São quatro ondas e você tem 10 minutos para concluir o desafio. Todos os monstros têm +500% de vida.\n\nApós derrotar o chefe final, os sobreviventes saem em 10 segundos e recebem +1% permanente de XP contra aquela criatura, até +100%. As ondas intermediárias não concedem bônus. As penalidades habituais de morte se aplicam.",
	},
	{
		key = "mining",
		positions = {891, 65, 6},
		title = "Sistema de Mining",
		message = "Bem-vindo ao sistema de mineração!\n\nUtilize a ferramenta de mineração nos pontos permitidos para obter recursos. Os resultados podem variar conforme o ponto minerado e as regras do sistema. Aguarde o tempo de renovação antes de tentar minerar novamente.",
	},
	{
		key = "book_world",
		positions = {32524, 32514, 8},
		title = "Book World",
		message = "Bem-vindo a Book World!\n\nExplore a area, observe os livros, pistas e mecanismos encontrados pelo caminho. Algumas etapas dependem da interacao com objetos ou da conclusao de desafios anteriores.",
	},
	{
		key = "warzones",
		positions = {645, 90, 7},
		title = "WarZones",
		message = "Bem-vindo as WarZones!\n\nOrganize seu grupo e siga as instrucoes de cada zona. As areas possuem criaturas, mecanismos e bosses proprios. Permaneca com o grupo e acompanhe as mensagens do servidor para concluir cada etapa.",
	},
	{
		key = "roulettes",
		positions = {6002, 6024, 11},
		title = "Sistema de Roletas",
		message = "Bem-vindo ao sistema de Roletas!\n\nConfira o custo e as recompensas disponíveis antes de jogar. Cada tentativa consome o recurso indicado e o prêmio é definido conforme as chances configuradas no sistema.",
	},
	{
		key = "imbuement_area",
		positions = {150, 48, 7},
		title = "Area de Imbuement",
		message = "Imbuements disponíveis por equipamento:\n\nHelmets: Mana Leech, skills de combate, Shielding e, em itens específicos, Magic Level ou Life Leech.\n\nArmors: Life Leech e proteções contra Fire, Ice, Earth, Energy, Death e Holy. Alguns equipamentos especiais também aceitam Mana Leech.\n\nLegs: atualmente não existem legs registradas para receber imbuement.\n\nBoots: Walking Speed.\n\nBackpacks: Capacity. Quivers especiais também podem aceitar Distance Fighting.\n\nShields e spellbooks: Shielding e proteções elementais. Equipamentos especiais também podem aceitar Life Leech e Mana Leech.\n\nSwords, axes e clubs: skill da arma, Critical Hit, Life Leech, Mana Leech e, quando permitido, dano elemental.\n\nBows e crossbows: Distance Fighting, Critical Hit, Life Leech, Mana Leech e dano elemental.\n\nRods, wands e staffs: Magic Level, Mana Leech, Critical Hit, Life Leech e dano elemental.\n\nO item precisa possuir slots e aceitar o tipo e o nível de imbuement escolhido.",
	},
	{
		key = "initial_hunts",
		positions = {32239, 32182, 5},
		title = "Hunts Iniciais",
		message = "Guia de caça:\n\n1. Escolha uma área de caça adequada ao seu nível e à sua vocação.\n2. Prepare poções, runas e equipamentos. Reserve capacidade para carregar os itens obtidos.\n3. Comece nas áreas de caça iniciais e avance conforme seu nível e sua resistência aumentarem.\n4. A partir do nível 200, utilize a área VIP Free. Lá, os monstros são mais numerosos e reaparecem mais depressa.\n5. Ao se tornar VIP, você terá acesso a áreas de caça exclusivas e receberá um bônus de 25% de experiência.\n\nRespeite os limites de cada área e escolha criaturas compatíveis com seu personagem.",
	},
	{
		key = "manual_trainer",
		positions = {32678, 32436, 6},
		title = "Trainer Manual",
		message = "Bem-vindo ao Trainer Manual!\n\nAqui você pode treinar suas habilidades pela forma tradicional. Também é possível adquirir exercise weapons e utilizá-las nos exercise dummies. Esse método permite treinar 100% mais rápido do que o treinamento tradicional.\n\nEscolha a exercise weapon correspondente à sua vocação e confira a quantidade de cargas antes de iniciar.",
	},
	{
		key = "castle_24h",
		positions = {32476, 32105, 7},
		title = "Castle24H",
		message = getCastle24Message,
	},
	{
		key = "castle_war",
		positions = {1300, 1280, 6},
		title = "CastleWar",
		message = getCastleWarMessage,
	},
	{
		key = "completed_quests",
		positions = {32370, 32129, 9},
		title = "Missões concluídas",
		message = getCompletedQuestsMessage,
	},
	{
		key = "other_systems",
		positions = {},
		title = "Informações da área",
		message = "Bem-vindo!\n\nEsta área possui regras e mecanismos proprios. Leia atentamente as mensagens do servidor e interaja com os objetos do local para conhecer seu funcionamento.",
	},
}

local translations = {
	en = {
		forge = { title = "Forge System", message = "Welcome to the Forge!\n\nUse this place to upgrade your equipment. Check the materials, costs and success chance before confirming each operation. Items and resources may be consumed during the process." },
		exclusive_cave = { title = "Exclusive Cave", message = "Welcome to the Exclusive Cave!\n\nThis area provides a reserved cave according to the server rules. Check your available time before entering and remove your belongings before the period expires." },
		boss_rooms = { title = "Boss Rooms", message = "Welcome to the Boss Rooms!\n\nAssemble your team before pulling the lever. Each room has a time limit and blocks other teams while occupied. After defeating the boss, collect the loot and leave within the displayed time." },
		soul_pit = { title = "Soul Pit", message = "Welcome to Soulpit!\n\nBring up to 5 players to the entrance tiles and use a Soul Core on the obelisk. Defeat 4 waves within 10 minutes. All arena monsters have +500% health.\n\nAfter the final boss dies, survivors leave in 10 seconds and receive +1% permanent XP against that creature, up to +100%. Intermediate waves grant no bonus. Normal death penalties apply." },
		mining = { title = "Mining System", message = "Welcome to Mining!\n\nUse the mining tool at valid mining spots to obtain resources. Results depend on the spot and system rules. Wait for the renewal time before mining the same spot again." },
		book_world = { title = "Book World", message = "Welcome to Book World!\n\nExplore the area and pay attention to books, clues and mechanisms. Some stages require interaction with objects or completion of previous challenges." },
		warzones = { title = "WarZones", message = "Welcome to the WarZones!\n\nOrganize your team and follow each zone's instructions. Every area has its own creatures, mechanisms and bosses. Stay with your group and follow the server messages." },
		roulettes = { title = "Roulette System", message = "Welcome to the Roulette System!\n\nCheck the cost and available rewards before playing. Each attempt consumes the indicated resource and the prize follows the configured chances." },
		imbuement_area = { title = "Imbuement Area", message = "Available imbuements by equipment:\n\nHelmets: Mana Leech, combat skills, Shielding and, on specific items, Magic Level or Life Leech.\n\nArmors: Life Leech and Fire, Ice, Earth, Energy, Death and Holy protection. Some special armors also accept Mana Leech.\n\nLegs: currently no registered legs accept imbuements.\n\nBoots: Walking Speed.\n\nBackpacks: Capacity. Special quivers may accept Distance Fighting.\n\nShields and spellbooks: Shielding and elemental protection. Special items may accept Life Leech and Mana Leech.\n\nSwords, axes and clubs: weapon skill, Critical Hit, Life Leech, Mana Leech and elemental damage when allowed.\n\nBows and crossbows: Distance Fighting, Critical Hit, Life Leech, Mana Leech and elemental damage.\n\nRods, wands and staffs: Magic Level, Mana Leech, Critical Hit, Life Leech and elemental damage.\n\nThe item must have slots and support the selected imbuement type and level." },
		initial_hunts = { title = "Starting Hunts", message = "Hunting guide:\n\n1. Choose a hunt suitable for your level and vocation.\n2. Prepare potions, runes, equipment and capacity for loot.\n3. Begin in the starting hunts and advance as you gain levels and resistance.\n4. At level 200, use the Free VIP area: its respawns are denser and faster.\n5. VIP players gain access to magnificent exclusive hunts and +25% experience.\n\nRespect each area's limits and choose creatures suitable for your character." },
		manual_trainer = { title = "Manual Trainer", message = "Welcome to the Manual Trainer!\n\nHere you can train skills traditionally. You can also acquire exercise weapons and use them on exercise dummies, training 100% faster than the traditional method.\n\nChoose the exercise weapon for your vocation and check its charges before starting." },
		castle_24h = { title = "Castle24H" }, castle_war = { title = "CastleWar" },
		completed_quests = { title = "Completed Quests" },
		other_systems = { title = "Area Information", message = "Welcome!\n\nThis area has its own rules and mechanisms. Read the server messages carefully and interact with local objects to learn how it works." },
	},
	es = {
		forge = { title = "Sistema de Forja", message = "Bienvenido a la Forja!\n\nUtiliza este lugar para mejorar tus equipos. Revisa los materiales, costos y la probabilidad de exito antes de confirmar. Los items y recursos pueden ser consumidos durante el proceso." },
		exclusive_cave = { title = "Cave Exclusiva", message = "Bienvenido a la Cave Exclusiva!\n\nEsta area ofrece una cave reservada segun las reglas del servidor. Revisa el tiempo disponible antes de entrar y retira tus pertenencias antes de que termine el periodo." },
		boss_rooms = { title = "Sala de Bosses", message = "Bienvenido a la Sala de Bosses!\n\nForma tu grupo antes de accionar la palanca. La sala tiene limite de tiempo y bloquea otros grupos mientras esta ocupada. Al derrotar al boss, recoge el loot y sal dentro del plazo indicado." },
		soul_pit = { title = "Soul Pit", message = "Bienvenido a Soulpit!\n\nReune hasta 5 jugadores en los pisos de entrada y usa un Soul Core en el obelisco. Son 4 oleadas y un limite de 10 minutos. Los monstruos tienen +500% de vida.\n\nTras derrotar al jefe final, los supervivientes salen en 10 segundos y reciben +1% permanente de XP contra esa criatura, hasta +100%. Las oleadas intermedias no dan bonus. La muerte tiene las penalizaciones normales." },
		mining = { title = "Sistema de Mining", message = "Bienvenido al sistema de Mining!\n\nUtiliza la herramienta de mining en los puntos permitidos para obtener recursos. Los resultados dependen del punto y de las reglas del sistema. Espera el tiempo de renovacion antes de intentarlo nuevamente." },
		book_world = { title = "Book World", message = "Bienvenido a Book World!\n\nExplora el area y observa los libros, pistas y mecanismos. Algunas etapas requieren interactuar con objetos o completar desafios anteriores." },
		warzones = { title = "WarZones", message = "Bienvenido a las WarZones!\n\nOrganiza tu grupo y sigue las instrucciones de cada zona. Cada area tiene criaturas, mecanismos y bosses propios. Permanece con tu grupo y sigue los mensajes del servidor." },
		roulettes = { title = "Sistema de Ruletas", message = "Bienvenido al sistema de Ruletas!\n\nRevisa el costo y las recompensas antes de jugar. Cada intento consume el recurso indicado y el premio se define segun las probabilidades configuradas." },
		imbuement_area = { title = "Area de Imbuement", message = "Imbuements disponibles por equipo:\n\nHelmets: Mana Leech, skills de combate, Shielding y, en items especificos, Magic Level o Life Leech.\n\nArmors: Life Leech y protecciones Fire, Ice, Earth, Energy, Death y Holy. Algunos equipos especiales aceptan Mana Leech.\n\nLegs: actualmente no hay legs registradas para imbuement.\n\nBoots: Walking Speed.\n\nBackpacks: Capacity. Quivers especiales pueden aceptar Distance Fighting.\n\nShields y spellbooks: Shielding y protecciones elementales. Items especiales pueden aceptar Life Leech y Mana Leech.\n\nSwords, axes y clubs: skill del arma, Critical Hit, Life Leech, Mana Leech y daño elemental cuando sea permitido.\n\nBows y crossbows: Distance Fighting, Critical Hit, Life Leech, Mana Leech y daño elemental.\n\nRods, wands y staffs: Magic Level, Mana Leech, Critical Hit, Life Leech y daño elemental.\n\nEl item necesita slots y debe aceptar el tipo y nivel de imbuement seleccionado." },
		initial_hunts = { title = "Hunts Iniciales", message = "Guia de hunts:\n\n1. Elige una hunt adecuada para tu level y vocation.\n2. Prepara potions, runes, equipos y capacity para el loot.\n3. Comienza en las hunts iniciales y avanza al ganar levels y resistencia.\n4. Al level 200, utiliza el area VIP Free: sus respawns son mas densos y rapidos.\n5. Los jugadores VIP acceden a hunts magnificas y exclusivas, ademas de +25% de experiencia.\n\nRespeta los limites de cada area y elige criaturas adecuadas para tu personaje." },
		manual_trainer = { title = "Trainer Manual", message = "Bienvenido al Trainer Manual!\n\nAqui puedes entrenar tus skills de forma tradicional. Tambien puedes adquirir exercise weapons y utilizarlas en exercise dummies, entrenando 100% mas rapido.\n\nElige la exercise weapon correspondiente a tu vocation y revisa sus charges antes de comenzar." },
		castle_24h = { title = "Castle24H" }, castle_war = { title = "CastleWar" },
		completed_quests = { title = "Quests Completadas" },
		other_systems = { title = "Informacion del Area", message = "Bienvenido!\n\nEsta area tiene reglas y mecanismos propios. Lee atentamente los mensajes del servidor e interactua con los objetos para conocer su funcionamiento." },
	},
}

local modalEvent = CreatureEvent(EVENT_NAME)

function modalEvent.onModalWindow(player, modalWindowId, buttonId, choiceId)
	if modalWindowId ~= MODAL_ID then
		return true
	end
	return true
end

modalEvent:register()

local function showGuide(creature, guide)
	local player = creature:getPlayer()
	if not player then
		return true
	end

	local playerGuid = player:getGuid()
	viewedGuides[playerGuid] = viewedGuides[playerGuid] or {}
	if viewedGuides[playerGuid][guide.key] then
		return true
	end

	player:registerEvent(EVENT_NAME)

	local language = getPlayerLanguage(player)
	local localizedGuide = translations[language] and translations[language][guide.key] or nil
	local title = localizedGuide and localizedGuide.title or guide.title
	local message = guide.message
	if type(message) == "function" then
		local ok, generatedMessage = pcall(message, player, language)
		local fallback = language == "en" and "The information for this area could not be loaded."
			or language == "es" and "No fue posible cargar la informacion de esta area."
			or "Não foi possível carregar as informações desta área."
		message = ok and generatedMessage or fallback
	elseif localizedGuide and localizedGuide.message then
		message = localizedGuide.message
	end

	local buttonText = "OK"
	local window = ModalWindow(MODAL_ID, title, message)
	window:addButton(1, buttonText)
	window:setDefaultEnterButton(1)
	window:setDefaultEscapeButton(1)
	window:setPriority(false)
	window:sendToPlayer(player)

	-- A leitura fica somente na memoria e e apagada ao reiniciar o servidor.
	viewedGuides[playerGuid][guide.key] = true
	return true
end

for _, guide in ipairs(guides) do
	local configuredGuide = guide
	local configuredPositions = configuredGuide.positions or {}

	-- Aceita uma coordenada curta: positions = {x, y, z}.
	if type(configuredPositions) == "table"
		and type(configuredPositions[1]) == "number"
		and type(configuredPositions[2]) == "number"
		and type(configuredPositions[3]) == "number" then
		configuredPositions = { Position(configuredPositions[1], configuredPositions[2], configuredPositions[3]) }
	end

	-- Tambem aceita positions = Position(x, y, z).
	if configuredPositions.x and configuredPositions.y and configuredPositions.z then
		configuredPositions = { configuredPositions }
	end

	for _, guidePosition in ipairs(configuredPositions) do
		-- Para varias entradas, aceita: {{x, y, z}, {x, y, z}}.
		if type(guidePosition) == "table"
			and type(guidePosition[1]) == "number"
			and type(guidePosition[2]) == "number"
			and type(guidePosition[3]) == "number" then
			guidePosition = Position(guidePosition[1], guidePosition[2], guidePosition[3])
		end

		if type(guidePosition) == "userdata" or type(guidePosition) == "table" then
			local guideMovement = MoveEvent()
			function guideMovement.onStepIn(creature, item, position, fromPosition)
				return showGuide(creature, configuredGuide)
			end

			guideMovement:type("stepin")
			guideMovement:position(guidePosition)
			guideMovement:register()
		else
			print(string.format("[AreaGuideModal] Posicao invalida na configuracao '%s'.", configuredGuide.key))
		end
	end
end
