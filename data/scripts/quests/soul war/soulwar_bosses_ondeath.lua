local bosses = {
	["goshnar's malice"] = Storage.U12_40.SoulWar.GoshnarMaliceKilled,
	["goshnar's hatred"] = Storage.U12_40.SoulWar.GoshnarHatredKilled,
	["goshnar's spite"] = Storage.U12_40.SoulWar.GoshnarSpiteKilled,
	["goshnar's cruelty"] = Storage.U12_40.SoulWar.GoshnarCrueltyKilled,
	["goshnar's greed"] = Storage.U12_40.SoulWar.GoshnarGreedKilled,
	["goshnar's megalomania"] = Storage.U12_40.SoulWar.GoshnarMegalomaniaKilled,
}

local soulwar_bosses_ondeath = CreatureEvent("soulwar_bosses_ondeath")
function soulwar_bosses_ondeath.onDeath(creature, corpse, lasthitkiller, mostdamagekiller, lasthitunjustified, mostdamageunjustified)
    if not creature:getMonster() or creature:getMaster() then
		return true
	end
	
	local storage = bosses[creature:getName():lower()]
	if not storage then
		
		return true
	end
	
	SOUL_WAR_LIB.onKillBoss(creature)
	
	local damagemap = creature:getDamageMap()
	if damagemap then
		for cid, _ in pairs(damagemap) do
			local tmp = Creature(cid)
			if tmp then
				local player = tmp:getPlayer()
				if player then
					player:setStorageValue(storage, 1)
					player:setStorageValue(Storage.U12_40.SoulWar.LastBossKilledTime, os.time() + (7 * 24 * 60 * 60))
				end
			end
		end
	end
    return true
end

soulwar_bosses_ondeath:register()