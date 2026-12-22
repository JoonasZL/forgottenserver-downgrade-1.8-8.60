local BLESS_PRICE = 100000
local BLESSINGS = {
    2, -- The Spiritual Shielding
    3, -- The Embrace of Tibia
    4, -- The Fire of the Suns
    5, -- The Spark of the Phoenix
    6  -- The Wisdom of Solitude
}

local talkaction = TalkAction("!bless", "/bless")
function talkaction.onSay(player, words, param)
    if not player then
        return false
    end

    local missingBlessings = 0

    for _, bless in ipairs(BLESSINGS) do
        if not player:hasBlessing(bless) then
            missingBlessings = missingBlessings + 1
        end
    end

    if missingBlessings == 0 then
        player:sendCancelMessage("You already have all 5 blessings!")
        return false
    end

    if not player:hasTotalMoney(BLESS_PRICE) then
        player:sendCancelMessage("You need " .. BLESS_PRICE .. " gold coins to buy all 5 blessings. (You're missing " .. missingBlessings .. " blessings)")
        return false
    end

    if player:removeTotalMoney(BLESS_PRICE) then
        for _, bless in ipairs(BLESSINGS) do
            player:addBlessing(bless)
        end
        player:sendTextMessage(MESSAGE_INFO_DESCR, "You received all 5 blessings for " .. BLESS_PRICE .. " gold coins.")
        player:getPosition():sendMagicEffect(CONST_ME_HOLYAREA)
    else
        player:sendCancelMessage("Error processing your purchase.")
    end

    return false
end

talkaction:register()
