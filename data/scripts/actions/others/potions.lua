local berserk = Condition(CONDITION_ATTRIBUTES)
berserk:setParameter(CONDITION_PARAM_TICKS, 10 * 60 * 1000)
berserk:setParameter(CONDITION_PARAM_SKILL_MELEE, 5)
berserk:setParameter(CONDITION_PARAM_SKILL_SHIELD, -10)
berserk:setParameter(CONDITION_PARAM_BUFF_SPELL, true)

local mastermind = Condition(CONDITION_ATTRIBUTES)
mastermind:setParameter(CONDITION_PARAM_TICKS, 10 * 60 * 1000)
mastermind:setParameter(CONDITION_PARAM_STAT_MAGICPOINTS, 3)
mastermind:setParameter(CONDITION_PARAM_BUFF_SPELL, true)

local bullseye = Condition(CONDITION_ATTRIBUTES)
bullseye:setParameter(CONDITION_PARAM_TICKS, 10 * 60 * 1000)
bullseye:setParameter(CONDITION_PARAM_SKILL_DISTANCE, 5)
bullseye:setParameter(CONDITION_PARAM_SKILL_SHIELD, -10)
bullseye:setParameter(CONDITION_PARAM_BUFF_SPELL, true)

local potionData = {
	[6558] = {
		transform = {236, 237},
		effect = CONST_ME_DRAWBLOOD,
		level = 8,
		description = "Apenas jogadores de nível 8 ou superior podem usar este item."
	},
	[7439] = {
		condition = berserk,
		vocations = {4, 8},
		level = 8,
		effect = CONST_ME_MAGIC_RED,
		description = "Apenas Knights de nível 8 ou superior podem usar esta poção.",
		text = "Você se sente mais forte."
	},
	[7440] = {
		condition = mastermind,
		--vocations = {1, 2, 5, 6},
		level = 8,
		effect = CONST_ME_MAGIC_BLUE,
		description = "Apenas jogadores de nível 8 ou superior podem usar esta poção.",
		text = "Você se sente mais inteligente."
	},
	[7443] = {
		condition = bullseye,
		vocations = {3, 7},
		level = 8,
		effect = CONST_ME_MAGIC_GREEN,
		description = "Apenas Paladins de nível 8 ou superior podem usar esta poção.",
		text = "Você se sente mais preciso."
	},
	[236] = {
		health = {250, 350},
		vocations = {3, 4, 7, 8, 9, 10},
		level = 8,
		flask = 283,
		description = "Apenas Knights e Paladins de nível 8 ou superior podem usar esta poção."
	},
	[237] = {
		mana = {115, 185},
		vocations = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10},
		level = 8,
		flask = 283,
		description = "Apenas jogadores de nível 8 ou superior podem usar esta poção."
	},
	[238] = {
		mana = {150, 250},
		vocations = {1, 2, 3, 5, 6, 7, 9, 10},
		level = 8,
		flask = 284,
		description = "Apenas Druids, Sorcerers e Paladins de nível 8 ou superior podem usar esta poção."
	},
	[23373] = {
		mana = {450, 550},
		vocations = {1, 2, 5, 6},
		level = 8,
		flask = 284,
		description = "Apenas Druids e Sorcerers de nível 8 ou superior podem usar esta poção."
	},
	[239] = {
		health = {430, 575},
		vocations = {4, 8, 9, 10},
		level = 8,
		flask = 284,
		description = "Apenas Knights de nível 8 ou superior podem usar esta poção."
	},
	[266] = {
		health = {125, 175},
		level = 8,
		flask = 285,
		description = "Apenas jogadores de nível 8 ou superior podem usar esta poção."
	},
	[268] = {
		mana = {75, 125},
		level = 8,
		flask = 285,
		description = "Apenas jogadores de nível 8 ou superior podem usar esta poção."
	},
	[7642] = {
		health = {250, 350},
		mana = {100, 200},
		vocations = {3, 7, 9, 10},
		level = 8,
		flask = 284,
		description = "Apenas Paladins de nível 8 ou superior podem usar esta poção."
	},
	[23374] = {
		health = {450, 550},
		mana = {200, 250},
		vocations = {3, 7, 9, 10},
		level = 8,
		flask = 284,
		description = "Apenas Paladins de nível 8 ou superior podem usar esta poção."
	},
	[7643] = {
		health = {650, 850},
		vocations = {4, 8, 9, 10},
		level = 8,
		flask = 284,
		description = "Apenas Knights de nível 8 ou superior podem usar esta poção."
	},
	[23375] = {
		health = {900, 1050},
		vocations = {4, 8, 9, 10},
		level = 8,
		flask = 284,
		description = "Apenas Knights de nível 8 ou superior podem usar esta poção."
	},
	[53162] = {
		mana = {240, 360},
		vocations = {1, 2, 3, 5, 6, 7, 9, 10, 11, 12, 13, 15},
		level = 8,
		flask = 284,
		description = "Apenas Paladins, Monks, Sorcerers e Druids podem usar esta poção."
	},
	[53163] = {
		mana = {240, 360},
		level = 8,
		flask = 284,
		description = "Apenas jogadores de nível 8 ou superior podem usar esta poção."
	},
	[53164] = {
		mana = {425, 575},
		level = 8,
		flask = 284,
		description = "Apenas jogadores de nível 8 ou superior podem usar esta poção."
	},
	[7644] = {
		antidote = true,
		level = 8,
		flask = 285,
		description = "Apenas jogadores de nível 8 ou superior podem usar esta poção."
	},
	[7876] = {
		health = {60, 90},
		level = 8,
		flask = 285,
		description = "Apenas jogadores de nível 8 ou superior podem usar esta poção."
	}
}

