local debugMode = true -- Set to true to enable debug messages, false to disable

-- Function to print debug messages
local function debugPrint(message)
    if debugMode then
        print(message)
    end
end

function triggerMomentum(player)
    local item = player:getSlotItem(CONST_SLOT_HEAD)
    if not item then
        return false
    end

    local attributeName = "Momentum"
    local tier = item:getAttribute(ITEM_ATTRIBUTE_TIER) or 0
    local chance = (_G.activationChances[attributeName] and _G.activationChances[attributeName][tier] or 0) * 100
    if chance == 0 then
        return false
    end

    local randomChance = math.random() * 100
    debugPrint("Momentum chance: " .. chance)
    debugPrint("Random chance: " .. randomChance)

    if chance > 0 and randomChance < chance then
        debugPrint("Momentum was triggered.")
		player:getPosition():sendMagicEffect(CONST_ME_HOURGLASS)
        return true
    else
        debugPrint("Momentum activation failed due to random chance.")
        return false
    end
end

--[[function triggerMomentum(player)
    local item = player:getSlotItem(CONST_SLOT_HEAD)
    if not item then
        debugPrint("No item in head slot.")
        return false
    end

    local attributeName = "Momentum"
    local tier = item:getAttribute(ITEM_ATTRIBUTE_TIER) or 0
    local chance = (_G.activationChances[attributeName] and _G.activationChances[attributeName][tier] or 0) * 100
    if chance == 0 then
        debugPrint("Momentum chance is missing or not set.")
        return false
    end

    local randomChance = math.random() * 100
    debugPrint("Momentum chance: " .. chance)
    debugPrint("Random chance: " .. randomChance)

    if chance > 0 and randomChance < chance then
        local triggered = false
        
        -- List of conditions to check
        local conditions = {CONDITION_SPELLGROUPCOOLDOWN}
        
        for _, condType in ipairs(conditions) do
            local condition = player:getCondition(condType, CONDITIONID_DEFAULT)
            while condition do
                local type = condition:getType()
                local spellId = condition:getSubId() > 65535 and 0 or condition:getSubId()
                if spellId < 0 then
                    spellId = 0
                end
                local ticks = condition:getTicks()
                local newTicks = (ticks <= 2000) and 0 or ticks - 2000
                debugPrint("Condition type: " .. type .. ", spellId: " .. spellId .. ", ticks: " .. ticks .. ", newTicks: " .. newTicks)
                
                if type == CONDITION_SPELLGROUPCOOLDOWN then
                    condition:setTicks(newTicks)
                    player:sendSpellGroupCooldown(spellId, newTicks)
                    triggered = true
                end
                
                condition = condition:getNext() -- Move to next condition of the same type
            end
        end

        if triggered then
            player:getPosition():sendMagicEffect(240)
            debugPrint("Momentum was triggered.")
            return true
        else
            debugPrint("Momentum was not triggered.")
        end
    else
        debugPrint("Momentum activation failed due to random chance.")
    end

    return false
end]]

function clearCooldowns(player)
    debugPrint("Clearing cooldowns")
    
    -- List of conditions to clear
    local conditions = {CONDITION_SPELLCOOLDOWN, CONDITION_SPELLGROUPCOOLDOWN}
    
    for _, condType in ipairs(conditions) do
        local condition = player:getCondition(condType, CONDITIONID_DEFAULT)
        while condition do
            local type = condition:getType()
            local spellId = condition:getSubId() > 65535 and 0 or condition:getSubId()
            if spellId < 0 then
                spellId = 0
            end
            debugPrint("Condition type: " .. type .. ", spellId: " .. spellId)
            
            if type == CONDITION_SPELLCOOLDOWN or type == CONDITION_SPELLGROUPCOOLDOWN then
                condition:setTicks(0)
                if type == CONDITION_SPELLGROUPCOOLDOWN then
                    player:sendSpellGroupCooldown(spellId, 0)
                else
                    player:sendSpellCooldown(spellId, 0)
                end
            end
            
            condition = condition:getNext() -- Move to next condition of the same type
        end
    end
end
