local nightmareMonsters = {
	"enfeebled silencer",
	"weakened frazzlemaw",
	"kroazur"
}
local ThreatenedDreams = Storage.Quest.U11_40.ThreatenedDreams

local threatenedDreamsNightmareMonstersKills = CreatureEvent("ThreatenedDreamsNightmareMonstersKills")
function threatenedDreamsNightmareMonstersKills.onKill(player, target)
	if not target or target:isPlayer() or target:getMaster() then
		return true
	end

	local targetName = target:getName()
	if not targetName then
		return true
	end
	local targetNameLower = targetName:lower()

	if not isInArray(nightmareMonsters, targetNameLower) then
		return true
	end
	
	local enfeebledKills = player:getStorageValue(ThreatenedDreams.Mission02.EnfeebledMission)
	local frazzlemawsKills = player:getStorageValue(ThreatenedDreams.Mission02.FrazzlemawsMission)
	if player:getStorageValue(ThreatenedDreams.Mission02[1]) == 1 then
		if targetNameLower == nightmareMonsters[1] then
			if player:getStorageValue(ThreatenedDreams.Mission02.EnfeebledMission) == 200 then
				return false
			end
			Game.sendAnimatedText("+1 Task", player:getPosition(), 102)
			player:setStorageValue(ThreatenedDreams.Mission02.EnfeebledMission, enfeebledKills + 1)
			player:sendTextMessage(MESSAGE_EVENT_ORANGE, "You have already killed ".. enfeebledKills .. "/200.")
		elseif targetNameLower == nightmareMonsters[2] then
			if player:getStorageValue(ThreatenedDreams.Mission02.FrazzlemawsMission) == 200 then
				return false
			end
			Game.sendAnimatedText("+1 Task", player:getPosition(), 102)
			player:setStorageValue(ThreatenedDreams.Mission02.FrazzlemawsMission, frazzlemawsKills + 1)
			player:sendTextMessage(MESSAGE_EVENT_ORANGE, "You have already killed ".. frazzlemawsKills .. "/200 Weakened Frazzlemaw.")
		elseif targetNameLower == nightmareMonsters[3] then
			Game.sendAnimatedText("+1 Task", player:getPosition(), 102)
			player:setStorageValue(ThreatenedDreams.Mission02.KroazurMission, 1)
			player:setStorageValue(ThreatenedDreams.Mission02.KroazurKill, 1)
		end
	end

	return true
end

threatenedDreamsNightmareMonstersKills:register()

local threatenedDreamsNightmareMonstersKillsL = CreatureEvent("threatenedDreamsNightmareMonstersKillsL")
function threatenedDreamsNightmareMonstersKillsL.onLogin(player)
	player:registerEvent("ThreatenedDreamsNightmareMonstersKills")
	return true
end

threatenedDreamsNightmareMonstersKillsL:register()
