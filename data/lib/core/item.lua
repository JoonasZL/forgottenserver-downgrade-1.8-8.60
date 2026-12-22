function Item:getType() return ItemType(self:getId()) end

function ItemType:getModernCombatDescriptions(abilities)
	abilities = abilities or self:getAbilities()
	local rows = {}
	if not abilities then
		return rows
	end

	-- The current engine exposes flat reflection as an integer. Older
	-- datapacks may supply the physical entry in an array or omit it.
	local reflection = abilities.reflectDamage
	if type(reflection) == "table" then
		reflection = reflection[1]
	end
	if type(reflection) == "number" and reflection ~= 0 then
		rows[#rows + 1] = string.format("damage reflection %+d", reflection)
	end

	local cleave = abilities.cleavePercent or 0
	if cleave ~= 0 then
		rows[#rows + 1] = string.format("cleave %+d%%", cleave)
	end

	local capacity = {}
	local shieldFlat = abilities.magicShieldCapacityFlat or 0
	local shieldPercent = abilities.magicShieldCapacityPercent or 0
	if shieldFlat ~= 0 then
		capacity[#capacity + 1] = string.format("%+d", shieldFlat)
	end
	if shieldPercent ~= 0 then
		capacity[#capacity + 1] = string.format("%+d%%", shieldPercent)
	end
	if #capacity > 0 then
		rows[#rows + 1] = "magic shield capacity " .. table.concat(capacity, " and ")
	end

	return rows
end

function Item:getContainer() return Container(self:getUniqueId()) end

function Item:getTeleport() return Teleport(self:getUniqueId()) end

function Item:isContainer() return false end

function Item:isCreature() return false end

function Item:getCreature() return nil end

function Item:getPlayer() return nil end

function Item:isMonster() return false end

function Item:isNpc() return false end

function Item:isPlayer() return false end

function Item:isTeleport() return false end

function Item:isPodium() return false end

function Item:isTile() return false end

function Item:isItemType() return false end

function Item:getItem() return self end

function Item:getAttack()
	local base = self:hasAttribute(ITEM_ATTRIBUTE_ATTACK) and self:getAttribute(ITEM_ATTRIBUTE_ATTACK) or self:getType():getAttack()
	return base + self:getUpgradeBonus("uf_attack")
end

function Item:getDefense()
	local base = self:hasAttribute(ITEM_ATTRIBUTE_DEFENSE) and self:getAttribute(ITEM_ATTRIBUTE_DEFENSE) or self:getType():getDefense()
	return base + self:getUpgradeBonus("uf_defense")
end

function Item:getExtraDefense()
	if self:hasAttribute(ITEM_ATTRIBUTE_EXTRADEFENSE) then
		return self:getAttribute(ITEM_ATTRIBUTE_EXTRADEFENSE) --[[@as integer]]
	end
	return self:getType():getExtraDefense()
end

function Item:getArmor()
	local base = self:hasAttribute(ITEM_ATTRIBUTE_ARMOR) and self:getAttribute(ITEM_ATTRIBUTE_ARMOR) or self:getType():getArmor()
	return base + self:getUpgradeBonus("uf_armor")
end

function Item:getReduceSkillLoss()
	if self:hasAttribute(ITEM_ATTRIBUTE_REDUCESKILLLOSS) then return self:getAttribute(ITEM_ATTRIBUTE_REDUCESKILLLOSS) --[[@as integer]] end
	return self:getType():getReduceSkillLoss()
end

function Item:getAttackSpeed()
	if self:hasAttribute(ITEM_ATTRIBUTE_ATTACK_SPEED) then
		return self:getAttribute(ITEM_ATTRIBUTE_ATTACK_SPEED) --[[@as integer]]
	end
	return self:getType():getAttackSpeed()
end

function Item:getClassification()
	if not configManager.getBoolean(configKeys.FORGE_SYSTEM_ENABLED) then
		return 0
	end

	if self:hasAttribute(ITEM_ATTRIBUTE_CLASSIFICATION) then
		return self:getAttribute(ITEM_ATTRIBUTE_CLASSIFICATION) --[[@as integer]]
	end
	return self:getType():getClassification()
end

function Item:getTier()
	if not configManager.getBoolean(configKeys.FORGE_SYSTEM_ENABLED) then
		return 0
	end

	if self:hasAttribute(ITEM_ATTRIBUTE_TIER) then
		return self:getAttribute(ITEM_ATTRIBUTE_TIER) --[[@as integer]]
	end
	return self:getType():getTier()
end

function Item:getHitChance()
	if self:hasAttribute(ITEM_ATTRIBUTE_HITCHANCE) then
		return self:getAttribute(ITEM_ATTRIBUTE_HITCHANCE) --[[@as integer]]
	end
	return self:getType():getHitChance()
end

function Item:getShootRange()
	local itemType = self:getType()
	local weaponType = itemType:getWeaponType()
	if weaponType == WEAPON_DISTANCE or weaponType == WEAPON_WAND then
		return itemType:getShootRange()
	end
	if self:hasAttribute(ITEM_ATTRIBUTE_SHOOTRANGE) then
		return self:getAttribute(ITEM_ATTRIBUTE_SHOOTRANGE) --[[@as integer]]
	end
	return itemType:getShootRange()
end

function Item:getDuration()
	if self:hasAttribute(ITEM_ATTRIBUTE_DURATION) then
		return self:getAttribute(ITEM_ATTRIBUTE_DURATION) --[[@as integer]]
	end
	return self:getType():getDuration()
end

function Item:getText()
	if self:hasAttribute(ITEM_ATTRIBUTE_TEXT) then return self:getAttribute(ITEM_ATTRIBUTE_TEXT) --[[@as string]] end
	return ""
end

function Item:getDate()
	if self:hasAttribute(ITEM_ATTRIBUTE_DATE) then return self:getAttribute(ITEM_ATTRIBUTE_DATE) --[[@as string]] end
	return ""
end

function Item:getWriter()
	if self:hasAttribute(ITEM_ATTRIBUTE_WRITER) then return self:getAttribute(ITEM_ATTRIBUTE_WRITER) --[[@as string]] end
	return ""
end

function Item:setDuration(duration)
	if duration > 0 then
		return self:setAttribute(ITEM_ATTRIBUTE_DURATION, duration)
	else
		return self:removeAttribute(ITEM_ATTRIBUTE_DURATION)
	end
end

function Item:setText(text)
	if text ~= "" then
		return self:setAttribute(ITEM_ATTRIBUTE_TEXT, text)
	else
		return self:removeAttribute(ITEM_ATTRIBUTE_TEXT)
	end
end

function Item:setDate(date)
	if date ~= 0 then
		return self:setAttribute(ITEM_ATTRIBUTE_DATE, date)
	else
		return self:removeAttribute(ITEM_ATTRIBUTE_DATE)
	end
end

function Item:setWriter(writer)
	if writer ~= "" then
		return self:setAttribute(ITEM_ATTRIBUTE_WRITER, writer)
	else
		return self:removeAttribute(ITEM_ATTRIBUTE_WRITER)
	end
end

local fmt = string.format
local concat = table.concat

do
	local StreamMeta = {}
	StreamMeta.__index = StreamMeta

	function StreamMeta:append(s, ...) self[#self + 1] = fmt(s, ...) end

	function StreamMeta:concat(s) return concat(self, s) end

	function StringStream() return setmetatable({}, StreamMeta) end

	---@param it ItemType
	---@param item Item
	---@param subType integer
	---@param addArticle boolean
	local function internalItemGetNameDescription(it, item, subType, addArticle)
		subType = subType or (item and item:getSubType() or -1)
		local ss = StringStream()
		local obj = item or it
		local name = obj:getName()
		if name ~= "" then
			if it:isStackable() and subType > 1 then
				if it:hasShowCount() then ss:append("%d ", subType) end
				ss:append("%s", obj:getPluralName())
			else
				if addArticle and obj:getArticle() ~= "" then ss:append("%s ", obj:getArticle()) end
				ss:append("%s", obj:getName())
			end
		else
			ss:append("an item of type %d", obj:getId())
		end
		return ss:concat()
	end

	function Item:getNameDescription(subType, addArticle)
		return internalItemGetNameDescription(self:getType(), self, subType, addArticle)
	end

	function ItemType:getNameDescription(subType, addArticle)
		return internalItemGetNameDescription(self, nil, subType, addArticle)
	end
end

do
	-- Lua item descriptions created by Zbizu
	local housePriceVisible = configManager.getBoolean(configKeys.HOUSE_DOOR_SHOW_PRICE)
	local pricePerSQM = configManager.getNumber(configKeys.HOUSE_PRICE)

	local showAtkWeaponTypes = {WEAPON_CLUB, WEAPON_SWORD, WEAPON_AXE, WEAPON_DISTANCE, WEAPON_FIST, WEAPON_AMMO}
	local showDefWeaponTypes = {WEAPON_CLUB, WEAPON_SWORD, WEAPON_AXE, WEAPON_DISTANCE, WEAPON_SHIELD, WEAPON_FIST, WEAPON_QUIVER}
	local suppressedConditionNames = {
		-- NOTE: these names are made up just to match dwarven ring attribute style
		[CONDITION_POISON] = "antidote",
		[CONDITION_FIRE] = "non-inflammable",
		[CONDITION_ENERGY] = "antistatic",
		[CONDITION_BLEEDING] = "antiseptic",
		[CONDITION_HASTE] = "heavy",
		[CONDITION_PARALYZE] = "slow immunity",
		[CONDITION_DRUNK] = "hard drinking",
		[CONDITION_DROWN] = "water breathing",
		[CONDITION_FREEZING] = "warm",
		[CONDITION_DAZZLED] = "dazzle immunity",
		[CONDITION_CURSED] = "curse immunity"
	}

	local function getDurationText(seconds)
		seconds = math.max(0, math.floor(seconds))

		local function formatUnit(value, unit)
			return fmt("%d %s%s", value, unit, value ~= 1 and "s" or "")
		end

		if seconds >= 86400 then
			local days = math.floor(seconds / 86400)
			local hours = math.floor((seconds % 86400) / 3600)
			local text = formatUnit(days, "day")

			if hours > 0 then
				text = fmt("%s and %s", text, formatUnit(hours, "hour"))
			end

			return text
		elseif seconds >= 3600 then
			local hours = math.floor(seconds / 3600)
			local minutes = math.floor((seconds % 3600) / 60)
			local text = formatUnit(hours, "hour")

			if minutes > 0 then
				text = fmt("%s and %s", text, formatUnit(minutes, "minute"))
			end

			return text
		elseif seconds >= 60 then
			local minutes = math.floor(seconds / 60)
			local remainingSeconds = seconds % 60
			local text = formatUnit(minutes, "minute")

			if remainingSeconds > 0 then
				text = fmt("%s and %s", text, formatUnit(remainingSeconds, "second"))
			end

			return text
		end

		return formatUnit(seconds, "second")
	end

	-- first argument: Item, itemType or item id
	local function internalItemGetDescription(item, lookDistance, subType, addArticle, player)
		-- optional, but true by default
		if addArticle == nil then addArticle = true end

		local isVirtual = false -- check if we're inspecting a real item or itemType only
		local itemType

		-- determine the kind of item data to process
		if tonumber(item) then
			-- number in function argument
			-- pull data from itemType instead
			isVirtual = true
			itemType = ItemType(item)
			if not itemType then return end

			-- polymorphism for item attributes (atk, def, etc)
			item = itemType
		elseif item:isItemType() then
			isVirtual = true
			itemType = item
		else
			itemType = item:getType()
		end

		-- use default values if not provided
		lookDistance = lookDistance or -1
		subType = subType or (not isVirtual and item:getSubType() or -1)

		-- possibility of picking the item up (will be reused later)
		local isPickupable = itemType:isMovable() and itemType:isPickupable()

		-- has uniqueId tag
		local isUnique = false
		if not isVirtual then
			local uid = item:getAttribute(ITEM_ATTRIBUTE_UNIQUEID) or 0
			if uid > 100 and uid < 0xFFFF then isUnique = true end
		end

		-- read item name with article
		local itemName = item:getNameDescription(subType, addArticle)

		-- things that will go in parenthesis "(...)"
		local descriptions = {}

		-- spell words
		do
			local spellName = itemType:getRuneSpellName()
			if spellName then descriptions[#descriptions + 1] = fmt('"%s"', spellName) end
		end

		-- container capacity
		do
			-- show container capacity only on non-quest containers
			if not isUnique then
				local isContainer = itemType:isContainer()
				if isContainer then descriptions[#descriptions + 1] = fmt("Vol:%d", itemType:getCapacity()) end
			end
		end

		-- actionId (will be reused)
		local actionId = 0
		if not isVirtual then actionId = item:getActionId() end

		-- key
		do
			if not isVirtual and itemType:isKey() then
				descriptions[#descriptions + 1] = fmt("Key:%0.4d", actionId)
			end
		end

		-- weapon type (will be reused)
		local weaponType = itemType:getWeaponType()

		-- attack attributes
		do
			local attack = item:getAttack()

			-- bows and crossbows
			-- range, attack, hit%
			if itemType:isBow() then
				descriptions[#descriptions + 1] = fmt("Range:%d", item:getShootRange())

				if attack ~= 0 then descriptions[#descriptions + 1] = fmt("Atk%+d", attack) end

				local hitPercent = item:getHitChance()
				if hitPercent ~= 0 then descriptions[#descriptions + 1] = fmt("Hit%%%+d", hitPercent) end

				-- melee weapons and missiles
				-- atk x physical +y% element
			elseif itemType:isWand() then
				local range = item:getShootRange()
				if range > 0 then descriptions[#descriptions + 1] = fmt("Range:%d", range) end
				if attack ~= 0 then
					descriptions[#descriptions + 1] = fmt("Magic Atk:%d", attack)
				end
			elseif table.contains(showAtkWeaponTypes, weaponType) then
				local atkString = fmt("Atk:%d", attack)
				local elementDmg = itemType:getElementDamage()
				if elementDmg ~= 0 then
					atkString = fmt("%s physical %+d %s", atkString, elementDmg,
					                getCombatName(itemType:getElementType()))
				end

				descriptions[#descriptions + 1] = atkString
			end
		end

		-- attack speed
		do
			local atkSpeed = item:getAttackSpeed()
			if atkSpeed ~= 0 then descriptions[#descriptions + 1] = fmt("AS:%0.2f/turn", 2000 / atkSpeed) end
		end

		for _, bonus in ipairs({
			{itemType:getAttackSpeedPercent(), "attack speed"},
			{itemType:getDamagePercent(), "damage"},
			{itemType:getDamageReductionPercent(), "damage reduction"},
		}) do
			if bonus[1] > 0 then
				descriptions[#descriptions + 1] = fmt("%s +%d%%", bonus[2], bonus[1])
			end
		end

		-- defense attributes
		do
			local showDef = table.contains(showDefWeaponTypes, weaponType)
			local ammoType = itemType:getAmmoType()
			if showDef then
				local defAttrs = {}

				local defense = item:getDefense()
				if defense ~= 0 then
					if weaponType == WEAPON_DISTANCE then
						-- throwables
						if ammoType ~= AMMO_ARROW and ammoType ~= AMMO_BOLT then
							defAttrs[#defAttrs + 1] = defense
						end
					else
						defAttrs[#defAttrs + 1] = defense
					end
				end

				-- extra def
				local xD = item:getExtraDefense()
				if xD ~= 0 then defAttrs[#defAttrs + 1] = fmt("%+d", xD) end

				if #defAttrs > 0 then descriptions[#descriptions + 1] = fmt("Def:%s", concat(defAttrs, " ")) end
			end
		end

		-- armor and mantra
		do
			local arm = item:getArmor()
			local mantra = itemType:getMantra()
			if arm > 0 or mantra ~= 0 then
				local str = ""
				if arm > 0 then
					str = fmt("Arm:%d", arm)
				end
				if mantra ~= 0 then
					if str ~= "" then
						str = str .. " "
					end
					str = str .. fmt("Mantra: %d", mantra)
				end
				descriptions[#descriptions + 1] = str
			end
		end

		-- skill loss reduction
		do
			local reduceSkillLoss = item:getReduceSkillLoss()
			if reduceSkillLoss > 0 then descriptions[#descriptions + 1] = fmt("reduces skill loss by %d%%", reduceSkillLoss) end
		end

		-- classification and tier + forge abilities
		local forgeDescriptions = {}
		if configManager.getBoolean(configKeys.FORGE_SYSTEM_ENABLED) then
			local classification = item:getClassification()
			local tier = item:getTier()
			if classification > 0 then
				forgeDescriptions[#forgeDescriptions + 1] = fmt("Classification: %d Tier: %d", classification, tier)
			end

			if tier > 0 and not isVirtual then
				-- Show forge ability based on item slot
				local slotPos = itemType:getSlotPosition()
				local fatalChance = item:getFatalChance()
				local dodgeChance = item:getDodgeChance()
				local momentumChance = item:getMomentumChance()
				local transcendenceChance = item:getTranscendenceChance()
				local amplification = 0
				if player and player:isPlayer() then
					local feet = player:getSlotItem(CONST_SLOT_FEET)
					if feet then
						amplification = feet:getMomentumChance()
					end
				end

				-- Weapon (hand slot) -> Onslaught
				if fatalChance > 0 and itemType:isWeapon() then
					local finalChance = fatalChance * (1.0 + (amplification * 0.02))
					forgeDescriptions[#forgeDescriptions + 1] = fmt("Onslaught: %.2f%%", finalChance)
				end
				-- Armor or Shield -> Ruse (Dodge)
				if dodgeChance > 0 and (itemType:isArmor() or itemType:isShield()) then
					local finalChance = dodgeChance * (1.0 + (amplification * 0.02))
					forgeDescriptions[#forgeDescriptions + 1] = fmt("Ruse: %.2f%%", finalChance)
				end
				-- Helmet -> Momentum
				if momentumChance > 0 and itemType:isHelmet() then
					local finalChance = momentumChance * (1.0 + (amplification * 0.02))
					forgeDescriptions[#forgeDescriptions + 1] = fmt("Momentum: %.2f%%", finalChance)
				end
				-- Legs -> Transcendence
				if transcendenceChance > 0 and itemType:isLegs() then
					local finalChance = transcendenceChance * (1.0 + (amplification * 0.02))
					forgeDescriptions[#forgeDescriptions + 1] = fmt("Transcendence: %.2f%%", finalChance)
				end
				-- Boots -> (amplifies other abilities)
				if momentumChance > 0 and itemType:isBoots() then
					forgeDescriptions[#forgeDescriptions + 1] = fmt("Amplification: %.2f%%", momentumChance)
				end
			end
		end

		-- abilities (will be reused)
		local abilities = itemType:getAbilities()

		-- stats: hp/mp/soul/magic level
		do
			local stats = {}
			-- flat buffs
			for stat, value in ipairs(abilities.stats) do
				stats[stat] = {name = getStatName(stat - 1)}
				if value ~= 0 then stats[stat].flat = value end
			end

			-- percent buffs
			for stat, value in ipairs(abilities.statsPercent) do
				if value ~= 0 then stats[stat].percent = value end
			end

			-- display the buffs
			for _, statData in ipairs(stats) do
				local displayValues = {}
				if statData.flat then displayValues[#displayValues + 1] = fmt("%+d", statData.flat) end

				if statData.percent then
					displayValues[#displayValues + 1] = fmt("%+d%%", statData.percent - 100)
				end

				-- desired format examples:
				-- +5%
				-- +20 and 5%
				if #displayValues ~= 0 then
					descriptions[#descriptions + 1] = fmt("%s %s", statData.name, concat(displayValues, " and "))
				end
			end
		end

		-- skill boosts
		do
			for skill, value in ipairs(abilities.skills) do
				if value ~= 0 then
					descriptions[#descriptions + 1] = fmt("%s %+d", getSkillName(skill - 1), value)
				end
			end
		end

		-- element magic level
		do
			for element, value in ipairs(abilities.specialMagicLevel) do
				if value ~= 0 then
					descriptions[#descriptions + 1] = fmt("%s magic level %+d", getCombatName(2 ^ (element - 1)),
					                                      value)
				end
			end
		end

		-- perfect shot
		do
			if abilities.perfectShotDamage ~= 0 and abilities.perfectShotRange ~= 0 then
				descriptions[#descriptions + 1] = fmt(
					"perfect shot %+d at range %d",
					abilities.perfectShotDamage,
					abilities.perfectShotRange
				)
			end
		end

		-- experience rates
		do
			for type, rate in ipairs(abilities.experienceRate) do
				if rate ~= 0 then
					descriptions[#descriptions + 1] = fmt("xp rate %s %+d%%", getExperienceRateName(type), rate)
				end
			end
		end

		-- special skills
		do
			for skill, value in ipairs(abilities.specialSkills) do
				if value ~= 0 then
					local formattedValue
					if skill - 1 >= 6 then
						-- fatal, dodge, momentum
						formattedValue = fmt("%g", value / 100)
					else
						-- critical chance, critical amount, leech chance, leech amount
						formattedValue = fmt("%+g", value / 100)
					end

					descriptions[#descriptions + 1] = fmt("%s %s%%", getSpecialSkillName(skill - 1), formattedValue)
				end
			end
		end

		-- protections
		do
			local absorbPercent = abilities.absorbPercent
			local protectionPhysical = absorbPercent[1] --[[@as integer?]]
			for elem = 2, #absorbPercent do
				local val = absorbPercent[elem]
				if protectionPhysical ~= val then
					protectionPhysical = nil
					break
				end
			end

			if protectionPhysical and protectionPhysical ~= 0 then
				descriptions[#descriptions + 1] = fmt("protection all %+d%%", protectionPhysical)
			else
				local protections = {}
				for element, value in ipairs(abilities.absorbPercent) do
					if value ~= 0 then
						protections[#protections + 1] = fmt("%s %+d%%", getCombatName(2 ^ (element - 1)), value)
					end
				end

				if #protections > 0 then
					descriptions[#descriptions + 1] = fmt("protection %s", concat(protections, ", "))
				end
			end
		end

		-- damage reflection
		do
			local reflectPercent = abilities.reflectPercent
			local reflectChance = abilities.reflectChance

			local allPercent = reflectPercent[1] --[[@as integer?]]
			local allChance = reflectChance[1] --[[@as integer?]]
			for elem = 2, #reflectPercent do
				if allPercent ~= reflectPercent[elem] then allPercent = nil; break end
			end
			if allPercent then
				for elem = 2, #reflectChance do
					if allChance ~= reflectChance[elem] then allChance = nil; break end
				end
			end

			if allPercent and allPercent ~= 0 and allChance ~= nil then
				if allChance and allChance ~= 0 then
					descriptions[#descriptions + 1] = fmt("reflect all %+d%% (chance: %d%%)", allPercent, allChance)
				else
					descriptions[#descriptions + 1] = fmt("reflect all %+d%%", allPercent)
				end
			else
				local reflections = {}
				for element, value in ipairs(reflectPercent) do
					if value ~= 0 then
						local chance = reflectChance[element] or 0
						if chance ~= 0 then
							reflections[#reflections + 1] = fmt("%s %+d%% (chance: %d%%)", getCombatName(2 ^ (element - 1)), value, chance)
						else
							reflections[#reflections + 1] = fmt("%s %+d%%", getCombatName(2 ^ (element - 1)), value)
						end
					end
				end

				if #reflections > 0 then
					descriptions[#descriptions + 1] = fmt("reflect %s", concat(reflections, ", "))
				end
			end

		end

		for _, text in ipairs(itemType:getModernCombatDescriptions(abilities)) do
			descriptions[#descriptions + 1] = text
		end

		-- boost percent
		do
			local all = abilities.boostPercent[1] --[[@as integer?]]
			for elem = 2, #abilities.boostPercent do
				local val = abilities.boostPercent[elem]
				if all ~= val then
					all = nil
					break
				end
			end

			if all and all ~= 0 then
				descriptions[#descriptions + 1] = fmt("boost all %+d%%", all)
			else
				local boosts = {}
				for element, value in ipairs(abilities.boostPercent) do
					if value ~= 0 then
						boosts[#boosts + 1] = fmt("%s %+d%%", getCombatName(2 ^ (element - 1)), value)
					end
				end

				if #boosts > 0 then descriptions[#descriptions + 1] = fmt("boost %s", concat(boosts, ", ")) end
			end
		end

		-- magic shield (classic)
		if abilities.manaShield then descriptions[#descriptions + 1] = "magic shield" end

		-- regeneration
		if abilities.regeneration then
			local displayHealth = {}
			local displayMana = {}

			if abilities.healthGain ~= 0 then
				displayHealth[#displayHealth + 1] = fmt("%+d", abilities.healthGain)
			end

			if abilities.healthGainPercent ~= 0 then
				displayHealth[#displayHealth + 1] = fmt("%+d%%", abilities.healthGainPercent - 100)
			end

			if abilities.manaGain ~= 0 then displayMana[#displayMana + 1] = fmt("%+d", abilities.manaGain) end

			if abilities.manaGainPercent ~= 0 then
				displayMana[#displayMana + 1] = fmt("%+d%%", abilities.manaGainPercent - 100)
			end

			local displayValues = {}
			if #displayHealth > 0 then
				local interval = abilities.healthTicks > 0 and fmt(" / %g s", abilities.healthTicks / 1000) or ""
				displayValues[#displayValues + 1] = "hp " .. concat(displayHealth, " and ") .. interval
			end
			if #displayMana > 0 then
				local interval = abilities.manaTicks > 0 and fmt(" / %g s", abilities.manaTicks / 1000) or ""
				displayValues[#displayValues + 1] = "mp " .. concat(displayMana, " and ") .. interval
			end

			if #displayValues ~= 0 then
				descriptions[#descriptions + 1] = fmt("regeneration %s", concat(displayValues, " and "))
			end
		end

		-- invisibility
		if abilities.invisible then descriptions[#descriptions + 1] = "invisibility" end

		-- condition immunities
		do
			local suppressions = abilities.conditionSuppressions
			for conditionId, conditionName in pairs(suppressedConditionNames) do
				if (abilities.conditionSuppressions & conditionId) ~= 0 then
					descriptions[#descriptions + 1] = conditionName
				end
			end
		end

		-- speed
		if abilities.speed ~= 0 then
			descriptions[#descriptions + 1] = fmt("speed %+d", math.floor(abilities.speed / 2))
		end

		-- drop bonus
		do
   			local dropBonus = itemType:getDropBonus()
    		if dropBonus ~= 0 then
        		descriptions[#descriptions + 1] = fmt("drop %+d%%", dropBonus)
    		end
		end

		-- collecting attributes finished
		-- build the output text
		local response = {itemName}

		-- item group (will be reused)
		local itemGroup = itemType:getGroup()

		-- fluid type
		do
			if (itemGroup == ITEM_GROUP_FLUID or itemGroup == ITEM_GROUP_SPLASH) and subType > 0 then
				local subTypeName = getSubTypeName(subType)
				response[#response + 1] = fmt(" of %s", (subTypeName ~= "" and subTypeName or "unknown"))
			end
		end

		-- door check (will be reused)
		local isDoor = itemType:isDoor()

		-- door info
		if isDoor then
			if not isVirtual then
				local minLevelDoor = itemType:getLevelDoor()
				if minLevelDoor ~= 0 then
					if actionId >= minLevelDoor then
						response[#response + 1] = fmt(" for level %d", actionId - minLevelDoor)
					end
				end
			end
		end

		-- primary attributes parenthesis
		if #descriptions > 0 then response[#response + 1] = fmt(" (%s)", concat(descriptions, ", ")) end

		if #forgeDescriptions > 0 then response[#response + 1] = fmt(".\n%s", concat(forgeDescriptions, ", ")) end

		-- charges and duration
		do
			local expireInfo = {}

			-- charges
			if itemType:hasShowCharges() then
				local charges = item:getCharges()
				expireInfo[#expireInfo + 1] = fmt(
					"has %d charge%s left",
					charges,
					charges ~= 1 and "s" or ""
				)
			end

			-- duration
			if itemType:hasShowDuration() then
				local currentDuration = item:getDuration()

				if isVirtual then
					currentDuration = currentDuration * 1000
				end

				local maxDuration = itemType:getDuration() * 1000

				if maxDuration == 0 then
					local transferTypeId = itemType:getTransformEquipId()

					if transferTypeId ~= 0 then
						local transferType = ItemType(transferTypeId)
						if transferType then
							maxDuration = transferType:getDuration() * 1000
						end
					end
				end

				if currentDuration == maxDuration then
					expireInfo[#expireInfo + 1] = "is brand-new"
				elseif currentDuration > 0 then
					expireInfo[#expireInfo + 1] = fmt(
						"will expire in %s",
						getDurationText(currentDuration / 1000)
					)
				end
			end

			if #expireInfo > 0 then
				response[#response + 1] = fmt(
					" that %s",
					concat(expireInfo, " and ")
				)
			end
		end

		-- dot after primary attributes info
		response[#response + 1] = "."

		local augmentDescription = itemType:getAugmentDescription()
		if augmentDescription ~= "" then response[#response + 1] = augmentDescription end

		-- The binding defaults to physical for all items. Show the bond only
		-- for fist weapons or when the catalogue supplies a specific element.
		local elementalBond = itemType.getElementalBond and itemType:getElementalBond()
		if elementalBond and elementalBond ~= "" and (elementalBond ~= "physical" or weaponType == WEAPON_FIST) then
			response[#response + 1] = fmt("\nElemental Bond: %s.", elementalBond)
		end

		-- imbuements
		if configManager.getBoolean(configKeys.IMBUEMENT_SYSTEM_ENABLED) then
			local totalSlots = isVirtual and itemType:getImbuementSlot() or item:getImbuementSlots()
			if totalSlots > 0 then
				local activeImbuements = not isVirtual and item:getImbuements() or nil
				local parts = {}

				for i = 1, totalSlots do
					local imbue = activeImbuements and activeImbuements[i]
					if imbue then
						local name = ImbuingWindow.getImbuementDisplayName(imbue)
						parts[#parts + 1] = fmt("%s (%s)", name, getDurationText(imbue:getDuration()))
					else
						parts[#parts + 1] = "Empty Slot"
					end
				end

				response[#response + 1] = fmt("\nImbuements: (%s).", concat(parts, ", "))
			end
		end

		-- empty fluid container suffix
		if itemGroup == ITEM_GROUP_FLUID and subType < 1 then response[#response + 1] = " It is empty." end

		-- item count (will be reused later)
		local count = isVirtual and 1 or item:getCount()

		-- wield info
		do
			if itemType:isRune() then
				local rune = Spell(itemType:getId())
				if rune then
					local runeLevel = rune:runeLevel()
					local runeMagLevel = rune:runeMagicLevel()
					local runeVocMap = rune:vocation()

					local hasLevel = runeLevel > 0
					local hasMLvl = runeMagLevel > 0
					local hasVoc = #runeVocMap > 0
					if hasLevel or hasMLvl or hasVoc then
						local vocAttrs = {}
						if not hasVoc then
							vocAttrs[#vocAttrs + 1] = "players"
						else
							for _, vocName in ipairs(runeVocMap) do
								local vocation = Vocation(vocName)
								if vocation and vocation:getPromotion() then vocAttrs[#vocAttrs + 1] = vocName end
							end
						end

						if #vocAttrs > 1 then vocAttrs[#vocAttrs - 1] = fmt("and %s", vocAttrs[#vocAttrs - 1]) end

						local levelInfo = {}
						if hasLevel then levelInfo[#levelInfo + 1] = fmt("level %d", runeLevel) end

						if hasMLvl then levelInfo[#levelInfo + 1] = fmt("magic level %d", runeMagLevel) end

						local levelStr = ""
						if #levelInfo > 0 then levelStr = fmt(" of %s or higher", concat(levelInfo, " and ")) end

						response[#response + 1] = fmt("\n%s can only be used properly by %s%s.",
						                              (count > 1 and "They" or "It"), concat(vocAttrs, ", "), levelStr)
					end
				end
			else
				local wieldInfo = itemType:getWieldInfo()
				if wieldInfo ~= 0 then
					local wieldAttrs = {}
					if (wieldInfo & WIELDINFO_PREMIUM) ~= 0 then wieldAttrs[#wieldAttrs + 1] = "premium" end

					local vocStr = itemType:getVocationString()
					if vocStr ~= "" then
						wieldAttrs[#wieldAttrs + 1] = vocStr
					else
						wieldAttrs[#wieldAttrs + 1] = "players"
					end

					local levelInfo = {}
					if (wieldInfo & WIELDINFO_LEVEL) ~= 0 then
						levelInfo[#levelInfo + 1] = fmt("level %d", itemType:getMinReqLevel())
					end

					if (wieldInfo & WIELDINFO_MAGLV) ~= 0 then
						levelInfo[#levelInfo + 1] = fmt("magic level %d", itemType:getMinReqMagicLevel())
					end

					if #levelInfo > 0 then
						wieldAttrs[#wieldAttrs + 1] = fmt("of %s or higher", concat(levelInfo, " and "))
					end

					local slotPosition = itemType:getSlotPosition()
					local wieldStr = "wielded"
					if (slotPosition & (SLOTP_HEAD | SLOTP_NECKLACE | SLOTP_ARMOR | SLOTP_LEGS | SLOTP_FEET | SLOTP_RING)) ~= 0 then
						wieldStr = "worn"
					end

					response[#response + 1] = fmt("\n%s can only be %s properly by %s.",
					                              (count > 1 and "They" or "It"), wieldStr, concat(wieldAttrs, " "))
				end
			end
		end

		if lookDistance <= 1 then
			if item:getWeight() > 0 and isPickupable and not isUnique and item:getId() ~= ITEM_REWARD_CONTAINER then
				response[#response + 1] = fmt("\n%s", item:getWeightDescription())
			end
		end

		-- item text
		if not isVirtual and itemType:hasAllowDistRead() then
			local text = item:getText()
			if text and text:len() > 0 then
				if lookDistance <= 4 then
					local writer = item:getAttribute(ITEM_ATTRIBUTE_WRITER)
					local writeDate = item:getAttribute(ITEM_ATTRIBUTE_DATE)
					local writeInfo = {}
					if writer and writer:len() > 0 then
						writeInfo[#writeInfo + 1] = fmt("\n%s wrote", writer)

						if writeDate and writeDate > 0 then
							writeInfo[#writeInfo + 1] = fmt(" on %s", os.date("%d %b %Y", writeDate))
						end
					end

					if #writeInfo > 0 then
						response[#response + 1] = fmt("%s:\n%s", concat(writeInfo, ""), text)
					else
						response[#response + 1] = fmt("\nYou read: %s", text)
					end
				else
					response[#response + 1] = "\nYou are too far away to read it."
				end
			else
				response[#response + 1] = "\nNothing is written on it."
			end
		end

		-- item description
		local isBed = itemType:isBed()
		if lookDistance <= 1 or (not isVirtual and (isDoor or isBed)) then
			-- custom item description
			local desc = not isVirtual and item:getSpecialDescription()

			-- native item description
			if not desc or desc == "" then desc = itemType:getDescription() end

			-- level door description
			if isDoor and lookDistance <= 1 and (not desc or desc == "") and itemType:getLevelDoor() ~= 0 then
				desc = "Only the worthy may pass."
			end

			if desc and desc:len() > 0 then
				if not (isBed and desc == "Nobody is sleeping there.") then
					response[#response + 1] = fmt("\n%s", desc)
				end
			end
		end

		-- turn response into a single string
		return concat(response, "")
	end

	function Item:getDescription(lookDistance, subType, addArticle, player)
		local description = internalItemGetDescription(self, lookDistance, subType, addArticle, player)
		local enchantment = self.getElementalEnchantment and self:getElementalEnchantment()
		if enchantment then
			description = description .. "\n" .. enchantment
		end
		local level = self:getUpgradeBonus("uf_level")
		if level <= 0 then
			return description
		end
		-- Atk, Def and Arm above already include the instance's upgrade.
	local attributes = { "damage", "magic", "fist", "club", "sword", "axe", "distance", "shielding", "fishing" }
		local bonuses = {}
		for _, stat in ipairs(attributes) do
			local amount = self:getUpgradeBonus("uf_" .. stat)
			if amount > 0 then
				bonuses[#bonuses + 1] = fmt("+%d %s", amount, stat == "magic" and "magic level" or stat)
			end
		end
		local details = #bonuses > 0 and (" (" .. concat(bonuses, ", ") .. ")") or ""
		return description .. fmt("\nUpgrade: +%d%s.", level, details)
	end

	function ItemType:getItemDescription(lookDistance, subType, addArticle)
		return internalItemGetDescription(self, lookDistance, subType, addArticle)
	end
end
