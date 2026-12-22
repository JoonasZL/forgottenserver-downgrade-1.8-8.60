--[[
    Revisioned NPC System:
        - Version: 1.0

    Credits:
        - Evil Hero (https://otland.net/members/evil-hero.4280/)
        - EvilHero90 (https://github.com/EvilHero90)
        - evilhero90 discord

    Description:
        - This system is designed to make it easier to create NPCs with complex interactions with players.
        - It includes a handler for the NPCs, a focus system, a talk queue, and a shop system.
        - The system is modular and can be expanded with additional features as needed.

    Features:
        - NpcsHandler: Handles the keywords, responses, and shops for the NPCs.
        - NpcFocus: Manages the focus of NPCs on players.
        - NpcTalkQueue: Manages a queue of messages for NPCs to say to players.
        - NpcShop: Handles the items available in the shops for the NPCs.
        - NpcEvents: Handles the appearance, disappearance, thinking, and interaction with players for the NPCs.
        - NpcRequirements: Stores the requirements for an NPC interaction.
        - Constants: Contains the constants used by the system.

    Functions:
        - string:replaceTags(playerName: string, amount: string, total: string, itemName: string)
        - checkStorageValueWithOperator(player: Player, storage: table<string, string>)
        - checkLevelWithOperator(player: Player, level: number, operator: string)
        - NpcType:defaultBehavior()
        - NpcType.onAppearCallback(creature)
        - NpcType.onMoveCallback(creature, oldPos, newPos)
        - NpcType.onPlayerCloseChannelCallback(creature)
        - NpcType.onPlayerEndTradeCallback(creature)
        - NpcType.onDisappearCallback(creature)
        - NpcType.onThinkCallback()
        - NpcType.onSayCallback(creature, messageType, message)

    Example:
        - An example of how to use the system is provided in the data/npc/lua/#test.lua file.
]]

---@alias NpcType.onAppearCallback fun(creature: Creature)
---@alias NpcType.onMoveCallback fun(creature: Creature, oldPos: Position, newPos: Position)
---@alias NpcType.onPlayerCloseChannelCallback fun(creature: Creature)
---@alias NpcType.onPlayerEndTradeCallback fun(creature: Creature)
---@alias NpcType.onDisappearCallback fun(creature: Creature)
---@alias NpcType.onThinkCallback fun()
---@alias NpcType.onSayCallback fun(creature: Creature, messageType: number, message: string)

if not RevNpcSysResolveNpcName then
    function RevNpcSysResolveNpcName(npc)
        if type(npc) == "string" then
            return npc
        end

        if not npc then
            return nil
        end

        local accessors = {
            function(value) return value:name() end,
            function(value) return value:getName() end,
            function(value)
                local name = value.name
                if type(name) == "function" then
                    return name(value)
                end
                return name
            end,
            function(value)
                local getName = value.getName
                if type(getName) == "function" then
                    return getName(value)
                end
                return getName
            end,
        }

        for _, getter in ipairs(accessors) do
            local ok, ret = pcall(getter, npc)
            if ok and type(ret) == "string" and ret ~= "" then
                return ret
            end
        end

        return nil
    end
end

if not RevNpcSysGetStorageValue then
    function RevNpcSysGetStorageValue(creature, key, defaultValue)
        local fallback = defaultValue
        if fallback == nil then
            fallback = -1
        end

        local value = creature:getStorageValue(key, fallback)
        if value == nil then
            return fallback
        end
        return value
    end
end

-- Load all the necessary files to create the NPC system
dofile('data/npc/lib/revnpcsys/constants.lua')
dofile('data/npc/lib/revnpcsys/handler.lua')
dofile('data/npc/lib/revnpcsys/events.lua')
dofile('data/npc/lib/revnpcsys/focus.lua')
dofile('data/npc/lib/revnpcsys/shop.lua')
dofile('data/npc/lib/revnpcsys/talkqueue.lua')
dofile('data/npc/lib/revnpcsys/requirements.lua')
dofile('data/npc/lib/revnpcsys/modules.lua')
dofile('data/npc/lib/revnpcsys/voices.lua')

-- Compatibility: protocol 8.60 has no bank system, so getTotalMoney/removeTotalMoney
-- are aliases for getMoney/removeMoney.
if not Player.getTotalMoney then
    function Player:getTotalMoney() return self:getMoney() end
end
if not Player.removeTotalMoney then
    function Player:removeTotalMoney(amount) return self:removeMoney(amount) end
end
if not Player.sendInboxItems then
    function Player:sendInboxItems(items, containerId)
        -- Fallback: add items directly to player since inbox does not exist in 8.60
        for _, item in pairs(items) do
            self:addItem(item.item, item.count)
        end
    end
end

local BankNpcCompat = rawget(_G, "BankNpcCompat")
if not BankNpcCompat then
    BankNpcCompat = {
        topic = {},
        amount = {},
        targetName = {},
        exchange = {},
        handled = {},
    }
    _G.BankNpcCompat = BankNpcCompat
end

local BANK_TOPIC_NONE = 0
local BANK_TOPIC_DEPOSIT_AMOUNT = 1
local BANK_TOPIC_DEPOSIT_CONFIRM = 2
local BANK_TOPIC_WITHDRAW_AMOUNT = 3
local BANK_TOPIC_WITHDRAW_CONFIRM = 4
local BANK_TOPIC_TRANSFER_AMOUNT = 5
local BANK_TOPIC_TRANSFER_TARGET = 6
local BANK_TOPIC_TRANSFER_CONFIRM = 7
local BANK_TOPIC_EXCHANGE_GOLD_AMOUNT = 8
local BANK_TOPIC_EXCHANGE_GOLD_CONFIRM = 9
local BANK_TOPIC_EXCHANGE_PLATINUM_TYPE = 10
local BANK_TOPIC_EXCHANGE_PLATINUM_GOLD_AMOUNT = 11
local BANK_TOPIC_EXCHANGE_PLATINUM_GOLD_CONFIRM = 12
local BANK_TOPIC_EXCHANGE_PLATINUM_CRYSTAL_AMOUNT = 13
local BANK_TOPIC_EXCHANGE_PLATINUM_CRYSTAL_CONFIRM = 14
local BANK_TOPIC_EXCHANGE_CRYSTAL_AMOUNT = 15
local BANK_TOPIC_EXCHANGE_CRYSTAL_CONFIRM = 16

local function bankNpcSay(npcHandler, text, npc, creature)
    if npcHandler and npcHandler.say then
        npcHandler:say(text, npc, creature)
    end
end

local function bankNpcReset(playerId, npcHandler)
    BankNpcCompat.topic[playerId] = BANK_TOPIC_NONE
    BankNpcCompat.amount[playerId] = nil
    BankNpcCompat.targetName[playerId] = nil
    BankNpcCompat.exchange[playerId] = nil
    BankNpcCompat.handled[playerId] = nil

    if npcHandler and npcHandler.setTopic then
        npcHandler:setTopic(playerId, BANK_TOPIC_NONE)
    end
end

local function bankNpcSetTopic(playerId, topic, npcHandler)
    BankNpcCompat.topic[playerId] = topic
    if npcHandler and npcHandler.setTopic then
        npcHandler:setTopic(playerId, topic)
    end
end

local function bankNpcGetTopic(playerId, npcHandler)
    if npcHandler and npcHandler.getTopic then
        local topic = npcHandler:getTopic(playerId)
        if topic and topic ~= BANK_TOPIC_NONE then
            return topic
        end
    end
    return BankNpcCompat.topic[playerId] or BANK_TOPIC_NONE
end

local function bankNpcMarkHandled(playerId)
    BankNpcCompat.handled[playerId] = true
    return true
end

local function bankNpcNumber(message, command)
    if command then
        message = message:match("^" .. command .. "%s+(.+)$") or ""
    end
    local text = message:match("^%s*(%d+)%s*$")
    local number = text and math.tointeger(text)
    return number and number > 0 and number or nil
end

local function bankNpcGoldAmount(message, command)
    if command then
        message = message:match("^" .. command .. "%s+(.+)$") or ""
    end
    return parseBankAmount(message)
end

local function bankNpcValidAmount(amount)
    return parseBankAmount(amount) ~= nil
end

local function bankNpcIsYes(message)
    return msgcontains(message, "yes")
end

local function bankNpcIsNo(message)
    return msgcontains(message, "no")
end

local function bankNpcPlayerVocation(player)
    local vocation = player:getVocation()
    if type(vocation) == "number" then
        return vocation
    end
    if vocation and vocation.getId then
        return vocation:getId()
    end
    return VOCATION_NONE
end

local function bankNpcTransferTarget(name)
    if type(Player.getPlayerDatabaseInfo) ~= "function" then
        return nil
    end
    return Player.getPlayerDatabaseInfo(name)
end

local function bankNpcParseTransfer(message)
    local text = message:gsub("^%s+", ""):gsub("%s+$", "")
    text = text:gsub("^transfer%s+", "")

    local amount, target = text:match("^(%d+)%s+gold%s+to%s+(.+)$")
    if not amount then
        amount, target = text:match("^(%d+)%s+to%s+(.+)$")
    end
    if not amount then
        amount, target = text:match("^(%d+)%s+(.+)$")
    end

    if amount then
        target = target and target:gsub("^%s+", ""):gsub("%s+$", "")
        return parseBankAmount(amount), target
    end

    return nil, nil
end

function NpcBankGreetCallback(npc, creature)
    local player = Player(creature)
    if player then
        bankNpcReset(player:getId())
    end
    return true
end

function Npc:parseBank(message, npc, creature, npcHandler)
    local player = Player(creature)
    if not player then
        return false
    end

    message = message:lower()
    local playerId = player:getId()
    BankNpcCompat.handled[playerId] = nil

    local topic = bankNpcGetTopic(playerId, npcHandler)
    if bankNpcIsNo(message) and topic ~= BANK_TOPIC_NONE then
        bankNpcReset(playerId, npcHandler)
        bankNpcSay(npcHandler, "Ok then, not.", npc, creature)
        return bankNpcMarkHandled(playerId)
    end

    if topic == BANK_TOPIC_DEPOSIT_AMOUNT then
        local amount = msgcontains(message, "all") and player:getMoney() or bankNpcNumber(message)
        if not isValidMoney(amount) then
            bankNpcSay(npcHandler, "I'm sorry, but you can't deposit a negative amount of money or no money at all.", npc, creature)
            return bankNpcMarkHandled(playerId)
        end
        if player:getMoney() < amount then
            bankNpcReset(playerId, npcHandler)
            bankNpcSay(npcHandler, "You don't have enough money to deposit " .. amount .. " gold.", npc, creature)
            return bankNpcMarkHandled(playerId)
        end
        BankNpcCompat.amount[playerId] = amount
        bankNpcSetTopic(playerId, BANK_TOPIC_DEPOSIT_CONFIRM, npcHandler)
        bankNpcSay(npcHandler, "You want to deposit " .. amount .. " gold coins into your bank account?", npc, creature)
        return bankNpcMarkHandled(playerId)
    elseif topic == BANK_TOPIC_DEPOSIT_CONFIRM then
        if bankNpcIsYes(message) then
            local amount = BankNpcCompat.amount[playerId]
            if isValidMoney(amount) and player:depositMoney(amount) then
                bankNpcSay(npcHandler, "You have deposited " .. amount .. " gold coins into your bank account.", npc, creature)
            else
                bankNpcSay(npcHandler, "You don't have enough money to deposit that amount.", npc, creature)
            end
            bankNpcReset(playerId, npcHandler)
            return bankNpcMarkHandled(playerId)
        end
    elseif topic == BANK_TOPIC_WITHDRAW_AMOUNT then
        local amount = msgcontains(message, "all") and player:getBankBalance() or bankNpcGoldAmount(message)
        if not bankNpcValidAmount(amount) then
            bankNpcSay(npcHandler, "I'm sorry, but you can't withdraw a negative amount of money or no money at all.", npc, creature)
            return bankNpcMarkHandled(playerId)
        end
        if not player:hasBankBalance(amount) then
            bankNpcReset(playerId, npcHandler)
            bankNpcSay(npcHandler, "You don't have enough money to withdraw " .. amount .. " gold.", npc, creature)
            return bankNpcMarkHandled(playerId)
        end
        if not player:canCarryMoney(amount) then
            bankNpcReset(playerId, npcHandler)
            bankNpcSay(npcHandler, "You can't carry that much money.", npc, creature)
            return bankNpcMarkHandled(playerId)
        end
        BankNpcCompat.amount[playerId] = amount
        bankNpcSetTopic(playerId, BANK_TOPIC_WITHDRAW_CONFIRM, npcHandler)
        bankNpcSay(npcHandler, "You want to withdraw " .. amount .. " gold coins from your bank account?", npc, creature)
        return bankNpcMarkHandled(playerId)
    elseif topic == BANK_TOPIC_WITHDRAW_CONFIRM then
        if bankNpcIsYes(message) then
            local amount = BankNpcCompat.amount[playerId]
            if bankNpcValidAmount(amount) and player:withdrawMoney(amount) then
                bankNpcSay(npcHandler, "You have withdrawn " .. amount .. " gold coins from your bank account.", npc, creature)
            else
                bankNpcSay(npcHandler, "You don't have enough money to withdraw that amount.", npc, creature)
            end
            bankNpcReset(playerId, npcHandler)
            return bankNpcMarkHandled(playerId)
        end
    elseif topic == BANK_TOPIC_TRANSFER_AMOUNT then
        local amount, target = bankNpcParseTransfer(message)
        amount = amount or bankNpcGoldAmount(message)
        if not bankNpcValidAmount(amount) then
            bankNpcSay(npcHandler, "You can't transfer a negative amount of money or no money at all.", npc, creature)
            return bankNpcMarkHandled(playerId)
        end
        if not player:hasBankBalance(amount) then
            bankNpcReset(playerId, npcHandler)
            bankNpcSay(npcHandler, "You don't have enough money to transfer " .. amount .. " gold coins.", npc, creature)
            return bankNpcMarkHandled(playerId)
        end
        BankNpcCompat.amount[playerId] = amount
        if target and target ~= "" then
            BankNpcCompat.targetName[playerId] = target
            bankNpcSetTopic(playerId, BANK_TOPIC_TRANSFER_CONFIRM, npcHandler)
            bankNpcSay(npcHandler, "You want to transfer money to " .. target .. " in the amount of " .. amount .. " gold coins?", npc, creature)
        else
            bankNpcSetTopic(playerId, BANK_TOPIC_TRANSFER_TARGET, npcHandler)
            bankNpcSay(npcHandler, "Who would you like to transfer " .. amount .. " gold coins to?", npc, creature)
        end
        return bankNpcMarkHandled(playerId)
    elseif topic == BANK_TOPIC_TRANSFER_TARGET then
        local target = message:gsub("^%s+", ""):gsub("%s+$", "")
        if target == "" then
            bankNpcSay(npcHandler, "Please tell me the name of the player.", npc, creature)
            return bankNpcMarkHandled(playerId)
        end
        BankNpcCompat.targetName[playerId] = target
        bankNpcSetTopic(playerId, BANK_TOPIC_TRANSFER_CONFIRM, npcHandler)
        bankNpcSay(npcHandler, "You want to transfer money to " .. target .. " in the amount of " .. BankNpcCompat.amount[playerId] .. " gold coins?", npc, creature)
        return bankNpcMarkHandled(playerId)
    elseif topic == BANK_TOPIC_TRANSFER_CONFIRM then
        if bankNpcIsYes(message) then
            local amount = BankNpcCompat.amount[playerId]
            local targetName = BankNpcCompat.targetName[playerId]
            local receiver = bankNpcTransferTarget(targetName)
            if not receiver then
                bankNpcSay(npcHandler, "There is no one named like " .. targetName .. ".", npc, creature)
            elseif receiver.guid == player:getGuid() then
                bankNpcSay(npcHandler, "You can't transfer money to yourself.", npc, creature)
            elseif receiver.vocation == VOCATION_NONE or bankNpcPlayerVocation(player) == VOCATION_NONE then
                bankNpcSay(npcHandler, "You can't transfer money to or from a player without a vocation.", npc, creature)
            elseif not bankNpcValidAmount(amount) or not player:hasBankBalance(amount) then
                bankNpcSay(npcHandler, "You don't have enough money to transfer " .. amount .. " gold coins to " .. targetName .. ".", npc, creature)
            elseif player:transferMoneyTo(receiver, amount) then
                bankNpcSay(npcHandler, "You have transferred " .. amount .. " gold coins to " .. receiver.name .. ".", npc, creature)
            else
                bankNpcSay(npcHandler, "The transfer could not be completed.", npc, creature)
            end
            bankNpcReset(playerId, npcHandler)
            return bankNpcMarkHandled(playerId)
        end
    elseif topic == BANK_TOPIC_EXCHANGE_GOLD_AMOUNT then
        local amount = bankNpcNumber(message)
        if not isValidMoney(amount) then
            bankNpcSay(npcHandler, "I'm sorry, but you can't change a negative amount of money or no money at all.", npc, creature)
            return bankNpcMarkHandled(playerId)
        end
        BankNpcCompat.amount[playerId] = amount
        bankNpcSetTopic(playerId, BANK_TOPIC_EXCHANGE_GOLD_CONFIRM, npcHandler)
        bankNpcSay(npcHandler, "You want to change " .. (amount * 100) .. " gold coins into " .. amount .. " platinum coins?", npc, creature)
        return bankNpcMarkHandled(playerId)
    elseif topic == BANK_TOPIC_EXCHANGE_GOLD_CONFIRM then
        if bankNpcIsYes(message) then
            local amount = BankNpcCompat.amount[playerId]
            if isValidMoney(amount) and player:removeItem(ITEM_GOLD_COIN, amount * 100) then
                player:addItem(ITEM_PLATINUM_COIN, amount)
                bankNpcSay(npcHandler, "You have changed " .. (amount * 100) .. " gold coins into " .. amount .. " platinum coins.", npc, creature)
            else
                bankNpcSay(npcHandler, "You don't have enough gold coins.", npc, creature)
            end
            bankNpcReset(playerId, npcHandler)
            return bankNpcMarkHandled(playerId)
        end
    elseif topic == BANK_TOPIC_EXCHANGE_PLATINUM_TYPE then
        if msgcontains(message, "gold") then
            BankNpcCompat.exchange[playerId] = "platinum-gold"
            bankNpcSetTopic(playerId, BANK_TOPIC_EXCHANGE_PLATINUM_GOLD_AMOUNT, npcHandler)
            bankNpcSay(npcHandler, "How many gold coins would you like to get?", npc, creature)
            return bankNpcMarkHandled(playerId)
        elseif msgcontains(message, "crystal") then
            BankNpcCompat.exchange[playerId] = "platinum-crystal"
            bankNpcSetTopic(playerId, BANK_TOPIC_EXCHANGE_PLATINUM_CRYSTAL_AMOUNT, npcHandler)
            bankNpcSay(npcHandler, "How many crystal coins would you like to get?", npc, creature)
            return bankNpcMarkHandled(playerId)
        end
    elseif topic == BANK_TOPIC_EXCHANGE_PLATINUM_GOLD_AMOUNT then
        local amount = bankNpcNumber(message)
        if not isValidMoney(amount) then
            bankNpcSay(npcHandler, "I'm sorry, but you can't change a negative amount of money or no money at all.", npc, creature)
            return bankNpcMarkHandled(playerId)
        end
        BankNpcCompat.amount[playerId] = amount
        bankNpcSetTopic(playerId, BANK_TOPIC_EXCHANGE_PLATINUM_GOLD_CONFIRM, npcHandler)
        bankNpcSay(npcHandler, "You want to change " .. math.floor(amount / 100) .. " platinum coins into " .. amount .. " gold coins?", npc, creature)
        return bankNpcMarkHandled(playerId)
    elseif topic == BANK_TOPIC_EXCHANGE_PLATINUM_GOLD_CONFIRM then
        if bankNpcIsYes(message) then
            local amount = BankNpcCompat.amount[playerId]
            local platinum = math.floor(amount / 100)
            if isValidMoney(amount) and amount % 100 == 0 and player:removeItem(ITEM_PLATINUM_COIN, platinum) then
                player:addItem(ITEM_GOLD_COIN, amount)
                bankNpcSay(npcHandler, "You have changed " .. platinum .. " platinum coins into " .. amount .. " gold coins.", npc, creature)
            else
                bankNpcSay(npcHandler, "You don't have enough platinum coins, or the gold amount is not divisible by 100.", npc, creature)
            end
            bankNpcReset(playerId, npcHandler)
            return bankNpcMarkHandled(playerId)
        end
    elseif topic == BANK_TOPIC_EXCHANGE_PLATINUM_CRYSTAL_AMOUNT then
        local amount = bankNpcNumber(message)
        if not isValidMoney(amount) then
            bankNpcSay(npcHandler, "I'm sorry, but you can't change a negative amount of money or no money at all.", npc, creature)
            return bankNpcMarkHandled(playerId)
        end
        BankNpcCompat.amount[playerId] = amount
        bankNpcSetTopic(playerId, BANK_TOPIC_EXCHANGE_PLATINUM_CRYSTAL_CONFIRM, npcHandler)
        bankNpcSay(npcHandler, "You want to change " .. (amount * 100) .. " platinum coins into " .. amount .. " crystal coins?", npc, creature)
        return bankNpcMarkHandled(playerId)
    elseif topic == BANK_TOPIC_EXCHANGE_PLATINUM_CRYSTAL_CONFIRM then
        if bankNpcIsYes(message) then
            local amount = BankNpcCompat.amount[playerId]
            if isValidMoney(amount) and player:removeItem(ITEM_PLATINUM_COIN, amount * 100) then
                player:addItem(ITEM_CRYSTAL_COIN, amount)
                bankNpcSay(npcHandler, "You have changed " .. (amount * 100) .. " platinum coins into " .. amount .. " crystal coins.", npc, creature)
            else
                bankNpcSay(npcHandler, "You don't have enough platinum coins.", npc, creature)
            end
            bankNpcReset(playerId, npcHandler)
            return bankNpcMarkHandled(playerId)
        end
    elseif topic == BANK_TOPIC_EXCHANGE_CRYSTAL_AMOUNT then
        local amount = bankNpcNumber(message)
        if not isValidMoney(amount) then
            bankNpcSay(npcHandler, "I'm sorry, but you can't change a negative amount of money or no money at all.", npc, creature)
            return bankNpcMarkHandled(playerId)
        end
        BankNpcCompat.amount[playerId] = amount
        bankNpcSetTopic(playerId, BANK_TOPIC_EXCHANGE_CRYSTAL_CONFIRM, npcHandler)
        bankNpcSay(npcHandler, "You want to change " .. math.floor(amount / 100) .. " crystal coins into " .. amount .. " platinum coins?", npc, creature)
        return bankNpcMarkHandled(playerId)
    elseif topic == BANK_TOPIC_EXCHANGE_CRYSTAL_CONFIRM then
        if bankNpcIsYes(message) then
            local amount = BankNpcCompat.amount[playerId]
            local crystal = math.floor(amount / 100)
            if isValidMoney(amount) and amount % 100 == 0 and player:removeItem(ITEM_CRYSTAL_COIN, crystal) then
                player:addItem(ITEM_PLATINUM_COIN, amount)
                bankNpcSay(npcHandler, "You have changed " .. crystal .. " crystal coins into " .. amount .. " platinum coins.", npc, creature)
            else
                bankNpcSay(npcHandler, "You don't have enough crystal coins, or the platinum amount is not divisible by 100.", npc, creature)
            end
            bankNpcReset(playerId, npcHandler)
            return bankNpcMarkHandled(playerId)
        end
    end

    if msgcontains(message, "balance") then
        bankNpcSay(npcHandler, "Your account balance is " .. player:getBankBalance() .. " gold.", npc, creature)
        return bankNpcMarkHandled(playerId)
    elseif msgcontains(message, "deposit") then
        local amount = msgcontains(message, "all") and player:getMoney() or bankNpcNumber(message, "deposit")
        if isValidMoney(amount) then
            if player:getMoney() < amount then
                bankNpcSay(npcHandler, "You don't have enough money to deposit " .. amount .. " gold.", npc, creature)
                return bankNpcMarkHandled(playerId)
            end
            BankNpcCompat.amount[playerId] = amount
            bankNpcSetTopic(playerId, BANK_TOPIC_DEPOSIT_CONFIRM, npcHandler)
            bankNpcSay(npcHandler, "You want to deposit " .. amount .. " gold coins into your bank account?", npc, creature)
        else
            bankNpcSetTopic(playerId, BANK_TOPIC_DEPOSIT_AMOUNT, npcHandler)
            bankNpcSay(npcHandler, "How much money would you like to deposit?", npc, creature)
        end
        return bankNpcMarkHandled(playerId)
    elseif msgcontains(message, "withdraw") then
        local amount = msgcontains(message, "all") and player:getBankBalance() or bankNpcGoldAmount(message, "withdraw")
        if bankNpcValidAmount(amount) then
            if not player:hasBankBalance(amount) then
                bankNpcSay(npcHandler, "You don't have enough money to withdraw " .. amount .. " gold.", npc, creature)
                return bankNpcMarkHandled(playerId)
            end
            if not player:canCarryMoney(amount) then
                bankNpcSay(npcHandler, "You can't carry that much money.", npc, creature)
                return bankNpcMarkHandled(playerId)
            end
            BankNpcCompat.amount[playerId] = amount
            bankNpcSetTopic(playerId, BANK_TOPIC_WITHDRAW_CONFIRM, npcHandler)
            bankNpcSay(npcHandler, "You want to withdraw " .. amount .. " gold coins from your bank account?", npc, creature)
        else
            bankNpcSetTopic(playerId, BANK_TOPIC_WITHDRAW_AMOUNT, npcHandler)
            bankNpcSay(npcHandler, "How much money would you like to withdraw?", npc, creature)
        end
        return bankNpcMarkHandled(playerId)
    elseif msgcontains(message, "transfer") then
        local amount, target = bankNpcParseTransfer(message)
        if bankNpcValidAmount(amount) then
            if not player:hasBankBalance(amount) then
                bankNpcSay(npcHandler, "You don't have enough money to transfer " .. amount .. " gold coins.", npc, creature)
                return bankNpcMarkHandled(playerId)
            end
            BankNpcCompat.amount[playerId] = amount
            if target and target ~= "" then
                BankNpcCompat.targetName[playerId] = target
                bankNpcSetTopic(playerId, BANK_TOPIC_TRANSFER_CONFIRM, npcHandler)
                bankNpcSay(npcHandler, "You want to transfer money to " .. target .. " in the amount of " .. amount .. " gold coins?", npc, creature)
            else
                bankNpcSetTopic(playerId, BANK_TOPIC_TRANSFER_TARGET, npcHandler)
                bankNpcSay(npcHandler, "Who would you like to transfer " .. amount .. " gold coins to?", npc, creature)
            end
        else
            bankNpcSetTopic(playerId, BANK_TOPIC_TRANSFER_AMOUNT, npcHandler)
            bankNpcSay(npcHandler, "You want to transfer money to another player? Please tell me the amount and the name of the player.", npc, creature)
        end
        return bankNpcMarkHandled(playerId)
    elseif msgcontains(message, "change") and msgcontains(message, "gold") then
        bankNpcSetTopic(playerId, BANK_TOPIC_EXCHANGE_GOLD_AMOUNT, npcHandler)
        bankNpcSay(npcHandler, "How many platinum coins would you like to get?", npc, creature)
        return bankNpcMarkHandled(playerId)
    elseif msgcontains(message, "change") and msgcontains(message, "platinum") then
        bankNpcSetTopic(playerId, BANK_TOPIC_EXCHANGE_PLATINUM_TYPE, npcHandler)
        bankNpcSay(npcHandler, "Would you like to change your platinum coins into gold or crystal coins?", npc, creature)
        return bankNpcMarkHandled(playerId)
    elseif msgcontains(message, "change") and msgcontains(message, "crystal") then
        bankNpcSetTopic(playerId, BANK_TOPIC_EXCHANGE_CRYSTAL_AMOUNT, npcHandler)
        bankNpcSay(npcHandler, "How many platinum coins would you like to get?", npc, creature)
        return bankNpcMarkHandled(playerId)
    elseif msgcontains(message, "change") then
        bankNpcSay(npcHandler, "Would you like to change gold coins, platinum coins or crystal coins?", npc, creature)
        return bankNpcMarkHandled(playerId)
    end

    return false
end

function Npc:parseGuildBank(message, npc, creature, playerId, npcHandler)
    if BankNpcCompat.handled[playerId] then
        return true
    end

    message = message:lower()
    if msgcontains(message, "guild bank") or msgcontains(message, "guild balance") then
        bankNpcSay(npcHandler, "Guild banking is handled by guild bankers.", npc, creature)
        return bankNpcMarkHandled(playerId)
    end

    return false
end

function Npc:parseBankMessages(message, npc, creature, npcHandler)
    local player = Player(creature)
    if not player then
        return false
    end

    local playerId = player:getId()
    if BankNpcCompat.handled[playerId] then
        return true
    end

    message = message:lower()
    if msgcontains(message, "bank account") then
        bankNpcSay(npcHandler, "Would you like to know more about the basic functions of your bank account, the advanced functions, or do you need to check your balance, deposit, withdraw, transfer or change money?", npc, creature)
        return bankNpcMarkHandled(playerId)
    elseif msgcontains(message, "basic") or msgcontains(message, "job") then
        bankNpcSay(npcHandler, "I can change money for you and help you with your bank account.", npc, creature)
        return bankNpcMarkHandled(playerId)
    elseif msgcontains(message, "advanced") then
        bankNpcSay(npcHandler, "Your bank account can be used by other systems such as houses or market features when they are enabled.", npc, creature)
        return bankNpcMarkHandled(playerId)
    end

    return false
end

-- Replaces tags in a string with corresponding values.
---@param params table<string, number|string|table<string|number, string|number>> The parameters to replace the tags with.
---@return string stringLib The string with the tags replaced.
function string.replaceTags(string, params)
    local ret = string
    for _, handler in pairs(MESSAGE_TAGS) do
        ret = ret:gsub(handler.tag, handler.func(params))
    end
    return ret
end

-- Uses the correct operator on storage values, depending on string.
---@param player Player The player to check the storage value for.
---@param storage table<string, string> The storage value to check.
---@return boolean The result of the storage value check.
function checkStorageValueWithOperator(player, storage)
    local storageValue = RevNpcSysGetStorageValue(player, storage.key, -1)

    if storage.operator == "==" then
        return storageValue == storage.value
    elseif storage.operator == "~=" then
        return storageValue ~= storage.value
    elseif storage.operator == "<" then
        if storage.value2 and storage.operator2 == ">" then
            return storageValue < storage.value and storageValue > storage.value2
        elseif storage.value2 and storage.operator2 == ">=" then
            return storageValue < storage.value and storageValue >= storage.value2
        end
        return storageValue < storage.value
    elseif storage.operator == ">" then
        if storage.value2 and storage.operator2 == "<" then
            return storageValue > storage.value and storageValue < storage.value2
        elseif storage.value2 and storage.operator2 == "<=" then
            return storageValue > storage.value and storageValue <= storage.value2
        end
        return storageValue > storage.value
    elseif storage.operator == "<=" then
        if storage.value2 and storage.operator2 == ">" then
            return storageValue <= storage.value and storageValue > storage.value2
        elseif storage.value2 and storage.operator2 == ">=" then
            return storageValue <= storage.value and storageValue >= storage.value2
        end
        return storageValue <= storage.value
    elseif storage.operator == ">=" then
        if storage.value2 and storage.operator2 == "<" then
            return storageValue >= storage.value and storageValue < storage.value2
        elseif storage.value2 and storage.operator2 == "<=" then
            return storageValue >= storage.value and storageValue <= storage.value2
        end
        return storageValue >= storage.value
    end
    print("[Warning - checkStorageValueWithOperator] operator: ".. storage.operator .." does not exist.\n".. debug.getinfo(2).source:match("@?(.*)"))
    return false
end

-- Uses the correct operator on level, depending on string.
---@param player Player The player to check the storage value for.
---@param level number The level to check.
---@param operator string The operator to use for the check.
---@return boolean The result of the storage value check.
function checkLevelWithOperator(player, level, operator)
    if operator == "==" then
        return player:getLevel() == level
    elseif operator == "~=" then
        return player:getLevel() ~= level
    elseif operator == "<" then
        return player:getLevel() < level
    elseif operator == ">" then
        return player:getLevel() > level
    elseif operator == "<=" then
        return player:getLevel() <= level
    elseif operator == ">=" then
        return player:getLevel() >= level
    end
    print("[Warning - checkLevelWithOperator] operator: ".. operator .." does not exist.\n".. debug.getinfo(2).source:match("@?(.*)"))
    return false
end

-- This function assigns event handlers for the NPC's appearance, disappearance, thinking, and interaction with players.
function NpcType:defaultBehavior()
    local function resolveNpcContext(a, b)
        if b ~= nil then
            return a, b
        end
        return Npc(getNpcCid()), a
    end

    -- The onAppear function is called when the NPC/Creature appears.
    self.onAppear = function(a, b)
        local npc, creature = resolveNpcContext(a, b)
        NpcEvents.onAppear(npc, creature)
        if self.onAppearCallback then
            self.onAppearCallback(npc, creature)
        end
    end
    -- The onDisappear function is called when the NPC/Creature disappears.
    self.onDisappear = function(a, b)
        local npc, creature = resolveNpcContext(a, b)
        NpcEvents.onDisappear(npc, creature)
        if self.onDisappearCallback then
            self.onDisappearCallback(npc, creature)
        end
    end
    -- The onThink function is called when the NPC thinks.
    self.onThink = function(a, b)
        local npc = Npc(getNpcCid())
        local interval = nil
        if b ~= nil then
            npc = a
            interval = b
        elseif a ~= nil then
            interval = a
        end

        NpcEvents.onThink(npc)
        if self.onThinkCallback then
            self.onThinkCallback(npc, interval)
        end
        return true
    end
    -- The onSay function is called when a player says something to the NPC.
    self.onSay = function(a, b, c, d)
        local npc = Npc(getNpcCid())
        local creature, messageType, message = a, b, c
        if d ~= nil then
            npc = a
            creature = b
            messageType = c
            message = d
        end

        NpcEvents.onSay(npc, creature, messageType, message)
        if self.onSayCallback then
            self.onSayCallback(npc, creature, messageType, message)
        end
    end
    -- The onMove function is called when the NPC moves.
    self.onMove = function(a, b, c, d)
        local npc = Npc(getNpcCid())
        local oldPos, newPos = b, c
        if d ~= nil then
            npc = a
            oldPos = c
            newPos = d
        end

        NpcEvents.onMove(npc, oldPos, newPos)
        if self.onMoveCallback then
            self.onMoveCallback(npc, oldPos, newPos)
        end
    end
    -- The onPlayerCloseChannel function is called when a player closes the channel with the NPC.
    self.onPlayerCloseChannel = function(a, b)
        local npc, creature = resolveNpcContext(a, b)
        NpcEvents.onPlayerCloseChannel(npc, creature)
        if self.onPlayerCloseChannelCallback then
            self.onPlayerCloseChannelCallback(npc, creature)
        end
    end
    -- The onPlayerEndTrade function is called when a player ends the trade with the NPC.
    self.onPlayerEndTrade = function(a, b)
        local npc, creature = resolveNpcContext(a, b)
        NpcEvents.onPlayerEndTrade(npc, creature)
        if self.onPlayerEndTradeCallback then
            self.onPlayerEndTradeCallback(npc, creature)
        end
    end
end
