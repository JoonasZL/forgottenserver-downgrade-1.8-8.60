local Monster_Name = "Northern Pike"

local event = CreatureEvent("Fish_North")

function event.onKill(creature, target)
	if not target or target:isPlayer() or target:getMaster() then
        return true
    end

	local targetName = target:getName()
	if not targetName or targetName:lower() ~= Monster_Name:lower() then
		return true
	end
	
	local chance = math.random(1, 100)
	if chance < 25 then
		local targetPosition = target:getPosition()
		addEvent(function() Game.createMonster("Slippery Northern Pike", targetPosition) end, 100)
		target:say("Slap-SLAP")
	end
	
    return true
end

event:register()

local login = CreatureEvent("Register_Fish_North")

function login.onLogin(player)
    player:registerEvent("Fish_North")
    return true
end

login:register()