local potionsAction = Action()
function potionsAction.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	if type(target) == "userdata" and not target:isPlayer() then
		return false
	end

	local potion = potionData[item:getId()]
	if not potion then
		return false
	end

	local baseVocationId = player:getVocation():getBase():getId()
	if (potion.level and player:getLevel() < potion.level) or
		(potion.vocations and not table.contains(potion.vocations, baseVocationId)) then
		player:say(potion.description, TALKTYPE_MONSTER_SAY)
		return true
	end

	if potion.condition then
		player:addCondition(potion.condition)
		player:say(potion.text, TALKTYPE_MONSTER_SAY)
		player:getPosition():sendMagicEffect(potion.effect, player:getInstanceId())

	elseif potion.transform then
		local reward = potion.transform[math.random(#potion.transform)]
		if fromPosition.x == CONTAINER_POSITION then
			local parent = item:getParent()
			if parent and parent:isContainer() then
				parent:addItem(reward, 1)
			else
				Game.createItem(reward, 1, player:getPosition())
			end
		else
			Game.createItem(reward, 1, fromPosition)
		end
		item:getPosition():sendMagicEffect(potion.effect, player:getInstanceId())
		if sendSupplyTracker then sendSupplyTracker(player, item) end
		item:remove(1)
		return true

	else
		-- Bonus de +1 de cura para cada 2 levels de quem usa a potion.
		local levelBonus = math.floor(player:getLevel() / 2)
		local topPotionBonus = target == player and player:hasTopVocationBonus()

		if potion.health then
	local minHeal = potion.health[1] + levelBonus
	local maxHeal = potion.health[2] + levelBonus
	if topPotionBonus then
		minHeal = minHeal + math.floor(minHeal * 5 / 100)
		maxHeal = maxHeal + math.floor(maxHeal * 5 / 100)
	end

	-- Realiza a cura
	doTargetCombat(0, target, COMBAT_HEALING, minHeal, maxHeal)

	-- Critical Heal (7% ou mais da cura máxima)
	local rolledHeal = math.random(minHeal, maxHeal)
	if math.random(100) <= 7 then
	target:getPosition():sendMagicEffect(341, target:getInstanceId())

	end
end

		if potion.mana then
	local minMana = potion.mana[1] + levelBonus
	local maxMana = potion.mana[2] + levelBonus

	local manaAmount = math.random(minMana, maxMana)
	if topPotionBonus then
		manaAmount = manaAmount + math.floor(manaAmount * 5 / 100)
	end
	target:addMana(manaAmount)

	-- Critical Mana (7% ou mais do valor máximo)
	if math.random(100) <= 7 then
		target:getPosition():sendMagicEffect(341, target:getInstanceId())
	end
end

		player:addAchievementProgress("Potion Addict", 100000)
		target:say("Aaaah...", TALKTYPE_MONSTER_SAY)
		target:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE, target:getInstanceId())
	end

	-- Apenas potions que restauram vida ou mana sao infinitas.
	-- Antidotos e potions de buff continuam consumindo uma unidade.
	if not potion.health and not potion.mana then
		if sendSupplyTracker then sendSupplyTracker(player, item) end
		item:remove(1)
	end

	return true
end

for id, _ in pairs(potionData) do
	potionsAction:id(id)
end
potionsAction:register()
