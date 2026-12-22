local teleportToCreature = TalkAction("/goto")

function teleportToCreature.onSay(player, words, param)
    -- Verifica se o jogador tem permissão (acima de ACCOUNT_TYPE_GOD)
    if not player:getGroup():getAccess() or player:getAccountType() < ACCOUNT_TYPE_GOD then
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You do not have permission to use this command.")
        return true
    end

    -- Se não houver parâmetro, exibe mensagem de ajuda
    if param == "" then
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Command param required. Use: /goto <creature> or /goto <x>, <y>, <z> or /goto (x, y, z) or [X: x], [Y: y], [Z: z]")
        return false
    end

    -- Tenta encontrar uma criatura primeiro
    local target = Creature(param)
    if target then
        local pos = target:getPosition()
        player:teleportTo(pos)
        return false
    end

    -- Remove parênteses, colchetes e dois-pontos para parsing
    local cleanParam = param:gsub("[()\\[\\]:]", ""):gsub("%s+", "") -- Remove ( ), [ ], :, e espaços
    player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Debug: Cleaned param = " .. cleanParam)

    -- Tenta parsear coordenadas no formato x,y,z
    local x, y, z = cleanParam:match("(%d+),(%d+),(%d+)")
    if not (x and y and z) then
        -- Tenta parsear no formato XxYyZz (após remover [X: ], [Y: ], [Z: ])
        x = cleanParam:match("X(%d+)") or cleanParam:match("%d+") -- Pega o primeiro número após X ou o primeiro número
        y = cleanParam:match("Y(%d+)") or cleanParam:match("%d+,(%d+)") -- Pega o segundo número
        z = cleanParam:match("Z(%d+)") or cleanParam:match(",(%d+)$") -- Pega o terceiro número
    end

    -- Depuração dos valores extraídos
    player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Debug: x = " .. (x or "nil") .. ", y = " .. (y or "nil") .. ", z = " .. (z or "nil"))

    -- Converte para números e valida
    x, y, z = tonumber(x), tonumber(y), tonumber(z)
    if x and y and z then
        if x >= 0 and y >= 0 and z >= 0 and z <= 15 then -- Limita z entre 0 e 15
            local position = Position(x, y, z)
            player:teleportTo(position)
            player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Teleported to [" .. x .. ", " .. y .. ", " .. z .. "].")
        else
            player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Invalid coordinates. Z must be between 0 and 15.")
        end
    else
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Invalid format. Use: /goto <creature> or /goto <x>, <y>, <z> or /goto (x, y, z) or [X: x], [Y: y], [Z: z]")
    end

    return false
end

teleportToCreature:separator(" ")
teleportToCreature:register()