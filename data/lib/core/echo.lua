-- Echo Raid balance and data. Runtime/lifecycle lives in EchoRaidManager (C++).
-- Occurrence values here use CustomBestiary's normalized representation:
-- 1 = Common, 2 = Uncommon, 3 = Rare, 4 = Very Rare.
EchoConfig = {
	enabled = true,

	portal = {
		itemId = 54133,
		delayMs = 10 * 1000,
		ttlMs = 30 * 60 * 1000,
	},

	eligibility = {
		-- Eligibility is governed by the native exclusion rules: bosses and
		-- summons never qualify. This list is retained only for compatibility.
		occurrences = { 0, 1, 2, 3, 4 },
	},

	spawn = {
		-- Retained for configuration compatibility. Echo Raid creatures always
		-- materialize at the portal origin and never use a radius fallback.
		radius = 3,
		intervalMs = 400, -- Crystal reference timing; configurable, not claimed as an official rate.
	},

	-- Exact Global probabilities are not public. These weights are deliberately
	-- configurable; completed Bestiary doubles only the Warden weight.
	outcomes = {
		normalWeight = 25,
		influencedWeight = 25,
		wardenWeight = 50,
		completedBestiaryWardenMultiplier = 1.0,
	},

	normal = {
		countMin = 5,
		countMax = 8,
	},

	influenced = {
		count = 4,
		levelMin = 1,
		levelMax = 5,
	},

	warden = {
		-- Community references document 3x health. The official announcement
		-- confirms a damage bonus for other monsters, but publishes no percentage.
		healthMultiplier = 3.0,
		selfAttackMultiplier = 1.0,
		empoweredDamageMultiplier = 1.5,
		-- Current composition: one Warden followed by two normal and two
		-- influenced companions. Counts remain configurable for custom worlds.
		normalCompanionCount = 2,
		influencedCompanionCount = 2,
		auraRange = 5,
		auraIntervalMs = 2000,
		auraDodgeChancePercent = 10.0,
	},

	lifetimeMs = 10 * 60 * 1000,

	rewards = {
		wardenDust = 50,
		scrollCount = 2,
		catalystCount = 2,
		-- First Warden per raceId: Harmless through Challenging.
		charmPointsByStars = { [0] = 1, [1] = 2, [2] = 5, [3] = 10, [4] = 15, [5] = 30 },
		basicScrollItemIds = {
			53751, 53752, 53753, 53754, 53755, 53756, 53757, 53758,
			53759, 53760, 53761, 53762, 53763, 53764, 53765, 53766,
			53767, 53768, 53769, 53770, 53771, 53772, 53773, 53774,
		},
		-- Catalyst rarity ratios are configurable because exact Global rates are
		-- Each Warden receives two independent catalyst rolls.
		catalysts = {
			{ itemId = 54266, weight = 50 }, -- Lesser
			{ itemId = 51588, weight = 30 }, -- Proficiency
			{ itemId = 51589, weight = 20 }, -- Greater
		},
	},
}
