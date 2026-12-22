ForgeRules = ForgeRules or {}

ForgeRules.itemId = {
	dust = 37160,
	sliver = 37109,
	exaltedCore = 37110,
	exaltationChestID = 37561,
}

ForgeRules.storage = {
	dust = PlayerStorageKeys.forgeDust,
	dustLimit = PlayerStorageKeys.forgeDustLimit,
}

ForgeRules.historyAction = {
	fusion = 0,
	transfer = 1,
	conversion = 2,
}

ForgeRules.classMaxTier = {
	[1] = 1,
	[2] = 2,
	[3] = 3,
	[4] = 10,
}

ForgeRules.fusionCosts = {
	[1] = { [0] = 25000 },
	[2] = { [0] = 750000, [1] = 5000000 },
	[3] = { [0] = 4000000, [1] = 10000000, [2] = 20000000 },
	[4] = {
		[0] = 8000000,
		[1] = 20000000,
		[2] = 40000000,
		[3] = 65000000,
		[4] = 100000000,
		[5] = 250000000,
		[6] = 750000000,
		[7] = 2500000000,
		[8] = 8000000000,
		[9] = 15000000000,
	},
}

ForgeRules.transferCores = {
	[1] = 1,
	[2] = 2,
	[3] = 5,
	[4] = 10,
	[5] = 15,
	[6] = 20,
	[7] = 25,
	[8] = 30,
	[9] = 35,
	[10] = 40,
}

ForgeRules.convergencePrices = {
	[0] = 8000000,
	[1] = 20000000,
	[2] = 40000000,
	[3] = 65000000,
	[4] = 100000000,
	[5] = 250000000,
	[6] = 750000000,
	[7] = 2500000000,
	[8] = 8000000000,
	[9] = 15000000000,
	[10] = 15000000000,
}

ForgeRules.transferPrices = ForgeRules.convergencePrices

ForgeRules.dustToSlivers = 60
ForgeRules.sliversGenerated = 3
ForgeRules.sliversToCore = 50
ForgeRules.maxDustLimit = 325
ForgeRules.historyLimit = 50

ForgeRules.dustFusion = 100
ForgeRules.dustFusionConvergence = 130
ForgeRules.dustTransfer = 100
ForgeRules.dustTransferConvergence = 160
ForgeRules.fusionSuccessChance = 50
ForgeRules.improveSuccessChance = 15
ForgeRules.tierLossChance = 100
ForgeRules.tierLossReduction = 50

-- Compatibility table for older exaltation scripts.
configForge = {
	bonusExaltedCores = ForgeRules.improveSuccessChance,
	chanceDoubledTier = 0,
	chanceDoubleTierBoth = 0,
	chancePreservatedItem = 0,
	chanceExaltedCores = 100,
	chanceLossItemTier = ForgeRules.tierLossChance,
	chancePreservatedMoney = 0,
	itemId = {
		exaltedCore = ForgeRules.itemId.exaltedCore,
		exaltationTransferCore = ForgeRules.itemId.exaltedCore,
		exaltationChestID = ForgeRules.itemId.exaltationChestID,
		sliversID = ForgeRules.itemId.sliver,
		dustID = ForgeRules.itemId.dust,
	},
}

local function boolConfig(key)
	return configManager and configKeys and configManager.getBoolean(configKeys[key])
end

function ForgeRules.isEnabled()
	return boolConfig("FORGE_SYSTEM_ENABLED")
end

function ForgeRules.formatMoney(value)
	local text = tostring(math.max(0, tonumber(value) or 0))
	local left, num, right = string.match(text, "^([^%d]*%d)(%d*)(.-)$")
	return left and (left .. (num:reverse():gsub("(%d%d%d)", "%1,"):reverse()) .. right) or text
end

