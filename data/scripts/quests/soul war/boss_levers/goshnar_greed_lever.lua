dofile('data/lib/tables/quest/bossroom.lua')
-- 33775, 31665, 14
local internalConfig = {}
internalConfig.bossName = "Goshnar's Greed"
internalConfig.areas = {
	{
		center = Position(33746, 31666, 14),
		range = {x = 13, y = 13},
	},
}
internalConfig.playersPosition = Position(33747, 31671, 14)
internalConfig.storage = Storage.U12_40.SoulWar.GoshnarGreedTimer
internalConfig.timeToKill = 20 -- minutes

internalConfig.delayToDoAgain = 20 -- hours
internalConfig.requiredlevel = 250
internalConfig.bossPosition = Position(33746, 31666, 14)
internalConfig.exitPosition = Position(33621, 31427, 10)
internalConfig.leverPositions = {
	Position(33776, 31665, 14),
	Position(33777, 31665, 14),
	Position(33778, 31665, 14),
	Position(33779, 31665, 14),
	Position(33780, 31665, 14)
}

local internalBossRoom = StaticBossRoom(internalConfig)

local greedbeastKillCount = 0

local wrong_blue_crystal = 33790
local blue_crystal = 15320
local vortex = 33791

local crystals_pos = {
	Position(33743, 31662, 14),
	Position(33749, 31661, 14),
	Position(33751, 31663, 14),
	Position(33754, 31665, 14),
	Position(33739, 31666, 14),
	Position(33747, 31666, 14),
	Position(33745, 31671, 14),
	Position(33751, 31670, 14)
}

local function resetGreedCrystals()
	for _, pos in pairs(crystals_pos) do
		local tile = Tile(pos)
		if tile then
			local item_w = tile:getItemById(wrong_blue_crystal)
			if item_w then
				item_w:remove()
			end
			local item_b = tile:getItemById(blue_crystal)
			if item_b then
				item_b:remove()
			end
			
			if not tile:getItemById(vortex) then
				tile:addItem(vortex, 1, pos)
			end
		end
	end
end

local sphere_pos = {
	Position(33741, 31659, 14), -- greed locked pos
	Position(33742, 31659, 14),
	Position(33743, 31659, 14),
	Position(33744, 31659, 14),
	Position(33745, 31659, 14),
	Position(33746, 31659, 14),
	Position(33747, 31659, 14),
	Position(33748, 31659, 14),
	Position(33749, 31659, 14),
	Position(33750, 31659, 14),
	Position(33751, 31659, 14),
	-- Position(33752, 31659, 14) -- sphere init pos
}
table.sort(sphere_pos, function (v1, v2) return v1.x > v2.x end )

local function sphereWalk(sphere_id, pos_index, delay)
	local sphere = internalBossRoom:getMonsterByName("Soul Sphere")
	if not sphere then
		print("Soul Sphere not found during sphereWalk!")
		return
	end
	
	if pos_index >= #sphere_pos then
		if sphere then
			sphere:remove()
		end
		return
	end
	
	local pos = sphere_pos[pos_index]
	local atual_pos = sphere:getPosition()
	if sphere.x ~= atual_pos.x then
		sphere:teleportTo(pos, true)
	end
	local eventId = addEvent(sphereWalk, delay, sphere_id, pos_index+1, delay)
	internalBossRoom:includeEvent(eventId)
end

function goshnarGreedSoulSphereEvent()
	local goshnarGreed = internalBossRoom:getBoss()
	if not goshnarGreed then
		print("Goshnar's Greed not found during Soul Sphere event!")
		return
	end
	local sphere = internalBossRoom:getMonsterByName("Soul Sphere")
	if not sphere then
		sphere = internalBossRoom:createMonster("Soul Sphere", Position(33752, 31659, 14), false, true)
		if not sphere then
			print("Failed to create Soul Sphere!")
			local eventId = addEvent(goshnarGreedSoulSphereEvent, 2000)
			internalBossRoom:includeEvent(eventId)
			return
		end
		
		-- Bloqueia o movimento do Soul Sphere
		sphere:setMovementBlocked(true)  -- Alterado para setMovementBlocked
		print("Soul Sphere created and locked in position.")
	end
	
	-- Não mover o boss
	-- O boss deve ficar parado
	-- Não há necessidade de mover o boss, então removemos qualquer lógica de movimentação do boss
	addEvent(sphereWalk, 6000, sphere:getId(), 1, 3000)
