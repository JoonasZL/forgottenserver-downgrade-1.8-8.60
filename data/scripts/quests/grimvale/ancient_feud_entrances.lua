local config = {
	{position = {x = 32379, y = 32204, z = 8}, destination = {x = 33117, y = 32252, z = 10}},
	{position = {x = 33116, y = 32252, z = 10}, destination = {x = 32379, y = 32205, z = 8}},
	{position = {x = 33092, y = 32314, z = 11}, destination = {x = 33090, y = 32280, z = 12}},
	{position = {x = 33090, y = 32279, z = 12}, destination = {x = 33092, y = 32315, z = 11}}
}

local entranceAncientFeud = Action()

local exhaust = {}
local exhaustTime = 2

function entranceAncientFeud.onUse(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if not player then
		return false
	end

	local playerId = player:getId()
	local currentTime = os.time()
	if exhaust[playerId] and exhaust[playerId] > currentTime then
		player:sendCancelMessage("You are on cooldown, now wait (0." .. exhaust[playerId] - currentTime .. "s).")
		return true
	end

	-- Removido o bloqueio da storage
	-- Agora todos os jogadores podem usar o teleporte

	for value in pairs(config) do
		if Position(config[value].position) == item:getPosition() then
			player:teleportTo(Position(config[value].destination))
			player:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
			exhaust[playerId] = currentTime + exhaustTime
			return true
		end
	end
end

entranceAncientFeud:id(33085, 33086)
entranceAncientFeud:register()
