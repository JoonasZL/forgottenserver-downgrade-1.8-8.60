local Monster_Name = "Scarab"

local event = CreatureEvent("Kill_Scarab")

function event.onKill(creature, target)
	if not target or target:isPlayer() or target:getMaster() then
        return true
    end

	local targetName = target:getName()
	if not targetName or targetName:lower() ~= Monster_Name:lower() then
		return true
	end
	
	if math.random(100) < 10 then
		local targetPosition = target:getPosition()
		addEvent(function() Game.createMonster("Scorpion", targetPosition) end, 100)
		target:say("Horestis' curse spawns a vengeful scorpion from the body!")
	end
	
    return true
end

event:register()

local login = CreatureEvent("Register_Scarab")

function login.onLogin(player)
    player:registerEvent("Kill_Scarab")
    return true
end

login:register()
