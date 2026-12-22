local function getPotionConfig(itemId)
    local cfg = AMP_RESI.POTIONS_AMPLIFICATION[itemId]
    if cfg then
        return cfg, "Amplification"
    end

    cfg = AMP_RESI.POTIONS_RESILIENCE[itemId]
    if cfg then
        return cfg, "Resilience"
    end

    return nil, nil
end

local ampResiPotion = Action()

function ampResiPotion.onUse(player, item, fromPosition, target, toPosition, isHotkey)
    local cfg, groupName = getPotionConfig(item:getId())
    if not cfg then
        return false
    end

    local stacks, added, remaining = AMP_RESI.addStack(player, cfg.storage, cfg.maxIncrease, cfg.duration)
    if not added then
        local minutes = math.max(1, math.ceil((remaining or 0) / 60))
        player:sendTextMessage(MESSAGE_STATUS_SMALL, string.format("%s já está ativa. Tempo restante: %d minuto(s).", cfg.name, minutes))
        player:getPosition():sendMagicEffect(CONST_ME_POFF)
        return true
    end

    local percent = stacks * (cfg.percent or AMP_RESI.PERCENT_PER_STACK)
    player:sendTextMessage(MESSAGE_STATUS_SMALL, string.format("%s ativada: +%d%% de %s durante 60 minutos.", cfg.name, percent, groupName))
    player:say("Aaaah...", TALKTYPE_MONSTER_SAY)
    player:getPosition():sendMagicEffect(cfg.effect)

    if sendSupplyTracker then
        sendSupplyTracker(player, item)
    end

    -- Estas potions especiais são sempre consumíveis, independentemente
    -- da configuração de potions de vida/mana infinitas.
    item:remove(1)
    return true
end

for itemId in pairs(AMP_RESI.POTIONS_AMPLIFICATION) do
    ampResiPotion:id(itemId)
end

for itemId in pairs(AMP_RESI.POTIONS_RESILIENCE) do
    ampResiPotion:id(itemId)
end

ampResiPotion:register()
