local event = Event()

local function isSoulPitMonster(source)
	if not source or not source.isMonster or not source:isMonster() then
		return false
	end

	local monster = source
	if Monster and source.getId then
		monster = Monster(source:getId()) or source
	end

	if not monster or not monster.soulPit then
		return SoulPit and SoulPit.getMonsterStack and SoulPit.getMonsterStack(monster) > 0 or false
	end

	local ok, result = pcall(function()
		return monster:soulPit()
	end)
	return ok and result == true
end

function event.onGainExperience(player, source, exp)
	if WeaponProficiencySystem and not isSoulPitMonster(source) then
		WeaponProficiencySystem.addExperience(player, source, exp)
	end
	return exp
end

event:register(100)
