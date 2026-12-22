-- data/lib/012-mount_bonuses_core.lua
-- Sistema SÓ das MONTARIAS (lista explícita por ID, bônus por montaria)

MountOnly  = MountOnly  or {}
BonusState = BonusState or {}

-- ================ CONFIG ================
MountOnly._debug = MountOnly._debug or false   -- use MountOnly.setDebug(true/false) ou talkaction externa
local TAG   = "[MountOnly]"

local SUBID_ATTR_MOUNT  = 77212
local SUBID_REGEN_MOUNT = 77214     -- se quiser também dar regen via montarias
local USE_REGEN_FOR_MOUNT = false   -- deixe false (você já está cheio no login via refill)
local REGEN_TICKS_MS      = 2000

-- toggles de debug (para usar no talkaction externo !mountdebug)
function MountOnly.setDebug(b) MountOnly._debug = not not b end
function MountOnly.isDebug() return MountOnly._debug end

local function dprint(fmt, ...)
  if MountOnly._debug then
    print(("%s %s"):format(TAG, (fmt and fmt:format(...) or "")))
  end
end

-- rótulos úteis no log
local PARAM_NAME = {
  [CONDITION_PARAM_STAT_MAXHITPOINTS]  = "HP Max",
  [CONDITION_PARAM_STAT_MAXMANAPOINTS] = "Mana Max",
  [CONDITION_PARAM_HEALTHGAIN]         = "HP Regen",
  [CONDITION_PARAM_HEALTHTICKS]        = "HP Regen Ticks",
  [CONDITION_PARAM_MANAGAIN]           = "Mana Regen",
  [CONDITION_PARAM_MANATICKS]          = "Mana Regen Ticks",
}

