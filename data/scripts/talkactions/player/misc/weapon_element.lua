local PRICE = 1000000
local COOLDOWN = 10 * 60
local ATTRIBUTE = "chosen_weapon_element"

local elements = {
    fogo = COMBAT_FIREDAMAGE, fire = COMBAT_FIREDAMAGE,
    gelo = COMBAT_ICEDAMAGE, ice = COMBAT_ICEDAMAGE,
    terra = COMBAT_EARTHDAMAGE, earth = COMBAT_EARTHDAMAGE,
    energia = COMBAT_ENERGYDAMAGE, energy = COMBAT_ENERGYDAMAGE,
    morte = COMBAT_DEATHDAMAGE, death = COMBAT_DEATHDAMAGE
}

local elementNames = {
    [COMBAT_FIREDAMAGE] = "fogo / fire",
    [COMBAT_ICEDAMAGE] = "gelo / ice",
    [COMBAT_EARTHDAMAGE] = "terra / earth",
    [COMBAT_ENERGYDAMAGE] = "energia / energy",
    [COMBAT_DEATHDAMAGE] = "morte / death"
}

local allowedWeapons = {
    [WEAPON_SWORD] = true,
    [WEAPON_CLUB] = true,
    [WEAPON_AXE] = true,
    [WEAPON_FIST] = true,
    [WEAPON_DISTANCE] = true,
    [WEAPON_WAND] = true
}

local function getEquippedWeapon(player)
    local left = player:getSlotItem(CONST_SLOT_LEFT)
    local right = player:getSlotItem(CONST_SLOT_RIGHT)
    local leftValid = left and allowedWeapons[ItemType(left:getId()):getWeaponType()]
    local rightValid = right and allowedWeapons[ItemType(right:getId()):getWeaponType()]
    return leftValid and left or (rightValid and right or nil)
end

local talkaction = TalkAction("!elemento", "!element")
function talkaction.onSay(player, words, param)
    if not player:getGroup():getAccess() or player:getAccountType() < ACCOUNT_TYPE_GOD then
        player:sendCancelMessage("Este comando esta disponivel apenas para administradores.")
        return false
    end

    local elementName = param:lower():match("^%s*(%S+)%s*$")
    if elementName == "status" then
        local weapon = getEquippedWeapon(player)
        if not weapon or not allowedWeapons[ItemType(weapon:getId()):getWeaponType()] then
            player:sendCancelMessage("Equipe uma arma valida para consultar o elemento.")
            return false
        end
        local current = weapon:getCustomAttribute(ATTRIBUTE)
        local currentName = elementNames[current] or "original"
        local remaining = math.max(0, player:getStorageValue(PlayerStorageKeys.weaponElementCooldown) - os.time())
        player:sendTextMessage(MESSAGE_INFO_DESCR,
            string.format("%s: elemento %s. Próxima troca em %d minuto(s) e %d segundo(s).", weapon:getName(), currentName, math.floor(remaining / 60), remaining % 60))
        return false
    end
    local element = elementName and elements[elementName]
    if not element then
        player:sendCancelMessage("Use !elemento ou !element com fogo/fire, gelo/ice, terra/earth, energia/energy ou morte/death. Custo: 1KK gold. Espera: 10 minutos.")
        return false
    end

    local weapon = getEquippedWeapon(player)
    if not weapon then
        player:sendCancelMessage("Equipe uma arma valida para trocar o elemento.")
        return false
    end
    if not allowedWeapons[ItemType(weapon:getId()):getWeaponType()] then
        player:sendCancelMessage("O item selecionado não é uma arma compatível.")
        return false
    end
    if weapon:getCustomAttribute(ATTRIBUTE) == element then
        player:sendCancelMessage("Essa arma ja usa o elemento " .. elementNames[element] .. ". Nenhuma moeda de ouro foi cobrada.")
        return false
    end

    local now = os.time()
    local remaining = player:getStorageValue(PlayerStorageKeys.weaponElementCooldown) - now
    if remaining > 0 then
        player:sendCancelMessage(string.format("Aguarde %d minuto(s) e %d segundo(s) para trocar novamente.", math.floor(remaining / 60), remaining % 60))
        return false
    end
    if not player:removeTotalMoney(PRICE) then
        player:sendCancelMessage("Para trocar o elemento, você precisa de 1.000.000 de moedas de ouro na mochila ou no banco.")
        return false
    end

    weapon:setCustomAttribute(ATTRIBUTE, element)
    player:setStorageValue(PlayerStorageKeys.weaponElementCooldown, now + COOLDOWN)
    player:sendTextMessage(MESSAGE_INFO_DESCR,
        string.format("A arma %s agora causa dano do elemento %s. Foram cobrados 1.000.000 de gold. Nova troca em 10 minutos.", weapon:getName(), elementNames[element]))
    player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
    return false
end

talkaction:separator(" ")
talkaction:register()
