DATA_DIRECTORY = "data"
CORE_DIRECTORY = DATA_DIRECTORY

-- Core API functions implemented in Lua
dofile(CORE_DIRECTORY .. '/lib/core/core.lua')
dofile(CORE_DIRECTORY .. '/lib/core/rotten_blood_locale.lua')

-- Compatibility library for our old Lua API
dofile(CORE_DIRECTORY .. '/lib/compat/compat.lua')

-- Debugging helper function for Lua developers
dofile(CORE_DIRECTORY .. '/lib/debugging/dump.lua')

dofile(CORE_DIRECTORY .. '/lib/functions/load.lua')
dofile('data/lib/Exaltation_Forge/init.lua')

dofile('data/lib/tables/quest/soul_war.lua')
dofile('data/lib/tables/quest/svargrond_arena.lua')
dofile('data/lib/tables/quest/the_queen_of_the_banshees.lua')
dofile('data/lib/tables/quest/bigfoot_burden.lua')
dofile('data/lib/tables/quest/bossroom.lua')
dofile('data/lib/tables/functions_customs.lua')
dofile('data/lib/tables/task_tables.lua')
dofile('data/lib/tables/guildlevel_tables.lua')
--dofile('data/lib/tables/registers_tables.lua')

-- DODGECRITICAL SYSTEM
dofile('data/lib/dodgeCritical.lua')

-- Mining
dofile('data/lib/custom/mining.lua')
dofile('data/lib/custom/taskLib.lua')
dofile('data/lib/custom/dungeon_system.lua')
--dofile('data/lib/custom/delaydropitem.lua')

-- AmpResiPOT library
dofile('data/lib/custom/potions_amp_resi.lua')

-- ADDON MOUNT BONUS
dofile('data/lib/010-unified_bonuses_bonusmap.lua')
dofile('data/lib/011-addon_bonuses_core.lua')
dofile('data/lib/012-mount_bonuses_core.lua')

local startupFile = io.open("data/startup/startup.lua", "r")
if startupFile ~= nil then
	dofile("data/startup/startup.lua")
	io.close(startupFile)
end
