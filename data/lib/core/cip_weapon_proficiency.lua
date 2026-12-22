-- Display names, formatting and sheet coordinates adapted from AstraClient.
local presentation = {}
local _ENV = setmetatable({}, { __index = _G })
ProficiencyData = {}
PERK_ATTACK_DAMAGE = 0
PERK_DEFENSE = 1
PERK_DEFENSE_MODIFIER = 2
PERK_SKILL_BONUS = 3
PERK_SPECIAL_MAGIC_BOOST = 4
PERK_SPELL_AUGMENT = 5
PERK_BESTIARY_DAMAGE = 6
PERK_POWERFUL_FOE_DAMAGE = 7
PERK_CRITICAL_HIT_CHANCE = 8
PERK_ELEMENTAL_CRITICAL_HIT_CHANCE = 9
PERK_RUNE_CRITICAL_HIT_CHANCE = 10
PERK_AUTO_ATTACK_CRITICAL_HIT_CHANCE = 11
PERK_CRITICAL_EXTRA_DAMAGE = 12
PERK_ELEMENTAL_CRITICAL_EXTRA_DAMAGE = 13
PERK_RUNE_CRITICAL_EXTRA_DAMAGE = 14
PERK_AUTO_ATTACK_CRITICAL_EXTRA_DAMAGE = 15
PERK_MANA_LEECH = 16
PERK_LIFE_LEECH = 17
PERK_MANA_GAIN_ON_HIT = 18
PERK_LIFE_GAIN_ON_HIT = 19
PERK_MANA_GAIN_ON_KILL = 20
PERK_LIFE_GAIN_ON_KILL = 21
PERK_PERFECT_SHOT = 22
PERK_RANGED_HIT_CHANCE = 23
PERK_ATTACK_RANGE = 24
PERK_SKILL_PERCENTAGE_AUTO_ATTACK = 25
PERK_SKILL_PERCENTAGE_SPELL_DAMAGE = 26
PERK_SKILL_PERCENTAGE_SPELL_HEALING = 27
PERK_ALPHA_STRIKE_EXTRA_DAMAGE = 28
PERK_OMEGA_STRIKE_EXTRA_DAMAGE = 29
PERK_ARMOR_PENETRATION = 30
PERK_ELEMENTAL_PIERCING = 31
PERK_HOMING_MISSILE = 32
PERK_HIGHEST_COMBAT_SKILL_EXTRA_DAMAGE_AUTO_ATTACK = 33
PERK_HIGHEST_COMBAT_SKILL_EXTRA_DAMAGE_SPELLS = 34
PERK_HIGHEST_COMBAT_SKILL_HEALING_SPELLS = 35
PERK_AUGMENT_BASE_DAMAGE = 2
PERK_AUGMENT_HEALING = 3
PERK_AUGMENT_CHAIN_LENGTH = 5
PERK_AUGMENT_COOLDOWN_REDUCTION = 6
PERK_AUGMENT_LIFE_LEECH = 14
PERK_AUGMENT_MANA_LEECH = 15
PERK_AUGMENT_CRITICAL_EXTRA_DAMAGE = 16
PERK_AUGMENT_CRITICAL_HIT_CHANCE = 17
PROFICIENCY_IMAGE_PATH = "/images/game/proficiency/"
SKILLWHEEL_SMALLPERKS_PATH = "/images/game/wheel/icons-skillwheel-smallperks"

function getIconOffset(index, iconSize)
	return string.format("%d 0", index * (iconSize or 32))
end

