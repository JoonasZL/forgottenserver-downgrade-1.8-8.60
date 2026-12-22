-- Storages adicionais da Rotten Blood Quest (Update 13.20)
-- Faixa reservada por esta correção: 930000 até 930199.
-- Não altere os números depois que jogadores começarem a usar a quest.

Storage = Storage or {}
Storage.Quest = Storage.Quest or {}
Storage.Quest.U13_20 = Storage.Quest.U13_20 or {}
Storage.Quest.U13_20.RottenBlood = Storage.Quest.U13_20.RottenBlood or {}

Storage.Quest.U13_20.RottenBlood.AccessDoor =
	Storage.Quest.U13_20.RottenBlood.AccessDoor or 930000

Storage.Quest.U13_20.RottenBlood.PutrefactoryTask =
	Storage.Quest.U13_20.RottenBlood.PutrefactoryTask or 930010

-- Estados globais temporários das arenas. Estas chaves precisam ser
-- numéricas porque Game.get/setStorageValue não aceita strings nesta source.
GlobalStorage = GlobalStorage or {}
GlobalStorage.RottenBlood = GlobalStorage.RottenBlood or {
	Bakragore = {
		TeleportPaused = 930100,
		ElderBloodjawSpawnPaused = 930101,
	},
	Chagorz = {
		TeleportPaused = 930102,
		ElderBloodjawSpawnPaused = 930103,
	},
	Ichgahal = {
		TeleportPaused = 930104,
		ElderBloodjawSpawnPaused = 930105,
	},
	Murcion = {
		TeleportPaused = 930106,
		ElderBloodjawSpawnPaused = 930107,
	},
	Vemiath = {
		TeleportPaused = 930108,
		ElderBloodjawSpawnPaused = 930109,
	},
}

-- PutrefactoryTask + 100 até +106 é usado como cooldown/exhaust
-- em creaturescripts_putrefactory-x.lua, portanto 930110-930116
-- também ficam reservados para esta quest.
