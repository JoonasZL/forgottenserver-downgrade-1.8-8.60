-- Battle Pass season data.
--
-- This is the only file that should need changing when a new season starts:
-- 1. Change season.id (and rewards/missions as desired).
-- 2. Reload the server scripts or restart the server.
-- 3. Use /battlepass newseason as a GM.
--
-- All reward item ids below exist in this data pack. Replace them with the
-- season's final items before opening the season to players.

BattlePassConfig = {
	requirements = {
		minimumLevel = 8,
		requireVocation = true,
	},

	season = {
		id = "season-01-gold",
		-- Leave startsAt at 0 to start when /battlepass newseason is used.
		-- A Unix timestamp can be used to schedule a fixed start.
		startsAt = 0,
		durationDays = 35,
		resetHour = 10,
		-- A primeira temporada oferece 7.000 pontos em missoes gerais.
		-- O jogador precisa de 6.400 pontos para concluir os 80 niveis.
		maxStep = 80,
		pointsPerStep = 80,
	},

	deluxe = {
		price = 250,
	},

	reroll = {
		goldPerLevel = 800,
	},

	-- The shop unlocks when the player completes level 80. From then until the
	-- season ends, completed daily missions award their normal point value as
	-- shop points. `shopPoints` can be added to an individual daily mission to
	-- override that amount. All catalog data is seasonal and lives here.
	shop = {
		items = {
			{ id = 4, type = "item", title = "Stamina Extension", description = "One stamina extension delivered to your Store Inbox.", price = 350, itemId = 36725, count = 1, repeatable = true },
			{ id = 5, type = "item", title = "Training Dummy", description = "A training dummy delivered to your Store Inbox.", price = 700, itemId = 28558, count = 1, repeatable = true },
			{ id = 6, type = "item", title = "Durable Exercise Weapon", description = "A durable exercise weapon for your training.", price = 900, itemId = 35279, count = 1, repeatable = true },
			{ id = 7, type = "prey", title = "Prey Wildcards", description = "Receive two Prey wildcards.", price = 200, count = 2, repeatable = true },
			{ id = 8, type = "charms", title = "Charm Points", description = "Receive 50 charm points.", price = 600, count = 50, repeatable = true },
			{ id = 9, type = "outfit", title = "Dragon Slayer Outfit", description = "Unlock the Dragon Slayer outfit with the first addon.", price = 1800, male = { { looktype = 1289, name = "Dragon Slayer" } }, female = { { looktype = 1289, name = "Dragon Slayer" } }, addons = 1 },
		},
	},

	dailyMissions = {
		free = {
			{ id = "daily_hunt_100", type = "kill", name = "Cacador Diario", description = "Derrote 100 criaturas.", maxProgress = 100, points = 25, targets = "*" },
			{ id = "daily_steps_1500", type = "steps", name = "Passos da Jornada", description = "Caminhe 1.500 passos pelo mapa.", maxProgress = 1500, points = 25 },
			{ id = "daily_fishing_15", type = "fishing", name = "Pescaria Diaria", description = "Pesque 15 peixes com sucesso.", maxProgress = 15, points = 25 },
			{ id = "daily_reward_claim", type = "daily_reward", name = "Rotina Premiada", description = "Colete sua Daily Reward.", maxProgress = 1, points = 25 },
			{ id = "daily_exercise_lever", type = "exercise_purchase", name = "Preparacao Fisica", description = "Adquira uma exercise nas alavancas abaixo do templo.", maxProgress = 1, points = 25 },
			{ id = "daily_exclusive_cave", type = "exclusive_cave", name = "Cacador Exclusivo", description = "Acesse uma cave exclusiva valida.", maxProgress = 1, points = 25, unique = true },
			{ id = "daily_roulette", type = "roulette", name = "Tente a Sorte", description = "Complete uma rodada na roulette.", maxProgress = 1, points = 25 },
			{ id = "daily_task_hunt", type = "task_hunt", name = "Trabalho Concluido", description = "Conclua e resgate uma Task Hunt.", maxProgress = 1, points = 25 },
		},
		deluxe = {
			{ id = "daily_deluxe_hunt_250", type = "kill", name = "Cacador Deluxe", description = "Derrote 250 criaturas.", maxProgress = 250, points = 40, targets = "*" },
			{ id = "daily_deluxe_steps_3000", type = "steps", name = "Longa Jornada", description = "Caminhe 3.000 passos pelo mapa.", maxProgress = 3000, points = 40 },
			{ id = "daily_deluxe_fishing_30", type = "fishing", name = "Mestre Pescador", description = "Pesque 30 peixes com sucesso.", maxProgress = 30, points = 40 },
			{ id = "daily_deluxe_forge", type = "forge", name = "Fogo da Forja", description = "Conclua uma operacao de fusion na forja.", maxProgress = 1, points = 40, targets = { "fusion" } },
			{ id = "daily_deluxe_imbuement", type = "imbuement", name = "Poder Imbuido", description = "Aplique um imbuiment em um equipamento.", maxProgress = 1, points = 40 },
			{ id = "daily_deluxe_boss", type = "boss", name = "Desafio de Boss", description = "Derrote 2 bosses reconhecidos pelo passe.", maxProgress = 2, points = 40 },
			{ id = "daily_deluxe_runes", type = "critical_dodge", name = "Runas de Combate", description = "Aplique 2 runas de critical ou dodge com sucesso.", maxProgress = 2, points = 40 },
			{ id = "daily_deluxe_task", type = "task_hunt", name = "Especialista em Tasks", description = "Conclua e resgate 2 Task Hunts.", maxProgress = 2, points = 40 },
		},
	},

	-- Missoes gerais da primeira temporada. O progresso somente e registrado
	-- depois que a acao correspondente e concluida com sucesso.
	generalMissions = {
		{ id = "w1_steps_10000", type = "steps", tier = "silver", unlockWeek = 1, name = "Explorador Black", description = "Caminhe 10.000 passos pelo mapa.", maxProgress = 10000, points = 250 },
		{ id = "w1_first_promotion", type = "first_promotion", tier = "bronze", unlockWeek = 1, name = "Novo Patamar", description = "Adquira sua primeira promocao com o NPC Promotion.", maxProgress = 1, points = 150, eligibleVocations = { 1, 2, 3, 4, 9 } },
		{ id = "w1_exercise_2", type = "exercise_purchase", tier = "bronze", unlockWeek = 1, name = "Arsenal de Treino", description = "Adquira 2 exercises nas alavancas abaixo do templo.", maxProgress = 2, points = 150 },
		{ id = "w1_daily_5", type = "daily_reward", tier = "silver", unlockWeek = 1, name = "Boa Rotina", description = "Colete 5 Daily Rewards.", maxProgress = 5, points = 250 },
		{ id = "w1_hunt_1000", type = "kill", tier = "silver", unlockWeek = 1, name = "Inicio da Temporada", description = "Derrote 1.000 criaturas.", maxProgress = 1000, points = 250, targets = "*" },

		{ id = "w2_caves_3", type = "exclusive_cave", tier = "bronze", unlockWeek = 2, name = "Hunts Exclusivas", description = "Acesse caves exclusivas em 3 dias diferentes.", maxProgress = 3, points = 150, unique = true },
		{ id = "w2_fishing_100", type = "fishing", tier = "silver", unlockWeek = 2, name = "Pescador Experiente", description = "Pesque 100 peixes com sucesso.", maxProgress = 100, points = 250 },
		{ id = "w2_roulette_10", type = "roulette", tier = "silver", unlockWeek = 2, name = "Mestre da Sorte", description = "Complete 10 rodadas na roulette.", maxProgress = 10, points = 250 },
		{ id = "w2_tasks_3", type = "task_hunt", tier = "silver", unlockWeek = 2, name = "Cacador de Recompensas", description = "Conclua e resgate 3 Task Hunts.", maxProgress = 3, points = 250 },
		{ id = "w2_levels_25", type = "level_advance", tier = "gold", unlockWeek = 2, name = "Ascensao", description = "Avance 25 levels durante a temporada.", maxProgress = 25, points = 350 },

		{ id = "w3_warzones_123", type = "warzone", tier = "gold", unlockWeek = 3, name = "Conquistador das WarZones", description = "Finalize as WarZones 1, 2 e 3.", maxProgress = 3, points = 500, targets = { "warzone 1", "warzone 2", "warzone 3" }, unique = true },
		{ id = "w3_forge_5", type = "forge", tier = "silver", unlockWeek = 3, name = "Mestre da Forja", description = "Conclua 5 operacoes de fusion na forja.", maxProgress = 5, points = 250, targets = { "fusion" } },
		{ id = "w3_imbuements_5", type = "imbuement", tier = "silver", unlockWeek = 3, name = "Equipamento Imbuido", description = "Aplique 5 imbuiments.", maxProgress = 5, points = 250 },
		{ id = "w3_bosses_10", type = "boss", tier = "gold", unlockWeek = 3, name = "Destruidor de Bosses", description = "Derrote 10 bosses reconhecidos pelo passe.", maxProgress = 10, points = 350 },
		{ id = "w3_runes_10", type = "critical_dodge", tier = "silver", unlockWeek = 3, name = "Poder das Runas", description = "Aplique 10 runas de critical ou dodge com sucesso.", maxProgress = 10, points = 250 },

		{ id = "w4_steps_50000", type = "steps", tier = "gold", unlockWeek = 4, name = "Viajante Incansavel", description = "Caminhe 50.000 passos pelo mapa.", maxProgress = 50000, points = 350 },
		{ id = "w4_weekly_tasks_3", type = "weekly_task", tier = "silver", unlockWeek = 4, name = "Agenda Semanal", description = "Conclua 3 tarefas semanais.", maxProgress = 3, points = 250 },
		{ id = "w4_soulseals_100", type = "soul_seal", tier = "silver", unlockWeek = 4, name = "Alma Fortalecida", description = "Conquiste 100 Soul Seal Points em recompensas de tasks.", maxProgress = 100, points = 250 },
		{ id = "w4_skill_5", type = "skill_advance", tier = "gold", unlockWeek = 4, name = "Aprimoramento", description = "Avance 5 skills ou magic levels.", maxProgress = 5, points = 350 },
		{ id = "w4_gold_500kk", type = "gold_spent", tier = "gold", unlockWeek = 4, name = "Grande Investidor", description = "Gaste 500.000.000 gold nas alavancas do templo.", maxProgress = 500000000, points = 350 },

		{ id = "w5_hunt_5000", type = "kill", tier = "gold", unlockWeek = 5, name = "Veterano da Temporada", description = "Derrote 5.000 criaturas.", maxProgress = 5000, points = 350, targets = "*" },
		{ id = "w5_caves_5", type = "exclusive_cave", tier = "silver", unlockWeek = 5, name = "Dono da Cave", description = "Acesse caves exclusivas em 5 dias diferentes.", maxProgress = 5, points = 250, unique = true },
		{ id = "w5_roulette_30", type = "roulette", tier = "gold", unlockWeek = 5, name = "A Sorte Favorece os Bravos", description = "Complete 30 rodadas na roulette.", maxProgress = 30, points = 350 },
		{ id = "w5_exercise_5", type = "exercise_purchase", tier = "silver", unlockWeek = 5, name = "Treino de Elite", description = "Adquira 5 exercises nas alavancas abaixo do templo.", maxProgress = 5, points = 250 },
		{ id = "w5_tasks_10", type = "task_hunt", tier = "gold", unlockWeek = 5, name = "Lenda das Tasks", description = "Conclua e resgate 10 Task Hunts.", maxProgress = 10, points = 350 },
	},

	-- Supported reward types: item, randomItem, randomMount, exercise,
	-- doubleSkill, level, prey, xpBoost, regeneration, charms, outfit,
	-- extraSkill, multiItem and choiceItem. All item rewards go to the server's
	-- persistent Store Inbox, which is used as the Battle Pass reward inbox.
	rewards = {},
}

