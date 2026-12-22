local rottenBloodBossDeath = CreatureEvent("RottenBloodBossDeath")

local bossNames = {
	["bakragore"] = "Bakragore",
	["chagorz"] = "Chagorz",
	["ichgahal"] = "Ichgahal",
	["murcion"] = "Murcion",
	["vemiath"] = "Vemiath",
}

local function advanceParticipants(creature, bossName)
	if bossName == "Bakragore" or not RottenBloodDaily then
		return
	end
	local lever = BossLever and BossLever[bossName:lower()]
	if not lever or not lever.area then
		logger.error("[RottenBloodDaily] Arena nao encontrada para " .. bossName)
		return
	end

	local playersInRoom = {}
	for _, player in ipairs(lever:getZone():getPlayers()) do
		if player:getHealth() > 0 and not player:isServerControlled() then
			playersInRoom[player:getId()] = player
		end
	end

	local winners = {}
	onDeathForDamagingPlayers(creature, function(_, player)
		local participant = playersInRoom[player:getId()]
		if participant then
			winners[#winners + 1] = participant
		end
	end)
	if #winners == 0 then
		for _, player in pairs(playersInRoom) do
			winners[#winners + 1] = player
		end
	end

	if #winners == 0 then
		logger.error("[RottenBloodDaily] " .. bossName .. " morreu, mas nenhum jogador vivo foi encontrado na arena.")
		return
	end
	local advanced = {}
	for _, player in ipairs(winners) do
		if RottenBloodDaily.advance(player, bossName) then
			advanced[#advanced + 1] = player
		end
	end
	if BossDifficulty and creature:hasBossDifficulty() and #advanced > 0 then
		BossDifficulty.recordVictory(advanced, creature:getBossDifficultyRaceId(), creature:getBossDifficulty())
	end
	if #advanced == 0 then
		logger.error("[RottenBloodDaily] " .. bossName .. " morreu, mas nenhuma fase avancou; verifique o checkpoint diario dos participantes.")
	end
end

function rottenBloodBossDeath.onDeath(creature, corpse, killer, mostDamageKiller, lastHitUnjustified, mostDamageUnjustified)
	local bossName = bossNames[creature:getName():lower()]
	if not bossName then
		return true
	end
	advanceParticipants(creature, bossName)

	local storages = GlobalStorage.RottenBlood[bossName]
	Game.setStorageValue(storages.TeleportPaused, -1)
	Game.setStorageValue(storages.ElderBloodjawSpawnPaused, -1)
	return true
end

rottenBloodBossDeath:register()