PerkMasterySheetOrder = {
	["icons-weaponmastery"] = {
		PERK_ATTACK_DAMAGE,
		PERK_DEFENSE,
		PERK_DEFENSE_MODIFIER,
		PERK_POWERFUL_FOE_DAMAGE,
		PERK_CRITICAL_HIT_CHANCE,
		PERK_RUNE_CRITICAL_HIT_CHANCE,
		PERK_AUTO_ATTACK_CRITICAL_HIT_CHANCE,
		PERK_CRITICAL_EXTRA_DAMAGE,
		PERK_RUNE_CRITICAL_EXTRA_DAMAGE,
		PERK_AUTO_ATTACK_CRITICAL_EXTRA_DAMAGE,
		PERK_LIFE_LEECH,
		PERK_MANA_LEECH,
		PERK_LIFE_GAIN_ON_HIT,
		PERK_MANA_GAIN_ON_HIT,
		PERK_LIFE_GAIN_ON_KILL,
		PERK_MANA_GAIN_ON_KILL,
		PERK_PERFECT_SHOT,
		PERK_RANGED_HIT_CHANCE,
		PERK_ATTACK_RANGE,
		PERK_ALPHA_STRIKE_EXTRA_DAMAGE,
		PERK_OMEGA_STRIKE_EXTRA_DAMAGE,
		PERK_ARMOR_PENETRATION
	},
	["icons-weaponmastery-criticalExtraDamageElement"] = {
		PERK_ELEMENTAL_CRITICAL_EXTRA_DAMAGE
	},
	["icons-weaponmastery-criticalHitChanceElement"] = {
		PERK_ELEMENTAL_CRITICAL_HIT_CHANCE
	},
	["icons-weaponmastery-damagaAgainstBestiary"] = {
		PERK_BESTIARY_DAMAGE
	},
	["icons-weaponmastery-elementalPiercing"] = {
		PERK_ELEMENTAL_PIERCING
	},
	["icons-weaponmastery-gainExtraDamageAutoAttack"] = {
		PERK_SKILL_PERCENTAGE_AUTO_ATTACK
	},
	["icons-weaponmastery-gainExtraDamageSpells"] = {
		PERK_SKILL_PERCENTAGE_SPELL_DAMAGE
	},
	["icons-weaponmastery-gainExtraHealingSpells"] = {
		PERK_SKILL_PERCENTAGE_SPELL_HEALING
	},
	["icons-weaponmastery-homingMissile"] = {
		PERK_HOMING_MISSILE
	},
	["icons-weaponmastery-offensiveBonusSkill"] = {
		PERK_SKILL_BONUS
	},
	["icons-weaponmastery-specializedMagicLevel"] = {
		PERK_SPECIAL_MAGIC_BOOST
	}
}
PerkMasteryIcons = {}

for sheet, perks in pairs(PerkMasterySheetOrder) do
	for i, perkType in ipairs(perks) do
		PerkMasteryIcons[perkType] = {
			sheet = sheet,
			index = i - 1
		}
	end
end

