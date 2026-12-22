local DAYS_BY_ITEM = {
    [9393] = 7,
    [9394] = 15,
    [9395] = 30,
    [9392] = 60,
    [51607] = 90,
}

local function redeem(player, item, days)
    local account = player:getAccountId()
    if not db.beginTransaction() then
        return
    end

    local row = db.storeQuery(string.format(
        "SELECT premium_ends_at, UNIX_TIMESTAMP() AS db_now FROM accounts WHERE id = %d FOR UPDATE", account))
    if not row then
        db.rollback()
        return
    end

    local now = result.getNumber(row, "db_now")
    local previous = result.getNumber(row, "premium_ends_at")
    result.free(row)
    local expires = math.max(previous, now) + days * 86400
    local remainingDays = math.ceil((expires - now) / 86400)
    local updated = db.query(string.format(
        "UPDATE accounts SET premium_ends_at = %d WHERE id = %d", expires, account))
    if not updated or db.affectedRows() ~= 1 then
        db.rollback()
        return
    end

    local itemId = item:getId()
    if not item:remove(1) then
        db.rollback()
        return
    end
    if not db.commit() then
        db.rollback()
        local persisted = db.storeQuery(string.format("SELECT premium_ends_at FROM accounts WHERE id = %d", account))
        local confirmed
        if persisted then
            confirmed = result.getNumber(persisted, "premium_ends_at")
            result.free(persisted)
        end
        if confirmed == expires then
            return expires, remainingDays
        end
        if confirmed == previous then
            local inbox = player:getInbox()
            if inbox and inbox:addItem(itemId, 1, INDEX_WHEREEVER, FLAG_NOLIMIT) then
                return
            end
        end
        print(string.format("[Premium] Resgate pendente de conciliacao para personagem %d, item %d.", player:getGuid(), itemId))
        return
    end

    return expires, remainingDays
end

local action = Action()
function action.onUse(player, item)
    local days = DAYS_BY_ITEM[item:getId()]
    if not days then return false end
    if item:getTopParent() ~= player then
        player:sendCancelMessage(RETURNVALUE_NOTPOSSIBLE)
        return true
    end

    local expires, remainingDays = redeem(player, item, days)
    if not expires then
        player:sendCancelMessage("Erro ao ativar PREMIUM.")
        return true
    end

    local message = string.format("Você ativou +%d dia(s) de PREMIUM! Expira em: %s (%d dia(s) restantes).",
        days, os.date("%c", expires), remainingDays)
    player:sendTextMessage(MESSAGE_INFO_DESCR, message)
    player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, message)
    return true
end

for id in pairs(DAYS_BY_ITEM) do
    action:id(id)
end
action:register()
