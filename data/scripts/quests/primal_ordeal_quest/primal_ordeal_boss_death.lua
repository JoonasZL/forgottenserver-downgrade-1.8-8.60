local bosses = {
	["magma bubble"] = Storage.Quest.U12_90.PrimalOrdeal.Bosses.MagmaBubbleKilled,
	["the primal menace"] = Storage.Quest.U12_90.PrimalOrdeal.Bosses.ThePrimalMenaceKilled,
}

local bossesPrimeOrdeal = CreatureEvent("ThePrimeOrdealBossDeath")

function bossesPrimeOrdeal.onDeath(creature, corpse, killer, mostDamageKiller, lastHitUnjustified, mostDamageUnjustified)
	local storage = bosses[creature:getName():lower()]
	if not storage then
		return true
	end

	onDeathForDamagingPlayers(creature, function(_, player)
		player:setStorageValue(storage, 1)
	end)
	return true
end

bossesPrimeOrdeal:register()

local thePrimalMenaceDeath = CreatureEvent("ThePrimalMenaceDeath")

function thePrimalMenaceDeath.onDeath(creature, corpse, killer, mostDamageKiller, lastHitUnjustified, mostDamageUnjustified)
	local hazard
	if Hazard and Hazard.getByName then
		hazard = Hazard.getByName("hazard.gnomprona-gardens")
	end

	local hazardPoints = 0
	if hazard and hazard.getHazardPlayerAndPoints then
		local _, points = hazard:getHazardPlayerAndPoints(creature:getDamageMap())
		hazardPoints = points or 0
	end

	onDeathForDamagingPlayers(creature, function(_, player)
		if player:getStorageValue(Storage.Quest.U12_90.PrimalOrdeal.Bosses.ThePrimalMenaceKilled) < 1 then
			player:setStorageValue(Storage.Quest.U12_90.PrimalOrdeal.Bosses.ThePrimalMenaceKilled, 1)
		end

		if hazard and hazard.getPlayerMaxLevel and hazard.levelUp and hazard:getPlayerMaxLevel(player) == hazardPoints then
			hazard:levelUp(player)
		end
	end)
	return true
end

thePrimalMenaceDeath:register()
