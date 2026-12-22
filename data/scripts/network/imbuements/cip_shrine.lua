local config = dofile("data/imbuement_shrine_config.lua")
local opcode, version = 0x57, 1
local snapshotKind, closeKind = 1, 2
local trackerAction, trackerKind = 8, 3
local trackerSlots = {
	CONST_SLOT_HEAD, CONST_SLOT_NECKLACE, CONST_SLOT_BACKPACK, CONST_SLOT_ARMOR, CONST_SLOT_RIGHT,
	CONST_SLOT_LEFT, CONST_SLOT_LEGS, CONST_SLOT_FEET, CONST_SLOT_RING, CONST_SLOT_AMMO,
}
local choiceMode, itemMode, scrollMode = 0, 1, 2
local pickAction, scrollAction, qualityAction, applyAction, clearAction, refreshAction, closeAction = 1, 2, 3, 4, 5, 6, 7
local requestSize = { [pickAction] = 15, [scrollAction] = 10, [qualityAction] = 11,
	[applyAction] = 18, [clearAction] = 18, [refreshAction] = 10, [closeAction] = 10 }
local sessions, nextSession = {}, 0
local mapShrines = {}
for _, id in ipairs(config.shrineIds) do
	mapShrines[id] = true
end

local function isEnabled()
	return configManager.getBoolean(configKeys.IMBUEMENT_SYSTEM_ENABLED)
end

local function isShrine(item)
	return item and (mapShrines[item:getId()] or
		(config.shrineActionId > 0 and item:getActionId() == config.shrineActionId))
end

local function withinRange(player, session)
	local source = session.shrine
	local p, q = player:getPosition(), session.position
	local tile = Tile(q)
	return isShrine(source) and tile and source:getParent() == tile and source:getPosition() == q
		and source:getInstanceId() == player:getInstanceId()
		and p.z == q.z and p:getDistance(q) <= config.range
end

local function ownedEquipment(player, item)
	-- A plain Use passes an empty Thing table as the target on TFS.
	if not item or type(item.isItem) ~= "function" or not item:isItem() then
		return false
	end
	if item:getImbuementSlots() == 0 or item:getTopParent() ~= player then
		return false
	end
	local owner = item:getAttribute(ITEM_ATTRIBUTE_OWNER)
	return not owner or owner == 0 or owner == player:getId()
end

local function getTarget(player, locator, index, sprite)
	local target
	if locator >= 0x40 and locator < 0x50 then
		local containerId = locator - 0x40
		local container = player:getContainerById(containerId)
		target = container and container:getItem(player:getContainerIndex(containerId) + index)
	elseif locator >= CONST_SLOT_HEAD and locator <= CONST_SLOT_AMMO and index == 0 then
		target = player:getSlotItem(locator)
	end
	return ownedEquipment(player, target) and ItemType(target:getId()):getClientId() == sprite and target or nil
end

local function recipeId(imbuementType, quality)
	return imbuementType * 100 + quality
end

local function definitions()
	-- The engine owns recipe definitions and their reload lifecycle.
	local all, byId = Game.getImbuementDefinitions(), {}
	table.sort(all, function(a, b)
		if a.name == b.name then
			return a.baseId < b.baseId
		end
		return a.name < b.name
	end)
	for _, def in ipairs(all) do
		byId[recipeId(def.imbuementType, def.baseId)] = def
	end
	return all, byId
end

local function title(def)
	return def.baseName .. " " .. def.name
end

local function access(player, def)
	if def.premium and not player:isPremium() then
		return false, "Premium required."
	end
	if config.requireRecipeStorage and def.storage > 0 and player:getStorageValue(def.storage) < 1 then
		return false, "This imbuement has not been unlocked."
	end
	return true, ""
end

local function compatible(item, def)
	return item and not item:hasImbuementType(def.imbuementType)
		and item:canApplyImbuement(def.categoryId, def.baseId)
end

local function scrollAvailable(def)
	return def.baseId >= 2 and def.scrollId > 0 and ItemType(def.scrollId):getClientId() > 0
end

