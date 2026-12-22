-- Idioma da Rotten Blood: configuracao da conta no site, com portugues padrao.
RottenBloodLocale = RottenBloodLocale or {}

local selectedColumn
local cache = {}
local cacheSeconds = 60

local function normalize(value)
	value = tostring(value or ""):lower():gsub("%s+", "")
	if value == "" or value == "--" then return "pt" end
	local portuguese = { pt = true, br = true, bra = true, brazil = true, brasil = true, ptbr = true, ["pt-br"] = true, portuguese = true, portugues = true, ao = true, mz = true }
	local spanish = { es = true, esp = true, spain = true, ["españa"] = true, espana = true, spanish = true, espanhol = true, ar = true, bo = true, cl = true, co = true, cr = true, cu = true, ["do"] = true, ec = true, sv = true, gt = true, hn = true, mx = true, ni = true, pa = true, py = true, pe = true, pr = true, uy = true, ve = true }
	local english = { en = true, eng = true, us = true, usa = true, gb = true, uk = true, english = true, ingles = true, ca = true, au = true, nz = true, ie = true }
	if portuguese[value] or value:match("^pt[_%-]") then return "pt" end
	if spanish[value] or value:match("^es[_%-]") then return "es" end
	if english[value] or value:match("^en[_%-]") then return "en" end
	return "pt"
end

local function accountLanguageColumn()
	if selectedColumn ~= nil then return selectedColumn or nil end
	local query = db.storeQuery([[SELECT `COLUMN_NAME` FROM `INFORMATION_SCHEMA`.`COLUMNS`
		WHERE `TABLE_SCHEMA` = DATABASE() AND `TABLE_NAME` = 'accounts'
		AND `COLUMN_NAME` IN ('country', 'nationality', 'language', 'locale')
		ORDER BY FIELD(`COLUMN_NAME`, 'country', 'nationality', 'language', 'locale') LIMIT 1]])
	if not query then selectedColumn = false return nil end
	selectedColumn = result.getString(query, "COLUMN_NAME")
	result.free(query)
	return selectedColumn
end

function RottenBloodLocale.language(player)
	if not player then return "pt" end
	local accountId = player:getAccountId()
	local entry = cache[accountId]
	local now = os.time()
	if entry and now < entry.expiresAt then return entry.language end
	local column = accountLanguageColumn()
	local language = "pt"
	if column then
		local query = db.storeQuery(("SELECT `%s` AS `quest_language` FROM `accounts` WHERE `id` = %d LIMIT 1")
			:format(column, accountId))
		if query then
			language = normalize(result.getString(query, "quest_language"))
			result.free(query)
		end
	end
	cache[accountId] = { language = language, expiresAt = now + cacheSeconds }
	return language
end

