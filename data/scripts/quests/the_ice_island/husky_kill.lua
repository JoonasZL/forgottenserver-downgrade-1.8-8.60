local huskyKill = CreatureEvent("HuskyKill")

function huskyKill.onKill(player, target)
	if not target or target:isPlayer() or target:getMaster() then
		return true
	end

	local targetName = target:getName()
	if not targetName then
		return true
	end

	if targetName:lower() == "husky" then
		player:setStorageValue(Storage.TheIceIslands.HuskyKill, player:getStorageValue(Storage.TheIceIslands.HuskyKill) + 1)
	end
	return true
end

huskyKill:register()

local huskyKillL = CreatureEvent("huskyKillL")
function huskyKillL.onLogin(player)
	player:registerEvent("HuskyKill")
	return true
end

huskyKillL:register()
