local config = {
	criticalStorage = 950101,
	dodgeStorage = 950100,
	maxPoints = 100,
	runeCriticalDamage = 40,
}

local function getPoints(player, storage)
	return math.max(0, math.min(config.maxPoints, player:getStorageValue(storage)))
end

local function getRuneChance(points)
	if points <= 0 then
		return 0
	end

	return 1 + ((points - 1) * 9 / (config.maxPoints - 1))
end

local function getForgeDodge(player)
	local armor = player:getSlotItem(CONST_SLOT_ARMOR)
	if not armor then
		return 0
	end

	local armorTier = armor:getAttribute(ITEM_ATTRIBUTE_TIER) or 0
	if armorTier <= 0 then
		return 0
	end

	local chance = armor:getDodgeChance()
	local boots = player:getSlotItem(CONST_SLOT_FEET)
	if boots and (boots:getAttribute(ITEM_ATTRIBUTE_TIER) or 0) > 0 then
		chance = chance * (1 + boots:getMomentumChance() * 0.02)
	end

	return chance
end

local criticalDodgeStatus = TalkAction("!critdodge", "!critical", "!dodge")

function criticalDodgeStatus.onSay(player, words, param)
	local criticalPoints = getPoints(player, config.criticalStorage)
	local dodgePoints = getPoints(player, config.dodgeStorage)
	local runeCriticalChance = getRuneChance(criticalPoints)
	local runeDodgeChance = getRuneChance(dodgePoints)

	local equipmentCriticalChance = player:getSpecialSkill(SPECIALSKILL_CRITICALHITCHANCE) / 100
	local equipmentCriticalDamage = player:getSpecialSkill(SPECIALSKILL_CRITICALHITAMOUNT) / 100
	local effectiveCriticalDamage = equipmentCriticalDamage
	if criticalPoints > 0 then
		effectiveCriticalDamage = math.max(effectiveCriticalDamage, config.runeCriticalDamage)
	end

	local forgeDodgeChance = getForgeDodge(player)
	local message = string.format(
		"STATUS DE CRITICAL E DODGE\n\n" ..
		"Critical por runas: %d/%d pontos (%.2f%%)\n" ..
		"Critical por equipamentos/imbuements: %.2f%%\n" ..
		"Chance total de critical: %.2f%%\n" ..
		"Dano adicional do critical: %.2f%%\n\n" ..
		"Dodge por runas: %d/%d pontos (%.2f%%)\n" ..
		"Dodge da forja: %.2f%%\n" ..
		"Chance total de dodge: %.2f%%\n\n" ..
		"Observacao: os valores totais podem ser limitados pelas regras internas de combate.",
		criticalPoints, config.maxPoints, runeCriticalChance,
		equipmentCriticalChance,
		equipmentCriticalChance + runeCriticalChance,
		effectiveCriticalDamage,
		dodgePoints, config.maxPoints, runeDodgeChance,
		forgeDodgeChance,
		forgeDodgeChance + runeDodgeChance
	)

	player:popupFYI(message)
	return false
end

criticalDodgeStatus:separator(" ")
criticalDodgeStatus:register()