function ForgeRules.getItemName(itemOrId)
	local itemId = type(itemOrId) == "number" and itemOrId or itemOrId:getId()
	local name = ItemType(itemId):getName()
	return (name:gsub("(%l)(%w*)", function(a, b)
		return a:upper() .. b:lower()
	end))
end

function ForgeRules.getForgeCategory(itemId)
	local itemType = ItemType(itemId)
	if itemType:isWeapon() then
		return 1
	elseif itemType:isArmor() then
		return 2
	elseif itemType:isHelmet() then
		return 3
	elseif itemType:isLegs() then
		return 4
	elseif itemType.isBoots and itemType:isBoots() then
		return 5
	end
	return 0
end

function ForgeRules.getMaxTierForClassification(classification)
	return ForgeRules.classMaxTier[classification] or 0
end

function ForgeRules.getTier(item)
	if item.getTier then
		return item:getTier()
	end
	return item:getAttribute(ITEM_ATTRIBUTE_TIER) or 0
end

function ForgeRules.setTier(item, tier)
	if item.setTier then
		item:setTier(tier)
	else
		item:setAttribute(ITEM_ATTRIBUTE_TIER, math.max(0, math.min(10, tonumber(tier) or 0)))
	end
end

function ForgeRules.hasImbuements(item)
	if item.hasImbuements and item:hasImbuements() then
		return true
	end
	if item.getImbuements then
		local imbuements = item:getImbuements()
		return imbuements and next(imbuements) ~= nil
	end
	return false
end

function ForgeRules.getRejectReason(item)
	if not item then
		return "Item not found."
	end
	if item:isContainer() then
		return "Containers cannot be forged."
	end
	if ForgeRules.hasImbuements(item) then
		return "Items with imbuements cannot be forged."
	end

	local classification = item:getClassification()
	if not ForgeRules.classMaxTier[classification] then
		return "This item has no valid forge classification."
	end

	if ForgeRules.getForgeCategory(item:getId()) == 0 then
		return "Only weapons, armor, helmets, legs and boots can be forged."
	end

	local maxTier = ForgeRules.getMaxTierForClassification(classification)
	if ForgeRules.getTier(item) > maxTier then
		return "Item exceeds the maximum tier."
	end

	return nil
end

function ForgeRules.isForgeableItem(item)
	return ForgeRules.getRejectReason(item) == nil
end

function ForgeRules.sameForgeGroup(a, b)
	return a and b and a:getClassification() == b:getClassification() and
		ForgeRules.getForgeCategory(a:getId()) == ForgeRules.getForgeCategory(b:getId())
end

function ForgeRules.getForgeDust(player)
	local value = player:getStorageValue(ForgeRules.storage.dust)
	return value and value > 0 and value or 0
end

function ForgeRules.getForgeDustLimit(player)
	local value = player:getStorageValue(ForgeRules.storage.dustLimit)
	if not value or value <= 0 then
		player:setStorageValue(ForgeRules.storage.dustLimit, 100)
		return 100
	end
	return value
end

function ForgeRules.setForgeDust(player, value)
	player:setStorageValue(ForgeRules.storage.dust, math.max(0, math.min(value, ForgeRules.getForgeDustLimit(player))))
end

function ForgeRules.addForgeDust(player, amount)
	ForgeRules.setForgeDust(player, ForgeRules.getForgeDust(player) + amount)
end

function ForgeRules.removeForgeDust(player, amount)
	local current = ForgeRules.getForgeDust(player)
	if current < amount then
		return false
	end
	player:setStorageValue(ForgeRules.storage.dust, current - amount)
	return true
end

function ForgeRules.getPlayerTotalMoney(player)
	return player:getTotalMoney()
end

function ForgeRules.canPay(player, dustCost, coreCost, goldCost)
	if ForgeRules.getForgeDust(player) < dustCost then
		return false, "You do not have enough Dust."
	end
	if player:getItemCount(ForgeRules.itemId.exaltedCore) < coreCost then
		return false, "You do not have enough Exalted Cores."
	end
	if not player:hasTotalMoney(goldCost) then
		return false, "You do not have enough gold."
	end
	return true