-- ================ LISTA EXPLÍCITA ================
-- Você pode ajustar valor por montaria separadamente.
-- Para bônus de regen, basta adicionar nas bonuses:
--   [CONDITION_PARAM_HEALTHGAIN] = { value = 5, ticks = 2000 }
--   [CONDITION_PARAM_MANAGAIN]   = { value = 5, ticks = 2000 }
-- ticks é opcional (default REGEN_TICKS_MS)
MountBonuses = MountBonuses or {
    { mount_id = 1, name = "Widow Queen", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 2, name = "Racing Bird", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 3, name = "War Bear", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 4, name = "Black Sheep", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 5, name = "Midnight Panther", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 40 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 40 }
    }},
    { mount_id = 6, name = "Draptor", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 7, name = "Titanica", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 8, name = "Tin Lizzard", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 9, name = "Blazebringer", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 10, name = "Rapid Boar", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 11, name = "Stampor", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 12, name = "Undead Cavebear", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 13, name = "Donkey", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 14, name = "Tiger Slug", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 15, name = "Uniwheel", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 16, name = "Crystal Wolf", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 17, name = "War Horse", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 18, name = "Kingly Deer", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 19, name = "Tamed Panda", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 20, name = "Dromedary", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 21, name = "Scorpion King", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 22, name = "Rented Horse", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 23, name = "Armoured War Horse", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 24, name = "Shadow Draptor", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 25, name = "Rented Horse (Gray)", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 26, name = "Rented Horse (Brown)", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 27, name = "Lady Bug", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 28, name = "Manta Ray", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 29, name = "Ironblight", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 30, name = "Magma Crawler", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 31, name = "Dragonling", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 32, name = "Gnarlhound", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 33, name = "Crimson Ray", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 34, name = "Steelbeak", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 35, name = "Water Buffalo", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 36, name = "Tombstinger", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 37, name = "Platesaurian", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 38, name = "Ursagrodon", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 39, name = "The Hellgrip", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 40, name = "Noble Lion", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 41, name = "Desert King", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 42, name = "Shock Head", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 43, name = "Walker", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 44, name = "Azudocus", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 45, name = "Carpacosaurus", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 46, name = "Death Crawler", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 47, name = "Flamesteed", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 48, name = "Jade Lion", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 49, name = "Jade Pincer", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 50, name = "Nethersteed", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 51, name = "Tempest", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 52, name = "Winter King", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 53, name = "Doombringer", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 54, name = "Woodland Prince", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 55, name = "Hailstorm Fury", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 56, name = "Siegebreaker", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 57, name = "Poisonbane", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 58, name = "Blackpelt", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 59, name = "Golden Dragonfly", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 60, name = "Steel Bee", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 61, name = "Copper Fly", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 62, name = "Tundra Rambler", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 63, name = "Highland Yak", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 64, name = "Glacier Vagabond", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 65, name = "Flying Divan", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 66, name = "Magic Carpet", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 67, name = "Floating Kashmir", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 68, name = "Ringtail Waccoon", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 69, name = "Night Waccoon", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 70, name = "Emerald Waccoon", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 71, name = "Glooth Glider", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 72, name = "Shadow Hart", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 73, name = "Black Stag", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 74, name = "Emperor Deer", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 75, name = "Flitterkatzen", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 76, name = "Venompaw", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 77, name = "Batcat", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 78, name = "Sea Devil", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 79, name = "Coralripper", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 80, name = "Plumfish", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 81, name = "Gorongra", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 82, name = "Noctungra", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 83, name = "Silverneck", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 84, name = "Slagsnare", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 85, name = "Nightstinger", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 86, name = "Razorcreep", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 87, name = "Rift Runner", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 88, name = "Nightdweller", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 89, name = "Frostflare", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 90, name = "Cinderhoof", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 91, name = "Mouldpincer", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 92, name = "Bloodcurl", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 93, name = "Leafscuttler", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 94, name = "Sparkion", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 95, name = "Swamp Snapper", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 96, name = "Mould Shell", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 97, name = "Reed Lurker", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 98, name = "Neon Sparkid", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 99, name = "Vortexion", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 100, name = "Ivory Fang", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 101, name = "Shadow Claw", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 102, name = "Snow Pelt", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 103, name = "Jackalope", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 104, name = "Dreadhare", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 105, name = "Wolpertinger", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 106, name = "Stone Rhino", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 107, name = "Gold Sphinx", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 108, name = "Emerald Sphinx", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 109, name = "Shadow Sphinx", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 110, name = "Jungle Saurian", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 111, name = "Ember Saurian", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 112, name = "Lagoon Saurian", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 113, name = "Blazing Unicorn", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 114, name = "Arctic Unicorn", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 115, name = "Prismatic Unicorn", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 116, name = "Cranium Spider", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 117, name = "Cave Tarantula", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 118, name = "Gloom Widow", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 119, name = "Mole", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 120, name = "Marsh Toad", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 121, name = "Sanguine Frog", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 122, name = "Toxic Toad", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 123, name = "Ebony Tiger", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 124, name = "Feral Tiger", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 125, name = "Jungle Tiger", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 126, name = "Fleeting Knowledge", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 127, name = "Tawny Owl", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 128, name = "Snowy Owl", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 129, name = "Boreal Owl", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 130, name = "Lacewing Moth", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 131, name = "Hibernal Moth", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 132, name = "Cold Percht Sleigh", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 133, name = "Bright Percht Sleigh", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 134, name = "Dark Percht Sleigh", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 135, name = "Festive Snowman", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 136, name = "Muffled Snowman", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 137, name = "Caped Snowman", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 138, name = "Rabbit Rickshaw", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 139, name = "Bunny Dray", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 140, name = "Cony Cart", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 141, name = "River Crocovile", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 142, name = "Swamp Crocovile", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 143, name = "Nightmarish Crocovile", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 144, name = "Gryphon", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 145, name = "Jousting Eagle", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 146, name = "Cerberus Champion", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 147, name = "Cold Percht Sleigh Variant", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 148, name = "Bright Percht Sleigh Variant", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 149, name = "Dark Percht Sleigh Variant", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 150, name = "Cold Percht Sleigh Final", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 151, name = "Bright Percht Sleigh Final", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 152, name = "Dark Percht Sleigh Final", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 153, name = "Battle Badger", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 154, name = "Ether Badger", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 155, name = "Zaoan Badger", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 15 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 156, name = "Blue Rolling Barrel", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 157, name = "Red Rolling Barrel", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 158, name = "Green Rolling Barrel", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 159, name = "Floating Sage", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 15 }
    }},
    { mount_id = 160, name = "Floating Scholar", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 161, name = "Floating Augur", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 162, name = "Haze", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 163, name = "Antelope", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 164, name = "Snow Strider", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 165, name = "Dusk Pryer", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 166, name = "Dawn Strayer", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 167, name = "Phantasmal Jade", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 60 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 60 }
    }},
    { mount_id = 168, name = "Savanna Ostrich", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 169, name = "Coral Rhea", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 170, name = "Eventide Nandu", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 171, name = "Voracious Hyaena", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 172, name = "Cunning Hyaena", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 173, name = "Scruffy Hyaena", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 174, name = "White Lion", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 175, name = "Krakoloss", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 176, name = "Merry Mammoth", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 177, name = "Holiday Mammoth", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 178, name = "Festive Mammoth", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 179, name = "Void Watcher", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 180, name = "Rune Watcher", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 181, name = "Rift Watcher", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 182, name = "Phant", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 183, name = "Shellodon", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 184, name = "Singeing Steed", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 200 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 200 }
    }},
    { mount_id = 185, name = "Hyacinth", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 186, name = "Peony", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 187, name = "Dandelion", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 188, name = "Rustwurm", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 189, name = "Bogwurm", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 190, name = "Gloomwurm", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 191, name = "Emerald Raven", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 192, name = "Mystic Raven", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 193, name = "Radiant Raven", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 194, name = "Gloothomotive", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 195, name = "Topaz Shrine", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 196, name = "Jade Shrine", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 197, name = "Obsidian Shrine", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 198, name = "Poppy Ibex", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 199, name = "Mint Ibex", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 200, name = "Cinnamon Ibex", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 201, name = "Giant Beaver", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 202, name = "Noxious Ripptor", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 0 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 203, name = "Parade Horse", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 204, name = "Jousting Horse", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 205, name = "Tourney Horse", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 206, name = "Mutated Abomination", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 0 }
    }},
    { mount_id = 207, name = "Tangerine Flecked Koi", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 208, name = "Brass Speckled Koi", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 209, name = "Ink Spotted Koi", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 210, name = "Frostbringer", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 211, name = "Winterstride", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 212, name = "Icebreacher", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 213, name = "Boisterous Bull", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 214, name = "Surly Steer", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 215, name = "Obstinate Ox", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 216, name = "Darkfire Devourer", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 217, name = "Spirit of Purity", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 90 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 90 }
    }},
    { mount_id = 218, name = "Foxmouse", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 219, name = "Doom Skull", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 220, name = "Magma Skull", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 221, name = "Corpsefire Skull", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 222, name = "Mystic Jaguar", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 223, name = "Gorgon Hydra", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 224, name = "Dawnbringer Pegasus", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 4 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 4 }
    }},
    { mount_id = 225, name = "Wrathfire Pegasus", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 226, name = "Skybreaker Pegasus", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 227, name = "Pegasus", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 228, name = "Glacier Wyrm", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 229, name = "Bog Tyrant", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 230, name = "Crimson Fang", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 231, name = "Bumblebee", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 232, name = "Primal Demonosaur", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 233, name = "Night Locust", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 234, name = "Leaf Locust", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 235, name = "Pearl Locust", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 236, name = "Corpse Phoenix", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 237, name = "Death Phoenix", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 238, name = "Soul Phoenix", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 239, name = "Satin Moth", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 240, name = "Purple Scorpion", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 241, name = "Red Scorpion", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 242, name = "Yellow Scorpion", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 243, name = "Raiboow Scorpion", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 6 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 6 }
    }},
    { mount_id = 244, name = "Blue Horse", bonuses = { 
        [CONDITION_PARAM_STAT_MAXHITPOINTS] = { value = 140 },
        [CONDITION_PARAM_STAT_MAXMANAPOINTS] = { value = 140 }
    }}
}
-- FIM DA LISTA