PerkMasteryIcons[PERK_HIGHEST_COMBAT_SKILL_EXTRA_DAMAGE_AUTO_ATTACK] = {
	sheet = "icons-weaponmastery-gainExtraDamageAutoAttack",
	index = 8
}
PerkMasteryIcons[PERK_HIGHEST_COMBAT_SKILL_EXTRA_DAMAGE_SPELLS] = {
	sheet = "icons-weaponmastery-gainExtraDamageSpells",
	index = 8
}
PerkMasteryIcons[PERK_HIGHEST_COMBAT_SKILL_HEALING_SPELLS] = {
	sheet = "icons-weaponmastery-gainExtraHealingSpells",
	index = 8
}
AugmentPerkIcons = {
	[PERK_AUGMENT_COOLDOWN_REDUCTION] = {
		index = 5,
		desc = "%ds cooldown for %s"
	},
	[PERK_AUGMENT_BASE_DAMAGE] = {
		index = 6,
		desc = "+%s%% base damage for %s"
	},
	[PERK_AUGMENT_HEALING] = {
		index = 6,
		desc = "+%s%% healing for %s"
	},
	[PERK_AUGMENT_CRITICAL_EXTRA_DAMAGE] = {
		index = 7,
		desc = "+%s%% critical extra damage for %s"
	},
	[PERK_AUGMENT_CRITICAL_HIT_CHANCE] = {
		index = 7,
		desc = "+%s%% critical hit chance for %s"
	},
	[PERK_AUGMENT_CHAIN_LENGTH] = {
		index = 10,
		desc = "+%s%% chain length for %s"
	},
	[PERK_AUGMENT_LIFE_LEECH] = {
		index = 11,
		desc = "+%s%% life leech for %s"
	},
	[PERK_AUGMENT_MANA_LEECH] = {
		index = 12,
		desc = "+%s%% mana leech for %s"
	}
}
ElementalMask = {
	[1] = {
		index = 0,
		name = "Physical"
	},
	[4] = {
		index = 0,
		name = "Physical"
	},
	[8] = {
		index = 1,
		name = "Fire"
	},
	[32] = {
		index = 2,
		name = "Energy"
	},
	[16] = {
		index = 3,
		name = "Earth"
	},
	[64] = {
		index = 4,
		name = "Ice"
	},
	[256] = {
		index = 5,
		name = "Death"
	},
	[128] = {
		index = 6,
		name = "Holy"
	}
}
MagicBoostMask = {
	[8] = {
		index = 0,
		name = "Fire"
	},
	[64] = {
		index = 1,
		name = "Ice"
	},
	[16] = {
		index = 2,
		name = "Earth"
	},
	[32] = {
		index = 3,
		name = "Energy"
	},
	[256] = {
		index = 4,
		name = "Death"
	},
	[128] = {
		index = 5,
		name = "Holy"
	},
	[1048576] = {
		index = 6,
		name = "Healing"
	}
}
SkillTypes = {
	[8] = {
		index = 0,
		name = "Sword Fighting"
	},
	[10] = {
		index = 1,
		name = "Axe Fighting"
	},
	[9] = {
		index = 2,
		name = "Club Fighting"
	},
	[11] = {
		index = 3,
		name = "Fist Fighting"
	},
	[1] = {
		index = 4,
		name = "Magic Level"
	},
	[6] = {
		index = 5,
		name = "Shielding"
	},
	[7] = {
		index = 6,
		name = "Distance Fighting"
	},
	[13] = {
		index = 7,
		name = "Fishing"
	}
}
BestiaryCategories = {
	Amphibic = {
		index = 0
	},
	Aquatic = {
		index = 1
	},
	Bird = {
		index = 2
	},
	Construct = {
		index = 3
	},
	Demon = {
		index = 4
	},
	Dragon = {
		index = 5
	},
	Elemental = {
		index = 6
	},
	Fey = {
		index = 7
	},
	Giant = {
		index = 8
	},
	Human = {
		index = 9
	},
	Humanoid = {
		index = 10
	},
	Lycanthrope = {
		index = 11
	},
	Magical = {
		index = 12
	},
	Mammal = {
		index = 13
	},
	Plant = {
		index = 14
	},
	Reptile = {
		index = 15
	},
	Slime = {
		index = 16
	},
	Undead = {
		index = 17
	},
	Vermin = {
		index = 18
	},
	["Extra Dimensional"] = {
		index = 19
	},
	Inkborn = {
		index = 20
	}
}

