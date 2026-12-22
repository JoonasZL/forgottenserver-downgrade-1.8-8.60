local catalog = {}
local spellArchive = dofile("data/lib/core/cip_spell_archive.lua")
local pageSize = 28
local itemsTab, mapTab, housesTab, characterTab, spellsTab = 0, 3, 4, 5, 8

local function compareItems(aId, aName, bId, bName)
	if aName == bName then return aId < bId end
	return aName < bName
end

local function matches(text, query)
	return query == "" or text:lower():find(query, 1, true) ~= nil
end

local function itemVocationNames(player)
	local names = {}
	local vocation = player:getVocation()
	while vocation do
		local name = vocation:getName():lower()
		if names[name] then break end
		names[name] = true
		vocation = vocation:getDemotion()
	end
	return names
end

local function allowsVocation(entry, item, names)
	if not names then return true end
	local restriction = entry.moveeventVocation or item:getVocationString() or ""
	if restriction == "" then return true end
	for entryName in restriction:lower():gsub("%s+and%s+", ","):gmatch("[^,]+") do
		local name = (entryName:match("^([^;]+)") or entryName):match("^%s*(.-)%s*$")
		if names[name] or names[name:gsub("s$", "")] then return true end
	end
	return false
end

local function legacyItemCategory(item, slot)
	return item:getArmor() > 0 and (slot & SLOTP_ARMOR) ~= 0 and 1
		or (slot & SLOTP_NECKLACE) ~= 0 and 2
		or (slot & SLOTP_FEET) ~= 0 and 3
		or item:isContainer() and 4
		or (slot & SLOTP_HEAD) ~= 0 and 5
		or (slot & SLOTP_LEGS) ~= 0 and 6
		or item:isRune() and 8
		or item:getWeaponType() ~= 0 and 7
		or 9
end

local function isWeaponCategory(group)
	return group >= 17 and group <= 21 or group == 27
end

