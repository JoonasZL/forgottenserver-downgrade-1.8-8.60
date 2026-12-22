local OPCODE_LANGUAGE = 1
local OPCODE_MEHAH_ID = 50
local OPCODE_VIP_ACTIVITY = 225
local STORAGE_MEHAH_CLIENT = 99999 -- Storage key to mark Mehah clients

-- Identificação apenas durante a sessão; não persiste ao trocar de cliente.
AstraClientSessions = AstraClientSessions or {}

local extendedOpcode = CreatureEvent("ExtendedOpcode")
function extendedOpcode.onExtendedOpcode(player, opcode, buffer)
    if opcode == OPCODE_LANGUAGE then
        -- language opcode received
    elseif opcode == OPCODE_MEHAH_ID then
        if buffer == "Mehah" then
            player:setStorageValue(STORAGE_MEHAH_CLIENT, 1)
        elseif buffer == "Astra" then
            AstraClientSessions[player:getId()] = true
        end
    elseif opcode == OPCODE_VIP_ACTIVITY then
        local requested = {}
        local count = 0
        for guid in buffer:gmatch("%d+") do
            count = count + 1
            if count > 200 then break end
            requested[tonumber(guid)] = true
        end
        local result = {}
        for _, online in ipairs(Game.getPlayers()) do
            if requested[online:getGuid()] then
                local activity
                if MiningSession and MiningSession.isMining(online) then
                    activity = "m"
                elseif onExerciseTraining and onExerciseTraining[online:getId()] then
                    activity = "e"
                end
                if activity then
                    result[#result + 1] = online:getGuid() .. ":" .. activity
                end
            end
        end
        player:sendExtendedOpcode(OPCODE_VIP_ACTIVITY, table.concat(result, ","))
	elseif BankSystem and opcode == BankSystem.OPCODE then
		-- O painel Astra nunca executa operacoes localmente: ele apenas solicita
		-- esta mesma rotina que atende o comando !bank.
		BankSystem.handleOpcode(player, buffer)
	elseif AutoLootSystem and opcode == AutoLootSystem.OPCODE then
		-- O proprio painel Astra se apresenta ao enviar seu primeiro opcode.
		-- Isto cobre a pequena janela entre o login e o marcador geral opcode 50,
		-- sem transformar o !autoloot dos clientes comuns em painel Astra.
		AstraClientSessions[player:getId()] = true
		AutoLootSystem.handleOpcode(player, buffer)
	elseif ExivaArrow and ExivaArrow.handleOpcode and ExivaArrow.handleOpcode(player, opcode, buffer) then
		-- O handler valida o opcode e a identificacao Astra antes de responder.
    end
    return true
end
extendedOpcode:register()

local login = CreatureEvent("ExtendedOpcodeLogin")
function login.onLogin(player)
	AstraClientSessions[player:getId()] = nil
    player:registerEvent("ExtendedOpcode")
    return true
end
login:register()

local logout = CreatureEvent("ExtendedOpcodeLogout")
function logout.onLogout(player)
	AstraClientSessions[player:getId()] = nil
	return true
end
logout:register()
