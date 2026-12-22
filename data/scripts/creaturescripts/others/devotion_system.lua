local devotion_kill = CreatureEvent("devotion_kill")

local bossPoints = {
    ["Scarlett Etzel"] = 10,
    ["Grand Master Oberon"] = 20,
}

function devotion_kill.onKill(player, target)
	if not target or target:isPlayer() or target:getMaster() then
        return true
    end
	
	local targetName = target:getName()
	if not targetName then
		return true
	end

	local devotion = bossPoints[targetName]
	if not devotion then
		return true
	end
	
	local damageMap = target:getDamageMap() or {}
	for key, value in pairs(damageMap) do
		local attackerPlayer = Player(key)
		if attackerPlayer then
			attackerPlayer:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Por derrotar o boss " .. targetName .. ", você recebeu " .. devotion .. " pontos de Devoção.")
			attackerPlayer:addDevotion(devotion)
		end
	end
	
	return true
end

devotion_kill:register()

local devotionLogin = CreatureEvent("devotionLogin")
function devotionLogin.onLogin(player)
	player:registerEvent("devotion_kill")
	return true
end

devotionLogin:register()

local talk = TalkAction("!devotion")

local exhaust = {}
local exhaustTime = 2

local skill = {MagicLevel = 700, Fist = 200, Club = 500, Sword = 500, Axe = 500, Distance = 600, HealthMax = 1200, ManaMax = 1200}