PerkTextData = {
	[PERK_ATTACK_DAMAGE] = {
		desc = "+%d attack",
		name = "Attack Damage"
	},
	[PERK_DEFENSE] = {
		desc = "+%d defence",
		name = "Defence"
	},
	[PERK_DEFENSE_MODIFIER] = {
		desc = "+%d defence modifier",
		name = "Weapon Shield Mod"
	},
	[PERK_SKILL_BONUS] = {
		desc = "+%d %s",
		name = "Skill Bonus"
	},
	[PERK_SPECIAL_MAGIC_BOOST] = {
		desc = "+%d %s Magic Level",
		name = "Special Magic Boost"
	},
	[PERK_SPELL_AUGMENT] = {
		desc = "Variable...",
		name = "Spell Augment"
	},
	[PERK_BESTIARY_DAMAGE] = {
		desc = "+%s%% damage against %s",
		name = "Bestiary Damage"
	},
	[PERK_POWERFUL_FOE_DAMAGE] = {
		desc = "+%s%% damage against bosses and Sinister Embraced",
		name = "Powerful Foe Bonus"
	},
	[PERK_CRITICAL_HIT_CHANCE] = {
		desc = "+%s%% critical hit chance",
		name = "Critical Hit Chance"
	},
	[PERK_ELEMENTAL_CRITICAL_HIT_CHANCE] = {
		desc = "+%s%% critical hit chance for %s spells and runes",
		name = "Element Critical Hit Chance"
	},
	[PERK_RUNE_CRITICAL_HIT_CHANCE] = {
		desc = "+%s%% critical hit chance for offensive runes",
		name = "Rune Critical Hit Chance"
	},
	[PERK_AUTO_ATTACK_CRITICAL_HIT_CHANCE] = {
		desc = "+%s%% critical hit chance for auto-attacks",
		name = "Auto-Attack Critical Hit Chance"
	},
	[PERK_CRITICAL_EXTRA_DAMAGE] = {
		desc = "+%s%% critical extra damage",
		name = "Critical Extra Damage"
	},
	[PERK_ELEMENTAL_CRITICAL_EXTRA_DAMAGE] = {
		desc = "+%s%% critical extra damage for %s spells and runes",
		name = "Element Critical Extra Damage"
	},
	[PERK_RUNE_CRITICAL_EXTRA_DAMAGE] = {
		desc = "+%s%% critical extra damage for offensive runes",
		name = "Rune Critical Extra Damage"
	},
	[PERK_AUTO_ATTACK_CRITICAL_EXTRA_DAMAGE] = {
		desc = "+%s%% critical extra damage for auto-attacks",
		name = "Auto-Attack Critical Extra Damage"
	},
	[PERK_LIFE_LEECH] = {
		desc = "+%s%% life leech",
		name = "Life Leech"
	},
	[PERK_MANA_LEECH] = {
		desc = "+%s%% mana leech",
		name = "Mana Leech"
	},
	[PERK_LIFE_GAIN_ON_HIT] = {
		desc = "+%d hit points on hit",
		name = "Life Gain on Hit"
	},
	[PERK_MANA_GAIN_ON_HIT] = {
		desc = "+%d mana on hit",
		name = "Mana Gain on Hit"
	},
	[PERK_LIFE_GAIN_ON_KILL] = {
		desc = "+%d hit points on kill",
		name = "Life Gain on Kill"
	},
	[PERK_MANA_GAIN_ON_KILL] = {
		desc = "+%d mana on kill",
		name = "Mana Gain on Kill"
	},
	[PERK_PERFECT_SHOT] = {
		desc = "+%d damage at range %d",
		name = "Perfect Shot Damage"
	},
	[PERK_RANGED_HIT_CHANCE] = {
		desc = "+%s%% hit chance",
		name = "Ranged Hit Chance"
	},
	[PERK_ATTACK_RANGE] = {
		desc = "+%d range",
		name = "Attack Range"
	},
	[PERK_SKILL_PERCENTAGE_AUTO_ATTACK] = {
		desc = "+%s%% of your %s as extra damage for auto-attacks",
		name = "Skill Percentage Auto-Attack Damage"
	},
	[PERK_SKILL_PERCENTAGE_SPELL_DAMAGE] = {
		desc = "+%s%% of your %s as extra damage for your spells",
		name = "Skill Percentage Spell Damage"
	},
	[PERK_SKILL_PERCENTAGE_SPELL_HEALING] = {
		desc = "+%s%% of your %s as extra healing for your spells",
		name = "Skill Percentage Spell Healing"
	},
	[PERK_ALPHA_STRIKE_EXTRA_DAMAGE] = {
		desc = "+%s%% damage against targets above 95%% hit points",
		name = "Alpha Strike Extra Damage"
	},
	[PERK_OMEGA_STRIKE_EXTRA_DAMAGE] = {
		desc = "+%s%% damage against targets below 30%% hit points",
		name = "Omega Strike Extra Damage"
	},
	[PERK_ARMOR_PENETRATION] = {
		desc = "+%s%% armor penetration",
		name = "Armor Penetration"
	},
	[PERK_ELEMENTAL_PIERCING] = {
		desc = "+%s%% %s pierce",
		name = "Elemental Pierce"
	},
	[PERK_HOMING_MISSILE] = {
		desc = "Offensive spells have a %s%% chance to fire a homing missile that deals %s damage equal to %s%% of your level",
		name = "Homing Missile"
	},
	[PERK_HIGHEST_COMBAT_SKILL_EXTRA_DAMAGE_AUTO_ATTACK] = {
		desc = "+%s%% of your highest combat skill as extra damage for auto-attacks",
		name = "Highest Combat Skill Percentage Auto-Attack Damage"
	},
	[PERK_HIGHEST_COMBAT_SKILL_EXTRA_DAMAGE_SPELLS] = {
		desc = "+%s%% of your highest combat skill as extra damage for your spells",
		name = "Highest Combat Skill Percentage Spell Damage"
	},
	[PERK_HIGHEST_COMBAT_SKILL_HEALING_SPELLS] = {
		desc = "+%s%% of your highest combat skill as extra healing for your spells, except heal-over-time spells",
		name = "Highest Combat Skill Percentage Spell Healing"
	}
}
ElementalCritical_t = {
	[PERK_ELEMENTAL_CRITICAL_HIT_CHANCE] = true,
	[PERK_ELEMENTAL_CRITICAL_EXTRA_DAMAGE] = true
}
ElementalMaskPerk_t = {
	[PERK_ELEMENTAL_CRITICAL_HIT_CHANCE] = true,
	[PERK_ELEMENTAL_CRITICAL_EXTRA_DAMAGE] = true,
	[PERK_ELEMENTAL_PIERCING] = true,
	[PERK_HOMING_MISSILE] = true
}
FlatDamageBonus_t = {
	[PERK_SKILL_PERCENTAGE_AUTO_ATTACK] = true,
	[PERK_SKILL_PERCENTAGE_SPELL_DAMAGE] = true,
	[PERK_SKILL_PERCENTAGE_SPELL_HEALING] = true,
	[PERK_SKILL_BONUS] = true
}
PercentageTypes = {
	PERK_RANGED_HIT_CHANCE,
	PERK_SPELL_AUGMENT,
	PERK_HOMING_MISSILE,
	PERK_AUTO_ATTACK_CRITICAL_EXTRA_DAMAGE,
	PERK_SKILL_PERCENTAGE_SPELL_DAMAGE,
	PERK_SKILL_PERCENTAGE_AUTO_ATTACK,
	PERK_SKILL_PERCENTAGE_SPELL_HEALING,
	PERK_HIGHEST_COMBAT_SKILL_EXTRA_DAMAGE_AUTO_ATTACK,
	PERK_HIGHEST_COMBAT_SKILL_EXTRA_DAMAGE_SPELLS,
	PERK_HIGHEST_COMBAT_SKILL_HEALING_SPELLS
}
PercentageTypesSet = {}

