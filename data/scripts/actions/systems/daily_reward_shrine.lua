local dailyRewardShrine = Action()

function dailyRewardShrine.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	DailyRewardSystem.openRewardWall(player, true)
	return true
end

dailyRewardShrine:id(25720, 25721, 25722, 25723, 25802, 25803)
dailyRewardShrine:register()
