-- data/scripts/talkactions/sell_points.lua
local talk = TalkAction("!sellpoints")

local function getPlayerPoints(player)
    local resultId = db.storeQuery(string.format(
        "SELECT `premium_points` FROM `accounts` WHERE `id`=%d",
        player:getAccountId()
    ))
    if resultId then
        local pts = result.getDataInt(resultId, "premium_points") or 0
        result.free(resultId)
        return pts
    end
    return 0
end

function talk.onSay(player, words, param)
    param = param and param:trim() or ""
    if param == "" then
        player:sendCancelMessage("[Sell Points System] Escolha uma quantidade de points.")
        return false
    end

    local amount = tonumber(param)
    if not amount or amount < 1 or amount % 1 ~= 0 then
        player:sendCancelMessage("[Sell Points System] Escolha a quantidade de points que você quer transferir ao documento.")
        return false
    end

    local has = getPlayerPoints(player)
    if has < amount then
        player:sendCancelMessage("[Sell Points System] Desculpe, os points não foram encontrados.")
        return false
    end

    -- Cria o documento (ID 51655)
    local paper = Game.createItem(51655, 1)
    if not paper then
        player:sendCancelMessage("[Sell Points System] Erro ao criar o documento.")
        return false
    end

    -- >>> use atributos CUSTOM (evita crash do core)
    paper:setCustomAttribute("pontos", amount)
    paper:setCustomAttribute("seller", player:getAccountId())

    -- descrição visível no item (ok usar attribute nativo "description")
    paper:setAttribute("description",
        string.format("[Sell Points System] Este documento vale %d points para você usar no site.", amount)
    )

    local ret = player:addItemEx(paper, true, CONST_SLOT_WHEREEVER)
    if ret ~= RETURNVALUE_NOERROR then
        paper:remove()
        player:sendCancelMessage("[Sell Points System] Você não tem espaço para o documento, libere um slot na sua backpack.")
        return false
    end

    db.query(string.format(
        "UPDATE `accounts` SET `premium_points` = `premium_points` - %d WHERE `id` = %d",
        amount, player:getAccountId()
    ))

    player:sendTextMessage(MESSAGE_INFO_DESCR,
        string.format("[Sell Points System] Você transferiu %d points para este documento.", amount))
    player:getPosition():sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
    return true
end

talk:separator(" ")
talk:register()

-- data/scripts/actions/sell_points_redeem.lua
local action = Action()

function action.onUse(player, item, fromPosition, target, toPosition)
    -- caso 1: item fixo (ex: 12638 dá 2 pontos)
    if item.itemid == 12638 then
        if item:remove(1) then
            db.query(string.format(
                "UPDATE `accounts` SET `premium_points` = `premium_points` + 2 WHERE `id` = %d",
                player:getAccountId()
            ))
            player:sendTextMessage(MESSAGE_INFO_DESCR, "[Sell Points System] Você recebeu 2 points!")
            player:getPosition():sendMagicEffect(28)
        end
        return true
    end

    -- caso 2: documento com atributos custom "pontos" e "seller"
    local points = tonumber(item:getCustomAttribute("pontos"))
    local sellerId = tonumber(item:getCustomAttribute("seller"))

    if points and points > 0 then
        if item:remove(1) then
            db.query(string.format(
                "UPDATE `accounts` SET `premium_points` = `premium_points` + %d WHERE `id` = %d",
                points, player:getAccountId()
            ))

            if sellerId and sellerId ~= player:getAccountId() then
                db.query(string.format(
                    "INSERT INTO `z_shop_history_sell` (from_account, to_account, points) VALUES (%d, %d, %d)",
                    sellerId, player:getAccountId(), points
                ))
            end

            player:sendTextMessage(MESSAGE_INFO_DESCR, "[Sell Points System] Você recebeu " .. points .. " points!")
            player:getPosition():sendMagicEffect(28)
        end
    else
        player:sendCancelMessage("Este documento não vale nenhum ponto.")
    end
    return true
end

-- Registros
action:id(32724)  -- opcional: item fixo de 2 pts
action:id(51655)  -- documento de points
-- action:aid(45000) -- opcional: se preferir por actionid
action:register()

