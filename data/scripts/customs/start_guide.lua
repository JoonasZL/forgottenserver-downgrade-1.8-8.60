-- Rota experimental da area inicial. O pacote visual e enviado exclusivamente
-- ao Astra; clientes antigos atravessam os mesmos pisos sem receber opcode.
local START_GUIDE_OPCODE = 232
local activationTiles = {
	Position(32828, 31454, 8),
	Position(32829, 31454, 8),
	Position(32830, 31454, 8),
	Position(32831, 31454, 8),
}

local startGuide = MoveEvent()
function startGuide.onStepIn(creature, item, position, fromPosition)
	if creature:isPlayer() and creature.isUsingAstraClient and creature:isUsingAstraClient() then
		creature:sendExtendedOpcode(START_GUIDE_OPCODE, 'start')
	end
	return true
end

for _, position in ipairs(activationTiles) do
	startGuide:position(position)
end
startGuide:type('stepin')
startGuide:register()

-- O teleporte troca a posicao do jogador imediatamente. Portanto o cliente
-- nao teria tempo de perceber que chegou ao ultimo waypoint; o servidor
-- encerra a trilha antes da troca de mapa acontecer.
local finishGuide = MoveEvent()
function finishGuide.onStepIn(creature, item, position, fromPosition)
	if creature:isPlayer() and creature.isUsingAstraClient and creature:isUsingAstraClient() then
		creature:sendExtendedOpcode(START_GUIDE_OPCODE, 'stop')
	end
	return true
end
finishGuide:position(Position(32823, 31499, 7))
finishGuide:type('stepin')
finishGuide:register()
