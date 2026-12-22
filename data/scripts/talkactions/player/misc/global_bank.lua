-- Banco global: a logica fica no servidor para que comandos e Astra tenham
-- exatamente as mesmas validacoes, independentemente de onde o jogador esteja.
BankSystem = BankSystem or {}

BankSystem.OPCODE = 227
BankSystem.COOLDOWN_MS = 1000
BankSystem.cooldowns = BankSystem.cooldowns or {}

local function validAmount(amount)
	amount = math.floor(tonumber(amount) or 0)
	return amount > 0 and amount <= 2147483647 and amount or nil
end

local function trim(text)
	return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function isOnCooldown(player)
	local now = os.mtime and os.mtime() or (os.time() * 1000)
	local key = player:getGuid()
	local nextUse = BankSystem.cooldowns[key] or 0
	if nextUse > now then
		return true
	end
	BankSystem.cooldowns[key] = now + BankSystem.COOLDOWN_MS
	return false
end

local function sendStatus(player, text, asOpcode)
	if asOpcode and player.sendExtendedOpcode then
		-- O protocolo do painel usa | como separador. Nunca deixe nome/mensagem
		-- enviados pelo jogador quebrarem a resposta.
		text = tostring(text or ""):gsub("[|\r\n]", " ")
		player:sendExtendedOpcode(BankSystem.OPCODE,
			-- A terceira coluna e a mesma carteira usada pela Store: tibia_coins.
			-- premium_points e um campo separado e nao representa os Astra Coins.
			string.format("state|%s|%s|%d|%s", player:getBankBalance(), player:getMoney(), player:getTibiaCoins(), text))
	end
end

local function notify(player, message, asOpcode)
	player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, "[Nu Bank] " .. message)
	sendStatus(player, message, asOpcode)
	return false
end

local function transfer(player, amount, targetName)
	local receiver = type(Player.getPlayerDatabaseInfo) == "function" and Player.getPlayerDatabaseInfo(targetName) or nil
	if not receiver then
		return false, "Jogador não encontrado."
	end
	if receiver.guid == player:getGuid() then
		return false, "Você não pode transferir moedas para si mesmo."
	end
	if receiver.vocation == VOCATION_NONE then
		return false, "O destinatario precisa possuir uma vocação."
	end
	if not player:hasBankBalance(amount) then
		return false, "Saldo insuficiente para esta transferencia."
	end
	if not player:transferMoneyTo(receiver, amount) then
		return false, "A transferência não pode ser concluída agora."
	end
	return true, string.format("Transferência de %s moedas de ouro para %s concluída.", amount, receiver.name)
end

local function transferStoreCoins(player, amount, targetName)
	local resultId = db.storeQuery("SELECT p.`account_id`, p.`name`, a.`tibia_coins` FROM `players` p INNER JOIN `accounts` a ON a.`id` = p.`account_id` WHERE p.`name` = " .. db.escapeString(targetName) .. " LIMIT 1")
	if not resultId then return false, "Jogador não encontrado." end
	local targetAccountId = result.getDataInt(resultId, "account_id")
	local storedTargetName = result.getDataString(resultId, "name")
	local targetCoins = result.getDataInt(resultId, "tibia_coins")
	result.free(resultId)
	if targetAccountId == player:getAccountId() then
		return false, "Você não pode transferir Astra Coins para a própria conta."
	end
	local coins = player:getTibiaCoins()
	if coins < amount then return false, "Astra Coins insuficientes." end

	-- Segue a mesma regra de transferencia da Game Store, inclusive para jogadores offline.
	player:setTibiaCoins(coins - amount)
	local targetPlayer = Player(storedTargetName)
	if targetPlayer then
		targetPlayer:setTibiaCoins(targetCoins + amount)
	elseif not db.query(string.format("UPDATE `accounts` SET `tibia_coins` = %d WHERE `id` = %d", targetCoins + amount, targetAccountId)) then
		player:setTibiaCoins(coins)
		return false, "A transferência de Astra Coins falhou. Tente novamente."
	end
	return true, string.format("Você transferiu %d Astra Coins para %s.", amount, storedTargetName)
end