local reward = BattlePassConfig.rewards
local exerciseWeapons = { 28552, 28553, 28554, 28555, 28556, 28557, 50293 }
local durableWeapons = { 35279, 35280, 35281, 35282, 35283, 35284, 50294 }
local lastingWeapons = { 35285, 35286, 35287, 35288, 35289, 35290, 50295 }

local function item(itemId, count, charges)
	return { type = "item", itemId = itemId, count = count or 1, charges = charges or 0 }
end

local function randomItem(items, count)
	return { type = "randomItem", items = items, count = count or 1 }
end

local function exercise(items, charges, boosted)
	return { type = boosted and "boostedExercise" or "exercise", choices = items, count = 1, charges = charges }
end

-- Free rewards follow the published Season 2 cadence. Deluxe has one reward
-- per step. These defaults are intentionally made from server-valid ids, so
-- the season is playable immediately and can be customised safely here.
reward[1] = { deluxe = { type = "outfit", male = { { looktype = 128, name = "Citizen" } }, female = { { looktype = 136, name = "Citizen" } }, addons = 1 } }
reward[2] = { deluxe = { type = "charms", count = 50 } }
reward[3] = { free = item(36725), deluxe = { type = "randomMount", mounts = { { id = 9, looktype = 376, name = "Blazebringer" }, { id = 11, looktype = 378, name = "Stampor" }, { id = 15, looktype = 389, name = "Uniwheel" } } } }
reward[4] = { deluxe = { type = "prey", count = 4 } }
reward[5] = { deluxe = exercise(durableWeapons, 3600, true) }
reward[6] = { free = { type = "randomMount", mounts = { { id = 24, looktype = 427, name = "Shadow Draptor" }, { id = 27, looktype = 447, name = "Lady Bug" }, { id = 71, looktype = 682, name = "Glooth Glider" } } }, deluxe = item(36725) }
reward[7] = { deluxe = { type = "regeneration", durationHours = 6 } }
reward[8] = { deluxe = { type = "prey", count = 3 } }
reward[9] = { free = exercise(exerciseWeapons, 3600), deluxe = { type = "doubleSkill", durationHours = 6 } }
reward[10] = { deluxe = { type = "outfit", male = { { looktype = 130, name = "Mage" } }, female = { { looktype = 138, name = "Mage" } }, addons = 2 } }
reward[11] = { deluxe = exercise(exerciseWeapons, 3600) }
reward[12] = { free = { type = "doubleSkill", durationHours = 6 }, deluxe = { type = "prey", count = 4 } }
reward[13] = { deluxe = { type = "charms", count = 50 } }
reward[14] = { deluxe = randomItem({ 3043, 3043 }, 1) }
reward[15] = { free = { type = "level", count = 1 }, deluxe = { type = "outfit", male = { { looktype = 130, name = "Mage" } }, female = { { looktype = 138, name = "Mage" } }, addons = 1 } }
reward[16] = { deluxe = { type = "randomMount", mounts = { { id = 29, looktype = 502, name = "Ironblight" }, { id = 30, looktype = 503, name = "Magma Crawler" }, { id = 71, looktype = 682, name = "Glooth Glider" } } } }
reward[17] = { deluxe = { type = "level", count = 1 } }
reward[18] = { free = { type = "prey", count = 3 }, deluxe = { type = "regeneration", durationHours = 3 } }
reward[19] = { deluxe = { type = "charms", count = 100 } }
reward[20] = { deluxe = item(36725) }
reward[21] = { free = randomItem({ 3043, 3043 }, 2), deluxe = item(36725) }
reward[22] = { deluxe = randomItem({ 3043, 3043 }, 1) }
reward[23] = { deluxe = { type = "multiItem", items = { { itemId = 3043, count = 5 }, { itemId = 3043, count = 2 } } } }
reward[24] = { free = randomItem({ 3043, 3043 }, 1), deluxe = { type = "prey", count = 3 } }
reward[25] = { deluxe = { type = "outfit", male = { { looktype = 130, name = "Mage" } }, female = { { looktype = 138, name = "Mage" } }, addons = 2 } }
reward[26] = { deluxe = { type = "multiItem", items = { { itemId = 28558, count = 1 }, { itemId = 3043, count = 3 } } } }
reward[27] = { free = { type = "xpBoost", durationHours = 2, percent = 50 }, deluxe = { type = "xpBoost", durationHours = 2, percent = 50 } }
reward[28] = { deluxe = exercise(durableWeapons, 3600, true) }
reward[29] = { deluxe = { type = "regeneration", durationHours = 18 } }
reward[30] = { free = { type = "regeneration", durationHours = 12 }, deluxe = { type = "choiceItem", choices = exerciseWeapons, count = 1, charges = 3600 } }
reward[31] = { deluxe = item(36725) }
reward[32] = { deluxe = exercise(durableWeapons, 3600, true) }
reward[33] = { free = exercise(lastingWeapons, 5400), deluxe = item(28558) }
reward[34] = { deluxe = randomItem({ 3043, 3043 }, 1) }
reward[35] = { deluxe = { type = "randomMount", mounts = { { id = 29, looktype = 502, name = "Ironblight" }, { id = 30, looktype = 503, name = "Magma Crawler" }, { id = 71, looktype = 682, name = "Glooth Glider" } } } }
reward[36] = { free = { type = "doubleSkill", durationHours = 2 }, deluxe = exercise(lastingWeapons, 5400) }
reward[37] = { deluxe = item(36726) }
reward[38] = { deluxe = item(28558) }
reward[39] = { free = item(28558), deluxe = { type = "prey", count = 5 } }
reward[40] = { deluxe = { type = "multiItem", items = { { itemId = 36725, count = 1 }, { itemId = 36726, count = 1 } } } }
reward[41] = { deluxe = { type = "extraSkill", count = 10, durationHours = 3 } }
reward[42] = { free = item(36726), deluxe = { type = "regeneration", durationHours = 6 } }
reward[43] = { deluxe = { type = "prey", count = 3 } }
reward[44] = { deluxe = { type = "xpBoost", durationHours = 3, percent = 50 } }
reward[45] = { free = { type = "prey", count = 3 }, deluxe = item(36725) }
reward[46] = { deluxe = randomItem({ 3043, 3043, 36725 }, 1) }
reward[47] = { deluxe = item(36726) }
reward[48] = { free = { type = "doubleSkill", durationHours = 12 }, deluxe = { type = "doubleSkill", durationHours = 12 } }
reward[49] = { free = { type = "xpBoost", durationHours = 2, percent = 50 }, deluxe = item(36725) }
reward[50] = { free = { type = "level", count = 2 }, deluxe = { type = "outfit", male = { { looktype = 1289, name = "Dragon Slayer" } }, female = { { looktype = 1289, name = "Dragon Slayer" } }, addons = 3 } }

