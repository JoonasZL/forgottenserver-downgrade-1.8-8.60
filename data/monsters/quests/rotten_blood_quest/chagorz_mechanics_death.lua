local chagorzDeath = CreatureEvent("ChagorzMechanicsDeath")

function chagorzDeath.onDeath(creature, corpse, killer, mostDamageKiller, lastHitUnjustified, mostDamageUnjustified)
	if not creature or creature:getName() ~= "Chagorz" then
		return true
	end

	Game.setStorageValue(GlobalStorage.RottenBlood.Chagorz.TeleportPaused, -1)
	Game.setStorageValue(GlobalStorage.RottenBlood.Chagorz.ElderBloodjawSpawnPaused, -1)

	return true
end

chagorzDeath:register()