local messages = {
	pt = {
		dailyWon = "Parabéns! Você derrotou Bakragore e conquistou +0,1%% de dano permanente! Bônus total da Rotten Blood: %.1f%%. Você poderá participar novamente na próxima rodada.",
		dailyAlready = "Você já recebeu o bônus da Rotten Blood nesta rodada. Aguarde a próxima rodada para participar novamente.",
		entryCompleted = "Você já concluiu a Rotten Blood nesta rodada. A entrada será liberada na próxima abertura.",
		stageResume = "Rotten Blood: você voltou para a fase %d (%s).",
		stageAdvanced = "Rotten Blood: %s foi derrotado! Fase %d (%s) liberada. Se morrer, você poderá retomar essa fase nesta rodada.",
		stageLocked = "Rotten Blood: conclua a fase %d (%s) antes de enfrentar %s.",
		bossAlreadyDefeated = "Você já derrotou %s nesta rodada. A alavanca ficará disponível na próxima rodada.",
		bossMemberAlreadyDefeated = "Rotten Blood: %s já derrotou %s nesta rodada e só poderá usar a alavanca na próxima rodada.",
		bossMemberCompleted = "Rotten Blood: %s já concluiu a missão nesta rodada e só poderá usar a alavanca na próxima rodada.",
		diffTitle = "Dificuldade: %s",
		diffPrompt = "Escolha a dificuldade (%d/%d). O limite do grupo é %d. A vitória libera mais 3 níveis.",
		diffChoice = "Nível %d | +%d%% vida | +%d%% dano | +%s%% loot",
		diffStart = "Iniciar", diffCancel = "Cancelar", diffPrev = "Anterior", diffNext = "Próxima",
		diffWaiting = "[Rotten Blood] Aguarde o líder escolher a dificuldade.",
		diffInvalid = "Selecione uma dificuldade válida.",
		diffUnavailable = "[Rotten Blood] Seleção de dificuldade indisponível.",
		diffOpenFailed = "[Rotten Blood] Não foi possível abrir a seleção de dificuldade.",
		diffGroupChanged = "[Rotten Blood] O grupo mudou. Puxe a alavanca novamente.",
		diffApplyFailed = "[Rotten Blood] Não foi possível aplicar a dificuldade selecionada.",
		diffModifierDamage = "Jogadores e summons recebem %d%% mais dano.",
		diffModifierHealth = "A vida do boss aumenta em %d%%.",
		diffModifierLoot = "%s%% mais loot.",
		diffModifierMoonsilver = "A chance compensatória de Moonsilver aumenta após vitórias sem esse loot.",
		entryClosed = "A entrada da Rotten Blood abre diariamente das 10h às 11h e das 19h às 20h, no horário de Brasília.",
		levelRequired = "Você precisa ter nível 250 ou superior para entrar.",
		offeringsInsufficient = "Suas oferendas ao mestre sanguíneo deste reino foram insuficientes. Você não pode passar.",
		teleportedOutside = "Você foi teletransportado para fora.",
		alreadyAccess = "Você já tem acesso.",
		sacrificeKeeper = "Encontre o guardião das lágrimas sangrentas e ofereça seus fluidos vitais ao mestre sanguíneo deste reino.",
		sacrificeTear = "Reforce o sacrifício com uma lágrima sangrenta para selar a troca com o mestre sanguíneo deste reino.",
		sacrificeAccepted = "Seu sacrifício foi aceito pelo mestre sanguíneo deste reino.",
		sacrificesAccepted = "Seus sacrifícios foram aceitos pelo mestre sanguíneo deste reino. Siga adiante e regue sua raiz com as águas da vida.",
		bakragoreDeath = "Você morreu no covil de Bakragore e perdeu %d nível(is) de mácula! Mácula atual: %d.",
		reservoirExhausted = "Você já esgotou este reservatório.",
		reservoirPoints = "Você precisa alcançar 100 pontos para entrar.",
		murcionIconRequired = "Você precisa de %d pontos no ícone da seta para acessar a alavanca de Murcion.",
		rottenChargeRequired = "Você precisa de %d Rotten Charges de %s para acessar a alavanca. Progresso atual: %d.",
		essenceImpossible = "Isso não é possível.",
		essenceFlameActive = "Esta chama já foi ativada.",
		essenceActivated = "Essencia de %s ativada.",
		energyDischarge = "A descarga de energia enfraqueceu a resistência do boss por instantes! PREPARE-SE PARA 2 ATAQUES MASSIVOS AO ALVO PRINCIPAL!",
		rottenCharge = "A carga podre vai explodir!",
		rottenChargeSoon = "A CARGA PODRE VAI EXPLODIR EM BREVE!",
		massiveAttackFirst = "Você recebeu %d de dano de %s no primeiro ataque massivo!",
		massiveAttackSecond = "Você recebeu %d de dano de %s no segundo ataque massivo!",
		damageEnergy = "energia",
		damageAgony = "agonia",
		npcGreet = "Mortal! Se você está em uma {missao} para servir ao deus do sangue, meu mestre, seja bem-vindo!",
		npcBye = "Até logo.",
		npcByeName = "Até logo, |PLAYERNAME|.",
		npcAlreadyStarted = "Você já iniciou esta missão.",
		npcRotten1 = "Primeiro, você deve enfrentar os dois pares de gêmeos malignos que espreitam no reino além daqui. ...",
		npcRotten2 = "Somente após vencer os quatro, o caminho até a fonte da vileza, Bakragore, será aberto. ...",
		npcRotten3 = "E mesmo essa vitória será apenas o começo.",
		npcSacrifice1 = "Para entrar no reino do mestre sanguíneo e destruir sua prole, é indispensável oferecer um sacrifício suficiente. ...",
		npcSacrifice2 = "Encontre e mate o guardião das lágrimas sangrentas. Leve o néctar de seus olhos ao deus do sangue e apresente a oferenda no altar sacrificial. ...",
		npcSacrifice3 = "Somente depois disso você poderá entrar no fluido sagrado. Mas também existe um {atalho} um pouco mais rápido.",
		npcDetour1 = "Entendo. Serei franco: todo sacrifício de sangue tem seu preço. Dinheiro também agrada ao deus do sangue... ...",
		npcDetour2 = "São cinco milhões de moedas de ouro. Eu... meu mestre ficará satisfeito. Você aceita esse sacrifício?",
		npcConfirmPay = "Você aceita pagar 5000000 moedas de ouro? Não haverá volta depois que nossa... transação terminar. Tem certeza?",
		npcNoGold = "Desculpe, você não tem ouro suficiente.",
		npcPaid = "O acordo foi selado. O acordo está concluído.",
		npcNo = "Tudo bem, então não.",
		leverOccupied = "Já há alguém enfrentando %s.",
		leverLevel = "Todos os jogadores precisam ser nível %d ou superior.",
		leverCooldown = "Você precisa esperar %s para enfrentar %s novamente!",
		leverTeamCooldown = "Um membro do seu grupo precisa esperar %s para enfrentar %s novamente!",
		leverPlayers = "Você precisa de %d jogadores aptos para este desafio.",
		leverDisabled = "Este boss esta temporariamente desativado.",
		leverAfterKill = "%s foi derrotado. Você tem %d segundos para sair da sala.",
	},
	en = {
		dailyWon = "Congratulations! You defeated Bakragore and earned +0.1%% permanent damage! Total Rotten Blood bonus: %.1f%%. You can complete the quest again at the next opening, at 10:00 or 19:00 (Brasilia time).",
		dailyAlready = "You already earned this opening's Rotten Blood bonus. Return at the next opening, at 10:00 or 19:00 (Brasilia time).",
		entryCompleted = "You have already completed Rotten Blood during this opening. Entry will be available again at the next opening, at 10:00 or 19:00 (Brasilia time).",
		stageResume = "Rotten Blood: you returned to stage %d (%s).",
		stageAdvanced = "Rotten Blood: %s has been defeated! Stage %d (%s) unlocked. If you die, you can resume this stage today.",
		stageLocked = "Rotten Blood: complete stage %d (%s) before fighting %s.",
		bossAlreadyDefeated = "You have already defeated %s during this opening. This lever will be available again at the next opening, at 10:00 or 19:00 (Brasilia time).",
		bossMemberAlreadyDefeated = "Rotten Blood: %s already defeated %s during this opening and cannot use this lever again before 00:00 (Brasilia time).",
		bossMemberCompleted = "Rotten Blood: %s already completed the quest during this opening and cannot use this lever before 00:00 (Brasilia time).",
		diffTitle = "Difficulty: %s",
		diffPrompt = "Choose a difficulty (%d/%d). The group's limit is %d. Victory unlocks 3 more levels.",
		diffChoice = "Level %d | +%d%% health | +%d%% damage | +%s%% loot",
		diffStart = "Start", diffCancel = "Cancel", diffPrev = "Previous", diffNext = "Next",
		diffWaiting = "[Rotten Blood] Wait for the leader to choose the difficulty.",
		diffInvalid = "Select a valid difficulty.",
		diffUnavailable = "[Rotten Blood] Difficulty selection is unavailable.",
		diffOpenFailed = "[Rotten Blood] Difficulty selection could not be opened.",
		diffGroupChanged = "[Rotten Blood] The group changed. Use the lever again.",
		diffApplyFailed = "[Rotten Blood] The selected difficulty could not be applied.",
		diffModifierDamage = "Players and summons take %d%% more damage.",
		diffModifierHealth = "Boss health increases by %d%%.",
		diffModifierLoot = "%s%% more loot.",
		diffModifierMoonsilver = "Moonsilver bad luck protection increases after victories without that loot.",
		entryClosed = "The Rotten Blood entrance opens daily from 10:00 to 11:00 and from 19:00 to 20:00 (Brasilia time).",
		levelRequired = "You need to be at least level 250 to enter.",
		offeringsInsufficient = "Your offerings to this realm's sanguine master are insufficient. You cannot pass.",
		teleportedOutside = "You have been teleported outside.",
		alreadyAccess = "You already have access.",
		sacrificeKeeper = "Find the keeper of the blooded tears and offer his life fluids to this realm's sanguine master.",
		sacrificeTear = "Reinforce your sacrifice with a blooded tear to seal this bargain with the sanguine master.",
		sacrificeAccepted = "Your sacrifice has been accepted by the sanguine master.",
		sacrificesAccepted = "Your sacrifices have been accepted by the sanguine master. Go forth and bedew your root with the waters of life.",
		bakragoreDeath = "You died in Bakragore's lair and lost %d taint level(s)! Current taint: %d.",
		reservoirExhausted = "You have already exhausted this reservoir.",
		reservoirPoints = "You need to reach 100 points to enter.",
		murcionIconRequired = "You need %d points on the arrow icon to reach Murcion's lever.",
		rottenChargeRequired = "You need %d %s Rotten Charges to reach the lever. Current progress: %d.",
		essenceImpossible = "That is not possible.",
		essenceFlameActive = "This flame has already been activated.",
		essenceActivated = "Essence of %s activated.",
		energyDischarge = "The energy discharge briefly weakened the boss! PREPARE FOR 2 MASSIVE ATTACKS ON THE MAIN TARGET!",
		rottenCharge = "The rotten charge is going to explode!",
		rottenChargeSoon = "THE ROTTEN CHARGE WILL EXPLODE SOON!",
		massiveAttackFirst = "You received %d %s damage from the first massive attack!",
		massiveAttackSecond = "You received %d %s damage from the second massive attack!",
		damageEnergy = "energy",
		damageAgony = "agony",
		npcGreet = "Mortal! If you are on a {quest} to serve the blood god, my master - be greeted!",
		npcBye = "Bye.",
		npcByeName = "Bye, |PLAYERNAME|.",
		npcAlreadyStarted = "You have already started this quest.",
		npcRotten1 = "First you must fight the two pairs of evil twins that lurk in the realm beyond here. ...",
		npcRotten2 = "Only when you have defeated all four will the path to Bakragore open. ...",
		npcRotten3 = "And even that victory will be only the beginning.",
		npcSacrifice1 = "To enter the sanguine master's realm and destroy its spawn, a sufficient sacrifice is required. ...",
		npcSacrifice2 = "Find and slay the keeper of blooded tears. Bring the nectar of his eyes to the blood god and present your offering at the altar. ...",
		npcSacrifice3 = "Only then may you enter the sacred fluid. There is also a slightly faster {detour}.",
		npcDetour1 = "I see. Every blood sacrifice has its price. Blood money will please the blood god just as well... ...",
		npcDetour2 = "The price is five million gold pieces. I... my master will be pleased. Do you accept?",
		npcConfirmPay = "Will you pay 5000000 gold pieces? There is no turning back after our transaction is complete. Are you sure?",
		npcNoGold = "Sorry, you do not have enough gold.",
		npcPaid = "The bargain has been made. The business is done.",
		npcNo = "Very well, then.",
		leverOccupied = "Someone is already fighting %s.",
		leverLevel = "All players need to be level %d or higher.",
		leverCooldown = "You must wait %s to face %s again!",
		leverTeamCooldown = "A team member must wait %s to face %s again!",
		leverPlayers = "You need %d qualified players for this challenge.",
		leverDisabled = "This boss is temporarily disabled.",
		leverAfterKill = "%s has been defeated. You have %d seconds to leave the room.",
	},
	es = {
		dailyWon = "Felicidades! Derrotaste a Bakragore y ganaste +0,1%% de dano permanente! Bono total de Rotten Blood: %.1f%%. Podras completar la mision otra vez en la proxima apertura, a las 10:00 o 19:00 (hora de Brasilia).",
		dailyAlready = "Ya recibiste el bono de Rotten Blood de esta apertura. Vuelve en la proxima apertura, a las 10:00 o 19:00 (hora de Brasilia).",
		entryCompleted = "Ya completaste Rotten Blood en esta apertura. La entrada estara disponible otra vez en la proxima apertura, a las 10:00 o 19:00 (hora de Brasilia).",
		stageResume = "Rotten Blood: regresaste a la fase %d (%s).",
		stageAdvanced = "Rotten Blood: %s fue derrotado! Fase %d (%s) desbloqueada. Si mueres, podras continuar esta fase hoy.",
		stageLocked = "Rotten Blood: completa la fase %d (%s) antes de enfrentar a %s.",
		bossAlreadyDefeated = "Ya derrotaste a %s en esta apertura. Esta palanca estara disponible otra vez en la proxima apertura, a las 10:00 o 19:00 (hora de Brasilia).",
		bossMemberAlreadyDefeated = "Rotten Blood: %s ya derroto a %s en esta apertura y no puede usar esta palanca otra vez antes de las 00:00 (hora de Brasilia).",
		bossMemberCompleted = "Rotten Blood: %s ya completo la mision en esta apertura y no puede usar esta palanca antes de las 00:00 (hora de Brasilia).",
		diffTitle = "Dificultad: %s",
		diffPrompt = "Elige la dificultad (%d/%d). El limite del grupo es %d. La victoria desbloquea 3 niveles mas.",
		diffChoice = "Nivel %d | +%d%% vida | +%d%% dano | +%s%% botin",
		diffStart = "Iniciar", diffCancel = "Cancelar", diffPrev = "Anterior", diffNext = "Siguiente",
		diffWaiting = "[Rotten Blood] Espera a que el lider elija la dificultad.",
		diffInvalid = "Elige una dificultad valida.",
		diffUnavailable = "[Rotten Blood] La seleccion de dificultad no esta disponible.",
		diffOpenFailed = "[Rotten Blood] No se pudo abrir la seleccion de dificultad.",
		diffGroupChanged = "[Rotten Blood] El grupo cambio. Usa la palanca otra vez.",
		diffApplyFailed = "[Rotten Blood] No se pudo aplicar la dificultad seleccionada.",
		diffModifierDamage = "Jugadores e invocaciones reciben %d%% mas dano.",
		diffModifierHealth = "La vida del boss aumenta un %d%%.",
		diffModifierLoot = "%s%% mas botin.",
		diffModifierMoonsilver = "La proteccion de mala suerte de Moonsilver aumenta tras victorias sin ese botin.",
		entryClosed = "La entrada de Rotten Blood abre todos los dias de 10:00 a 11:00 y de 19:00 a 20:00 (hora de Brasilia).",
		levelRequired = "Necesitas al menos nivel 250 para entrar.",
		offeringsInsufficient = "Tus ofrendas al maestro sanguineo de este reino son insuficientes. No puedes pasar.",
		teleportedOutside = "Has sido teletransportado fuera.",
		alreadyAccess = "Ya tienes acceso.",
		sacrificeKeeper = "Encuentra al guardian de las lagrimas sangrientas y ofrece sus fluidos vitales al maestro sanguineo.",
		sacrificeTear = "Refuerza tu sacrificio con una lagrima sangrienta para sellar el trato.",
		sacrificeAccepted = "Tu sacrificio fue aceptado por el maestro sanguineo.",
		sacrificesAccepted = "Tus sacrificios fueron aceptados. Sigue adelante y riega tu raiz con las aguas de la vida.",
		bakragoreDeath = "Moriste en la guarida de Bakragore y perdiste %d nivel(es) de mancha! Mancha actual: %d.",
		reservoirExhausted = "Ya agotaste este deposito.",
		reservoirPoints = "Necesitas alcanzar 100 puntos para entrar.",
		murcionIconRequired = "Necesitas %d puntos en el icono de flecha para acceder a la palanca de Murcion.",
		rottenChargeRequired = "Necesitas %d Rotten Charges de %s para acceder a la palanca. Progreso actual: %d.",
		essenceImpossible = "Eso no es posible.",
		essenceFlameActive = "Esta llama ya fue activada.",
		essenceActivated = "Esencia de %s activada.",
		energyDischarge = "La descarga de energia debilito brevemente al boss! PREPARATE PARA 2 ATAQUES MASIVOS AL OBJETIVO PRINCIPAL!",
		rottenCharge = "La carga podrida va a explotar!",
		rottenChargeSoon = "LA CARGA PODRIDA EXPLOTARA PRONTO!",
		massiveAttackFirst = "Recibiste %d de dano de %s en el primer ataque masivo!",
		massiveAttackSecond = "Recibiste %d de dano de %s en el segundo ataque masivo!",
		damageEnergy = "energia",
		damageAgony = "agonia",
		npcGreet = "Mortal! Si estas en una {mision} para servir al dios de la sangre, mi amo, bienvenido!",
		npcBye = "Adios.",
		npcByeName = "Adios, |PLAYERNAME|.",
		npcAlreadyStarted = "Ya comenzaste esta mision.",
		npcRotten1 = "Primero debes enfrentar a los dos pares de gemelos malignos que acechan en el reino mas alla de aqui. ...",
		npcRotten2 = "Solo despues de vencer a los cuatro se abrira el camino hacia Bakragore. ...",
		npcRotten3 = "Y aun esa victoria sera solo el principio.",
		npcSacrifice1 = "Para entrar en el reino del maestro sanguineo y destruir su prole, necesitas un sacrificio suficiente. ...",
		npcSacrifice2 = "Encuentra y mata al guardian de las lagrimas sangrientas. Lleva el nectar de sus ojos al dios de la sangre y presenta la ofrenda en el altar. ...",
		npcSacrifice3 = "Solo entonces podras entrar en el fluido sagrado. Tambien existe un {atajo} mas rapido.",
		npcDetour1 = "Entiendo. Todo sacrificio de sangre tiene su precio. El dinero tambien agrada al dios de la sangre... ...",
		npcDetour2 = "El precio es cinco millones de monedas de oro. Yo... mi amo estara satisfecho. Aceptas?",
		npcConfirmPay = "Pagaras 5000000 monedas de oro? No habra vuelta atras cuando termine nuestra transaccion. Estas seguro?",
		npcNoGold = "Lo siento, no tienes suficiente oro.",
		npcPaid = "El trato esta sellado. El negocio termino.",
		npcNo = "Esta bien, entonces no.",
		leverOccupied = "Ya hay alguien luchando contra %s.",
		leverLevel = "Todos los jugadores deben tener nivel %d o superior.",
		leverCooldown = "Debes esperar %s para enfrentar a %s otra vez!",
		leverTeamCooldown = "Un miembro de tu grupo debe esperar %s para enfrentar a %s otra vez!",
		leverPlayers = "Necesitas %d jugadores aptos para este desafio.",
		leverDisabled = "Este boss esta desactivado temporalmente.",
		leverAfterKill = "%s fue derrotado. Tienes %d segundos para salir de la sala.",
	},
}

function RottenBloodLocale.text(player, key, ...)
	local language = RottenBloodLocale.language(player)
	local template = (messages[language] and messages[language][key]) or messages.pt[key]
	if not template then return key end
	if select("#", ...) > 0 then return template:format(...) end
	return template
end

function RottenBloodLocale.duration(seconds)
	seconds = math.max(0, math.floor(tonumber(seconds) or 0))
	local days = math.floor(seconds / 86400)
	local hours = math.floor((seconds % 86400) / 3600)
	local minutes = math.ceil((seconds % 3600) / 60)
	if days > 0 then return ("%dd %dh %dmin"):format(days, hours, minutes) end
	if hours > 0 then return ("%dh %dmin"):format(hours, minutes) end
	return ("%dmin"):format(math.max(1, minutes))
end

function RottenBloodLocale.isBoss(name)
	name = tostring(name or ""):lower()
	return name == "bakragore" or name == "chagorz" or name == "ichgahal" or
		name == "murcion" or name == "vemiath"
end