for _, v in ipairs(PercentageTypes) do
	PercentageTypesSet[v] = true
end


-- Atlas indices from Astra SpellIcons and the Magical Archive.
local PROFICIENCY_SPELL_ICON_BY_ID = {
	[1] = 6, [2] = 7, [13] = 43, [19] = 44, [21] = 64, [22] = 41, [23] = 42, [24] = 49,
	[43] = 46, [56] = 48, [57] = 59, [59] = 20, [61] = 23, [62] = 24, [80] = 21, [84] = 8,
	[87] = 38, [88] = 29, [89] = 26, [105] = 22, [106] = 25, [107] = 19, [112] = 32, [113] = 35,
	[118] = 50, [119] = 52, [120] = 47, [121] = 45, [122] = 39, [123] = 3, [124] = 40, [125] = 2,
	[141] = 57, [148] = 17, [150] = 27, [153] = 36, [154] = 28, [155] = 31, [156] = 34, [157] = 37,
	[158] = 4, [169] = 127, [173] = 136, [177] = 133, [178] = 132, [238] = 139, [240] = 103, [258] = 153,
	[260] = 155, [261] = 150, [262] = 151, [263] = 152, [264] = 149, [265] = 151, [266] = 152, [267] = 150,
	[268] = 159, [270] = 160, [271] = 161, [283] = 172, [287] = 173, [288] = 174, [289] = 175, [290] = 176,
	[292] = 181, [293] = 182, [294] = 180, [301] = 185, [302] = 186, [303] = 187, [310] = 193, [316] = 197,
	[317] = 198, [318] = 199,
}