local function itemCatalog(player, category, query, flags, classification, extended)
	local rows = {}
	local maxLevel = (flags & 1) ~= 0 and player:getLevel() or nil
	local vocations = (flags & 2) ~= 0 and itemVocationNames(player) or nil
	local hands = (flags >> 2) & 3
	for _, entry in ipairs(CustomMarket and CustomMarket.getCyclopediaCatalog() or {}) do
		if matches(entry.name, query) then
			local item = ItemType(entry.id)
			local slot = item:getSlotPosition()
			local group = extended and (entry.category or 9) or legacyItemCategory(item, slot)
			if (category == 0 or category == group or extended and category == 31 and (isWeaponCategory(group) or group == 16))
				and (not maxLevel or (entry.requiredLevel or item:getMinReqLevel()) <= maxLevel)
				and (classification == 0 or (item:getClassification() or 0) == classification - 1)
				and (hands == 0 or isWeaponCategory(group) and hands == ((slot & SLOTP_TWO_HAND) ~= 0 and 2 or 1))
				and allowsVocation(entry, item, vocations) then
				rows[#rows + 1] = {entry.id, item:getClientId(), entry.name, ""}
			end
		end
	end
	return rows
end

local function houseCatalog(player, filter, query)
	local rows = {}
	for _, house in pairs(Game.getHouses()) do
		local owner = house:getOwnerGuid()
		local isMine = owner == player:getGuid()
		local name = house:getName()
		if (filter == 0 or filter == 1 and isMine or filter == 2 and owner == 0 or filter == 3 and owner > 0)
			and matches(name, query) then
			local town = house:getTown()
			rows[#rows + 1] = {house:getId(), 0, name, (town and town:getName() or "") ..
				(owner > 0 and " | Occupied" or " | Available")}
		end
	end
	return rows
end

local function spellCatalog(player, filter, query)
	local rows = {}
	for _, spell in ipairs(Game.getInstantSpells()) do
		local name, words = spell:name(), spell:words()
		local level = spell:level()
		if spellArchive.playerInstant(spell) and (filter == 0 or level <= player:getLevel()) and (matches(name, query) or matches(words, query)) then
			rows[#rows + 1] = {spell:id(), 0, name, words}
		end
	end
	return rows
end

local function appendCharacterStats(player, filter, label)
	if filter == 6 then
		label("Level", player:getLevel())
		label("Experience", player:getExperience())
		label("Hit Points", player:getHealth() .. " / " .. player:getMaxHealth())
		label("Mana", player:getMana() .. " / " .. player:getMaxMana())
		label("Soul Points", player:getSoul())
		label("Free capacity", string.format("%.2f oz", player:getFreeCapacity() / 100))
		label("Speed", player:getSpeed())
		label("Stamina", string.format("%02d:%02d", player:getStamina() // 60, player:getStamina() % 60))
		label("Offline Training", string.format("%02d:%02d", player:getOfflineTrainingTime() // 3600000,
			player:getOfflineTrainingTime() // 60000 % 60))
		label("Magic level", player:getMagicLevel())
		local skills = {{"Fist Fighting", SKILL_FIST}, {"Club Fighting", SKILL_CLUB},
			{"Sword Fighting", SKILL_SWORD}, {"Axe Fighting", SKILL_AXE},
			{"Distance Fighting", SKILL_DISTANCE}, {"Shielding", SKILL_SHIELD}, {"Fishing", SKILL_FISHING}}
		for _, skill in ipairs(skills) do
			local base = player:getSkillLevel(skill[2])
			if skill[2] == SKILL_FIST and player:isMonk() then
				local effective = player:getEffectiveSkillLevel(SKILL_FIST)
				label(skill[1], string.format("%d (base %d)", effective, base))
			else
				label(skill[1], base)
			end
		end
	elseif filter == 7 then
		label("Attack", player:getWeaponAttackValue())
		label("Critical Hit Chance", player:getSpecialSkill(SPECIALSKILL_CRITICALHITCHANCE) .. "%")
		label("Critical Hit Damage", player:getSpecialSkill(SPECIALSKILL_CRITICALHITAMOUNT) .. "%")
		label("Life Leech", player:getSpecialSkill(SPECIALSKILL_LIFELEECHAMOUNT) .. "%")
		label("Mana Leech", player:getSpecialSkill(SPECIALSKILL_MANALEECHAMOUNT) .. "%")
	elseif filter == 8 then
		label("Armor", player:getArmor())
		label("Defence", player:getDefense())
		label("Mitigation", string.format("%.2f%%", player:getMitigation()))
		if player.getMagicShieldCapacity then
			local capacity = player:getMagicShieldCapacity()
			if capacity >= 0 then
				label("Magic Shield Capacity", capacity)
			end
		end
		label("Shielding", player:getSkillLevel(SKILL_SHIELD))
	elseif filter == 9 then
		local blessings = 0
		for id = 1, 8 do
			if player:getBlessingCount(id) > 0 then blessings = blessings + 1 end
		end
		label("Blessings", blessings .. " / 8")
		label("Soul Points", player:getSoul() .. " / " .. player:getMaxSoul())
		label("Bank balance", player:getBankBalance())
	end
end

local function characterText(value, maximum)
	local text = tostring(value or "")
	if #text <= maximum then return text end
	return text:sub(1, utf8.offset(text, 0, maximum + 1) - 1)
end

local function writeCharacterInspection(out, outfits, items, version)
	out:addByte(version)
	out:addU16(outfits.lookMount or 0)
	out:addU16(outfits.lookTypeEx or 0)
	out:addByte(items and 1 or 0)
	if not items then return end
	local definitions
	for slot = CONST_SLOT_HEAD, CONST_SLOT_AMMO do
		local item = items[slot]
		if item then
			local kind = item:getType()
			local count = kind:isStackable() and item:getCount() or 1
			local slots = math.min(8, item:getImbuementSlots())
			local active = slots > 0 and item:getImbuements() or {}
			out:addU32(count)
			out:addU16(math.max(0, math.min(65535, item:getSubType())))
			out:addByte(math.min(10, item:getTier()))
			out:addU16(math.max(0, math.min(65535, item:getUpgradeBonus("uf_level"))))
			out:addByte(slots)
			out:addString(characterText(item:getName(), 65))
			out:addString(characterText(item:getDescription(1), 145))
			out:addByte(math.min(#active, slots))
			if #active > 0 and not definitions then
				definitions = {}
				for _, def in ipairs(Game.getImbuementDefinitions()) do
					definitions[def.imbuementType * 100 + def.baseId] = def
				end
			end
			for i = 1, math.min(#active, slots) do
				local imbue = active[i]
				local id = imbue:getType() * 100 + imbue:getBaseId()
				local def = definitions[id]
				out:addU16(id)
				out:addU32(imbue:getDuration())
				out:addString(characterText(def and (def.baseName .. " " .. def.name) or "", 45))
			end
		end
	end
end

local function appendItemSummary(player, label)
	local counts = {}
	local function add(item, source)
		local kind = item:getType()
		local id, tier = item:getId(), item:getTier()
		local key = source .. ":" .. id .. ":" .. tier
		local row = counts[key]
		if not row then
			row = {name = kind:getName(), id = id, clientId = kind:getClientId(), tier = tier, source = source, quantity = 0}
			counts[key] = row
		end
		row.quantity = row.quantity + (kind:isStackable() and item:getCount() or 1)
	end
	local function container(item, source)
		if item and item:isContainer() then
			for _, child in ipairs(item:getItems(true)) do add(child, source) end
		end
	end
	for slot = CONST_SLOT_HEAD, CONST_SLOT_AMMO do
		local item = player:getSlotItem(slot)
		if item then
			add(item, "Inventory")
			container(item, "Inventory")
		end
	end
	container(player:getStoreInbox(), "Store Inbox")
	container(player:getInbox(), "Inbox")
	local depotId = player:getLastDepotId()
	if depotId and depotId > 0 then container(player:getDepotChest(depotId, false), "Depot") end
	local stash = db.storeQuery("SELECT itemtype, tier, amount FROM player_supplystash WHERE player_id = " .. player:getGuid())
	if stash then
		repeat
			local id = result.getNumber(stash, "itemtype")
			local tier = result.getNumber(stash, "tier")
			local quantity = result.getNumber(stash, "amount")
			if id > 0 and quantity > 0 then
				local kind = ItemType(id)
				local name = kind and kind:getName()
				if name and name ~= "" then
					counts["Stash:" .. id .. ":" .. tier] = {name = name, id = id, clientId = kind:getClientId(), tier = tier, source = "Stash", quantity = quantity}
				end
			end
		until not result.next(stash)
		result.free(stash)
	end
	local ordered = {}
	for _, row in pairs(counts) do ordered[#ordered + 1] = row end
	table.sort(ordered, function(a, b)
		if a.name ~= b.name then return a.name < b.name end
		if a.id ~= b.id then return a.id < b.id end
		if a.tier ~= b.tier then return a.tier < b.tier end
		return a.source < b.source
	end)
	for _, row in ipairs(ordered) do
		label(row.name, ("%s | %s%s"):format(row.source, row.quantity, row.tier > 0 and " | Tier " .. row.tier or ""), row.clientId)
	end
end

local function characterCatalog(player, filter, extended)
	local rows = {}
	local function label(name, value, look)
		rows[#rows + 1] = {#rows + 1, look or 0, name, tostring(value)}
	end
	if filter >= 6 and filter <= 9 then
		appendCharacterStats(player, filter, label)
	elseif filter == 10 then
		local data = db.storeQuery("SELECT d.time, d.level, d.unjustified, p.name AS victim FROM player_deaths d " ..
			"JOIN players p ON p.id = d.player_id WHERE d.is_player = 1 AND d.killed_by = " ..
			db.escapeString(player:getName()) .. " ORDER BY d.time DESC LIMIT 100")
		if data then
			repeat
				label(os.date("%Y-%m-%d %H:%M", result.getNumber(data, "time")),
					result.getString(data, "victim") .. " (Level " .. result.getNumber(data, "level") .. ") | " ..
					(result.getNumber(data, "unjustified") > 0 and "Unjustified" or "Justified"))
			until not result.next(data)
			result.free(data)
		end
	elseif filter == 1 then
		local data = db.storeQuery("SELECT `time`, `level`, `killed_by` FROM `player_deaths` WHERE `player_id` = " ..
			player:getGuid() .. " ORDER BY `time` DESC LIMIT 100")
		if data then
			repeat
				label(os.date("%Y-%m-%d %H:%M", result.getNumber(data, "time")),
					"Level " .. result.getNumber(data, "level") .. " | " .. result.getString(data, "killed_by"))
			until not result.next(data)
			result.free(data)
		end
	elseif filter == 2 then
		for _, id in ipairs(player:getAchievements()) do
			local achievement = getAchievementInfoById(id)
			if achievement then label(achievement.name, achievement.description or "") end
		end
	elseif filter == 3 and extended then
		appendItemSummary(player, label)
	elseif filter == 3 then
		for slot = CONST_SLOT_HEAD, CONST_SLOT_AMMO do
			local item = player:getSlotItem(slot)
			if item then label(item:getName(), "Equipped", item:getType():getClientId()) end
		end
	elseif filter == 4 then
		for _, outfit in ipairs(Game.getOutfits(player:getSex())) do
			if player:hasOutfit(outfit.lookType) then label(outfit.name, "Outfit", outfit.lookType) end
		end
		if extended then
			for _, mount in ipairs(Game.getMounts()) do
				if player:ownsMount(mount.id) then label(mount.name, "Mount", mount.clientId) end
			end
		end
	elseif filter == 5 then
		for _, title in ipairs(CharacterTitles and CharacterTitles.cyclopediaList(player) or {}) do
			label(title.name, title.description)
		end
	else
		label("Level", player:getLevel())
		label("Vocation", player:getVocation():getName())
		label("Experience", player:getExperience())
		label("Health", player:getHealth() .. " / " .. player:getMaxHealth())
		label("Mana", player:getMana() .. " / " .. player:getMaxMana())
		label("Magic level", player:getMagicLevel())
		label("Free capacity", string.format("%.2f oz", player:getFreeCapacity() / 100))
		label("Bank balance", player:getBankBalance())
	end
	return rows
end

-- CYC1 Character v2. A single snapshot per player is reused across its pages.
local characterSnapshots = {}

local function characterData(player, filter, requestedTitle)
	local rows, metrics = {}, {}
	local function row(id, look, title, description, flags, value)
		rows[#rows + 1] = {id or #rows + 1, look or 0, title, description or "", flags or 0, value or 0}
	end
	if filter == 2 then
		local points, regular, secrets = player:getAchievementPoints(), 0, 0
		local grades, regularDone, secretDone = {0, 0, 0, 0}, 0, 0
		for id, def in ipairs(getAchievements()) do
			local unlocked = player:hasAchievement(id)
			local grade = math.min(4, math.max(0, tonumber(def.grade) or 0))
			if def.secret then secrets = secrets + 1 else regular = regular + 1 end
			if unlocked then
				if def.secret then secretDone = secretDone + 1 else regularDone = regularDone + 1 end
				if grade > 0 then grades[grade] = grades[grade] + 1 end
			end
			-- Locked secret entries remain undisclosed.
			if unlocked or not def.secret then
				local stamp = unlocked and player:getStorageValue(PlayerStorageKeys.achievementsBase + id) or 0
				row(id, 0, def.name, def.description, grade | (def.secret and 8 or 0) | (unlocked and 16 or 0),
					stamp > 1 and stamp or 0)
			end
		end
		table.sort(rows, function(a, b) return a[3]:lower() < b[3]:lower() end)
		metrics = {points, regularDone, regular, secretDone, secrets, table.unpack(grades)}
	elseif filter == 3 then
		local counts, sourceMask, partialMask = {}, 1 | 4 | 8 | 16, 0
		local function count(source, id, tier, name, amount)
			if id <= 0 or name == "" or amount <= 0 then return end
			local key = source .. ":" .. id .. ":" .. tier
			local item = counts[key]
			if not item then
				item = {id = id, name = name, tier = tier, source = source, amount = 0}
				counts[key] = item
			end
			item.amount = item.amount + amount
		end
		local function add(source, item)
			local kind = item:getType()
			local amount = kind:isStackable() and math.max(1, item:getCount()) or 1
			count(source, kind:getClientId(), item:getTier(), kind:getName(), amount)
		end
		local function addContainer(source, container)
			if container and container:isContainer() then
				for _, item in ipairs(container:getItems(true)) do add(source, item) end
			end
		end
		for slot = CONST_SLOT_HEAD, CONST_SLOT_AMMO do
			local item = player:getSlotItem(slot)
			if item then
				add(0, item)
				addContainer(0, item)
			end
		end
		addContainer(4, player:getStoreInbox())
		if player.getCyclopediaStorageContainers then
			local depots, inboxes = player:getCyclopediaStorageContainers()
			sourceMask = sourceMask | 2
			for _, chest in ipairs(depots) do addContainer(1, chest) end
			for _, inbox in ipairs(inboxes) do addContainer(2, inbox) end
		else
			-- The legacy binding can read only the last selected depot without changing it.
			local depot = player:getLastDepotId()
			if depot and depot > 0 then
				sourceMask = sourceMask | 2
				addContainer(1, player:getDepotChest(depot, false))
			end
			addContainer(2, player:getInbox())
			partialMask = 2 | 4
		end
		local stash = db.storeQuery("SELECT itemtype, tier, amount FROM player_supplystash WHERE player_id = " .. player:getGuid())
		if stash then
			repeat
				local itemId = result.getNumber(stash, "itemtype")
				local kind = itemId > 0 and ItemType(itemId)
				if kind then
					count(3, kind:getClientId(), result.getNumber(stash, "tier"),
						kind:getName(), result.getNumber(stash, "amount"))
				end
			until not result.next(stash)
			result.free(stash)
		end
		for _, item in pairs(counts) do
			row(nil, item.id, item.name, "", item.source | (math.min(10, item.tier) << 3), item.amount)
		end
		-- Astra lists the sources separately and preserves item ID / tier per source.
		local ranks = {[0] = 0, [4] = 1, [3] = 2, [1] = 3, [2] = 4}
		table.sort(rows, function(a, b)
			local aa, bb = ranks[a[5] & 7], ranks[b[5] & 7]
			if aa ~= bb then return aa < bb end
			if a[2] ~= b[2] then return a[2] < b[2] end
			return a[5] < b[5]
		end)
		metrics = {sourceMask, partialMask}
	elseif filter == 4 then
		for _, outfit in ipairs(Game.getOutfits(player:getSex())) do
			if player:canWearOutfit(outfit.lookType, 0) then
				local addons = (player:canWearOutfit(outfit.lookType, 1) and 1 or 0) |
					(player:canWearOutfit(outfit.lookType, 2) and 2 or 0)
				row(nil, outfit.lookType, outfit.name, "", 1 << 2 | addons << 4)
			end
		end
		for _, mount in ipairs(Game.getMounts()) do
			if player:hasMount(mount.id) then row(nil, mount.clientId, mount.name, "", 1 | 1 << 2) end
		end
		local look, name
		if player.getCyclopediaFamiliar then
			look, name = player:getCyclopediaFamiliar()
		else
			look = player:getOutfit().lookFamiliar
			name = player:getFamiliarName()
		end
		if look and look > 0 and name then row(nil, look, name, "", 2 | 1 << 2) end
		metrics = {player.getCyclopediaFamiliar and 1 or 0}
	elseif filter == 5 and CharacterTitles then
		if requestedTitle then CharacterTitles.setCurrent(player, requestedTitle) end
		local titles, current = CharacterTitles.cyclopediaList(player, true)
		for _, title in ipairs(titles) do
			row(title.id, 0, title.name, title.description, (title.permanent and 1 or 0) | (title.unlocked and 2 or 0))
		end
		table.sort(rows, function(a, b) return a[3]:lower() < b[3]:lower() end)
		metrics = {current or 0}
	else
		rows = characterCatalog(player, filter, true)
		if filter == 6 then
			local regen = player:getCondition(CONDITION_REGENERATION, CONDITIONID_DEFAULT)
			metrics = {regen and math.max(0, regen:getTicks() // 1000) or 0}
		elseif filter == 8 then
			local elements = {{"Physical", COMBAT_PHYSICALDAMAGE}, {"Earth", COMBAT_EARTHDAMAGE},
				{"Fire", COMBAT_FIREDAMAGE}, {"Energy", COMBAT_ENERGYDAMAGE}, {"Ice", COMBAT_ICEDAMAGE},
				{"Holy", COMBAT_HOLYDAMAGE}, {"Death", COMBAT_DEATHDAMAGE},
				{"Drown", COMBAT_DROWNDAMAGE}, {"Agony", COMBAT_AGONYDAMAGE}}
			for _, element in ipairs(elements) do
				row(nil, 0, element[1], string.format("%+.2f%%", player:getCombatAbsorbPercent(element[2])))
			end
		end
	end
	return rows, metrics
end

local function characterSnapshot(player, filter, page, serial, requestedTitle)
	local now, guid, id = os.mtime(), player:getGuid(), player:getId()
	local snapshot = characterSnapshots[guid]
	if page == 0 then
		if filter == 0 or filter == 6 or filter == 7 or filter == 8 or filter == 9 then
			return characterData(player, filter)
		end
		for key, stored in pairs(characterSnapshots) do
			if stored.expires <= now then characterSnapshots[key] = nil end
		end
		local rows, metrics = characterData(player, filter, requestedTitle)
		snapshot = {rows = rows, metrics = metrics, serial = serial, filter = filter, id = id, expires = now + 60000}
		characterSnapshots[guid] = snapshot
	elseif not snapshot or snapshot.serial ~= serial or snapshot.filter ~= filter or snapshot.id ~= id or snapshot.expires <= now then
		return
	end
	snapshot.expires = now + 60000
	return snapshot.rows, snapshot.metrics
end

local function houseText(text)
	text = text or ""
	local nextCharacter = utf8.offset(text, 49)
	return nextCharacter and text:sub(1, nextCharacter - 1) or text
end

local function houseAuctions(town)
	local auctions = {}
	local rows = db.storeQuery("SELECT h.id, h.last_bid, h.bid_end, p.name FROM houses h " ..
		"JOIN players p ON p.id = h.highest_bidder WHERE h.owner = 0 AND h.bid_end > 0 AND h.town_id = " .. town)
	if rows then
		repeat
			auctions[result.getNumber(rows, "id")] = {
				amount = result.getNumber(rows, "last_bid"),
				ending = result.getNumber(rows, "bid_end"),
				bidder = result.getString(rows, "name"),
			}
		until not result.next(rows)
		result.free(rows)
	end
	return auctions
end

local function houseDirectory(player, response, page, query)
	local town, request, state, order, halls = query:match("^(%d+):(%d+):([012]):([0-4]):([01])$")
	town, request = tonumber(town), tonumber(request)
	if not town or town > 0xffffffff or not request or request == 0 or request > 0xffffffff then return end
	state, order, halls = tonumber(state), tonumber(order), halls == "1"

	local playerId = player:getGuid()
	local guild = player:getGuild()
	local guildId = guild and guild:getId() or 0
	local towns, seenTowns, entries = {}, {}, {}
	local auctions = town > 0 and state ~= 2 and houseAuctions(town) or {}
	for _, house in pairs(Game.getHouses()) do
		local locality = house:getTown()
		local townId = locality and locality:getId() or 0
		if townId > 0 and not seenTowns[townId] and #towns < 64 then
			seenTowns[townId] = true
			towns[#towns + 1] = {id = townId, name = locality:getName()}
		end
		local hall = house:getType() == HOUSE_TYPE_GUILDHALL
		if hall == halls then
			local owner = (hall and house:getOwnerGuild() or house:getOwnerGuid()) or 0
			local rented = owner > 0
			local mine = rented and owner == (hall and guildId or playerId)
			if (town == 0 and mine or town > 0 and town == townId)
				and (state == 0 or state == 1 and not rented or state == 2 and rented) then
				local id = house:getId()
				local auction = not rented and auctions[id] or nil
				local name = house:getName()
				entries[#entries + 1] = {
					house = house, id = id, name = name, nameKey = name:lower(), rented = rented, mine = mine,
					size = house:getTileCount(), rent = house:getRent(), auction = auction,
					amount = auction and auction.amount or 0, ending = auction and auction.ending or 0,
				}
			end
		end
	end

	table.sort(towns, function(a, b)
		if a.name == b.name then return a.id < b.id end
		return a.name:lower() < b.name:lower()
	end)
	table.sort(entries, function(a, b)
		if order == 1 and a.size ~= b.size then return a.size < b.size end
		if order == 2 and a.rent ~= b.rent then return a.rent < b.rent end
		if order == 3 and a.amount ~= b.amount then return a.amount > b.amount end
		if order == 4 and a.ending ~= b.ending then return a.ending > b.ending end
		if a.nameKey ~= b.nameKey then return a.nameKey < b.nameKey end
		return a.id < b.id
	end)

	local pages = math.max(1, (#entries + pageSize - 1) // pageSize)
	page = math.min(page, pages - 1)
	local out = response(player, 22)
	out:addU32(request)
	out:addU16(page)
	out:addU16(pages)
	out:addU64(player:getBankBalance())
	out:addByte(page == 0 and #towns or 0)
	if page == 0 then
		for _, entry in ipairs(towns) do
			out:addU32(entry.id)
			out:addString(houseText(entry.name))
		end
	end
	local first, last = page * pageSize + 1, math.min(#entries, (page + 1) * pageSize)
	out:addU16(last - first + 1)
	for i = first, last do
		local entry = entries[i]
		local house = entry.house
		local pos = house:getExitPosition()
		out:addU32(entry.id)
		out:addU16(pos.x)
		out:addU16(pos.y)
		out:addByte(pos.z <= 15 and pos.z or 0)
		out:addByte((entry.rented and 1 or 0) | (entry.mine and 2 or 0))
		out:addU32(entry.size)
		out:addU16(house:getBedCount())
		out:addU64(entry.rent)
		out:addU64(entry.rented and math.max(0, house:getPaidUntil()) or entry.ending)
		out:addU64(entry.amount)
		out:addString(houseText(entry.name))
		out:addString(houseText(entry.rented and house:getOwnerName() or entry.auction and entry.auction.bidder))
	end
	return out:sendToPlayer(player)
end


function catalog.list(player, response, tab, filter, page, query)
	if tab == spellsTab and filter == 0x80 then
		local version, token
		if page == 0 then version, token = query:match("^A([12]):(%x%x%x%x%x%x%x%x)$") end
		local serial = token and tonumber(token, 16)
		if serial and serial ~= 0 then return spellArchive.send(player, response, serial, tonumber(version)) end
		return
	end
	if tab == housesTab and filter == 0x80 then
		return houseDirectory(player, response, page, query)
	end
	local rows = {}
	local extended = tab == itemsTab and (filter & 0x80) ~= 0
	local inspection = tab == characterTab and (filter & 0x80) ~= 0
	local characterSerial, metrics
	if tab == itemsTab then
		local options = extended and (query:byte(1) or 0) - string.byte("A") or 0
		if options < 0 or options >= 96 or (options & 12) == 12 then return end
		local term = extended and query:sub(2) or query
		rows = itemCatalog(player, filter & 0x7f, term:lower(), options & 15, options >> 4, extended)
	elseif tab == housesTab then
		rows = houseCatalog(player, filter, query:lower())
	elseif tab == spellsTab then
		rows = spellCatalog(player, filter, query:lower())
	elseif tab == characterTab then
		local tabFilter = filter & 0x7f
		local serial, op = query:match("^C2:(%x%x%x%x%x%x%x%x):(%d+)$")
		serial = serial or query:match("^C2:(%x%x%x%x%x%x%x%x)$")
		if inspection and serial then
			local requested = tonumber(op)
			if requested and (page ~= 0 or tabFilter ~= 5 or requested > 255) then return end
			characterSerial = tonumber(serial, 16)
			rows, metrics = characterSnapshot(player, tabFilter, page, characterSerial, requested)
			if not rows then return end
		else
			rows = characterCatalog(player, tabFilter, inspection)
		end
	elseif tab ~= mapTab then
		return
	end
	if tab == itemsTab or tab == housesTab or tab == spellsTab then
		table.sort(rows, function(a, b)
			return compareItems(a[1], a[3]:lower(), b[1], b[3]:lower())
		end)
	end
	local pages = math.max(1, (#rows + pageSize - 1) // pageSize)
	page = math.min(page, pages - 1)
	local out = response(player, 20)
	out:addByte(tab)
	out:addByte(filter)
	out:addU16(page)
	out:addU16(pages)
	local pos = player:getPosition()
	out:addU16(pos.x)
	out:addU16(pos.y)
	out:addByte(pos.z)
	out:addU64(player:getTotalMoney())
	local look, inspectionItems
	if tab == characterTab or tab == spellsTab then
		look = player:getOutfit()
		if inspection and (filter & 0x7f) == 0 then inspectionItems = {} end
		out:addString(player:getName())
		out:addString(player:getVocation():getName())
		out:addU32(player:getLevel())
		out:addU16(look.lookType)
		out:addByte(look.lookHead)
		out:addByte(look.lookBody)
		out:addByte(look.lookLegs)
		out:addByte(look.lookFeet)
		out:addByte(look.lookAddons)
		for slot = CONST_SLOT_HEAD, CONST_SLOT_AMMO do
			local item = player:getSlotItem(slot)
			local clientId = item and item:getType():getClientId() or 0
			out:addU16(clientId)
			if inspectionItems and clientId ~= 0 then inspectionItems[slot] = item end
		end
	end
	local start = page * pageSize + 1
	local last = math.min(#rows, start + pageSize - 1)
	out:addU16(last - start + 1)
	for i = start, last do
		local entry = rows[i]
		out:addU32(entry[1])
		out:addU16(entry[2])
		out:addString(characterSerial and characterText(entry[3], 75) or entry[3])
		out:addString(inspection and characterText(entry[4], 145) or entry[4]:sub(1, 170))
	end
	if extended then out:addByte(1) end
	if inspection then writeCharacterInspection(out, look, inspectionItems, characterSerial and 2 or 1) end
	if characterSerial then
		out:addU32(characterSerial)
		out:addByte(#metrics)
		for _, value in ipairs(metrics) do out:addU32(math.min(0xFFFFFFFF, math.max(0, value))) end
		for i = start, last do
			out:addByte(rows[i][5] or 0)
			out:addU64(rows[i][6] or 0)
		end
	end
	return out:sendToPlayer(player)
end

function catalog.detail(player, response, tab, id, redirectClientId, redirectCategory, redirectPage)
	local fields, title, look, pos = {}, "", 0
	local function add(name, value) fields[#fields + 1] = {name, tostring(value)} end
	if tab == itemsTab and id <= 65535 and CustomMarket and CustomMarket.isMarketCatalogItem(id) then
		local item = ItemType(id)
		title, look = item:getName(), item:getClientId()
		for _, detail in ipairs(CyclopediaItemDetails and CyclopediaItemDetails(id) or {}) do
			add(detail.detail, detail.description)
		end
		add("Average Market Price", CustomMarket.getAveragePrice(id))
		add("NPC Sell Value", item:getSellPrice())
		add("NPC Buy Price", item:getBuyPrice())
		local offers = ItemPriceRegistry and ItemPriceRegistry.getNpcSaleData(id) or {}
		for i = 1, math.min(#offers, 12) do
			local offer = offers[i]
			local label = tostring(offer.name or "NPC") .. (offer.location and " | " .. offer.location or "")
			if offer.buyPrice and offer.buyPrice > 0 then
				add("Sell To", label .. " | " .. offer.buyPrice .. " gold")
			end
			if offer.salePrice and offer.salePrice > 0 then
				add("Buy From", label .. " | " .. offer.salePrice .. " gold")
			end
		end
	elseif tab == housesTab then
		local house = House(id)
		if not house then return end
		title, pos = house:getName(), house:getExitPosition()
		local town = house:getTown()
		add("Town", town and town:getName() or "")
		add("Rent", house:getRent())
		add("Size", tostring(house:getTileCount()) .. " sqm")
		add("Beds", house:getBedCount())
		add("Owner", house:getOwnerGuid() > 0 and (house:getOwnerName() or "") or "Available")
	elseif tab == spellsTab and id <= 65535 then
		for _, spell in ipairs(Game.getInstantSpells()) do
			if spell:id() == id and spellArchive.playerInstant(spell) then
				title = spell:name()
				add("Incantation", spell:words())
				add("Level", spell:level())
				add("Magic level", spell:magicLevel())
				add("Mana", spell:mana())
				add("Soul", spell:soul())
				add("Cooldown", (spell:cooldown() / 1000) .. "s")
				local groups = {"None", "Attack", "Healing", "Support", "Special"}
				add("Spell group", groups[spell:group() + 1] or spell:group())
				add("Range", spell:range())
				add("Premium", spell:isPremium() and "Yes" or "No")
				add("Target required", spell:needTarget() and "Yes" or "No")
				break
			end
		end
	end
	if title == "" and not redirectClientId then return end
	local out = response(player, redirectClientId and 27 or 21)
	out:addByte(tab)
	out:addU32(title ~= "" and id or 0)
	out:addU16(redirectClientId or look)
	out:addString(title)
	out:addU16(pos and pos.x or 0)
	out:addU16(pos and pos.y or 0)
	out:addByte(pos and pos.z or 0)
	out:addU16(math.min(#fields, 37))
	for i = 1, math.min(#fields, 37) do
		out:addString(fields[i][1])
		out:addString(fields[i][2]:sub(1, 170))
	end
	if redirectCategory then
		out:addByte(redirectCategory)
		out:addU16(redirectPage)
	end
	return out:sendToPlayer(player)
end

function catalog.itemRedirect(player, response, clientId, extended)
	if clientId < 100 then return end
	local item = Game.getItemTypeByClientId(clientId)
	local id = item and item:getClientId() == clientId and item:getId() or 0
	local category, page
	if extended then
		local target = CustomMarket and CustomMarket.getCyclopediaCatalogEntry(id)
		category, page = target and (target.category or 9) or 0, 0
		if target then
			local rank, name = 0, target.name:lower()
			for _, entry in ipairs(CustomMarket.getCyclopediaCatalog()) do
				if (entry.category or 9) == category and compareItems(entry.id, entry.name:lower(), id, name) then
					rank = rank + 1
				end
			end
			page = rank // pageSize
		end
	end
	catalog.detail(player, response, itemsTab, id, clientId, category, page)
end

return catalog