end

function ForgeRules.takePayment(player, dustCost, coreCost, goldCost)
	if not ForgeRules.removeForgeDust(player, dustCost) then
		return false
	end

	if coreCost > 0 and not player:removeItem(ForgeRules.itemId.exaltedCore, coreCost) then
		ForgeRules.addForgeDust(player, dustCost)
		return false
	end

	if goldCost > 0 and not player:removeMoneyBank(goldCost) then
		ForgeRules.addForgeDust(player, dustCost)
		if coreCost > 0 then
			player:addItem(ForgeRules.itemId.exaltedCore, coreCost)
		end
		return false
	end
	return true
end

function ForgeRules.ensureHistoryTable()
	if ForgeRules.historyReady then
		return true
	end

	local created = db.query([[
		CREATE TABLE IF NOT EXISTS `player_forge_history` (
			`id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
			`player_id` INT NOT NULL,
			`created_at` INT UNSIGNED NOT NULL,
			`action` TINYINT UNSIGNED NOT NULL,
			`details` VARCHAR(255) NOT NULL,
			PRIMARY KEY (`id`),
			KEY `idx_player_forge_history_player` (`player_id`, `created_at`, `id`)
		) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8;
	]])

	ForgeRules.historyReady = created ~= false
	return ForgeRules.historyReady
end

function ForgeRules.addHistory(player, action, details)
	if not ForgeRules.ensureHistoryTable() then
		return false
	end

	local safeDetails = tostring(details or ""):sub(1, 255)
	local guid = player:getGuid()
	local now = os.time()
	db.query("INSERT INTO `player_forge_history` (`player_id`, `created_at`, `action`, `details`) VALUES (" ..
		guid .. ", " .. now .. ", " .. (tonumber(action) or 0) .. ", " .. db.escapeString(safeDetails) .. ")")
	db.query("DELETE FROM `player_forge_history` WHERE `player_id` = " .. guid .. " AND `id` NOT IN " ..
		"(SELECT `id` FROM (SELECT `id` FROM `player_forge_history` WHERE `player_id` = " .. guid ..
		" ORDER BY `created_at` DESC, `id` DESC LIMIT " .. ForgeRules.historyLimit .. ") AS `keep_history`)")
	return true
end

function ForgeRules.getChestItems(container)
	local items = {}
	if not container or not container:isContainer() then
		return items
	end

	for slot = 0, container:getSize() - 1 do
		local item = container:getItem(slot)
		if item then
			items[#items + 1] = item
		end
	end
	return items
end

function ForgeRules.describeChest(container)
	local lines = {}
	local size = container and container:getSize() or 2
	for slot = 0, size - 1 do
		local item = container and container:getItem(slot)
		if item then
			lines[#lines + 1] = string.format("- %s (Tier: %d)", ForgeRules.getItemName(item), ForgeRules.getTier(item))
		else
			lines[#lines + 1] = "- Empty"
		end
	end
	return table.concat(lines, "\n")
end

function ForgeRules.getFusionInfo(container, convergence, boostSuccess, protectTierLoss)
	local items = ForgeRules.getChestItems(container)
	if #items ~= 2 then
		return nil, "Place exactly two equipment items in the Exaltation Chest."
	end

	local mainItem, sacrificeItem = items[1], items[2]
	local reject = ForgeRules.getRejectReason(mainItem) or ForgeRules.getRejectReason(sacrificeItem)
	if reject then
		return nil, reject
	end

	local tier = ForgeRules.getTier(mainItem)
	if ForgeRules.getTier(sacrificeItem) ~= tier then
		return nil, "Both items must have the same tier."
	end

	if convergence then
		if not ForgeRules.sameForgeGroup(mainItem, sacrificeItem) then
			return nil, "Items must have the same forge class and category."
		end
	elseif mainItem:getId() ~= sacrificeItem:getId() then
		return nil, "Regular fusion requires two equal items."
	end

	local classification = mainItem:getClassification()
	local maxTier = ForgeRules.getMaxTierForClassification(classification)
	if tier >= maxTier then
		return nil, "This item is already at its maximum tier."
	end

	local dustCost = convergence and ForgeRules.dustFusionConvergence or ForgeRules.dustFusion
	local coreCost = (boostSuccess and 1 or 0) + (protectTierLoss and 1 or 0)
	local goldCost = convergence and (ForgeRules.convergencePrices[tier] or 0) or
		(ForgeRules.fusionCosts[classification] and ForgeRules.fusionCosts[classification][tier] or 0)
	local chance = ForgeRules.fusionSuccessChance + (boostSuccess and ForgeRules.improveSuccessChance or 0)

	return {
		mainItem = mainItem,
		sacrificeItem = sacrificeItem,
		tier = tier,
		classification = classification,
		dustCost = dustCost,
		coreCost = coreCost,
		goldCost = goldCost,
		chance = chance,
		tierLossChance = protectTierLoss and ForgeRules.tierLossReduction or ForgeRules.tierLossChance,
		convergence = convergence,
		boostSuccess = boostSuccess,
		protectTierLoss = protectTierLoss,
	}
end

function ForgeRules.performFusion(player, container, convergence, boostSuccess, protectTierLoss)
	local info, message = ForgeRules.getFusionInfo(container, convergence, boostSuccess, protectTierLoss)
	if not info then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, message)
		player:getPosition():sendMagicEffect(CONST_ME_POFF)
		return false
	end

	local valid, payMessage = ForgeRules.canPay(player, info.dustCost, info.coreCost, info.goldCost)
	if not valid then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, payMessage)
		player:getPosition():sendMagicEffect(CONST_ME_POFF)
		return false
	end
	if not ForgeRules.takePayment(player, info.dustCost, info.coreCost, info.goldCost) then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Could not take forge payment.")
		player:getPosition():sendMagicEffect(CONST_ME_POFF)
		return false
	end

	local itemId = info.mainItem:getId()
	local success = math.random(1, 100) <= info.chance
	local details
	if success then
		ForgeRules.setTier(info.mainItem, info.tier + 1)
		info.sacrificeItem:remove(1)
		details = string.format("Success %d tier %d -> %d", itemId, info.tier, info.tier + 1)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format(
			"Fusion successful. %s upgraded to Tier %d. Cost: %s gold, %d Dust, %d Exalted Core(s).",
			ForgeRules.getItemName(itemId), info.tier + 1, ForgeRules.formatMoney(info.goldCost), info.dustCost, info.coreCost))
		player:getPosition():sendMagicEffect(CONST_ME_GHOST_SMOKE)
		player:getPosition():sendMagicEffect(CONST_ME_DAZZLING)
	else
		info.sacrificeItem:remove(1)
		local finalTier = info.tier
		local lostTier = false
		if info.tier > 0 and math.random(1, 100) <= info.tierLossChance then
			finalTier = info.tier - 1
			ForgeRules.setTier(info.mainItem, finalTier)
			lostTier = true
		end
		details = string.format("Fail %d tier %d%s", itemId, info.tier, lostTier and (" -> " .. finalTier) or "; no tier loss")
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format(
			"Fusion failed. Sacrifice item was destroyed%s. Cost: %s gold, %d Dust, %d Exalted Core(s).",
			lostTier and (" and the main item dropped to Tier " .. finalTier) or "", ForgeRules.formatMoney(info.goldCost),
			info.dustCost, info.coreCost))
		player:getPosition():sendMagicEffect(CONST_ME_GROUNDSHAKER)
	end

	ForgeRules.addHistory(player, ForgeRules.historyAction.fusion, details)
	if BattlePassSystem and BattlePassSystem.addProgress then
		BattlePassSystem.addProgress(player, "forge", 1, { target = "fusion" })
	end
	return true
end

function ForgeRules.getTransferInfo(container, convergence)
	local items = ForgeRules.getChestItems(container)
	if #items ~= 2 then
		return nil, "Place exactly two equipment items in the Exaltation Chest."
	end

	local source, target = items[1], items[2]
	local reject = ForgeRules.getRejectReason(source) or ForgeRules.getRejectReason(target)
	if reject then
		return nil, reject
	end

	if not ForgeRules.sameForgeGroup(source, target) then
		return nil, "Items must have the same forge class and category."
	end
	if source:getId() == target:getId() then
		return nil, "Transfer requires two different items."
	end

	local sourceTier = ForgeRules.getTier(source)
	local targetTier = ForgeRules.getTier(target)
	if targetTier ~= 0 then
		return nil, "The target item cannot have a tier."
	end
	if not convergence and sourceTier < 2 then
		return nil, "Regular transfer requires a source item of tier 2 or higher."
	end
	if convergence and sourceTier < 1 then
		return nil, "Convergence transfer requires a source item of tier 1 or higher."
	end

	local classification = source:getClassification()
	local resultTier = convergence and sourceTier or (sourceTier - 1)
	local dustCost = convergence and ForgeRules.dustTransferConvergence or ForgeRules.dustTransfer
	local coreCost = convergence and (ForgeRules.transferCores[sourceTier] or 1) or
		(ForgeRules.transferCores[sourceTier - 1] or 1)
	local goldCost = convergence and (ForgeRules.transferPrices[sourceTier] or 0) or
		(ForgeRules.fusionCosts[classification] and ForgeRules.fusionCosts[classification][sourceTier - 1] or 0)

	return {
		source = source,
		target = target,
		sourceTier = sourceTier,
		resultTier = resultTier,
		dustCost = dustCost,
		coreCost = coreCost,
		goldCost = goldCost,
		convergence = convergence,
	}
end

function ForgeRules.performTransfer(player, container, convergence)
	local info, message = ForgeRules.getTransferInfo(container, convergence)
	if not info then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, message)
		player:getPosition():sendMagicEffect(CONST_ME_POFF)
		return false
	end

	local valid, payMessage = ForgeRules.canPay(player, info.dustCost, info.coreCost, info.goldCost)
	if not valid then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, payMessage)
		player:getPosition():sendMagicEffect(CONST_ME_POFF)
		return false
	end
	if not ForgeRules.takePayment(player, info.dustCost, info.coreCost, info.goldCost) then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Could not take forge payment.")
		player:getPosition():sendMagicEffect(CONST_ME_POFF)
		return false
	end

	local sourceId = info.source:getId()
	local targetId = info.target:getId()
	ForgeRules.setTier(info.target, info.resultTier)
	info.source:remove(1)

	local details = string.format("Transfer %d tier %d -> %d tier %d", sourceId, info.sourceTier, targetId, info.resultTier)
	ForgeRules.addHistory(player, ForgeRules.historyAction.transfer, details)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format(
		"Transfer successful. Target item is now Tier %d. Cost: %s gold, %d Dust, %d Exalted Core(s).",
		info.resultTier, ForgeRules.formatMoney(info.goldCost), info.dustCost, info.coreCost))
	player:getPosition():sendMagicEffect(CONST_ME_GHOST_SMOKE)
	return true
end

function ForgeRules.convertDustToSlivers(player)
	if not ForgeRules.removeForgeDust(player, ForgeRules.dustToSlivers) then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You need more Dust to generate Slivers.")
		return false
	end

	local added = player:addItem(ForgeRules.itemId.sliver, ForgeRules.sliversGenerated)
	if not added then
		ForgeRules.addForgeDust(player, ForgeRules.dustToSlivers)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Your inventory is full.")
		return false
	end

	ForgeRules.addHistory(player, ForgeRules.historyAction.conversion,
		string.format("%d Dust -> %d Slivers", ForgeRules.dustToSlivers, ForgeRules.sliversGenerated))
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format(
		"Converted %d Dust into %d Slivers.", ForgeRules.dustToSlivers, ForgeRules.sliversGenerated))
	return true
end

function ForgeRules.convertSliversToCore(player)
	if not player:removeItem(ForgeRules.itemId.sliver, ForgeRules.sliversToCore) then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You need more Slivers to generate an Exalted Core.")
		return false
	end

	local added = player:addItem(ForgeRules.itemId.exaltedCore, 1)
	if not added then
		player:addItem(ForgeRules.itemId.sliver, ForgeRules.sliversToCore)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Your inventory is full.")
		return false
	end

	ForgeRules.addHistory(player, ForgeRules.historyAction.conversion,
		string.format("%d Slivers -> 1 Exalted Core", ForgeRules.sliversToCore))
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format(
		"Converted %d Slivers into 1 Exalted Core.", ForgeRules.sliversToCore))
	return true
end

function ForgeRules.getDustLimitIncreaseCost(player)
	return ForgeRules.getForgeDustLimit(player) - 75
end

function ForgeRules.increaseDustLimit(player)
	local limit = ForgeRules.getForgeDustLimit(player)
	if limit >= ForgeRules.maxDustLimit then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Your Dust limit is already at maximum.")
		return false
	end

	local cost = ForgeRules.getDustLimitIncreaseCost(player)
	if not ForgeRules.removeForgeDust(player, cost) then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You need more Dust to increase your Dust limit.")
		return false
	end

	player:setStorageValue(ForgeRules.storage.dustLimit, limit + 1)
	ForgeRules.addHistory(player, ForgeRules.historyAction.conversion,
		string.format("Dust limit %d -> %d", limit, limit + 1))
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Dust limit increased to %d.", limit + 1))
	return true
end

function ForgeRules.validateChestMove(player, item, count, container)
	if not container or container:getId() ~= ForgeRules.itemId.exaltationChestID then
		return true
	end

	local reject = ForgeRules.getRejectReason(item)
	if reject then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, reject)
		return false
	end

	local existing = ForgeRules.getChestItems(container)
	if #existing >= container:getSize() then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "The Exaltation Chest only has two forge slots.")
		return false
	end
	if count and count > 1 then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Move only one equipment item at a time.")
		return false
	end
	if #existing == 0 then
		return true
	end

	local other = existing[1]
	if not ForgeRules.sameForgeGroup(other, item) then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Items must have the same forge class and category.")
		return false
	end

	local otherTier = ForgeRules.getTier(other)
	local itemTier = ForgeRules.getTier(item)
	if other:getId() == item:getId() then
		if otherTier ~= itemTier then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Equal items must have the same tier.")
			return false
		end
		return true
	end

	if otherTier == itemTier or otherTier == 0 or itemTier == 0 then
		return true
	end

	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Different items must have the same tier for convergence or one tier 0 item for transfer.")
	return false
end

function getItemTier(tier)
	return {
		chance = ForgeRules.fusionSuccessChance,
		cost = ForgeRules.convergencePrices[tier] or 0,
	}
end

function getMaxTierForClassification(classification)
	return ForgeRules.getMaxTierForClassification(classification)
end

function calculateSuccessRate()
	return ForgeRules.fusionSuccessChance
end

function recordForgeHistory(playerId, action, details)
	local player = Player(playerId)
	if not player then
		return false
	end
	return ForgeRules.addHistory(player, action == "Transfer" and ForgeRules.historyAction.transfer or
		(action == "Conversion" and ForgeRules.historyAction.conversion or ForgeRules.historyAction.fusion), details)
end

ForgeRules.ensureHistoryTable()