local PROFICIENCY_SPELL_NAME_BY_ID = {
	[1] = "Light Healing",
	[2] = "Intense Healing",
	[13] = "Energy Wave",
	[19] = "Fire Wave",
	[21] = "Sudden Death Rune",
	[22] = "Energy Beam",
	[23] = "Great Energy Beam",
	[24] = "Hell's Core",
	[43] = "Strong Ice Wave",
	[56] = "Wrath of Nature",
	[57] = "Strong Ethereal Spear",
	[59] = "Front Sweep",
	[61] = "Brutal Strike",
	[62] = "Annihilation",
	[80] = "Berserk",
	[84] = "Heal Friend",
	[87] = "Death Strike",
	[88] = "Energy Strike",
	[89] = "Flame Strike",
	[105] = "Fierce Berserk",
	[106] = "Groundshaker",
	[107] = "Whirlwind Throw",
	[112] = "Ice Strike",
	[113] = "Terra Strike",
	[118] = "Eternal Winter",
	[119] = "Rage of the Skies",
	[120] = "Terra Wave",
	[121] = "Ice Wave",
	[122] = "Divine Missile",
	[123] = "Wound Cleansing",
	[124] = "Divine Caldera",
	[125] = "Divine Healing",
	[141] = "Inflict Wound",
	[148] = "Physical Strike",
	[150] = "Strong Flame Strike",
	[153] = "Strong Terra Strike",
	[154] = "Ultimate Flame Strike",
	[155] = "Ultimate Energy Strike",
	[156] = "Ultimate Ice Strike",
	[157] = "Ultimate Terra Strike",
	[158] = "Intense Wound Cleansing",
	[169] = "Apprentice's Strike",
	[173] = "Chill Out",
	[177] = "Buzz",
	[178] = "Scorch",
	[238] = "Divine Dazzle",
	[240] = "Great Fire Wave",
	[258] = "Divine Grenade",
	[260] = "Great Death Beam",
	[261] = "Executioner's Throw",
	[262] = "Terra Burst",
	[263] = "Ice Burst",
	[264] = "Avatar of Steel",
	[265] = "Avatar of Light",
	[266] = "Avatar of Storm",
	[267] = "Avatar of Nature",
	[268] = "Divine Empowerment",
	[270] = "Lesser Ethereal Spear",
	[271] = "Lesser Front Sweep",
	[283] = "Avatar of Balance",
	[287] = "Flurry of Blows",
	[288] = "Chained Penance",
	[289] = "Greater Flurry of Blows",
	[290] = "Mystic Repulse",
	[292] = "Greater Tiger Clash",
	[293] = "Devastating Knockout",
	[294] = "Sweeping Takedown",
	[301] = "Thousand Fist Blows",
	[302] = "Divine Barrage",
	[303] = "Ethereal Barrage",
	[310] = "Death Echo",
	[316] = "Shield Slam",
	[317] = "Forked Glacier",
	[318] = "Forked Thorns",
}