local function requirements(def, scroll)
	local list, byId = {}, {}
	local function append(id, count)
		local row = byId[id]
		if row then
			row.count = row.count + count
		else
			row = { id = id, count = count }
			byId[id] = row
			list[#list + 1] = row
		end
	end
	for _, req in ipairs(def.items) do
		append(req.itemId, req.count)
	end
	if scroll then
		append(config.blankScrollId, 1)
	end
	return list
end

local function publish(player, body)
	local message = NetworkMessage()
	message:addByte(opcode)
	message:addU16(#body)
	for start = 1, #body, 8192 do
		if not message:addBytes(body:sub(start, start + 8191)) then
			return
		end
	end
	message:sendToPlayer(player)
end

local function wireText(value, limit)
	-- CIP text uses single-byte glyphs. Keep Latin-1 and replace other UTF-8.
	local encoded = value:gsub("[\194-\244][\128-\191]+", function(character)
		local lead, trail = character:byte(1, 2)
		return #character == 2 and lead <= 195 and string.char((lead - 194) * 64 + trail) or "?"
	end)
	return encoded:sub(1, limit)
end

local function isTrackerSlot(itemType, slot)
	if slot ~= CONST_SLOT_RIGHT and slot ~= CONST_SLOT_LEFT then
		-- Classic equipment slots can hold unrelated items in the ammo slot.
		return itemType:usesSlot(slot)
	end

	-- Generic hand bits also exist on items that are not weapons or shields.
	local weaponType = itemType:getWeaponType()
	if weaponType == WEAPON_NONE or weaponType == WEAPON_AMMO then
		return false
	end
	return itemType:usesSlot(slot) or (itemType:isTwoHanded()
		and not itemType:usesSlot(CONST_SLOT_RIGHT) and not itemType:usesSlot(CONST_SLOT_LEFT))
end

local function sendTracker(player, request)
	local rows, byId = {}, nil
	if isEnabled() then
		for _, slot in ipairs(trackerSlots) do
			local item = player:getSlotItem(slot)
			local total = item and math.min(item:getImbuementSlots(), 16) or 0
			local itemType = total > 0 and ItemType(item:getId())
			local sprite = itemType and isTrackerSlot(itemType, slot) and itemType:getClientId() or 0
			if sprite > 0 then
				local active = item:getImbuements()
				local count = math.min(#active, total)
				if count > 0 and not byId then
					local _, indexed = definitions()
					byId = indexed
				end
				local row = {string.pack("<!1BI2BB", slot, sprite, total, count)}
				for index = 1, count do
					local imbue = active[index]
					local id = recipeId(imbue:getType(), imbue:getBaseId())
					local def = byId[id]
					local decaying = imbue:isEquipDecayed() or imbue:isInfightDecayed()
					row[#row + 1] = string.pack("<!1I2I4Bs2", id, imbue:getDuration(), decaying and 1 or 0,
						def and wireText(title(def), 64) or "Imbuement")
				end
				rows[#rows + 1] = table.concat(row)
			end
		end
	end
	publish(player, string.pack("<!1BBI4B", version, trackerKind, request, #rows) .. table.concat(rows))
end

local function snapshot(player, session, status)
	local item = session.item
	local active = item and item:getImbuements() or {}
	local all, byId = definitions()
	local header, slots, rows, inventory = {}, {}, {}, {}
	local function itemCount(id)
		if inventory[id] == nil then
			inventory[id] = math.min(player:getItemCount(id, -1, true), 0xFFFFFFFF)
		end
		return inventory[id]
	end

	header[1] = string.pack("<!1BBI4I4BBBI8I2", version, snapshotKind, session.id, session.request,
		session.mode, session.quality, player:isPremium() and 1 or 0,
		moneyWireBits(player:getTotalMoney()), ItemType(config.blankScrollId):getClientId())
	header[2] = string.pack("<!1I2s2I2", item and ItemType(item:getId()):getClientId() or 0,
		item and wireText(item:getName(), 100) or "", item and item:getImbuementSlots() or 0)
	for i, imbue in ipairs(active) do
		local id = recipeId(imbue:getType(), imbue:getBaseId())
		local def = byId[id]
		slots[i] = string.pack("<!1I2I4I4s2", id, imbue:getDuration(), def and def.removeCost or 0,
			def and wireText(title(def), 100) or "Imbuement")
	end

	status = wireText(status, 192)
	local used = #header[1] + #header[2] + 5 + #status
	for _, row in ipairs(slots) do
		used = used + #row
	end
	if session.mode ~= choiceMode then
		for _, def in ipairs(all) do
			local scroll = session.mode == scrollMode
			if def.baseId == session.quality and (scroll and scrollAvailable(def) or not scroll and compatible(item, def)) then
				local materials = requirements(def, scroll)
				local allowed, reason = access(player, def)
				local parts = { string.pack("<!1I2BBI4I4Bs2s2s2", recipeId(def.imbuementType, def.baseId),
					def.categoryId, allowed and 1 or 0, def.price, def.duration, #materials,
					wireText(title(def), 100), wireText(def.description or "", 192), reason) }
				for _, row in ipairs(materials) do
					local material = ItemType(row.id)
					parts[#parts + 1] = string.pack("<!1I2I2I4s2", material:getClientId(), row.count,
						itemCount(row.id), wireText(material:getName(), 64))
				end
				local encoded = table.concat(parts)
				if #materials > 8 or #rows >= 64 or used + #encoded > 15000 then
					publish(player, string.pack("<!1BBI4", version, closeKind, session.id))
					player:sendTextMessage(MESSAGE_STATUS_SMALL, "The imbuement catalog exceeds the client limit.")
					sessions[player:getId()] = nil
					return
				end
				rows[#rows + 1] = encoded
				used = used + #encoded
			end
		end
	end

	if used > 15000 then
		publish(player, string.pack("<!1BBI4", version, closeKind, session.id))
		sessions[player:getId()] = nil
		return
	end
	publish(player, table.concat(header) .. string.pack("<!1I2", #slots) .. table.concat(slots)
		.. string.pack("B", #rows) .. table.concat(rows) .. string.pack("<!1s2", status))
end

local function restore(player, paid)
	for _, row in ipairs(paid.materials) do
		player:addItem(row.id, row.count)
	end
	if paid.cash > 0 then
		player:addMoney(paid.cash)
	end
	if paid.bank > 0 then
		player:creditBankBalance(paid.bank)
	end
end

local function charge(player, cost, rows)
	for _, row in ipairs(rows) do
		if player:getItemCount(row.id, -1, true) < row.count then
			return nil, "You do not have all required materials."
		end
	end
	local cash = math.min(cost, player:getMoney())
	local bank = cost - cash
	if not player:hasBankBalance(bank) then
		return nil, "You do not have enough gold."
	end
	if cash > 0 and not player:removeMoney(cash) then
		return nil, "The gold payment could not be completed."
	end
	if bank > 0 then
		player:debitBankBalance(bank)
	end
	local paid = { cash = cash, bank = bank, materials = {} }
	for _, row in ipairs(rows) do
		if not player:removeItem(row.id, row.count, -1, true) then
			restore(player, paid)
			return nil, "The materials changed before payment."
		end
		paid.materials[#paid.materials + 1] = row
	end
	return paid
end

local function apply(player, session, id, slot, quote, byId)
	local def = byId[id]
	local scroll, item = session.mode == scrollMode, session.item
	if not def or def.baseId ~= session.quality
		or (scroll and (slot ~= 0 or not scrollAvailable(def)))
		or (not scroll and (not compatible(item, def) or slot ~= #item:getImbuements() or item:getFreeImbuementSlots() == 0)) then
		return "This imbuement cannot be applied to the selected slot."
	end
	local allowed, reason = access(player, def)
	if not allowed then
		return reason
	end
	if quote ~= def.price then
		return "The price changed. Check the updated recipe."
	end
	local product
	if scroll then
		product = Game.createItem(def.scrollId, 1)
	else
		product = Imbuement(def.imbuementType, def.value, def.duration, def.decayType, def.baseId)
	end
	if not product then
		return "The recipe is unavailable."
	end
	local paid, failure = charge(player, def.price, requirements(def, scroll))
	if not paid then
		return failure
	end
	local success
	if scroll then
		success = player:addItemEx(product, false) == RETURNVALUE_NOERROR
	else
		success = item:addImbuement(product)
	end
	if not success then
		restore(player, paid)
		return scroll and "Make room for the scroll in your inventory." or "The imbuement could not be applied."
	end
	return scroll and title(def) .. " scroll created." or title(def) .. " applied."
end

local function clear(player, item, id, slot, quote, byId)
	local imbue = item and item:getImbuements()[slot + 1]
	if not imbue or recipeId(imbue:getType(), imbue:getBaseId()) ~= id then
		return "The selected imbuement has changed."
	end
	local def = byId[id]
	local price = def and def.removeCost or 0
	if quote ~= price then
		return "The price changed. Check the updated removal cost."
	end
	local paid, failure = charge(player, price, {})
	if not paid then
		return failure
	end
	if not item:removeImbuement(imbue) then
		restore(player, paid)
		return "The imbuement could not be removed."
	end
	return "Imbuement removed."
end

CipImbuingWindow = {}

function CipImbuingWindow.close(player, notify)
	local session = sessions[player:getId()]
	sessions[player:getId()] = nil
	if session and notify then
		publish(player, string.pack("<!1BBI4", version, closeKind, session.id))
	end
end

function CipImbuingWindow.onStepTile(player)
	local session = sessions[player:getId()]
	if session and not withinRange(player, session) then
		CipImbuingWindow.close(player, true)
	end
end

function CipImbuingWindow.open(player, shrine, target)
	if not isEnabled() or not isShrine(shrine) then
		player:sendCancelMessage(RETURNVALUE_NOTPOSSIBLE)
		return
	end
	nextSession = nextSession % 0xFFFFFFFF + 1
	local session = {id = nextSession, request = 0, mode = choiceMode, quality = 1,
		shrine = shrine, position = shrine:getPosition(), lastRefresh = os.mtime(), nextMutation = 0}
	if not withinRange(player, session) then
		return
	end
	if ownedEquipment(player, target) then
		session.mode, session.item = itemMode, target
	end
	sessions[player:getId()] = session
	snapshot(player, session, "")
end

local handler = PacketHandler(opcode)
function handler.onReceive(player, msg)
	if not player:supportsDllImbuement() or not NetworkGuard.canRead(msg, 2) then
		return
	end
	local bytes = msg:len() - msg:tell()
	if msg:getByte() ~= version then
		return
	end
	local action = msg:getByte()
	if action >= 0x20 and action <= 0x23 then
		if PreySystem and PreySystem.onCipRequest then
			PreySystem.onCipRequest(player, action, msg, bytes, publish, wireText)
		elseif action ~= 0x23 and (bytes == 7 or bytes == 19) and NetworkGuard.canRead(msg, 4) then
			publish(player, string.pack("<!1BBI4Bs2", version, 4, msg:getU32(), 0, "Prey is disabled on this server."))
		end
		return
	end
	if action == trackerAction then
		if bytes == 6 and NetworkGuard.canRead(msg, 4) then
			local request = msg:getU32()
			if request ~= 0 and NetworkGuard.cooldown(player, "cip-imbuement-tracker", 900) then
				sendTracker(player, request)
			end
		end
		return
	end
	if requestSize[action] ~= bytes or not NetworkGuard.canRead(msg, 8) then
		return
	end
	local sessionId, request = msg:getU32(), msg:getU32()
	local session = sessions[player:getId()]
	if not session or session.id ~= sessionId or request <= session.request then
		return
	end
	local now = os.mtime()
	if action ~= closeAction and not NetworkGuard.cooldown(player, "cip-imbuement", 100) then
		return
	end
	if action == closeAction or not isEnabled() or not withinRange(player, session) or now - session.lastRefresh > 60000 then
		CipImbuingWindow.close(player, action ~= closeAction)
		return
	end
	session.request, session.lastRefresh = request, now
	local status = ""
	if session.item and not ownedEquipment(player, session.item) then
		session.mode, session.item = choiceMode, nil
		status = "The selected item is no longer available."
	end
	if action == pickAction then
		local locator, index, sprite = msg:getU16(), msg:getByte(), msg:getU16()
		local item = getTarget(player, locator, index, sprite)
		if item then
			session.mode, session.item, session.quality = itemMode, item, 1
			status = ""
		else
			status = "Select a compatible item from your inventory or backpack."
		end
	elseif action == scrollAction then
		session.mode, session.item, session.quality = scrollMode, nil, 2
	elseif action == qualityAction then
		local quality = msg:getByte()
		if session.mode ~= choiceMode and quality >= (session.mode == scrollMode and 2 or 1) and quality <= 3 then
			session.quality = quality
		end
	elseif (action == applyAction or action == clearAction) and session.mode ~= choiceMode then
		local id, slot, quote = msg:getU16(), msg:getU16(), msg:getU32()
		if now < session.nextMutation or not player:canModifyImbuements() then
			status = "You cannot modify imbuements right now."
		else
			session.nextMutation = now + 500
			local _, byId = definitions()
			if action == applyAction then
				status = apply(player, session, id, slot, quote, byId)
			else
				status = clear(player, session.item, id, slot, quote, byId)
			end
		end
	end
	snapshot(player, session, status)
end
handler:register()
