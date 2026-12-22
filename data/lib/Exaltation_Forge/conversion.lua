function convertDust(playerId)
	local player = Player(playerId)
	if not player then
		return false
	end
	return ForgeRules.convertDustToSlivers(player)
end

function convertSlivers(playerId)
	local player = Player(playerId)
	if not player then
		return false
	end
	return ForgeRules.convertSliversToCore(player)
end

function increaseForgeDustLimit(playerId)
	local player = Player(playerId)
	if not player then
		return false
	end
	return ForgeRules.increaseDustLimit(player)
end