end

local function weakSoulEvent()
	local goshnarGreed = internalBossRoom:getBoss()
	if not goshnarGreed then
		print("Goshnar's Greed not found during Weak Soul event!")
		return
	end
	local count = internalBossRoom:getMonstersCountByName({"Weak Soul", "Strong Soul", "Powerful Soul"})
	if count < 2 then
		internalBossRoom:createMonster("Weak Soul", Position(33745, 31665, 14))
	end
	local eventId = addEvent(weakSoulEvent, 10000)
	internalBossRoom:includeEvent(eventId)
end

local function greedbeastEvent()
	local goshnarGreed = internalBossRoom:getBoss()
	if not goshnarGreed then
		print("Goshnar's Greed not found during Greedbeast event!")
		return
	end
	
	if not internalBossRoom:getMonsterByName("Greedbeast") then
		local greedB = internalBossRoom:createMonster("Greedbeast", Position(33745, 31665, 14))
		if greedB then
			greedB:registerEvent("greedbeastOnDeath")
		end
	end
	
	local eventId = addEvent(greedbeastEvent, 7000)
	internalBossRoom:includeEvent(eventId)
end

local DefaultBossLever = Action()

function DefaultBossLever.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	if internalBossRoom:isBusy() then
		player:sendTextMessage(MESSAGE_STATUS_SMALL, "A team is already inside the boss room.")
		return true
	end
	
	if player:getPosition() ~= internalConfig.leverPositions[1] then
		player:sendTextMessage(MESSAGE_STATUS_SMALL, "You can\'t start the battle.")
		return true
	end
	
	local checked = {}
	local toKick = {}
	
	for _, pos in pairs(internalConfig.leverPositions) do
		local tile = Tile(pos)
		if tile then
			local creature = tile:getTopCreature()
			if creature and creature:isPlayer() then
				
				if creature:getLevel() < internalConfig.requiredlevel then
					player:sendTextMessage(MESSAGE_STATUS_SMALL, "All players must be level "..internalConfig.requiredlevel.." or higher")
					return true
				end
				
				if creature:getStorageValue(internalConfig.storage) > os.time() then
					player:sendTextMessage(MESSAGE_STATUS_SMALL, "All players must wait for the cooldown.")
					return true
				end
				
				table.insert(checked, creature)
				table.insert(toKick, creature:getId())
			end
		end
	end
	
	internalBossRoom:cleanMonsters()
	
	print("Creating boss: " .. internalConfig.bossName)
	local GoshnarGreed = internalBossRoom:createBoss(internalConfig.bossName, internalConfig.bossPosition)
	if not GoshnarGreed then
		print("Failed to create boss!")
		return false
	end
	print("Boss created successfully!")

	GoshnarGreed:registerEvent("greedOnHealthChange")

	greedbeastKillCount = 0
	
	local eventId = addEvent(goshnarGreedSoulSphereEvent, 15000)
	internalBossRoom:includeEvent(eventId)
	weakSoulEvent()
	resetGreedCrystals()
	greedbeastEvent()
	
	-- teleport player and set storage
	for _, p in pairs(checked) do
		p:sendTextMessage(MESSAGE_STATUS_SMALL, "You have "..internalConfig.timeToKill.." minutes to defeat the boss.")
		p:teleportTo(internalConfig.playersPosition)
		p:setStorageValue(internalConfig.storage, os.time() + (internalConfig.delayToDoAgain * 3600))
		internalBossRoom:addPlayer(p:getId())
	end
	
	internalBossRoom:kickPlayersAfterMinutes(internalConfig.timeToKill, toKick)
	return true
end

DefaultBossLever:aid(45115)
DefaultBossLever:register()

local greedOnHealth = CreatureEvent("greedOnHealthChange")
function greedOnHealth.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	if creature:getName() ~= "Goshnar's Greed" then
		return primaryDamage, primaryType, secondaryDamage, secondaryType
	end
	if greedbeastKillCount < 5 then
		return true
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
greedOnHealth:register()

local greedbeastOnDeath = CreatureEvent("greedbeastOnDeath")
function greedbeastOnDeath.onDeath(creature)
	local goshnarGreed = internalBossRoom:getBoss()
	if goshnarGreed then
		goshnarGreed:say("Ahhh! my force..", TALKTYPE_MONSTER_SAY)
	end
	greedbeastKillCount = greedbeastKillCount + 1
	return true
end

greedbeastOnDeath:register()