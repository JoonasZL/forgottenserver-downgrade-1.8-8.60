-- Server item IDs. The client receives their DAT IDs from ItemType.
return {
	itemId = 54751, -- Map item. Set the Action ID below on each station.
	actionId = 54751,
	-- DAT Magic Effect IDs. Zero disables the corresponding visual effect.
	effects = { processing = 18, success = 15, failure = 3 },
	distance = 1,
	maxLevel = 12,
	chances = { 100, 90, 80, 70, 60, 50, 40, 35, 30, 25, 20, 15 },
	failureLevels = 1,
	bankCost = 0,
	cooldownMs = 1200,
	-- Initial material IDs and cap/chance rules from FORK-VPS. Customize these
	-- with the buyer's own catalog. Up to three alternatives fit the client.
	-- Amount overrides may use amountByLevel[targetLevel] and
	-- amountByCategory[category] = { [targetLevel] = quantity }.
	stones = {
		{ id = 3029, name = "Small Sapphire", amount = 1, cap = 4, bonus = 0 },
		{ id = 675, name = "Small Enchanted Sapphire", amount = 1, cap = 8, bonus = 10 },
		{ id = 3041, name = "Blue Gem", amount = 1, cap = 12, bonus = 20 },
	},
	rules = {
		Sword = { attack = 2, defense = 1 },
		Axe = { attack = 2, defense = 1 },
		Club = { attack = 2, defense = 1 },
		Distance = { attack = 2 },
		Wand = { damage = 10 },
		Rod = { damage = 10 },
		Armor = { armor = 1 },
		Helmet = { armor = 1 },
		Legs = { armor = 1 },
		Boots = { armor = 1 },
		Shield = { defense = 2 },
		Ring = { magic = 1 },
		Amulet = { armor = 1 },
	},
	-- An entry replaces its category. 'bonuses' may use attack, defense, armor,
	-- damage (native wands/rods), magic, fist, club, sword, axe, distance, shielding, fishing.
	items = {
		-- [serverId] = { name = "Wand", maxLevel = 10, bonuses = { damage = 10 } },
		-- [serverId] = false,
	},
	messages = {
		select = "Select an item and a stone to upgrade.",
		client = "Use the Baiak Black client to open the Upgrade Forge.",
		success = "Upgrade succeeded!",
		failure = "Upgrade failed!",
		stale = "Your equipment changed. Select it again.",
		unavailable = "This item or stone is unavailable.",
		materials = "Requires %d x %s.",
		funds = "There is not enough gold in your bank.",
		busy = "Finish your trade before using the forge.",
		cooldown = "Wait before starting another upgrade.",
	},
}