-- ================ BUILDERS ================
local function buildAttrCondition(map)
  local cond = Condition(CONDITION_ATTRIBUTES)
  cond:setParameter(CONDITION_PARAM_TICKS, -1)
  cond:setParameter(CONDITION_PARAM_SUBID, SUBID_ATTR_MOUNT)
  for k, v in pairs(map) do
    cond:setParameter(k, v)
    dprint("  setParameter %s(%d) = %d", PARAM_NAME[k] or tostring(k), k, v)
  end
  return cond
end

local function buildRegenCondition(hpGain, hpTicks, mpGain, mpTicks)
  local cond = Condition(CONDITION_REGENERATION, CONDITIONID_DEFAULT)
  cond:setParameter(CONDITION_PARAM_TICKS, -1)
  cond:setParameter(CONDITION_PARAM_SUBID, SUBID_REGEN_MOUNT)
  if (hpGain or 0) > 0 then
    cond:setParameter(CONDITION_PARAM_HEALTHGAIN, hpGain)
    cond:setParameter(CONDITION_PARAM_HEALTHTICKS, hpTicks or REGEN_TICKS_MS)
    dprint("  [REGEN] HP +%d / %dms", hpGain, hpTicks or REGEN_TICKS_MS)
  end
  if (mpGain or 0) > 0 then
    cond:setParameter(CONDITION_PARAM_MANAGAIN, mpGain)
    cond:setParameter(CONDITION_PARAM_MANATICKS, mpTicks or REGEN_TICKS_MS)
    dprint("  [REGEN] Mana +%d / %dms", mpGain, mpTicks or REGEN_TICKS_MS)
  end
  return cond
