-- Ascension: valores do sistema. Liga/desliga em config.lua (ascensionSystemEnabled).
-- Lido uma vez ao iniciar o servidor; mudancas exigem reinicio.
-- ATENCAO: custos e itens abaixo sao valores de TESTE.

local day, hour = 24 * 60 * 60, 60 * 60

local ok, reason = Game.configureAscension({
	minLevel = 200,

	-- Custo de cada um dos 5 Perks, em ordem.
	soloCosts = {
		gold = {1000000, 5000000, 15000000, 40000000, 100000000},
		items = {25, 50, 100, 200, 400},
	},
	-- Custo POR MEMBRO da guild com nivel suficiente.
	guildCosts = {
		gold = {500000, 2500000, 7500000, 20000000, 50000000},
		items = {10, 25, 50, 100, 200},
	},

	-- Item pedido em cada slot: 3 gerais, dano por raca, dano elemental, protecao elemental.
	-- demonic essence, soul orb, gold ingot, blue gem, violet crystal shard, green crystal shard
	items = {6499, 5944, 9058, 3041, 16120, 16121},

	-- Porcentagem que cada Perk acrescenta (os cinco somam). Remova uma linha
	-- dos bonus gerais para que ela nunca seja sorteada.
	percent = {
		experience = {1, 1.5, 2, 2.5, 3},                 -- 10%
		loot = {1, 1.5, 2, 2.5, 3},                       -- 10%
		stamina = {2, 3, 4, 5, 6},                        -- 20% mais rapido
		exercise = {1, 1.5, 2, 2.5, 3},                   -- 10%
		lifeLeech = {0.1, 0.15, 0.2, 0.25, 0.3},          -- 1%
		manaLeech = {0.05, 0.08, 0.1, 0.12, 0.15},        -- 0.5%
		critical = {0.2, 0.3, 0.4, 0.5, 0.6},             -- 2% de chance
		skill = {1, 1.5, 2, 2.5, 3},                      -- 10%
		raceDamage = {0.5, 0.75, 1, 1.25, 1.5},           -- 5%
		elementDamage = {0.5, 0.75, 1, 1.25, 1.5},        -- 5%
		elementProtection = {0.5, 0.75, 1, 1.25, 1.5},    -- 5%
	},

	-- Troca Solo <-> Guild. A primeira escolha da temporada e gratis.
	switchGold = 10000000,
	switchCooldown = 4 * day,
	switchErasesSolo = false,

	-- Guild
	guildMinMembers = 5,
	guildJoinDelay = 1 * day, -- espera para receber os bonus ao entrar em outra guild

	-- Novo sorteio de um slot (apaga o progresso daquele slot). Limite 0 = sem limite.
	soloRerollGold = 5000000,
	soloRerollCooldown = 6 * hour,
	soloRerollLimit = 20,
	guildRerollGold = 25000000,
	guildRerollCooldown = 6 * hour,
	guildRerollLimit = 20,
})

if not ok and configManager.getBoolean(configKeys.ASCENSION_SYSTEM_ENABLED) then
	print("[Ascension] " .. reason)
end

-- /ascension                  mostra a temporada
-- /ascension open, dias, nome abre uma temporada agora
-- /ascension close            encerra a temporada atual (o historico fica no banco)
local command = TalkAction("/ascension")

function command.onSay(player, words, param)
	if not player:getGroup():getAccess() or player:getAccountType() < ACCOUNT_TYPE_GOD then
		return true
	end
	if not configManager.getBoolean(configKeys.ASCENSION_SYSTEM_ENABLED) then
		player:sendCancelMessage("Ascension is disabled in config.lua.")
		return false
	end

	local action, days, name = param:match("^(%a+)%s*,?%s*(%d*)%s*,?%s*(.-)%s*$")
	if action == "open" then
		days = tonumber(days) or 0
		local now = os.time()
		if days < 1 or days > 366 or name == "" or not Game.openAscensionSeason(name, now, now + days * day) then
			player:sendCancelMessage("Use: /ascension open, days, name. Seasons cannot overlap.")
			return false
		end
	elseif action == "close" then
		if not Game.closeAscensionSeason() then
			player:sendCancelMessage("There is no running season.")
			return false
		end
	end

	local id, startTime, endTime = Game.getAscensionSeason()
	if id then
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, ("Ascension season %d: %s to %s."):format(id,
			os.date("%Y-%m-%d %H:%M", startTime), os.date("%Y-%m-%d %H:%M", endTime)))
	else
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, "No Ascension season is open.")
	end
	return false
end

command:separator(" ")
command:register()
