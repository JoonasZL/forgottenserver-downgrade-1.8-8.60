local ETCHER_ID = 51443
local WORKBENCH_ID = 27547

local SCROLL_IDS = {
    -- Powerful (tier 3)
    51444, 51445, 51446, 51447, 51448, 51449, 51450, 51451,
    51452, 51453, 51454, 51455, 51456, 51457, 51458, 51459,
    51460, 51461, 51462, 51463, 51464, 51465, 51466, 51467,
    -- Intricate (tier 2)
    51724, 51725, 51726, 51727, 51728, 51729, 51730, 51731,
    51732, 51733, 51734, 51735, 51736, 51737, 51738, 51739,
    51740, 51741, 51742, 51743, 51744, 51745, 51746, 51747,
}

local VALID_SCROLLS = {}
for _, id in ipairs(SCROLL_IDS) do
    VALID_SCROLLS[id] = true
end

local TYPE_NAMES = {
    [IMBUEMENT_TYPE_FIST_SKILL]           = "Fist Fighting",
    [IMBUEMENT_TYPE_CLUB_SKILL]           = "Club Fighting",
    [IMBUEMENT_TYPE_SWORD_SKILL]          = "Sword Fighting",
    [IMBUEMENT_TYPE_AXE_SKILL]            = "Axe Fighting",
    [IMBUEMENT_TYPE_DISTANCE_SKILL]       = "Distance Fighting",
    [IMBUEMENT_TYPE_SHIELD_SKILL]         = "Shielding",
    [IMBUEMENT_TYPE_FISHING_SKILL]        = "Fishing",
    [IMBUEMENT_TYPE_MAGIC_LEVEL]          = "Magic Level",
    [IMBUEMENT_TYPE_LIFE_LEECH]           = "Life Leech",
    [IMBUEMENT_TYPE_MANA_LEECH]           = "Mana Leech",
	[IMBUEMENT_TYPE_CRITICAL_CHANCE]      = "Critical Hit",
	[IMBUEMENT_TYPE_CRITICAL_AMOUNT]      = "Critical Hit",
    [IMBUEMENT_TYPE_FIRE_DAMAGE]          = "Fire Damage",
    [IMBUEMENT_TYPE_EARTH_DAMAGE]         = "Earth Damage",
    [IMBUEMENT_TYPE_ICE_DAMAGE]           = "Ice Damage",
    [IMBUEMENT_TYPE_ENERGY_DAMAGE]        = "Energy Damage",
    [IMBUEMENT_TYPE_DEATH_DAMAGE]         = "Death Damage",
    [IMBUEMENT_TYPE_HOLY_DAMAGE]          = "Holy Damage",
	[IMBUEMENT_TYPE_FIRE_RESIST]          = "Protect Fire",
	[IMBUEMENT_TYPE_EARTH_RESIST]         = "Protect Earth",
	[IMBUEMENT_TYPE_ICE_RESIST]           = "Protect Ice",
	[IMBUEMENT_TYPE_ENERGY_RESIST]        = "Protect Energy",
	[IMBUEMENT_TYPE_DEATH_RESIST]         = "Protect Death",
    [IMBUEMENT_TYPE_HOLY_RESIST]          = "Holy Protection",
	[IMBUEMENT_TYPE_PARALYSIS_DEFLECTION] = "Paralysis Removal",
	[IMBUEMENT_TYPE_SPEED_BOOST]          = "Walking Speed",
	[IMBUEMENT_TYPE_CAPACITY_BOOST]       = "Capacity",
}

local BASE_PRICES = {
    [1] = 5000000,
    [2] = 25000000,
    [3] = 100000000,
}

local ALL_DEFS = Game.getImbuementDefinitions() or {}

local function isImbuementEnabled()
    return configManager.getBoolean(configKeys.IMBUEMENT_SYSTEM_ENABLED)
end