function BankSystem.execute(player, rawCommand, asOpcode)
	if isOnCooldown(player) then
		return notify(player, "Aguarde 1 segundo antes de usar o banco novamente.", asOpcode)
	end

	local command = trim(rawCommand):lower()
	if command == "" or command == "balance" or command == "saldo" then
		return notify(player, string.format("Saldo bancário: %s moedas de ouro. Na mochila: %s moedas de ouro.", player:getBankBalance(), player:getMoney()), asOpcode)
	end

	if command == "help" or command == "ajuda" then
		return notify(player, "Use: !bank balance, !bank depositall, !bank deposit <quantia>, !bank withdraw <quantia>, !bank transfer <quantia>, <jogador>, !bank points ou !bank transferpoints <quantia>, <jogador>.", asOpcode)
	end

	if command == "points" or command == "premium" or command == "premium points" or command == "coins" or command == "astracoins" or command == "astra coins" then
		return notify(player, string.format("Sua conta possui %d Astra Coins (mesmo saldo exibido na Store).", player:getTibiaCoins()), asOpcode)
	end

	local pointsAmount, pointsTarget = command:match("^transferpoints%s+(%d+)%s*,%s*(.+)$")
	if not pointsAmount then pointsAmount, pointsTarget = command:match("^transferirpoints%s+(%d+)%s*,%s*(.+)$") end
	if not pointsAmount then pointsAmount, pointsTarget = command:match("^transfercoins%s+(%d+)%s*,%s*(.+)$") end
	if not pointsAmount then pointsAmount, pointsTarget = command:match("^transferirastracoins%s+(%d+)%s*,%s*(.+)$") end
	if pointsAmount then
		local amount = validAmount(pointsAmount)
		pointsTarget = trim(pointsTarget)
		if not amount or pointsTarget == "" then return notify(player, "Use: !bank transferpoints <quantia>, <jogador>.", asOpcode) end
		local _, message = transferStoreCoins(player, amount, pointsTarget)
		return notify(player, message, asOpcode)
	end

	if command == "depositall" or command == "deposit all" or command == "depositar tudo" then
		local amount = player:getMoney()
		if amount <= 0 then
			return notify(player, "Você não tem moedas de ouro na mochila para depositar.", asOpcode)
		end
		if not player:depositMoney(amount) then
			return notify(player, "Não foi possível depositar seu ouro agora.", asOpcode)
		end
		return notify(player, string.format("Foram depositados %d gold.", amount), asOpcode)
	end

	local depositAmount = command:match("^deposit%s+(%d+)$") or command:match("^depositar%s+(%d+)$")
	if depositAmount then
		local amount = validAmount(depositAmount)
		if not amount then return notify(player, "Informe uma quantia válida.", asOpcode) end
		if player:getMoney() < amount then return notify(player, "Você não possui essa quantia na mochila.", asOpcode) end
		if not player:depositMoney(amount) then return notify(player, "Não foi possível concluir o depósito.", asOpcode) end
		return notify(player, string.format("Foram depositados %d gold.", amount), asOpcode)
	end

	local withdrawAmount = command:match("^withdraw%s+(%d+)$") or command:match("^sacar%s+(%d+)$")
	if withdrawAmount then
		local amount = validAmount(withdrawAmount)
		if not amount then return notify(player, "Informe uma quantia válida.", asOpcode) end
		if not player:hasBankBalance(amount) then return notify(player, "Saldo insuficiente.", asOpcode) end
		if not player:canCarryMoney(amount) then return notify(player, "Você não tem espaço ou capacidade na mochila para sacar essa quantia.", asOpcode) end
		if not player:withdrawMoney(amount) then return notify(player, "Não foi possível concluir o saque.", asOpcode) end
		return notify(player, string.format("Foram sacados %d gold.", amount), asOpcode)
	end

	local transferAmount, targetName = command:match("^transfer%s+(%d+)%s*,%s*(.+)$")
	if not transferAmount then
		transferAmount, targetName = command:match("^transferir%s+(%d+)%s*,%s*(.+)$")
	end
	if transferAmount then
		local amount = parseBankAmount(transferAmount)
		if not amount then
			return notify(player, "Informe uma quantia válida.", asOpcode)
		end
		targetName = trim(targetName)
		if targetName == "" then return notify(player, "Use: !bank transfer <quantia>, <jogador>.", asOpcode) end
		local ok, message = transfer(player, amount, targetName)
		return notify(player, message, asOpcode)
	end

	return notify(player, "Comando inválido. Digite !bank help para ver as opções.", asOpcode)
end

function BankSystem.handleOpcode(player, buffer)
	local action, value, target = tostring(buffer or ""):match("^([%a]+):?([^|]*)|?(.*)$")
	action = (action or ""):lower()
	if action == "balance" or action == "refresh" then
		return BankSystem.execute(player, "balance", true)
	elseif action == "depositall" then
		return BankSystem.execute(player, "depositall", true)
	elseif action == "deposit" then
		return BankSystem.execute(player, "deposit " .. value, true)
	elseif action == "withdraw" then
		return BankSystem.execute(player, "withdraw " .. value, true)
	elseif action == "transfer" then
		return BankSystem.execute(player, "transfer " .. value .. ", " .. target, true)
	elseif action == "premiumtransfer" or action == "cointransfer" then
		return BankSystem.execute(player, "transferpoints " .. value .. ", " .. target, true)
	end
	return BankSystem.execute(player, "help", true)
end

local talkaction = TalkAction("!bank")
function talkaction.onSay(player, words, param)
	return BankSystem.execute(player, param, false)
end
talkaction:separator(" ")
talkaction:register()
