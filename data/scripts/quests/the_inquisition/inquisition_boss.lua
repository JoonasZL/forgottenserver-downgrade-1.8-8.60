local bosses = {
	['ushuriel'] = 200,
	['zugurosh'] = 201,
	['madareth'] = 202,
	['latrivan'] = 203,
	['golgordan'] = 203, -- par com latrivan, mesmo storage
	['annihilon'] = 204,
	['hellgorak'] = 205
}

local inquisitionBossKill = CreatureEvent("InquisitionBossKill")
function inquisitionBossKill.onKill(player, target)
	local targetMonster = target:getMonster()
	if not targetMonster then
		return true
	end

	local targetName = targetMonster:getName():lower()
	local bossStorage = bosses[targetName]
	if not bossStorage then
		return true
	end

	local newValue = 2
	if targetName == 'latrivan' or targetName == 'golgordan' then
		-- Normaliza o valor lido da storage (trata nil e -1)
		local stored = Game.getStorageValue(bossStorage)
		if type(stored) ~= "number" then
			stored = 0
		elseif stored < 0 then
			stored = 0
		end
		newValue = stored + 1
		-- Alternativa compacta:
		-- newValue = (math.max(0, tonumber(Game.getStorageValue(bossStorage)) or 0)) + 1
	end

	Game.setStorageValue(bossStorage, newValue)

	if newValue == 2 then
		player:say('You now have 10 minutes to exit this room through the teleporter. It will bring you to the next room.', TALKTYPE_MONSTER_SAY)
		addEvent(Game.setStorageValue, 10 * 60 * 1000, bossStorage, 0)
	end
	return true
end

inquisitionBossKill:register()

local inquisitionBossKillL = CreatureEvent("inquisitionBossKillL")
function inquisitionBossKillL.onLogin(player)
	player:registerEvent("InquisitionBossKill")
	return true
end

inquisitionBossKillL:register()
