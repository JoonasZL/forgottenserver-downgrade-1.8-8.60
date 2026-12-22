-- Defining tables in the global scope
_G.attributes = {
    Onslaught = {name = "Onslaught", effect = "FATAL!", itemType = "weapon"},
    Ruse = {name = "Ruse", effect = "Dodge", itemType = "armor"},
    Momentum = {name = "Momentum", effect = "Reduced Cooldown", itemType = "helmet"},
    Transcendence = {name = "Transcendence", effect = "Avatar", itemType = "legs"}
}

_G.activationChances = {
    Onslaught = {
        [1] = 0.005,  -- 0.50%
        [2] = 0.0105, -- 1.05%
        [3] = 0.017,  -- 1.70%
        [4] = 0.0245, -- 2.45%
        [5] = 0.033,  -- 3.30%
        [6] = 0.0425, -- 4.25%
        [7] = 0.053,  -- 5.30%
        [8] = 0.0645, -- 6.45%
        [9] = 0.077,  -- 7.70%
        [10] = 0.0905  -- 9.05%
    },
    Ruse = {
        [1] = 0.005,  -- 0.50%
        [2] = 0.0103, -- 1.03%
        [3] = 0.0162, -- 1.62%
        [4] = 0.0228, -- 2.28%
        [5] = 0.03,   -- 3.00%
        [6] = 0.0378, -- 3.78%
        [7] = 0.0462, -- 4.62%
        [8] = 0.0552, -- 5.52%
        [9] = 0.0648, -- 6.48%
        [10] = 0.0751 -- 7.51%
    },
    Momentum = {
        [1] = 0.0200,   -- 2.00%
        [2] = 0.0405, -- 4.05%
        [3] = 0.062,  -- 6.20%
        [4] = 0.0845, -- 8.45%
        [5] = 0.108,  -- 10.80%
        [6] = 0.1325, -- 13.25%
        [7] = 0.158,  -- 15.80%
        [8] = 0.1845, -- 18.45%
        [9] = 0.212,  -- 21.20%
        [10] = 0.2405 -- 24.05%
    },
    Transcendence = {
        [1] = 0.0013, -- 0.13%
        [2] = 0.0027, -- 0.27%
        [3] = 0.0044, -- 0.44%
        [4] = 0.0064, -- 0.64%
        [5] = 0.0086, -- 0.86%
        [6] = 0.0111, -- 1.11%
        [7] = 0.0138, -- 1.38%
        [8] = 0.0168, -- 1.68%
        [9] = 0.02,   -- 2.00%
        [10] = 0.0235 -- 2.35%
    }
}

-- Function to apply the attribute to the item
function applyAttribute(item, attributeName)
    local attribute = _G.attributes[attributeName]
    if not attribute then
        --print("Attribute not found: " .. attributeName)
        return false
    end

    local itemType = ItemType(item:getId())

    -- Verify the item type and apply the correct attribute
    local isCorrectType = false
    if attribute.itemType == "weapon" then
        isCorrectType = itemType:getWeaponType() ~= WEAPON_NONE
    elseif attribute.itemType == "armor" then
        isCorrectType = itemType:isArmor()
    elseif attribute.itemType == "helmet" then
        isCorrectType = itemType:isHelmet()
    elseif attribute.itemType == "legs" then
        isCorrectType = itemType:isLegs()
    end

    if isCorrectType then
        local tier = item:getAttribute(ITEM_ATTRIBUTE_TIER) or 0
        local activationChance = _G.activationChances[attributeName] and _G.activationChances[attributeName][tier] or 0

        item:setCustomAttribute(attributeName, attribute.name)
        item:setCustomAttribute(attribute.effect, attribute.effect)
        item:setCustomAttribute("ActivationChance", activationChance)

        --print("Applied  to item " .. item:getName())
        return true
    else
        --print("Item type does not match attribute type: " .. item:getName())
    end
    
    return false
end

-- Function to display the classification and tier of the item
function getClassificationTierDisplay(thing)
    local itemType = thing:getType()
    local classification = itemType:getClassification() or 0
    local tier = thing:getAttribute(ITEM_ATTRIBUTE_TIER) or 0
    local attribute = thing:getCustomAttribute("ActivationChance") or ""
    local attributeName = ""
    
    if itemType:isArmor() then
        attributeName = "Ruse"
    elseif itemType:isWeapon() then
        attributeName = "Onslaught"
    elseif itemType:isHelmet() then
        attributeName = "Momentum"
    elseif itemType:isLegs() then
        attributeName = "Transcendence"
    end
    
    local classificationDisplay
    if attribute ~= "" then
        local attribute = string.format("%.2f%%", tonumber(attribute) * 100)
        classificationDisplay = string.format(
            "Classification: %d Tier: %d (%s %s).",
            classification,
            tier,
			attribute ~= "" and "" .. attribute .. "%%" or "",
            attributeName
        )
    else
        classificationDisplay = string.format(
            "Classification: %d Tier: %d.",
            classification,
            tier
        )
    end
    
    --print("Classification display for " .. thing:getName() .. ": " .. classificationDisplay)
    return classificationDisplay
end