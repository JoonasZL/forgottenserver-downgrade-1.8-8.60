local TaintI_onThink = GlobalEvent("TaintI_onThink")

function TaintI_onThink.onThink(interval, lastExecution)
	SOUL_WAR_LIB.TaintI.onThink()
	return true
end

TaintI_onThink:interval(2000)
TaintI_onThink:register()

local Taint1_onDeath = CreatureEvent("Taint1_onDeath")
function Taint1_onDeath.onDeath(creature, corpse, lasthitkiller, mostdamagekiller, lasthitunjustified, mostdamageunjustified)
	SOUL_WAR_LIB.TaintI.onDisappear(creature)
	return true
end
Taint1_onDeath:register()

local TaintV_onThink = GlobalEvent("TaintV_onThink")
function TaintV_onThink.onThink(interval, lastExecution)
	for _, player in pairs(Game.getPlayers()) do
		local lair = SOUL_WAR_LIB.getGoshnarLair(player:getPosition())
		if lair ~= SOUL_WAR_LIB.ENUMS.Lairs.NONE then
			if player:getStorageValue(Storage.U12_40.SoulWar.GoshnarTaints.TaintV) > 0 then
				player:addHealth(-(player:getHealth() * 0.1), COMBAT_DEATHDAMAGE)
				player:addMana(-(player:getMana() * 0.1), COMBAT_DEATHDAMAGE)
				player:getPosition():sendMagicEffect(CONST_ME_SMALLCLOUDS)
			end
		end
	end
	return true
end

TaintV_onThink:interval(10000)
TaintV_onThink:register()