function ProficiencyData:formatFloatValue(value, roundFloat, perkType)
	if value == nil then
		return "0"
	end

	local isInteger = math.floor(value) == value

	if not isInteger or isInteger and PercentageTypesSet[perkType] then
		local percentage = math.floor(value * 10000 + 0.5) / 100
		local intPart = math.floor(percentage)
		local decimal1 = math.floor(percentage * 10 + 0.5) / 10

		if percentage == intPart then
			return tostring(intPart)
		elseif percentage == decimal1 then
			return string.format("%.1f", percentage)
		else
			return string.format("%.2f", percentage)
		end
	else
		return tostring(value)
	end
end

local function buildImagePath(sheet)
	return PROFICIENCY_IMAGE_PATH .. sheet
end

function ProficiencyData:getImageSourceAndClip(perkData)
	local perkType = perkData.Type

	if perkType == PERK_SPELL_AUGMENT then
		local iconIndex = PROFICIENCY_SPELL_ICON_BY_ID[perkData.SpellId] or 1
		local row = math.floor((iconIndex - 1) / 20)
		local column = (iconIndex - 1) % 20

		return SpelllistSettings.Default.iconsFolder, string.format("%d %d", column * 32, row * 32)
	end

	local sheetData = PerkMasteryIcons[perkType]

	if not sheetData then
		return buildImagePath("icons-weaponmastery"), "0 0"
	end

	if perkType == PERK_BESTIARY_DAMAGE then
		local bd = BestiaryCategories[perkData.BestiaryName]

		return buildImagePath(sheetData.sheet), getIconOffset(bd and bd.index or 0)
	end

	if perkType == PERK_SPECIAL_MAGIC_BOOST then
		local ed = MagicBoostMask[perkData.DamageType]

		return buildImagePath(sheetData.sheet), getIconOffset(ed and ed.index or 0)
	end

	if ElementalMaskPerk_t[perkType] then
		local ed = ElementalMask[perkData.ElementId]

		return buildImagePath(sheetData.sheet), getIconOffset(ed and ed.index or 0)
	end

	if FlatDamageBonus_t[perkType] then
		local sd = SkillTypes[perkData.SkillId]

		return buildImagePath(sheetData.sheet), getIconOffset(sd and sd.index or 0)
	end

	return buildImagePath(sheetData.sheet), getIconOffset(sheetData.index)
end

function ProficiencyData:getBonusNameAndTooltip(perkData)
	local perkType = perkData.Type
	local data = PerkTextData[perkType]
	local bonusName = data and data.name or "Empty"

	if not data then
		return bonusName, "Empty"
	end

	local value = self:formatFloatValue(perkData.Value, false, perkType)

	if perkType == PERK_SPELL_AUGMENT then
		local spellData = Spells.getSpellDataById(perkData.SpellId)
		local augmentData = AugmentPerkIcons[perkData.AugmentType]

		if not augmentData then
			return "Spell Augment", "Unknown spell augment"
		end
		local spellName = spellData and spellData.name
			or PROFICIENCY_SPELL_NAME_BY_ID[perkData.SpellId]
			or string.format("Spell %d", tonumber(perkData.SpellId) or 0)

		value = self:formatFloatValue(perkData.Value, true, perkType)

		if perkData.AugmentType == PERK_AUGMENT_COOLDOWN_REDUCTION then
			value = value / 100
		end

		local description = string.format(augmentData.desc, value, spellName)

		return bonusName, description
	end

	if perkType == PERK_BESTIARY_DAMAGE then
		local description = string.format(data.desc, value, perkData.BestiaryName or "Unknown")

		return bonusName, description
	end

	if perkType == PERK_SPECIAL_MAGIC_BOOST then
		local elementData = MagicBoostMask[perkData.DamageType]
		local description = string.format(data.desc, value, elementData and elementData.name or "Unknown")

		return bonusName, description
	end

	if perkType == PERK_PERFECT_SHOT then
		local description = string.format(data.desc, value, perkData.Range or 0)

		return bonusName, description
	end

	if perkType == PERK_ELEMENTAL_PIERCING then
		local elementData = ElementalMask[perkData.ElementId]
		local elementName = perkData.AllElements and "all elements" or (elementData and elementData.name or "Unknown")
		local description = string.format(data.desc, value, elementName)

		return bonusName, description
	end

	if perkType == PERK_HOMING_MISSILE then
		local elementData = ElementalMask[perkData.ElementId]
		local probability = self:formatFloatValue(perkData.Probability, false, perkType)
		local multiplier = self:formatFloatValue(perkData.Multiplier, false, perkType)
		local description = string.format(data.desc, probability, elementData and elementData.name or "Unknown", multiplier)

		return bonusName, description
	end

	if ElementalCritical_t[perkType] then
		local elementData = ElementalMask[perkData.ElementId]
		local description = string.format(data.desc, value, elementData and elementData.name or "Unknown")

		return bonusName, description
	end

	if FlatDamageBonus_t[perkType] then
		local skillData = SkillTypes[perkData.SkillId]
		local description = string.format(data.desc, value, skillData and skillData.name or "Unknown Skill")

		return bonusName, description
	end

	return bonusName, string.format(data.desc, value)
