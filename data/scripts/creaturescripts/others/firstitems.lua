local config = {
	[VOCATION.ID.NONE] = {
		container = {
			{ 3003, 1 }, -- rope
			{ 3457, 1 }, -- shovel
		},
	},

	[VOCATION.ID.SORCERER] = {
		items = {
			{ 3059, CONST_SLOT_RIGHT }, -- spellbook
			{ 3074, CONST_SLOT_LEFT }, -- wand of vortex
			{ 7991, CONST_SLOT_ARMOR }, -- magician's robe
			{ 7992, CONST_SLOT_HEAD }, -- mage hat
			{ 3362, CONST_SLOT_LEGS }, -- studded legs
			{ 3552, CONST_SLOT_FEET }, -- leather boots
			{ 3572, CONST_SLOT_NECKLACE }, -- scarf
		},

		container = {
			{ 3003, 1 }, -- rope
			{ 5710, 1 }, -- light shovel
			{ 238, 1 }, -- great mana potion
			{ 3155, 1 }, -- sudden death rune
			{ 3180, 1 }, -- magic wall rune
			{ 3192, 1 }, -- fire bomb rune
		},
	},

	[VOCATION.ID.DRUID] = {
		items = {
			{ 3059, CONST_SLOT_RIGHT }, -- spellbook
			{ 3066, CONST_SLOT_LEFT }, -- snakebite rod
			{ 7991, CONST_SLOT_ARMOR }, -- magician's robe
			{ 7992, CONST_SLOT_HEAD }, -- mage hat
			{ 3362, CONST_SLOT_LEGS }, -- studded legs
			{ 3552, CONST_SLOT_FEET }, -- leather boots
			{ 3572, CONST_SLOT_NECKLACE }, -- scarf
		},

		container = {
			{ 3003, 1 }, -- rope
			{ 5710, 1 }, -- light shovel
			{ 238, 1 }, -- great mana potion
			{ 3155, 1 }, -- sudden death rune
			{ 3180, 1 }, -- magic wall rune
			{ 3156, 1 }, -- wild growth rune
			{ 3192, 1 }, -- fire bomb rune
		},
	},

	[VOCATION.ID.PALADIN] = {
		items = {
			{ 35562, CONST_SLOT_RIGHT }, -- quiver
			{ 3347, CONST_SLOT_LEFT }, -- hunting spear
			{ 3571, CONST_SLOT_ARMOR }, -- ranger's cloak
			{ 8095, CONST_SLOT_LEGS }, -- ranger legs
			{ 3552, CONST_SLOT_FEET }, -- leather boots
			{ 3572, CONST_SLOT_NECKLACE }, -- scarf
			{ 3374, CONST_SLOT_HEAD }, -- legion helmet
		},

		container = {
			{ 3003, 1 }, -- rope
			{ 5710, 1 }, -- light shovel
			{ 7642, 1 }, -- spirit potion
			{ 7438, 1 }, -- bow
			{ 3447, 1 }, -- 1 arrows
			{ 3425, 1 }, -- dwarven shield (reserve; quiver occupies shield hand)
			{ 3155, 1 }, -- sudden death rune
			{ 3192, 1 }, -- fire bomb rune
		},
	},

	[VOCATION.ID.KNIGHT] = {
		items = {
			{ 3425, CONST_SLOT_RIGHT }, -- dwarven shield
			{ 7773, CONST_SLOT_LEFT }, -- steel axe
			{ 3359, CONST_SLOT_ARMOR }, -- brass armor
			{ 3354, CONST_SLOT_HEAD }, -- brass helmet
			{ 3372, CONST_SLOT_LEGS }, -- brass legs
			{ 3552, CONST_SLOT_FEET }, -- leather boots
			{ 3572, CONST_SLOT_NECKLACE }, -- scarf
		},

		container = {
			{ 7774, 1 }, -- jagged sword
			{ 3327, 1 }, -- daramanian mace
			{ 3003, 1 }, -- rope
			{ 5710, 1 }, -- light shovel
			{ 7643, 1 }, -- ultimate health potion
			{ 3180, 1 }, -- magic wall rune
			{ 3192, 1 }, -- fire bomb rune
		},
	},

	[VOCATION.ID.MONK] = {
		items = {
			{ 50171, CONST_SLOT_LEFT }, -- jo staff
			{ 3359, CONST_SLOT_ARMOR }, -- brass armor
			{ 3354, CONST_SLOT_HEAD }, -- brass helmet
			{ 3372, CONST_SLOT_LEGS }, -- brass legs
			{ 3552, CONST_SLOT_FEET }, -- leather boots
			{ 3572, CONST_SLOT_NECKLACE }, -- scarf
		},

		container = {
			{ 3425, 1 }, -- dwarven shield
			{ 3003, 1 }, -- rope
			{ 5710, 1 }, -- light shovel
			{ 266, 10 }, -- health potion
		},
	},
}

local firstItems = CreatureEvent("FirstItems")
function firstItems.onLogin(player)
	local vocationId = player:getVocation():getId()
	local lastLogin = player:getLastLoginSaved()

	if not configManager.getBoolean(configKeys.MONK_VOCATION_ENABLED) and (vocationId == 9 or vocationId == 10) then
		return true
	end

	if lastLogin > 0 then
		return true
	end

	local targetVocation = config[vocationId]
	if not targetVocation then
		return true
	end

	local backpack = player:getSlotItem(CONST_SLOT_BACKPACK)
	if backpack and backpack:getId() == 2853 then
		backpack:transform(2854) -- preserve any contents from an older character template
	end
	backpack = player:getSlotItem(CONST_SLOT_BACKPACK) or player:addItem(2854, 1, false, 1, CONST_SLOT_BACKPACK)
	if not backpack then
		return true
	end

	if targetVocation.items then
		for i = 1, #targetVocation.items do
			local itemId, slot = targetVocation.items[i][1], targetVocation.items[i][2]
			local equipped = player:getSlotItem(slot)
			if equipped and equipped:getId() ~= itemId then
				equipped:remove() -- discard wrong equipment inherited from a sample character
				equipped = nil
			end
			if not equipped then
				if not player:addItem(itemId, 1, false, 1, slot) then
					backpack:addItem(itemId, 1)
				end
			end
		end
	end

	if targetVocation.container then
		for i = 1, #targetVocation.container do
			backpack:addItem(targetVocation.container[i][1], targetVocation.container[i][2])
		end
	end
	if vocationId ~= VOCATION.ID.NONE then
		backpack:addItem(3725, 100) -- brown mushrooms
		backpack:addItem(3043, 20) -- crystal coins
	end
	return true
end
firstItems:register()
