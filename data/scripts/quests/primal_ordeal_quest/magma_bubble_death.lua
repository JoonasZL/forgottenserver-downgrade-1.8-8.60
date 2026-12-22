local magmaBubbleDeath = CreatureEvent("MagmaBubbleDeath")

local function hasFireFighterOutfit(player)
	return player:hasOutfit(1569) or player:hasOutfit(1568)
end

function magmaBubbleDeath.onDeath(creature, corpse, killer, mostDamageKiller, lastHitUnjustified, mostDamageUnjustified)
	onDeathForDamagingPlayers(creature, function(_, player)
		if not hasFireFighterOutfit(player) then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Congratulations you received the Fire-Fighter Outfit.")
			player:addOutfit(1569, 0)
			player:addOutfit(1568, 0)
		end

		if player:getStorageValue(Storage.Quest.U12_90.PrimalOrdeal.Bosses.MagmaBubbleKilled) < 1 then
			player:setStorageValue(Storage.Quest.U12_90.PrimalOrdeal.Bosses.MagmaBubbleKilled, 1)
		end
	end)
	return true
end

magmaBubbleDeath:register()
