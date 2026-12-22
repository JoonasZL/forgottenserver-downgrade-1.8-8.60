-- Character level reward: Forge Dust.
-- The amount is intentionally small and is capped by the player's own Dust limit.
local DUST_PER_LEVEL = 1
local RESOURCE_BALANCE_OPCODE = 0xEE
local RESOURCE_FORGE_DUST = 23

local function getDust(player)
	local amount = player:getStorageValue(PlayerStorageKeys.forgeDust)
	return amount and amount > 0 and amount or 0
end

local function getDustLimit(player)
	local limit = player:getStorageValue(PlayerStorageKeys.forgeDustLimit)
	if not limit or limit <= 0 then
		limit = 100
		player:setStorageValue(PlayerStorageKeys.forgeDustLimit, limit)
	end
	return limit
end

local function sendDustBalance(player, amount)
	if not player.isUsingAstraClient or not player:isUsingAstraClient() then
		return
	end

	local message = NetworkMessage(player)
	message:addByte(RESOURCE_BALANCE_OPCODE)
	message:addByte(RESOURCE_FORGE_DUST)
	message:addU64(amount)
	message:sendToPlayer(player)
end

local login = CreatureEvent("LevelUpForgeDustLogin")

function login.onLogin(player)
	player:registerEvent("LevelUpForgeDust")
	return true
end

login:register()

local advance = CreatureEvent("LevelUpForgeDust")

function advance.onAdvance(player, skill, oldLevel, newLevel)
	if skill ~= SKILL_LEVEL or newLevel <= oldLevel then
		return true
	end

	local current = getDust(player)
	local limit = getDustLimit(player)
	local requested = (newLevel - oldLevel) * DUST_PER_LEVEL
	if player:isPremium() then
		local remainder = math.max(0, player:getStorageValue(780311))
		local tenths = requested + remainder
		requested = requested + math.floor(tenths / 10)
		player:setStorageValue(780311, tenths % 10)
	end
	local granted = math.max(0, math.min(requested, limit - current))
	if granted <= 0 then
		return true
	end

	local total = current + granted
	if player:setStorageValue(PlayerStorageKeys.forgeDust, total) ~= true then
		return true
	end
	sendDustBalance(player, total)
	if current < limit and total >= limit then
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_RED,
			string.format("[Forge] Seu Dust atingiu o limite (%d/%d). Use-o na Forja ou na Proficiencia para continuar acumulando.", total, limit))
	end
	player:sendTextMessage(MESSAGE_STATUS_SMALL,
		string.format("You received %d Forge Dust for advancing %d level%s.", granted, newLevel - oldLevel,
			newLevel - oldLevel == 1 and "" or "s"))
	return true
end

advance:register()