local function formatDuration(seconds)
    local hours = math.floor(seconds / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    return string.format("%dh %02dmin", hours, minutes)
end

-- Apply the whole batch before charging anything. On any failure, undo only
-- this batch and restore any resources already removed from the workbench.
local function applyWorkbenchBatch(player, equipment, workbench, etcher, entries, resources, cost)
    local added, consumed, names = {}, {}, {}
    resources[#resources + 1] = {item = etcher, count = 1}

    -- Keep exact temporary copies, including custom attributes, until commit.
    -- If we cannot prepare a backup, do not modify the equipment or resources.
    for _, resource in ipairs(resources) do
        local ok, backup = pcall(resource.item.clone, resource.item)
        if not ok or not backup then
            return false, 'Não foi possível proteger os itens da bancada. Tente novamente.'
        end
        if resource.count < resource.item:getCount() then
            ok, backup = pcall(backup.split, backup, resource.count)
            if not ok or not backup then
                return false, 'Não foi possível proteger os itens da bancada. Tente novamente.'
            end
        end
        resource.backup = backup
        resource.id = resource.item:getId()
    end

    local function rollback()
        local complete = true
        for i = #added, 1, -1 do
            local ok, removed = pcall(equipment.removeImbuement, equipment, added[i])
            if not ok or not removed then
                complete = false
                print('[Imbuement] Failed to roll back an imbuement for ' .. player:getName())
            end
        end
        for i = #consumed, 1, -1 do
            local resource = consumed[i]
            local ok, restored = pcall(workbench.addItemEx, workbench, resource.backup, INDEX_WHEREEVER, FLAG_NOLIMIT)
            if not ok or restored ~= RETURNVALUE_NOERROR then
                local inbox = player:getInbox()
                if inbox then ok, restored = pcall(inbox.addItemEx, inbox, resource.backup, INDEX_WHEREEVER, FLAG_NOLIMIT) end
            end
            if not ok or restored ~= RETURNVALUE_NOERROR then
                complete = false
                print(string.format('[Imbuement] RESTORE FAILED player=%s item=%d count=%d',
                    player:getName(), resource.id, resource.count))
                player:sendTextMessage(MESSAGE_STATUS_WARNING, 'Falha ao devolver um item. Avise a administração imediatamente.')
            end
        end
        return complete
    end

    for _, def in ipairs(entries) do
        local imbue = Imbuement(def.imbuementType, def.value, def.duration, def.decayType, def.baseId)
        local ok, applied = pcall(equipment.addImbuement, equipment, imbue)
        if not imbue or not ok or not applied then
            local restored = rollback()
            return false, restored and 'Não foi possível aplicar todos os imbuements. Nenhum recurso foi cobrado.'
                or 'Falha ao reverter imbuement. Avise a administração imediatamente.'
        end
        added[#added + 1] = imbue
        names[#names + 1] = def.baseName .. ' ' .. def.name
    end

    for _, resource in ipairs(resources) do
        local ok, removed = pcall(resource.item.remove, resource.item, resource.count)
        if not ok or not removed then
            local restored = rollback()
            return false, restored and 'Não foi possível consumir os itens. A aplicação foi cancelada.'
                or 'Falha ao devolver recursos. Avise a administração imediatamente.'
        end
        consumed[#consumed + 1] = resource
    end

    if cost > 0 then
        local ok, paid = pcall(player.removeTotalMoney, player, cost)
        if not ok or not paid then
            local restored = rollback()
            return false, restored and 'Não foi possível cobrar os imbuements. A aplicação foi cancelada.'
                or 'Falha ao devolver recursos. Avise a administração imediatamente.'
        end
    end
    return true, names
end

local function findMaterialRecipes(availMap, equipment)
    local bestByType = {}
    for _, def in ipairs(ALL_DEFS) do
        if #def.items > 0 and equipment:canApplyImbuement(def.categoryId, def.baseId) then
            local satisfied = true
            for _, req in ipairs(def.items) do
                if (availMap[req.itemId] or 0) < req.count then
                    satisfied = false
                    break
                end
            end
            if satisfied then
                local itype = def.imbuementType
                if not bestByType[itype] or def.baseId > bestByType[itype].baseId then
                    bestByType[itype] = def
                end
            end
        end
    end

    local candidates = {}
    for _, def in pairs(bestByType) do
        table.insert(candidates, def)
    end
    table.sort(candidates, function(a, b)
        if a.baseId ~= b.baseId then return a.baseId > b.baseId end
        return #a.items > #b.items
    end)

    local finalRecipes = {}
    local reservedItems = {}
    for _, def in ipairs(candidates) do
        local canFit = true
        for _, req in ipairs(def.items) do
            local reserved = reservedItems[req.itemId] or 0
            if (availMap[req.itemId] or 0) - reserved < req.count then
                canFit = false
                break
            end
        end
        if canFit then
            table.insert(finalRecipes, def)
            for _, req in ipairs(def.items) do
                reservedItems[req.itemId] = (reservedItems[req.itemId] or 0) + req.count
            end
        end
    end

    return finalRecipes
end

local action = Action()
function action.onUse(player, item, fromPosition, target, toPosition, isHotkey)
    if not isImbuementEnabled() then
        player:sendCancelMessage(RETURNVALUE_NOTPOSSIBLE)
        player:getPosition():sendMagicEffect(CONST_ME_POFF)
        return true
    end

    if not target then
        player:sendTextMessage(MESSAGE_STATUS_SMALL, "Use o Etcher na bancada de imbuement.")
        return true
    end

    local container = Container(target.uid)
    if not container or target:getId() ~= WORKBENCH_ID then
        player:sendTextMessage(MESSAGE_STATUS_SMALL, "Use o Etcher na bancada de imbuement.")
        return true
    end

    if not WorkbenchSessions.isSameInstance(target, player) then
        player:sendCancelMessage(RETURNVALUE_NOTPOSSIBLE)
        return true
    end

    if WorkbenchSessions.isInUseByOther(target, player) then
        player:sendTextMessage(MESSAGE_STATUS_SMALL, "Esta bancada esta sendo utilizada.")
        return true
    end

    local size = container:getSize()
    if size == 0 then
        player:sendTextMessage(MESSAGE_STATUS_SMALL, "A bancada esta vazia. Coloque o equipamento e os pergaminhos ou materiais.")
        return true
    end

    local equipment = nil
    local equipIdx = -1
    for i = 0, size - 1 do
        local subItem = container:getItem(i)
        if subItem then
            local id = subItem:getId()
            if not VALID_SCROLLS[id] then
                local ok, slots = pcall(function() return subItem:getImbuementSlots() end)
                if ok and slots and slots > 0 then
                    equipment = subItem
                    equipIdx = i
                    break
                end
            end
        end
    end

    if not equipment then
        player:sendTextMessage(MESSAGE_STATUS_SMALL, "Coloque um equipamento com slots de imbuement na bancada.")
        return true
    end

    local equipOwner = equipment:getAttribute(ITEM_ATTRIBUTE_OWNER)
    if equipOwner and equipOwner ~= 0 and equipOwner ~= player:getId() then
        player:sendTextMessage(MESSAGE_STATUS_SMALL, "Este equipamento não pertence a você.")
        return true
    end

    local scrolls = {}
    local materialItems = {}
    for i = 0, size - 1 do
        if i ~= equipIdx then
            local subItem = container:getItem(i)
            if subItem then
                local id = subItem:getId()
                if VALID_SCROLLS[id] then
                    local def = Game.getImbuementByScroll(id)
                    if def then
                        table.insert(scrolls, { item = subItem, def = def })
                    end
                else
                    table.insert(materialItems, subItem)
                end
            end
        end
    end

    if #scrolls == 0 then
        if #materialItems == 0 then
            player:sendTextMessage(MESSAGE_STATUS_SMALL, "Coloque pergaminhos de imbuement ou materiais na bancada junto ao equipamento.")
            return true
        end

        local availMap = {}
        for _, it in ipairs(materialItems) do
            local id = it:getId()
            availMap[id] = (availMap[id] or 0) + it:getCount()
        end

        local recipes = findMaterialRecipes(availMap, equipment)
        if #recipes == 0 then
            player:sendTextMessage(MESSAGE_STATUS_SMALL, "Os itens na bancada não correspondem a nenhuma receita de imbuement para este equipamento.")
            return true
        end

        local freeSlots = equipment:getFreeImbuementSlots()
        if freeSlots == 0 then
            local total = equipment:getImbuementSlots()
            player:sendTextMessage(MESSAGE_STATUS_SMALL,
                string.format("O equipamento não possui slots livres. (%d/%d)", total, total))
            return true
        end

        if #recipes > freeSlots then
            while #recipes > freeSlots do
                table.remove(recipes)
            end
        end

        local typesUsed = {}
        local existingImbuements = equipment:getImbuements()
        for _, imbue in ipairs(existingImbuements) do
            typesUsed[imbue:getType()] = true
        end
        for _, def in ipairs(recipes) do
            if typesUsed[def.imbuementType] then
                local typeName = TYPE_NAMES[def.imbuementType] or "Desconhecido"
                player:sendTextMessage(MESSAGE_STATUS_SMALL,
                    string.format("O equipamento já possui '%s'. Remova-o primeiro.", typeName))
                return true
            end
            typesUsed[def.imbuementType] = true
        end

        local totalCost = 0
        for _, def in ipairs(recipes) do
            totalCost = totalCost + (BASE_PRICES[def.baseId] or 0)
        end
        if totalCost > 0 and not player:hasTotalMoney(totalCost) then
            player:sendTextMessage(MESSAGE_STATUS_SMALL,
                string.format("Você precisa de %d moedas de ouro para aplicar estes imbuements.", totalCost))
            return true
        end

        local toConsume = {}
        for _, def in ipairs(recipes) do
            for _, req in ipairs(def.items) do
                toConsume[req.itemId] = (toConsume[req.itemId] or 0) + req.count
            end
        end
        local resources = {}
        for itemId, totalNeeded in pairs(toConsume) do
            local remaining = totalNeeded
            for _, it in ipairs(materialItems) do
                if remaining <= 0 then break end
                if it:getId() == itemId then
                    local count = math.min(it:getCount(), remaining)
                    resources[#resources + 1] = {item = it, count = count}
                    remaining = remaining - count
                end
            end
            if remaining > 0 then
                player:sendTextMessage(MESSAGE_STATUS_SMALL, 'Os materiais da bancada mudaram. Tente novamente.')
                return true
            end
        end

        local success, result = applyWorkbenchBatch(player, equipment, container, item, recipes, resources, totalCost)
        if not success then
            player:sendTextMessage(MESSAGE_STATUS_SMALL, result)
            return true
        end
        local applied, appliedNames = #recipes, result

		if BattlePassSystem and BattlePassSystem.addProgress then
			BattlePassSystem.addProgress(player, "imbuement", applied)
		end

        equipment:moveTo(player)

        local totalImb = equipment:getImbuements()
        local totalSlots = equipment:getImbuementSlots()
        local defDuration = recipes[1] and recipes[1].duration or 72000
        player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE,
            string.format("%d imbuement(s) aplicado(s): %s\nDuracao: %s | Slots: %d/%d | Custo: %d gp",
                applied,
                table.concat(appliedNames, ", "),
                formatDuration(defDuration),
                totalImb and #totalImb or applied,
                totalSlots,
                totalCost))

        toPosition:sendMagicEffect(302)
        return true
    end

    local freeSlots = equipment:getFreeImbuementSlots()
    if freeSlots == 0 then
        local total = equipment:getImbuementSlots()
        player:sendTextMessage(MESSAGE_STATUS_SMALL,
            string.format("O equipamento não possui slots livres. (%d/%d)", total, total))
        return true
    end

    if #scrolls > freeSlots then
        player:sendTextMessage(MESSAGE_STATUS_SMALL,
            string.format("Muitos pergaminhos! Slots livres: %d, pergaminhos: %d. Remova o excesso.", freeSlots, #scrolls))
        return true
    end

    local typesUsed = {}
    local existingImbuements = equipment:getImbuements()
    if existingImbuements then
        for _, imbue in ipairs(existingImbuements) do
            typesUsed[imbue:getType()] = true
        end
    end

    for _, scroll in ipairs(scrolls) do
        if typesUsed[scroll.def.imbuementType] then
            local typeName = TYPE_NAMES[scroll.def.imbuementType] or "Desconhecido"
            player:sendTextMessage(MESSAGE_STATUS_SMALL,
                string.format("Tipo duplicado: '%s'. Remova o pergaminho repetido.", typeName))
            return true
        end
        typesUsed[scroll.def.imbuementType] = true
    end

    for _, scroll in ipairs(scrolls) do
        local def = scroll.def
        if not equipment:canApplyImbuement(def.categoryId, def.baseId) then
            local typeName = TYPE_NAMES[def.imbuementType] or def.name
            player:sendTextMessage(MESSAGE_STATUS_SMALL,
                string.format("Este equipamento não aceita o imbuement '%s' (nível %d).", typeName, def.baseId))
            return true
        end
    end

    local totalCost = 0
    for _, scroll in ipairs(scrolls) do
        local price = BASE_PRICES[scroll.def.baseId] or 0
        totalCost = totalCost + price
    end

    if totalCost > 0 then
        if not player:hasTotalMoney(totalCost) then
            player:sendTextMessage(MESSAGE_STATUS_SMALL,
                string.format("Você precisa de %d moedas de ouro para aplicar estes imbuements.", totalCost))
            return true
        end
    end

    local entries, resources = {}, {}
    for _, scroll in ipairs(scrolls) do
        entries[#entries + 1] = scroll.def
        resources[#resources + 1] = {item = scroll.item, count = 1}
    end
    local success, result = applyWorkbenchBatch(player, equipment, container, item, entries, resources, totalCost)
    if not success then
        player:sendTextMessage(MESSAGE_STATUS_SMALL, result)
        return true
    end
    local applied, appliedNames = #entries, result

	if BattlePassSystem and BattlePassSystem.addProgress then
		BattlePassSystem.addProgress(player, "imbuement", applied)
	end

    equipment:moveTo(player)

    local totalImb = equipment:getImbuements()
    local totalSlots = equipment:getImbuementSlots()
    local defDuration = scrolls[1] and scrolls[1].def.duration or 72000
    player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE,
        string.format("%d imbuement(s) aplicado(s): %s\nDuracao: %s | Slots: %d/%d | Custo: %d gp",
            applied,
            table.concat(appliedNames, ", "),
            formatDuration(defDuration),
            totalImb and #totalImb or applied,
            totalSlots,
            totalCost))

    toPosition:sendMagicEffect(302)
    return true
end

action:id(ETCHER_ID)
action:allowFarUse(true)
action:register()

local directScrollAction = Action()
function directScrollAction.onUse(player, item, fromPosition, target, toPosition, isHotkey)
    if not isImbuementEnabled() then
        player:sendCancelMessage(RETURNVALUE_NOTPOSSIBLE)
        player:getPosition():sendMagicEffect(CONST_ME_POFF)
        return true
    end

    if not target or not target:isItem() then
        player:sendTextMessage(MESSAGE_STATUS_SMALL, "Use o pergaminho de imbuement em um item.")
        return true
    end

    if target:getImbuementSlots() <= 0 then
        player:sendTextMessage(MESSAGE_STATUS_SMALL, "Este item não aceita imbuement.")
        return true
    end

    if target:getTopParent() ~= player then
        player:sendTextMessage(MESSAGE_STATUS_SMALL, "Use o pergaminho de imbuement em um item do seu inventario.")
        return true
    end

    local def = Game.getImbuementByScroll(item:getId())
    if not def then
        player:sendCancelMessage(RETURNVALUE_NOTPOSSIBLE)
        return true
    end

    if target:getFreeImbuementSlots() <= 0 then
        player:sendTextMessage(MESSAGE_STATUS_SMALL, "O equipamento não possui slots de imbuement livres.")
        return true
    end

    if target:hasImbuementType(def.imbuementType) then
        local typeName = TYPE_NAMES[def.imbuementType] or def.name
        player:sendTextMessage(MESSAGE_STATUS_SMALL,
            string.format("O equipamento já possui '%s'. Remova-o primeiro.", typeName))
        return true
    end

    if not target:canApplyImbuement(def.categoryId, def.baseId) then
        local typeName = TYPE_NAMES[def.imbuementType] or def.name
        player:sendTextMessage(MESSAGE_STATUS_SMALL,
            string.format("Este equipamento não aceita o imbuement '%s' (nível %d).", typeName, def.baseId))
        return true
    end

    local imbuement = Imbuement(def.imbuementType, def.value, def.duration, def.decayType, def.baseId)
    if not target:addImbuement(imbuement) then
        player:sendTextMessage(MESSAGE_STATUS_SMALL, "Não foi possível aplicar o imbuement. Desequipe o item primeiro.")
        return true
    end

    item:remove(1)
	if BattlePassSystem and BattlePassSystem.addProgress then
		BattlePassSystem.addProgress(player, "imbuement", 1)
	end
    player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE,
        string.format("%s %s aplicado.\nDuracao: %s | Slots: %d/%d",
            def.baseName,
            def.name,
            formatDuration(def.duration),
            #target:getImbuements(),
            target:getImbuementSlots()))
    return true
end

for _, scrollId in ipairs(SCROLL_IDS) do
    directScrollAction:id(scrollId)
end
directScrollAction:register()
