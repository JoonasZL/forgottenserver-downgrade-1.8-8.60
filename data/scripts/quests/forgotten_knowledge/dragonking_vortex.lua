local function functionBack()
	local soul, diference, health = false, 0, 0
	local center = Position(33358, 31183, 11)

	local spectators = Game.getSpectators(center, false, false, 15, 15, 15, 15)
	for _, spec in ipairs(spectators) do
		if spec:isMonster() and spec:getName():lower() == "soul of dragonking zyrtarch" then
			soul = true
			break
		end
	end

	local dragonking = Tile(Position(33359, 31182, 12))
	local boss = dragonking and dragonking:getTopCreature()

	if not soul and boss then
		boss:remove()
		return true
	end

	for _, spec in ipairs(spectators) do
		if spec:isPlayer() then
			spec:teleportTo(Position(33358, 31183, 10))
		elseif spec:isMonster() and spec:getName():lower() == "soul of dragonking zyrtarch" then
			spec:teleportTo(Position(33359, 31182, 12))
			health = spec:getHealth()
			if boss then
				diference = boss:getHealth() - health
			end
		end
	end

	if boss then
		boss:addHealth(-diference)
		boss:teleportTo(Position(33358, 31183, 10))
	end
end

local function removeVortex(position)
	local vortex = Tile(position):getItemById(23912)
	if vortex then
		vortex:remove()
	end
end

local dragonkingVortex = MoveEvent()

function dragonkingVortex.onStepIn(creature, item, position, fromPosition)
	if creature:isMonster() and creature:getName():lower() ~= "dragonking zyrtarch" then
		return true
	end

	if creature:isPlayer() then
		creature:teleportTo(Position(33357, 31183, 11))
		return true
	end

	if creature:getName():lower() == "dragonking zyrtarch" then
		-- Remove o boss original
		creature:remove()
		-- Cria o Soul diretamente na sala de baixo
		Game.createMonster("Soul of Dragonking Zyrtarch", Position(33358, 31183, 11))
		-- Continua normalmente com eventos
		addEvent(functionBack, 540 * 1000)
		addEvent(removeVortex, 60 * 1000, position)
	end

	return true
end

dragonkingVortex:type("stepin")
dragonkingVortex:id(23728)
dragonkingVortex:register()
