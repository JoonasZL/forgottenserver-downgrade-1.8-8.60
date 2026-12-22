local timers = {}

local function summonHungry(creatureId, instanceId)
	timers[creatureId] = nil
	local monster = Monster(creatureId)
	if not monster or monster:getName():lower() ~= "the baron from below" or monster:getInstanceId() ~= instanceId then
		return
	end

	local oldBossHealth = monster:getHealth()
	monster:setType("The Hungry Baron From Below")
	monster:addHealth(oldBossHealth - monster:getHealth())
	monster:teleportTo(Position(33648, 32300, 15))
	local matter = Game.createMonster("organic matter", Position(33647, 32300, 15), true, true, CONST_ME_TELEPORT, instanceId)
	local matterId
	if matter then
		matter:registerEvent("OrganicMatterKill")
		matterId = matter:getId()
	end
	if monster:getName():lower() ~= "the hungry baron from below" then
		return
	end
	monster:addHealth(oldBossHealth - monster:getHealth())
	monster:say("Gulp!", TALKTYPE_MONSTER_SAY)

	addEvent(function(id, expectedInstance)
		local hungry = Monster(id)
		if hungry and hungry:getInstanceId() == expectedInstance and hungry:getName():lower() == "the hungry baron from below" then
			hungry:say("Gulp!", TALKTYPE_MONSTER_SAY)
		end
	end, 2000, creatureId, instanceId)
	addEvent(function(id, expectedInstance, organicId)
		local hungry = Monster(id)
		if not hungry or hungry:getInstanceId() ~= expectedInstance or hungry:getName():lower() ~= "the hungry baron from below" then
			return
		end

		local organic = organicId and Monster(organicId)
		local consumedAt
		if organic and organic:getInstanceId() == expectedInstance and organic:getName():lower() == "organic matter"
				and organic:getPosition():isInRange(Position(33628, 32283, 15), Position(33668, 32323, 15)) then
			consumedAt = organic:getPosition()
			organic:remove()
		end

		local health = hungry:getHealth()
		hungry:setType("The Baron From Below")
		hungry:addHealth(health - hungry:getHealth())
		if consumedAt then
			hungry:addHealth(math.random(10000, 30000))
			for _ = 1, 4 do
				Game.createMonster("Aggressive Matter", consumedAt, true, false, CONST_ME_TELEPORT, expectedInstance)
			end
		end
	end, 10000, creatureId, instanceId, matterId)
end

local theBaronFromBelowThink = CreatureEvent("TheBaronFromBelowThink")
function theBaronFromBelowThink.onThink(creature)
	if not creature:isMonster() then
		return true
	end

	if creature:getName():lower() == "the baron from below" then
		if not timers[creature:getId()] then
			timers[creature:getId()] = addEvent(summonHungry, 30000, creature:getId(), creature:getInstanceId())
		end
	end
	return true
end

theBaronFromBelowThink:register()

local organicMatterKill = CreatureEvent("OrganicMatterKill")
function organicMatterKill.onKill(player, creature)
	if not player:isPlayer() then
		return true
	end

	if not creature:isMonster() then
		return true
	end

	if creature:getName():lower() == "organic matter" then
		for i = 1, 4 do
			Game.createMonster("aggressive matter", creature:getPosition(), true, false)
		end
	end
end

organicMatterKill:register()

local OrganicMatterKillL = CreatureEvent("OrganicMatterKillL")
function OrganicMatterKillL.onLogin(player)
	player:registerEvent("OrganicMatterKill")
	return true
end
OrganicMatterKillL:register()