function talk.onSay(player, words, param)

	local playerId = player:getId()
    local currentTime = os.time()
    if exhaust[playerId] and exhaust[playerId] > currentTime then
		player:sendCancelMessage("Aguarde antes de usar o comando novamente.")
		return false
	end

	if param == "magic level" then
		local skillCost = skill.MagicLevel
		if player:getDevotion() >= skillCost then
			player:addDevotion(-skillCost)
			player:popupFYI("[Sistema de Devoção]\nVocê recebeu +1 de nível mágico por "..skillCost.." pontos de Devoção.\n\nSaldo atual: "..player:getDevotion().." pontos.")
			player:addMagicLevel(1)
			return false
		else
			player:popupFYI("[Sistema de Devoção]\nVocê não tem pontos de Devoção suficientes.")
			exhaust[playerId] = currentTime + exhaustTime
			return false
		end
	elseif param == "fist" or param == "fist fighting" then
		local skillCost = skill.Fist
		if player:getDevotion() >= skillCost then
			player:addDevotion(-skillCost)
			player:popupFYI("[Sistema de Devoção]\nVocê recebeu +1 de combate desarmado por "..skillCost.." pontos de Devoção.\n\nSaldo atual: "..player:getDevotion().." pontos.")
			player:addSkillTries(SKILL_FIST, player:getVocation():getRequiredSkillTries(SKILL_FIST, player:getSkillLevel(SKILL_FIST) + 1) - player:getSkillTries(SKILL_FIST), true)
			return false
		else
			player:popupFYI("[Sistema de Devoção]\nVocê não tem pontos de Devoção suficientes.")
			exhaust[playerId] = currentTime + exhaustTime
			return false
		end
	elseif param == "club" or param == "club fighting" then
		local skillCost = skill.Club
		if player:getDevotion() >= skillCost then
			player:addDevotion(-skillCost)
			player:popupFYI("[Sistema de Devoção]\nVocê recebeu +1 de habilidade com clavas por "..skillCost.." pontos de Devoção.\n\nSaldo atual: "..player:getDevotion().." pontos.")
			player:addSkillTries(SKILL_CLUB, player:getVocation():getRequiredSkillTries(SKILL_CLUB, player:getSkillLevel(SKILL_CLUB) + 1) - player:getSkillTries(SKILL_CLUB), true)
			return false
		else
			player:popupFYI("[Sistema de Devoção]\nVocê não tem pontos de Devoção suficientes.")
			exhaust[playerId] = currentTime + exhaustTime
			return false
		end
	elseif param == "sword" or param == "sword fighting" then
		local skillCost = skill.Sword
		if player:getDevotion() >= skillCost then
			player:addDevotion(-skillCost)
			player:popupFYI("[Sistema de Devoção]\nVocê recebeu +1 de habilidade com espadas por "..skillCost.." pontos de Devoção.\n\nSaldo atual: "..player:getDevotion().." pontos.")
			player:addSkillTries(SKILL_SWORD, player:getVocation():getRequiredSkillTries(SKILL_SWORD, player:getSkillLevel(SKILL_SWORD) + 1) - player:getSkillTries(SKILL_SWORD), true)
			return false
		else
			player:popupFYI("[Sistema de Devoção]\nVocê não tem pontos de Devoção suficientes.")
			exhaust[playerId] = currentTime + exhaustTime
			return false
		end
	elseif param == "axe" or param == "axe fighting" then
		local skillCost = skill.Axe
		if player:getDevotion() >= skillCost then
			player:addDevotion(-skillCost)
			player:popupFYI("[Sistema de Devoção]\nVocê recebeu +1 de habilidade com machados por "..skillCost.." pontos de Devoção.\n\nSaldo atual: "..player:getDevotion().." pontos.")
			player:addSkillTries(SKILL_AXE, player:getVocation():getRequiredSkillTries(SKILL_AXE, player:getSkillLevel(SKILL_AXE) + 1) - player:getSkillTries(SKILL_AXE), true)
			return false
		else
			player:popupFYI("[Sistema de Devoção]\nVocê não tem pontos de Devoção suficientes.")
			exhaust[playerId] = currentTime + exhaustTime
			return false
		end
	elseif param == "distance" or param == "distance fighting" then
		local skillCost = skill.Distance
		if player:getDevotion() >= skillCost then
			player:addDevotion(-skillCost)
			player:popupFYI("[Sistema de Devoção]\nVocê recebeu +1 de combate à distância por "..skillCost.." pontos de Devoção.\n\nSaldo atual: "..player:getDevotion().." pontos.")
			player:addSkillTries(SKILL_DISTANCE, player:getVocation():getRequiredSkillTries(SKILL_DISTANCE, player:getSkillLevel(SKILL_DISTANCE) + 1) - player:getSkillTries(SKILL_DISTANCE), true)
			return false
		else
			player:popupFYI("[Sistema de Devoção]\nVocê não tem pontos de Devoção suficientes.")
			exhaust[playerId] = currentTime + exhaustTime
			return false
		end
	elseif param == "health" or param == "health max" then
		local skillCost = skill.HealthMax
		if player:getDevotion() >= skillCost then
			player:addDevotion(-skillCost)
			player:popupFYI("[Sistema de Devoção]\nVocê recebeu +10 de vida máxima por "..skillCost.." pontos de Devoção.\n\nSaldo atual: "..player:getDevotion().." pontos.")
			player:setMaxHealth(player:getMaxHealth() + 10)
			return false
		else
			player:popupFYI("[Sistema de Devoção]\nVocê não tem pontos de Devoção suficientes.")
			exhaust[playerId] = currentTime + exhaustTime
			return false
		end
	elseif param == "mana" or param == "mana max" then
		local skillCost = skill.ManaMax
		if player:getDevotion() >= skillCost then
			player:addDevotion(-skillCost)
			player:popupFYI("[Sistema de Devoção]\nVocê recebeu +10 de mana máxima por "..skillCost.." pontos de Devoção.\n\nSaldo atual: "..player:getDevotion().." pontos.")
			player:setMaxMana(player:getMaxMana() + 10)
			return false
		else
			player:popupFYI("[Sistema de Devoção]\nVocê não tem pontos de Devoção suficientes.")
			exhaust[playerId] = currentTime + exhaustTime
			return false
		end
		return false
	end
	
	local text = "[Sistema de Devoção]\nParticipe da derrota de Scarlett Etzel ou Grand Master Oberon para ganhar pontos.\n\nSeu saldo: "..player:getDevotion().." pontos.\n\nMelhorias permanentes:\nNível mágico +1: "..skill.MagicLevel.." pontos\nCombate desarmado +1: "..skill.Fist.." pontos\nClavas +1: "..skill.Club.." pontos\nEspadas +1: "..skill.Sword.." pontos\nMachados +1: "..skill.Axe.." pontos\nDistância +1: "..skill.Distance.." pontos\nVida máxima +10: "..skill.HealthMax.." pontos\nMana máxima +10: "..skill.ManaMax.." pontos\n\nUse !devotion [habilidade] para comprar.\nExemplo: !devotion magic level\nPara vida ou mana: !devotion health / !devotion mana."
	player:popupFYI(text)
	exhaust[playerId] = currentTime + exhaustTime
	return false
end

talk:separator(" ")
talk:register()
