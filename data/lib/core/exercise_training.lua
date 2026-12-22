-- ===========================
-- Exercise Weapons & Dummies
-- ===========================

-- Lista de armas de treino
ExerciseWeaponsTable = {
	-- Espadas
	[28540] = { skill = SKILL_SWORD }, -- antigo
	[28552] = { skill = SKILL_SWORD }, -- normal
	[35279] = { skill = SKILL_SWORD }, -- advanced
	[35285] = { skill = SKILL_SWORD }, -- supreme

	-- Machados
	[28541] = { skill = SKILL_AXE }, -- antigo
	[28553] = { skill = SKILL_AXE }, -- normal
	[35280] = { skill = SKILL_AXE }, -- advanced
	[35286] = { skill = SKILL_AXE }, -- supreme

	-- Clavas
	[28542] = { skill = SKILL_CLUB }, -- antigo
	[28554] = { skill = SKILL_CLUB }, -- normal
	[35281] = { skill = SKILL_CLUB }, -- advanced
	[35287] = { skill = SKILL_CLUB }, -- supreme

	-- Distância (bows)
	[28543] = { skill = SKILL_DISTANCE, effect = CONST_ANI_SIMPLEARROW, allowFarUse = true }, -- antigo
	[28555] = { skill = SKILL_DISTANCE, effect = CONST_ANI_SIMPLEARROW, allowFarUse = true }, -- normal
	[35282] = { skill = SKILL_DISTANCE, effect = CONST_ANI_SIMPLEARROW, allowFarUse = true }, -- advanced
	[35288] = { skill = SKILL_DISTANCE, effect = CONST_ANI_SIMPLEARROW, allowFarUse = true }, -- supreme

	-- Rods
	[28544] = { skill = SKILL_MAGLEVEL, effect = CONST_ANI_SMALLICE, allowFarUse = true }, -- antigo
	[28556] = { skill = SKILL_MAGLEVEL, effect = CONST_ANI_SMALLICE, allowFarUse = true }, -- normal
	[35283] = { skill = SKILL_MAGLEVEL, effect = CONST_ANI_SMALLICE, allowFarUse = true }, -- advanced
	[35289] = { skill = SKILL_MAGLEVEL, effect = CONST_ANI_SMALLICE, allowFarUse = true }, -- supreme

	-- Wands
	[28545] = { skill = SKILL_MAGLEVEL, effect = CONST_ANI_FIRE, allowFarUse = true }, -- antigo
	[28557] = { skill = SKILL_MAGLEVEL, effect = CONST_ANI_FIRE, allowFarUse = true }, -- normal
	[35284] = { skill = SKILL_MAGLEVEL, effect = CONST_ANI_FIRE, allowFarUse = true }, -- advanced
	[35290] = { skill = SKILL_MAGLEVEL, effect = CONST_ANI_FIRE, allowFarUse = true }  -- supreme
}

-- ==================
-- Training Dummies
-- ==================

-- Bônus por dummy
TrainingDummies = {
	[28558] = 1.05, -- Normal Dummy (+5%)
	[28565] = 1.05, -- Normal Dummy 2 (+5%)
	[35291] = 1.20, -- Advanced Dummy (+20%) -> você deve criar no items.xml
	[35292] = 1.30  -- Supreme Dummy (+30%) -> você deve criar no items.xml
}

-- Dummies livres
FreeDummies = {28558, 28565}
-- Dummies de casa (mantive compatibilidade com os antigos)
HouseDummies = {28559, 28560, 28561, 28562, 28563, 28564}

MaxAllowedOnADummy = configManager.getNumber(configKeys.MAX_ALLOWED_ON_A_DUMMY)

-- ==========================
-- Funções do Sistema
-- ==========================

local magicLevelRate = configManager.getNumber(configKeys.RATE_MAGIC)
local skillLevelRate = configManager.getNumber(configKeys.RATE_SKILL)

function LeaveTraining(playerId)
	if onExerciseTraining[playerId] then
		stopEvent(onExerciseTraining[playerId].event)
		onExerciseTraining[playerId] = nil
	end
end

function ExerciseEvent(playerId, tilePosition, weaponId, dummyId)
	local player = Player(playerId)
	if not player then
		return LeaveTraining(playerId)
	end

	if not Tile(tilePosition):getItemById(dummyId) then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Someone has moved the dummy, the training has stopped.")
		LeaveTraining(playerId)
		return false
	end

	local weapon = player:getItemById(weaponId, true)
	if not weapon or not weapon:isItem() or not weapon:hasAttribute(ITEM_ATTRIBUTE_CHARGES) then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "The selected item is not a training weapon, the training has stopped.")
		LeaveTraining(playerId)
		return false
	end

	local weaponCharges = weapon:getAttribute(ITEM_ATTRIBUTE_CHARGES)
	if not weaponCharges or weaponCharges <= 0 then
		weapon:remove(1)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Your training weapon has disappeared.")
		LeaveTraining(playerId)
		return false
	end

	-- Detectar bônus do dummy
	local bonusDummy = TrainingDummies[dummyId] or 1.0
	if player:isPremium() then bonusDummy = bonusDummy * 1.10 end
	local ascension = player:getAscensionBonus(4)
	bonusDummy = bonusDummy * (1 + ascension / 100)
	local keepRemainder = player:isPremium() or ascension > 0
	local baseTries = ExerciseWeaponsTable[weaponId].skill == SKILL_MAGLEVEL and 500 or 7
	local storageKey = 780320 + ExerciseWeaponsTable[weaponId].skill
	local remainder = keepRemainder and math.max(0, player:getStorageValue(storageKey)) or 0
	local scaledTries = math.floor(baseTries * bonusDummy * 1000 + remainder + 0.5)
	local trainingTries = math.floor(scaledTries / 1000)
	if keepRemainder then player:setStorageValue(storageKey, scaledTries % 1000) end

	-- Executar treino
	if ExerciseWeaponsTable[weaponId].skill == SKILL_MAGLEVEL then
		player:addManaSpent(trainingTries)
	else
		player:addSkillTries(ExerciseWeaponsTable[weaponId].skill, trainingTries)
	end

	weapon:setAttribute(ITEM_ATTRIBUTE_CHARGES, weaponCharges - 1)
	tilePosition:sendMagicEffect(CONST_ME_HITAREA)

	if ExerciseWeaponsTable[weaponId].effect then
		player:getPosition():sendDistanceEffect(tilePosition, ExerciseWeaponsTable[weaponId].effect)
	end

	if weapon:getAttribute(ITEM_ATTRIBUTE_CHARGES) <= 0 then
		weapon:remove(1)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Your training weapon has disappeared.")
		LeaveTraining(playerId)
		return false
	end

	local vocation = player:getVocation()
	onExerciseTraining[playerId].event = addEvent(
		ExerciseEvent,
		vocation:getAttackSpeed() / configManager.getNumber(configKeys.RATE_EXERCISE_TRAINING_SPEED),
		playerId, tilePosition, weaponId, dummyId
	)
	return true
end