end



local sheets = {
    ["icons-weaponmastery"] = 0,
    ["icons-weaponmastery-criticalExtraDamageElement"] = 1,
    ["icons-weaponmastery-criticalHitChanceElement"] = 2,
    ["icons-weaponmastery-damagaAgainstBestiary"] = 3,
    ["icons-weaponmastery-elementalPiercing"] = 4,
    ["icons-weaponmastery-gainExtraDamageAutoAttack"] = 5,
    ["icons-weaponmastery-gainExtraDamageSpells"] = 6,
    ["icons-weaponmastery-gainExtraHealingSpells"] = 7,
    ["icons-weaponmastery-homingMissile"] = 8,
    ["icons-weaponmastery-offensiveBonusSkill"] = 9,
    ["icons-weaponmastery-specializedMagicLevel"] = 10,
    ["spell-icons-32x32"] = 11,
}
SpelllistSettings = { Default = { iconsFolder = "spell-icons-32x32" } }
local spellNames
Spells = {
    getSpellDataById = function(id)
        if not spellNames then
            spellNames = {}
            for _, spell in ipairs(Game.getInstantSpells()) do
                spellNames[spell:id()] = { name = spell:name() }
            end
        end
        return spellNames[id]
    end,
}

local bestiaryNames = {
    "Amphibic", "Aquatic", "Bird", "Construct", "Demon", "Dragon", "Elemental",
    "Fey", "Giant", "Human", "Humanoid", "Lycanthrope", "Magical", "Mammal",
    "Plant", "Reptile", "Slime", "Undead", "Vermin", "Extra Dimensional", "Inkborn",
}

function presentation.writePerk(out, perk, rank)
    if perk.BestiaryId and not perk.BestiaryName then
        perk = setmetatable({ BestiaryName = bestiaryNames[perk.BestiaryId] }, { __index = perk })
    end
    local image, clip = ProficiencyData:getImageSourceAndClip(perk)
    local name, description = ProficiencyData:getBonusNameAndTooltip(perk)
    local x, y = clip:match("^(%d+) (%d+)$")
    local sheet = assert(sheets[image:gsub(PROFICIENCY_IMAGE_PATH, "")])
    local augment = perk.Type == PERK_SPELL_AUGMENT and AugmentPerkIcons[perk.AugmentType]
    out:addByte(sheet)
    out:addByte(tonumber(x) // 32 + (sheet == 11 and tonumber(y) // 32 * 20 or 0))
    out:addByte(augment and augment.index + 1 or 0)
    out:addByte(rank or 0)
    out:addString(name, 62)
    out:addString(description, 178)
end

return presentation