end

-- ================ CÁLCULO ================
local function playerHasMount(p, id)
  local ok = false
  -- algumas distros retornam erro se id inválido; protege:
  pcall(function() ok = p:hasMount(id) end)
  return ok
end

function MountOnly.compute(player)
  local totals = {}
  local regen  = { hp = 0, mp = 0, hpTicks = REGEN_TICKS_MS, mpTicks = REGEN_TICKS_MS }
  local mCount = 0

  for _, entry in ipairs(MountBonuses or {}) do
    local id   = entry.mount_id
    local name = entry.name or ("Mount #" .. tostring(id))
    local bon  = entry.bonuses or {}

    if playerHasMount(player, id) then
      mCount = mCount + 1
      dprint("Tem montaria: #%d - %s", id, name)

      for param, cfg in pairs(bon) do
        local val   = (type(cfg) == "table") and (cfg.value or 0) or tonumber(cfg) or 0
        local prev  = totals[param] or 0
        totals[param] = prev + val
        dprint("  +%d em %s(%d)", val, PARAM_NAME[param] or tostring(param), param)

        -- se vierem parâmetros de regen diretamente nas bonuses, soma também
        if param == CONDITION_PARAM_HEALTHGAIN then
          regen.hp = regen.hp + val
          regen.hpTicks = (cfg.ticks or regen.hpTicks or REGEN_TICKS_MS)
        elseif param == CONDITION_PARAM_MANAGAIN then
          regen.mp = regen.mp + val
          regen.mpTicks = (cfg.ticks or regen.mpTicks or REGEN_TICKS_MS)
        end
      end
    end
  end

  local pack = {
    totals = totals,
    mountsCount = mCount,
    sums = {
      hp = totals[CONDITION_PARAM_STAT_MAXHITPOINTS]  or 0,
      mp = totals[CONDITION_PARAM_STAT_MAXMANAPOINTS] or 0
    },
    regen = nil
  }

  if USE_REGEN_FOR_MOUNT and (regen.hp > 0 or regen.mp > 0) then
    pack.regen = {
      hp = regen.hp, mp = regen.mp,
      ticks = REGEN_TICKS_MS, hpTicks = regen.hpTicks, mpTicks = regen.mpTicks
    }
  end

  return pack
end

-- ================ APLICAÇÃO ================
function MountOnly.apply(player, pack)
  local p = player; if not p then return end
  local c = pack or MountOnly.compute(p)

  -- limpa condições antigas
  p:removeCondition(CONDITION_ATTRIBUTES,   CONDITIONID_DEFAULT, SUBID_ATTR_MOUNT)
  p:removeCondition(CONDITION_REGENERATION, CONDITIONID_DEFAULT, SUBID_REGEN_MOUNT)

  -- aplica ATTR
  local cond = buildAttrCondition(c.totals or {})
  p:addCondition(cond)

  -- aplica REGEN (opcional)
  if c.regen and ((c.regen.hp or 0) > 0 or (c.regen.mp or 0) > 0) then
    local creg = buildRegenCondition(c.regen.hp or 0, c.regen.hpTicks or c.regen.ticks,
                                     c.regen.mp or 0, c.regen.mpTicks or c.regen.ticks)
    p:addCondition(creg)
  end

  -- refill só do teto de MONTARIA
  local hpAdd = (c.totals or {})[CONDITION_PARAM_STAT_MAXHITPOINTS]  or 0
  local mpAdd = (c.totals or {})[CONDITION_PARAM_STAT_MAXMANAPOINTS] or 0
  if hpAdd > 0 then p:addHealth(hpAdd) end
  if mpAdd > 0 then p:addMana(mpAdd)   end
end

-- ================ LOGIN HOOK ================
function MountOnly.loginHook(player)
  dprint("Login MOUNT: %s (id=%s)", player:getName(), tostring(player:getId()))
  local pack = MountOnly.compute(player)
  MountOnly.apply(player, pack)
  BonusState[player:getId()] = BonusState[player:getId()] or {}
  BonusState[player:getId()].mount = pack     -- cache p/ !bonuses
  return true
end
