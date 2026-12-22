if not configManager or not configKeys
	or not configManager.getBoolean(configKeys.SOULPIT_SYSTEM_ENABLED)
	or not configManager.getBoolean(configKeys.WEAPON_PROFICIENCY_SYSTEM_ENABLED) then
	return
end

local EVENT_KILL = "SoulPitWeaponProficiencyKill"

local bossExperience = 500

local killEvent = CreatureEvent(EVENT_KILL)
function killEvent.onKill(player, target)
	if not player or not target or not Game.isSoulPitBoss(target:getId()) then
		return true
	end

	local amount = bossExperience

	if WeaponProficiencySystem and WeaponProficiencySystem.addExperience then
		if WeaponProficiencySystem.addExperience(player, target, amount, nil, false) then
			player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE,
				string.format("Proficiencia de arma: +%d de experiencia.", amount))
			return true
		end
	end

	if not player.addWeaponProficiencyExperience then
		return true
	end

	local total = player:addWeaponProficiencyExperience(amount)
	if total > 0 then
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE,
			string.format("Experiencia total de proficiencia de arma: %d.", total))
	end
	return true
end
killEvent:register()

local loginEvent = CreatureEvent("SoulPitWeaponProficiencyLogin")
function loginEvent.onLogin(player)
	player:registerEvent(EVENT_KILL)
	return true
end
loginEvent:register()

if Game and Game.getPlayers then
	for _, player in ipairs(Game.getPlayers()) do
		player:registerEvent(EVENT_KILL)
	end
end
