local loginMessage = CreatureEvent("loginMessage")

function loginMessage.onLogin(player)
	-- O painel Astra usa opcode estendido. Registrar aqui, no login principal
	-- que sempre e executado, garante que a rota do Auto Loot exista antes de
	-- o cliente enviar a primeira busca.
	player:registerEvent("ExtendedOpcode")
	-- O Astra so permite enviar opcodes estendidos depois de receber o primeiro
	-- opcode do servidor. Este pacote de inicializacao libera o canal antes de
	-- o usuario digitar na busca do Auto Loot.
	player:sendExtendedOpcode(228, "ready")
    local rewardChest = player:getRewardChest()
    local rewardContainerCount = 0
    for _, item in ipairs(rewardChest:getItems()) do
        if item:getId() == ITEM_REWARD_CONTAINER then
            rewardContainerCount = rewardContainerCount + 1
        end
    end
    if rewardContainerCount > 0 then
        local rewards = rewardContainerCount == 1 and "1 recompensa" or ("%d recompensas"):format(rewardContainerCount)
        player:sendTextMessage(MESSAGE_STATUS_DEFAULT, ("Você tem %s no baú de recompensas."):format(rewards))
    end

    local serverName = configManager.getString(configKeys.SERVER_NAME)
    local lastLogin = player:getLastLoginSaved()
    local loginStr = ("Boas-vindas ao %s! Escolha seu traje para começar."):format(serverName)
    if lastLogin <= 0 then
        player:sendOutfitWindow()
    else
        local date = os.date("!%d/%m/%Y às %H:%M:%S", lastLogin - 3 * 60 * 60)
        loginStr = ("Seu último acesso ao %s foi em %s, no horário de Brasília."):format(serverName, date)
    end
    player:sendTextMessage(MESSAGE_STATUS_DEFAULT, loginStr)

    if player:isPremium() then
        player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE,
            "[Premium] Bônus ativos: +25% de XP de monstros e +10% de Pó recebido. " ..
            "Por dia: uma troca gratuita adicional de Prey e uma missão extra no Passe de Batalha. " ..
            "Mais 10% de eficiência no treino com armas de treino e off-line, e mais 10% de vida e mana base.")
    end

    local vocation = player:getVocation()
    local promotion = vocation:getPromotion()
    if player:isPremium() then
        local value = player:getStorageValue(PlayerStorageKeys.promotion)
        if value and value == 1 then
            player:setVocation(promotion)
        end
    elseif not promotion then
        player:setVocation(vocation:getDemotion())
    end

    -- Update Experience Rate Stamina
    player:updateStamina()

    player:registerEvent("logoutMessage")

    player:openChannel(10)

	if configManager.getBoolean(RESET_SYSTEM_ENABLED) then
		if ResetBonusConfig then
			ResetBonusConfig.applyBonuses(player)
		end
	end

    if player:isTokenProtected() then
        player:setTokenLocked(true)
        player:popupFYI("=== PROTEÇÃO POR TOKEN ===\n\nSua conta está protegida por token.\n\nPara mover o personagem ou soltar itens, primeiro desbloqueie o acesso.\n\nUse !token <senha> para desbloquear.")
        player:sendTextMessage(MESSAGE_STATUS_CONSOLE_RED, "[Token] Acesso bloqueado. Use !token <senha> para desbloquear.")
    end

    player:sendTextMessage(MESSAGE_STATUS_DEFAULT, "[Montaria] Use Ctrl+M para montar ou desmontar.")

    return true
end
loginMessage:register()

local logoutMessage = CreatureEvent("logoutMessage")
function logoutMessage.onLogout(player)
    local playerId = player:getId()
    nextUseStaminaTime[playerId] = nil
    WorkbenchSessions.clearOwner(playerId, false)
    ImbuingWindow.close(player)
    if CipImbuingWindow then
        CipImbuingWindow.close(player, false)
    end
    if stopHarmonyFullLoop then
        stopHarmonyFullLoop(playerId)
    end
    return true
end
logoutMessage:register()