-- Levels 51-80 keep the same supported reward types and only use ids that
-- exist in this data pack. Change this table freely for a later season.
local extendedRewards = {
	{ free = item(3043, 5), deluxe = item(36725) },
	{ deluxe = { type = "prey", count = 3 } },
	{ free = exercise(exerciseWeapons, 3600), deluxe = exercise(durableWeapons, 3600, true) },
	{ deluxe = { type = "charms", count = 50 } },
	{ free = { type = "doubleSkill", durationHours = 3 }, deluxe = { type = "regeneration", durationHours = 6 } },
	{ deluxe = item(28558) },
	{ free = randomItem({ 3043, 3043 }, 2), deluxe = { type = "xpBoost", durationHours = 2, percent = 50 } },
	{ deluxe = { type = "randomMount", mounts = { { id = 29, looktype = 502, name = "Ironblight" }, { id = 30, looktype = 503, name = "Magma Crawler" }, { id = 71, looktype = 682, name = "Glooth Glider" } } } },
	{ free = { type = "prey", count = 2 }, deluxe = item(36726) },
	{ deluxe = { type = "multiItem", items = { { itemId = 36725, count = 1 }, { itemId = 3043, count = 3 } } } },
}

for step = 51, 80 do
	reward[step] = extendedRewards[((step - 51) % #extendedRewards) + 1]
end

reward[80] = {
	free = { type = "outfit", male = { { looktype = 1210, name = "Golden" } }, female = { { looktype = 1211, name = "Golden" } }, addons = 3 },
	deluxe = { type = "randomMount", mounts = { { id = 107, looktype = 950, name = "Gold Sphinx" } } },
}
