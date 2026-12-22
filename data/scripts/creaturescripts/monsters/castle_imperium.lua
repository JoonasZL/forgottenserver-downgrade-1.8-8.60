local event = CreatureEvent("CastleImperium")

local PULSE_RANGE_X = 7
local PULSE_RANGE_Y = 5
local PULSE_DELAY = 5 -- segundos entre uma reação e outra do Emperium
local WAVE_STEP_DELAY = 140 -- milissegundos entre cada faixa da onda
local PULSE_EFFECT = CONST_ME_ENERGYAREA
local TARGET_EFFECT = CONST_ME_PURPLEENERGY
local lastPulseAt = {}

-- A onda e feita manualmente (sem Combat) para atravessar paredes. Cada faixa
-- e aplicada no instante em que chega ao sqm, portanto quem entrar na frente
-- dela tambem sera atingido e quem sair antes escapa daquela faixa.
local function affectWaveRing(center, ring)
    for x = -PULSE_RANGE_X, PULSE_RANGE_X do
        for y = -PULSE_RANGE_Y, PULSE_RANGE_Y do
            if math.max(math.abs(x), math.abs(y)) == ring then
                local position = Position(center.x + x, center.y + y, center.z)
                position:sendMagicEffect(PULSE_EFFECT)
                local tile = Tile(position)
                if tile then
                    for _, creature in ipairs(tile:getCreatures() or {}) do
                        if creature:isPlayer() and (not CastleWoe.isInsideArena or CastleWoe.isInsideArena(creature)) then
                            -- Nunca mata: um jogador com 1 de vida permanece com 1.
                            local health = creature:getHealth()
                            local healthLoss = health > 1 and math.min(math.floor(health * 0.70), health - 1) or 0
                            local manaLoss = math.floor(creature:getMana() * 0.70)
                            if healthLoss > 0 then creature:addHealth(-healthLoss) end
                            if manaLoss > 0 then creature:addMana(-manaLoss) end
                            if healthLoss > 0 or manaLoss > 0 then
                                position:sendMagicEffect(TARGET_EFFECT)
                            end
                        end
                    end
                end
            end
        end
    end
end

local function castEmperiumPulse(emperium)
    local now, id = os.time(), emperium:getId()
    if lastPulseAt[id] and now - lastPulseAt[id] < PULSE_DELAY then return false end
    lastPulseAt[id] = now

    local center = emperium:getPosition()
    local maxRing = math.max(PULSE_RANGE_X, PULSE_RANGE_Y)
    for ring = 0, maxRing do
        local waveCenter, waveRing = Position(center.x, center.y, center.z), ring
        addEvent(function()
            affectWaveRing(waveCenter, waveRing)
        end, ring * WAVE_STEP_DELAY)
    end
    return true
end

