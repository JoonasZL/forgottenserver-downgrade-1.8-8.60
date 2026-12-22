local Roulette = require('data/scripts/magic-roulette-master/lib/roulette')

local globalevent = GlobalEvent("magic_roulette_startup")

function globalevent.onStartup()
	Roulette:startup()
end

globalevent:register()
