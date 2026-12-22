local function checkBlood(position)
    local tile = Tile(position)
    if not tile then
        return
    end

    local items = tile:getItems()
    if not items or #items == 0 then
        return
    end

    for i = 1, #items do
        local item = items[i]
        -- remova tudo que NÃO é movível (como “blood/poças” e efeitos de cenário)
        if not item:isMovable() then
            item:remove()
        end
    end
end

local thornKnightDeath = CreatureEvent("ThornKnightDeath")

function thornKnightDeath.onDeath(creature, corpse, lasthitkiller, mostdamagekiller, lasthitunjustified, mostdamageunjustified)
    local targetMonster = creature:getMonster()
    if not targetMonster then
        return true
    end

    local name = targetMonster:getName():lower()
    local pos  = targetMonster:getPosition()

    if name == 'mounted thorn knight' then
        targetMonster:say('The thorn knight unmounts!', TALKTYPE_MONSTER_SAY)
        Game.createMonster('the shielded thorn knight', pos, true, true)
        Game.createMonster('thorn steed', pos, false, true)
        addEvent(checkBlood, 1, pos)
        return true

    elseif name == 'the shielded thorn knight' then
        Game.createMonster('the enraged thorn knight', pos, true, true)
        addEvent(checkBlood, 1, pos)
        return true
    end

    return true
end

thornKnightDeath:register()