function event.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
    -- O Emperium nunca perde vida real. Cada hit válido vale exatamente um
    -- ponto para a guilda, seja causado por arma, rune ou magia.
    if CastleWoe then
        if not CastleWoe.isOpen() or not attacker or not attacker:isPlayer() then
            return 0, COMBAT_NONE, 0, COMBAT_NONE
        end
        local guild = attacker:getGuild()
        if not guild then
            attacker:sendTextMessage(MESSAGE_STATUS_CONSOLE_RED, "[Castle WOE] Você precisa estar em uma guilda para atacar o Emperium.")
            return 0, COMBAT_NONE, 0, COMBAT_NONE
        end
        local hit = math.abs(primaryDamage or 0) + math.abs(secondaryDamage or 0)
        if hit > 0 then
            if CastleWoe.recordHit(guild:getId()) then
                -- Cada acerto pontuavel recebe seu proprio +1 flutuante.
                -- A onda, por sua vez, continua com recarga global de 5 s.
                Game.sendAnimatedText("+1", attacker:getPosition(), TEXTCOLOR_YELLOW)
                -- O Emperium fica passivo enquanto nao recebe hit pontuavel.
                -- A recarga e global: varios atacantes nao aceleram a magia.
                castEmperiumPulse(creature)
            end
        end
        return 0, COMBAT_NONE, 0, COMBAT_NONE
    end

    if not creature or not attacker then
        return primaryDamage, primaryType, secondaryDamage, secondaryType
    end

    if not CASTLE_SYSTEM or not CASTLE_SYSTEM.WOE or not CASTLE_SYSTEM.WOE.IS_OPEN() then
        return 0, COMBAT_NONE, 0, COMBAT_NONE
    end

    if not attacker:isPlayer() or not attacker:getGuild() then
        return 0, COMBAT_NONE, 0, COMBAT_NONE
    end

    local guildId = attacker:getGuild():getId()

    if not CASTLE_SYSTEM.WOE.CAN_ATTACK(guildId) then
        attacker:sendTextMessage(MESSAGE_STATUS_CONSOLE_RED, "[Castle WOE] Sua guild está dominando o castelo e não pode atacar o Emperium!")
        return 0, COMBAT_NONE, 0, COMBAT_NONE
    end

    if not CASTLE_SYSTEM.WOE.CAN_TAKE_DAMAGE() then
        attacker:sendTextMessage(MESSAGE_STATUS_CONSOLE_RED, "[Castle WOE] O Emperium atingiu o limite de dano (80%)!")
        return 0, COMBAT_NONE, 0, COMBAT_NONE
    end

    local totalDamage = math.abs(primaryDamage) + math.abs(secondaryDamage)
    
    CASTLE_SYSTEM.WOE.CONTAB_GUILD_DAMAGE(guildId, totalDamage)

    local currentHealth = Game.getStorageValue(CASTLE_SYSTEM.CONFIG.WOE.STORAGES.DAMAGE)
    if currentHealth == -1 or not currentHealth then
        currentHealth = CASTLE_SYSTEM.CONFIG.WOE.EMPERIUM.MAX_HEALTH
        Game.setStorageValue(CASTLE_SYSTEM.CONFIG.WOE.STORAGES.DAMAGE, currentHealth)
    end
    
    local newHealth = math.max(0, currentHealth - totalDamage)
    Game.setStorageValue(CASTLE_SYSTEM.CONFIG.WOE.STORAGES.DAMAGE, newHealth)

    CASTLE_SYSTEM.WOE.UPDATE_CONTROL_TIME(guildId)
    
    local damagePercentage = CASTLE_SYSTEM.WOE.GET_EMPERIUM_STATUS()

    -- Mensagens individuais de dano removidas - apenas resumo final será exibido
    local guild = attacker:getGuild()

    if damagePercentage == 25 then
        Game.broadcastMessage(string.format("[Castle WOE] O Emperium recebeu 25%% de dano! Guild %s está dominando!", guild:getName()), MESSAGE_STATUS_WARNING)
    elseif damagePercentage == 50 then
        Game.broadcastMessage(string.format("[Castle WOE] O Emperium recebeu 50%% de dano! Guild %s está dominando!", guild:getName()), MESSAGE_STATUS_WARNING)
    elseif damagePercentage == 75 then
        Game.broadcastMessage(string.format("[Castle WOE] O Emperium recebeu 75%% de dano! Guild %s está dominando!", guild:getName()), MESSAGE_STATUS_WARNING)
    elseif damagePercentage >= 80 then
        local previousDominant = CASTLE_SYSTEM.WOE.GET_DOMINANT()
        
        -- Define a guild como dominante apenas quando conquista o Emperium (80% de dano)
        CASTLE_SYSTEM.WOE.SET_DOMINANT(guildId)
        
        if previousDominant > 0 and previousDominant ~= guildId then
            local previousGuild = Guild(previousDominant)
            local previousName = previousGuild and previousGuild:getName() or "Guild Desconhecida"
            Game.broadcastMessage(string.format("[Castle WOE] Guild %s derrotou %s e conquistou o Emperium!", guild:getName(), previousName), MESSAGE_STATUS_WARNING)
        else
            Game.broadcastMessage(string.format("[Castle WOE] Guild %s conquistou o Emperium!", guild:getName()), MESSAGE_STATUS_WARNING)
        end
        
        Game.broadcastMessage(string.format("[Castle WOE] Guild %s terá 30%% de bônus XP por 48 horas!", guild:getName()), MESSAGE_STATUS_WARNING)
        
        CASTLE_SYSTEM.DB.CLEAN_ALL_GUILDS("WOE")
        CASTLE_SYSTEM.DB.INSERT_NEW_GUILD(guildId, "WOE")

        local file = io.open(CASTLE_SYSTEM.CONFIG.WOE.DATA_PATH, "r")
        if file then
            local guildDamages = {}
            for line in file:lines() do
                local id, damage = line:match("(%d+):(%d+)")
                if id and damage then
                    table.insert(guildDamages, {id = tonumber(id), damage = tonumber(damage)})
                end
            end
            file:close()

            table.sort(guildDamages, function(a, b) return a.damage > b.damage end)
            Game.broadcastMessage("[Castle WOE] ?? RANKING FINAL DE DANO:", MESSAGE_STATUS_WARNING)
            for i, guildInfo in ipairs(guildDamages) do
                if i > 3 then break end
                local guildObj = Guild(guildInfo.id)
                if guildObj then
                    Game.broadcastMessage(string.format("[Castle WOE] %dº lugar - Guild %s: %d de dano", i, guildObj:getName(), guildInfo.damage), MESSAGE_STATUS_WARNING)
                end
            end
        end
    end

    return primaryDamage, primaryType, secondaryDamage, secondaryType
end

event:register()
