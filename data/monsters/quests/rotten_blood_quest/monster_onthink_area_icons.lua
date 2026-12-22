-- Compatibility names for the reservoir actions and shared kill callback.
local function charges(area)
	return {
		contains = function(position) return Game.getRottenBloodArea(position) == area end,
		add = function(player, amount) return player:addRottenBloodCharges(area, amount) end,
	}
end

RottenBloodJadedCharges = charges(1)
RottenBloodDarklightCharges = charges(2)
RottenBloodGloomCharges = charges(3)
RottenBloodPutrefactoryCharges = charges(4)
