local config = {
	actionId = 65491, -- Coloque este Action ID na alavanca do mapa.
	boss = {
		name = "The Primal Menace",
		position = Position(33558, 32759, 15)
	},
	requiredLevel = 500,
	timeToFightAgain = 20 * 60 * 60,
    timeToDefeatBoss = 20 * 60,
	playerPositions = {
		{pos = Position(33548, 32752, 14), teleport = Position(33565, 32758, 15), effect = CONST_ME_TELEPORT},
		{pos = Position(33549, 32752, 14), teleport = Position(33565, 32758, 15), effect = CONST_ME_TELEPORT},
		{pos = Position(33550, 32752, 14), teleport = Position(33565, 32758, 15), effect = CONST_ME_TELEPORT},
		{pos = Position(33551, 32752, 14), teleport = Position(33565, 32758, 15), effect = CONST_ME_TELEPORT},
		{pos = Position(33552, 32752, 14), teleport = Position(33565, 32758, 15), effect = CONST_ME_TELEPORT}
	},
	specPos = {
		from = Position(33547, 32749, 15),
		to = Position(33570, 32769, 15)
	},
	exit = Position(33520, 32871, 15),
	storage = Storage.Quest.U12_90.PrimalOrdeal.Bosses.ThePrimalMenaceTimer
}

local PrimalMenaceLever = Action()
function PrimalMenaceLever.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	return CreateDefaultLeverBoss(player, config)
end

-- Não registre pelo Item ID 8911: esse é o ID visual genérico de alavancas
-- e já pertence ao sistema global de transformações.
PrimalMenaceLever:aid(config.actionId)
PrimalMenaceLever:register()
