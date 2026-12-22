local svargrondArenaPlayerDeath = CreatureEvent("SvargrondArenaPlayerDeath")
function svargrondArenaPlayerDeath.onDeath(player, corpse, killer, mostDamageKiller, unjustified, mostDamageUnjustified)
	if not player then
		return true
	end

	if player:getStorageValue(Storage.Quest.U8_0.BarbarianArena.PitDoor) > 0 then
		player:setStorageValue(Storage.Quest.U8_0.BarbarianArena.PitDoor, 0)
	end
	SvargrondArena.cancelEvents(player:getId())
	return true
end
svargrondArenaPlayerDeath:register()
