-- data/lib/010-unified_bonuses_bonusmap.lua
-- Mapa: cada entrada aplica 1x se o player tiver qualquer looktype listado com addon 3

-- ============================================================================
-- Aliases robustos para params do TFS (com fallbacks e custom IDs inofensivos)
-- ============================================================================
-- Observação: os "custom IDs" são seguros caso seu fork não possua o param.
-- Mantive alternativas comuns de forks antigos (STAT_*, sem STAT, etc).

-- Ofensivos/Skills
local SWORD    = _G.CONDITION_PARAM_SKILL_SWORD
             or _G.CONDITION_PARAM_STAT_SWORD
             or 10005

local AXE      = _G.CONDITION_PARAM_SKILL_AXE
             or _G.CONDITION_PARAM_STAT_AXE
             or 10006

local CLUB     = _G.CONDITION_PARAM_SKILL_CLUB
             or _G.CONDITION_PARAM_STAT_CLUB
             or 10007

local DISTANCE = _G.CONDITION_PARAM_SKILL_DISTANCE
             or _G.CONDITION_PARAM_STAT_DISTANCE
             or 10008

local FIST     = _G.CONDITION_PARAM_SKILL_FIST
             or _G.CONDITION_PARAM_STAT_FIST
             or 10009

local SHIELD   = _G.CONDITION_PARAM_SKILL_SHIELD
             or _G.CONDITION_PARAM_STAT_SHIELD
             or 10010

local FISHING  = _G.CONDITION_PARAM_SKILL_FISHING
             or _G.CONDITION_PARAM_STAT_FISHING
             or 10011

-- Atributos/Stats
local MAXHP = _G.CONDITION_PARAM_STAT_MAXHITPOINTS
          or _G.CONDITION_PARAM_MAXHITPOINTS
          or 10012

local MAXMP = _G.CONDITION_PARAM_STAT_MAXMANAPOINTS
          or _G.CONDITION_PARAM_MAXMANAPOINTS
          or 10013

-- Magic level é STAT no TFS; mantém fallback por segurança
local MAGIC = _G.CONDITION_PARAM_STAT_MAGICPOINTS
          or _G.CONDITION_PARAM_SKILL_MAGICPOINTS
          or 10004

-- Crítico / Leech (variantes comuns entre forks)
local CRIT = _G.CONDITION_PARAM_SKILL_CRITICAL_HIT_DAMAGE
         or _G.CONDITION_PARAM_CRITICAL_HIT_DAMAGE
         or _G.CONDITION_PARAM_CRITICAL_DAMAGE
         or 10001

local LIFE_LEECH = _G.CONDITION_PARAM_SKILL_LIFE_LEECH_AMOUNT
                or _G.CONDITION_PARAM_LIFE_LEECH_AMOUNT
                or 10002

local MANA_LEECH = _G.CONDITION_PARAM_SKILL_MANA_LEECH_AMOUNT
                or _G.CONDITION_PARAM_MANA_LEECH_AMOUNT
                or 10003

-- ============================================================================
-- Mapa de bônus por looktype (aplica 1x se o player tiver qualquer looktype com addon 3)
-- Use sempre os aliases acima dentro dos colchetes para evitar nil
-- ============================================================================

AddonBonuses = {
  { looktypes = {136,128}, bonuses = { [MAXHP]={value=4}, [SWORD]={value=1}, [AXE]={value=1}, [CLUB]={value=1}, [SHIELD]={value=1} } }, -- Citizen (♀136 / ♂128)
  { looktypes = {137,129}, bonuses = { [MAXHP]={value=4}, [SWORD]={value=1}, [AXE]={value=1}, [CLUB]={value=1}, [DISTANCE]={value=1}, [SHIELD]={value=1} } }, -- Hunter (♀137 / ♂129)
  { looktypes = {138,130}, bonuses = { [MAXHP]={value=4}, [MAXMP]={value=4}, [MAGIC]={value=1} } }, -- Mage (♀138 / ♂130)
  { looktypes = {139,131}, bonuses = { [MAXHP]={value=6}, [MAXMP]={value=6} } }, -- Knight (♀139 / ♂131)
  { looktypes = {140,132}, bonuses = { [MAXHP]={value=6}, [MAXMP]={value=6} } }, -- Noblewoman / Nobleman (♀140 / ♂132)
  { looktypes = {141,133}, bonuses = { [MAXHP]={value=6}, [MAXMP]={value=6} } }, -- Summoner (♀141 / ♂133)
  { looktypes = {142,134}, bonuses = { [MAXHP]={value=6}, [MAXMP]={value=6} } }, -- Warrior (♀142 / ♂134)
  { looktypes = {147,143}, bonuses = { [MAXHP]={value=6}, [MAXMP]={value=6} } }, -- Barbarian (♀147 / ♂143)
  { looktypes = {148,144}, bonuses = { [MAXHP]={value=6}, [MAXMP]={value=6} } }, -- Druid (♀148 / ♂144)
  { looktypes = {149,145}, bonuses = { [MAXHP]={value=6}, [MAXMP]={value=6} } }, -- Wizard (♀149 / ♂145)
  { looktypes = {150,146}, bonuses = { [MAXHP]={value=6}, [MAXMP]={value=6} } }, -- Oriental (♀150 / ♂146)
  { looktypes = {155,151}, bonuses = { [MAXHP]={value=6}, [MAXMP]={value=6} } }, -- Pirate (♀155 / ♂151)
  { looktypes = {156,152}, bonuses = { [MAXHP]={value=6}, [MAXMP]={value=6} } }, -- Assassin (♀156 / ♂152)
  { looktypes = {157,153}, bonuses = { [MAXHP]={value=6}, [MAXMP]={value=6} } }, -- Beggar (♀157 / ♂153)
  { looktypes = {158,154}, bonuses = { [MAXHP]={value=6}, [MAXMP]={value=6} } }, -- Shaman (♀158 / ♂154)
  { looktypes = {252,251}, bonuses = { [MAXHP]={value=6}, [MAXMP]={value=6} } }, -- Norsewoman / Norseman (♀252 / ♂251)
  { looktypes = {269,268}, bonuses = { [MAXHP]={value=6}, [MAXMP]={value=6} } }, -- Nightmare (♀269 / ♂268)
  { looktypes = {270,273}, bonuses = { [MAXHP]={value=6}, [MAXMP]={value=6} } }, -- Jester (♀270 / ♂273)
  { looktypes = {279,278}, bonuses = { [MAXHP]={value=6}, [MAXMP]={value=6} } }, -- Brotherhood (♀279 / ♂278)
  { looktypes = {288,289}, bonuses = { [MAXHP]={value=6}, [MAXMP]={value=6} } }, -- Demon Hunter (♀288 / ♂289)
  { looktypes = {324,325}, bonuses = { [DISTANCE] = { value = 1 } } }, -- Yalaharian (♀324 / ♂325)
  { looktypes = {329,328}, bonuses = { [SWORD] = { value = 1 } } }, -- Newly Wed (♀329 / ♂328)
  { looktypes = {336,335}, bonuses = { [FISHING] = { value = 2 } } }, -- Warmaster (♀336 / ♂335)
  { looktypes = {366,367}, bonuses = { [SHIELD] = { value = 2 } } }, -- Wayfarer (♀366 / ♂367)
  { looktypes = {431,430}, bonuses = { [FISHING] = { value = 2 } } }, -- Afflicted (♀431 / ♂430)
  { looktypes = {433,432}, bonuses = { [FISHING] = { value = 2 } } }, -- Elementalist (♀433 / ♂432)
  { looktypes = {464,463}, bonuses = { [AXE] = { value = 1 } } }, -- Deepling (♀464 / ♂463)
  { looktypes = {466,465}, bonuses = { [MAXHP]={value=6}, [MAXMP]={value=6} } }, -- Insectoid (♀466 / ♂465)
  { looktypes = {471,472}, bonuses = { [CLUB] = { value = 1 } } }, -- Entrepreneur (♀471 / ♂472)
  { looktypes = {513,512}, bonuses = { [MAXHP]={value=6}, [MAXMP]={value=6} } }, -- Crystal Warlord (♀513 / ♂512)
  { looktypes = {514,516}, bonuses = { [FISHING] = { value = 2 } } }, -- Soil Guardian (♀514 / ♂516)
  { looktypes = {542,541}, bonuses = { [MAXHP]={value=6}, [MAXMP]={value=6} } }, -- Demon (♀542 / ♂541)
  { looktypes = {575,574}, bonuses = { [MAGIC] = { value = 1 } } }, -- Cave Explorer (♀575 / ♂574)
  { looktypes = {578,577}, bonuses = { [SWORD] = { value = 1 } } }, -- Dream Warden (♀578 / ♂577)
  { looktypes = {618,610}, bonuses = { [FISHING] = { value = 2 } } }, -- Glooth Engineer (♀618 / ♂610)
  { looktypes = {620,619}, bonuses = { [FISHING] = { value = 2 } } }, -- Jersey (♀620 / ♂619)
  { looktypes = {632,633}, bonuses = { [AXE] = { value = 1 } } }, -- Champion (♀632 / ♂633)
  { looktypes = {635,634}, bonuses = { [DISTANCE] = { value = 1 } } }, -- Conjurer (♀635 / ♂634)
  { looktypes = {636,637}, bonuses = { [CLUB] = { value = 1 } } }, -- Beastmaster (♀636 / ♂637)
  { looktypes = {664,665}, bonuses = { [SHIELD] = { value = 2 } } }, -- Chaos Acolyte (♀664 / ♂665)
  { looktypes = {666,667}, bonuses = { [MAGIC] = { value = 1 } } }, -- Death Herald (♀666 / ♂667)
  { looktypes = {683,684}, bonuses = { [MAGIC] = { value = 1 } } }, -- Ranger (♀683 / ♂684)
  { looktypes = {694,695}, bonuses = { [FISHING] = { value = 2 } } }, -- Ceremonial Garb (♀694 / ♂695)
  { looktypes = {696,697}, bonuses = { [FISHING] = { value = 2 } } }, -- Puppeteer (♀696 / ♂697)
  { looktypes = {698,699}, bonuses = { [SHIELD] = { value = 2 } } }, -- Spirit Caller (♀698 / ♂699)
  { looktypes = {724,725}, bonuses = { [FIST] = { value = 1 } } }, -- Evoker (♀724 / ♂725)
  { looktypes = {732,733}, bonuses = { [DISTANCE] = { value = 1 } } }, -- Seaweaver (♀732 / ♂733)
  { looktypes = {745,746}, bonuses = { [AXE] = { value = 1 } } }, -- Recruiter (♀745 / ♂746)
  { looktypes = {749,750}, bonuses = { [SHIELD] = { value = 2 } } }, -- Sea Dog (♀749 / ♂750)
  { looktypes = {759,760}, bonuses = { [CLUB] = { value = 1 } } }, -- Royal Pumpkin (♀759 / ♂760)
  { looktypes = {845,846}, bonuses = { [MAGIC] = { value = 1 } } }, -- Rift Warrior (♀845 / ♂846)
  { looktypes = {852,853}, bonuses = { [MAGIC] = { value = 1 } } }, -- Winter Warden (♀852 / ♂853)
  { looktypes = {874,873}, bonuses = { [SWORD] = { value = 1 } } }, -- Philosopher (♀874 / ♂873)
  { looktypes = {885,884}, bonuses = { [MAGIC] = { value = 1 } } }, -- Arena Champion (♀885 / ♂884)
  { looktypes = {900,899}, bonuses = { [AXE] = { value = 1 } } }, -- Lupine Warden (♀900 / ♂899)
  { looktypes = {909,908}, bonuses = { [DISTANCE] = { value = 1 } } }, -- Grove Keeper (♀909 / ♂908)
  { looktypes = {929,931}, bonuses = { [SHIELD] = { value = 2 } } }, -- Festive (♀929 / ♂931)
  { looktypes = {956,955}, bonuses = { [SHIELD] = { value = 2 } } }, -- Pharaoh (♀956 / ♂955)
  { looktypes = {958,957}, bonuses = { [FISHING] = { value = 2 } } }, -- Trophy Hunter (♀958 / ♂957)
  { looktypes = {963,962}, bonuses = { [MAXHP]={value=6}, [MAXMP]={value=6} } }, -- Retro Warrior (♀963 / ♂962)
  { looktypes = {965,964}, bonuses = { [MAXHP]={value=6}, [MAXMP]={value=6} } }, -- Retro Summoner (♀965 / ♂964)
  { looktypes = {967,966}, bonuses = { [MAXHP]={value=6}, [MAXMP]={value=6} } }, -- Retro Noblewoman / Retro Nobleman (♀967 / ♂966)
  { looktypes = {969,968}, bonuses = { [MAXHP]={value=6}, [MAXMP]={value=6} } }, -- Retro Mage (♀969 / ♂968)
  { looktypes = {971,970}, bonuses = { [MAXHP]={value=6}, [MAXMP]={value=6} } }, -- Retro Knight (♀971 / ♂970)
  { looktypes = {973,972}, bonuses = { [MAXHP]={value=6}, [MAXMP]={value=6} } }, -- Retro Hunter (♀973 / ♂972)
  { looktypes = {975,974}, bonuses = { [MAXHP]={value=6}, [MAXMP]={value=6} } }, -- Retro Citizen (♀975 / ♂974)
  { looktypes = {1020,1021}, bonuses = { [AXE] = { value = 1 } } }, -- Herbalist (♀1020 / ♂1021)
  { looktypes = {1024,1023}, bonuses = { [MAGIC] = { value = 1 } } }, -- Sun Priest (♀1024 / ♂1023)
  { looktypes = {1043,1042}, bonuses = { [SHIELD] = { value = 2 } } }, -- Makeshift Warrior (♀1043 / ♂1042)
  { looktypes = {1050,1051}, bonuses = { [CLUB] = { value = 1 } } }, -- Siege Master (♀1050 / ♂1051)
  { looktypes = {1057,1056}, bonuses = { [DISTANCE] = { value = 1 } } }, -- Mercenary (♀1057 / ♂1056)
  { looktypes = {1070,1069}, bonuses = { [FISHING] = { value = 2 } } }, -- Battle Mage (♀1070 / ♂1069)
  { looktypes = {1095,1094}, bonuses = { [FIST] = { value = 1 } } }, -- Discoverer (♀1095 / ♂1094)
  { looktypes = {1103,1102}, bonuses = { [MAGIC] = { value = 1 } } }, -- Sinister Archer (♀1103 / ♂1102)
  { looktypes = {1128,1127}, bonuses = { [SHIELD] = { value = 2 } } }, -- Pumpkin Mummy (♀1128 / ♂1127)
  { looktypes = {1147,1146}, bonuses = { [FISHING] = { value = 2 } } }, -- Dream Warrior (♀1147 / ♂1146)
  { looktypes = {1162,1161}, bonuses = { [AXE] = { value = 1 } } }, -- Percht Raider (♀1162 / ♂1161)
  { looktypes = {1174,1173}, bonuses = { [DISTANCE] = { value = 1 } } }, -- Owl Keeper (♀1174 / ♂1173)
  { looktypes = {1187,1186}, bonuses = { [MAGIC] = { value = 1 } } }, -- Guidon Bearer (♀1187 / ♂1186)
  { looktypes = {1203,1202}, bonuses = { [FIST] = { value = 1 } } }, -- Void Master (♀1203 / ♂1202)
  { looktypes = {1205,1204}, bonuses = { [MAGIC] = { value = 1 } } }, -- Veteran Paladin (♀1205 / ♂1204)
  { looktypes = {1207,1206}, bonuses = { [SHIELD] = { value = 2 } } }, -- Lion of War (♀1207 / ♂1206)
  { looktypes = {1211,1210}, bonuses = { [MAXHP]={value=225}, [MAXMP]={value=225}, [SWORD]={value=5}, [AXE]={value=5}, [CLUB]={value=5}, [DISTANCE]={value=5}, [SHIELD]={value=5}, [MAGIC]={value=5} } }, -- Golden (♀1211 / ♂1210)
  { looktypes = {1244,1243}, bonuses = { [FIST] = { value = 1 } } }, -- Hand of the Inquisition (♀1244 / ♂1243)
  { looktypes = {1246,1245}, bonuses = { [DISTANCE] = { value = 1 } } }, -- Breezy Garb (♀1246 / ♂1245)
  { looktypes = {1252,1251}, bonuses = { [MAGIC] = { value = 1 } } }, -- Orcsoberfest Garb (♀1252 / ♂1251)
  { looktypes = {1271,1270}, bonuses = { [SWORD] = { value = 1 } } }, -- Poltergeist (♀1271 / ♂1270)
  { looktypes = {1280,1279}, bonuses = { [MAGIC] = { value = 1 } } }, -- Herder (♀1280 / ♂1279)
  { looktypes = {1283,1282}, bonuses = { [SHIELD] = { value = 2 } } }, -- Falconer (♀1283 / ♂1282)
  { looktypes = {1289,1288}, bonuses = { [FISHING] = { value = 2 } } }, -- Dragon Slayer (♀1289 / ♂1288)
  { looktypes = {1293,1292}, bonuses = { [AXE] = { value = 1 } } }, -- Trailblazer (♀1293 / ♂1292)
  { looktypes = {1323,1322}, bonuses = { [DISTANCE] = { value = 1 } } }, -- Revenant (♀1323 / ♂1322)
  { looktypes = {1332,1331}, bonuses = { [MAGIC] = { value = 1 } } }, -- Jouster (♀1332 / ♂1331)
  { looktypes = {1339,1338}, bonuses = { [CLUB] = { value = 1 } } }, -- Moth Cape (♀1339 / ♂1338)
  { looktypes = {1372,1371}, bonuses = { [MAGIC] = { value = 1 } } }, -- Rascoohan (♀1372 / ♂1371)
  { looktypes = {1383,1382}, bonuses = { [SHIELD] = { value = 2 } } }, -- Merry Garb (♀1383 / ♂1382)
  { looktypes = {1385,1384}, bonuses = { [FISHING] = { value = 2 } } }, -- Rune Master (♀1385 / ♂1384)
  { looktypes = {1387,1386}, bonuses = { [FIST] = { value = 1 } } }, -- Citizen of Issavi (♀1387 / ♂1386)
  { looktypes = {1416,1415}, bonuses = { [DISTANCE] = { value = 1 } } }, -- Forest Warden (♀1416 / ♂1415)
  { looktypes = {1437,1436}, bonuses = { [MAGIC] = { value = 1 } } }, -- Royal Bounacean Advisor (♀1437 / ♂1436)
  { looktypes = {1445,1444}, bonuses = { [SWORD] = { value = 1 } } }, -- Dragon Knight (♀1445 / ♂1444)
  { looktypes = {1450,1449}, bonuses = { [MAGIC] = { value = 1 } } }, -- Arbalester (♀1450 / ♂1449)
  { looktypes = {1456,1457}, bonuses = { [SHIELD] = { value = 2 } } }, -- Royal Costume (♀1456 / ♂1457)
  { looktypes = {1461,1460}, bonuses = { [FISHING] = { value = 2 } } }, -- Formal Dress (♀1461 / ♂1460)
  { looktypes = {1490,1489}, bonuses = { [AXE] = { value = 1 } } }, -- Ghost Blade (♀1490 / ♂1489)
  { looktypes = {1501,1500}, bonuses = { [DISTANCE] = { value = 1 } } }, -- Nordic Chieftain (♀1501 / ♂1500)
  { looktypes = {1569,1568}, bonuses = { [MAGIC] = { value = 1 } } }, -- Fire-Fighter (♀1569 / ♂1568)
  { looktypes = {1576,1575}, bonuses = { [CLUB] = { value = 1 } } }, -- Fencer (♀1576 / ♂1575)
  { looktypes = {1582,1581}, bonuses = { [MAGIC] = { value = 1 } } }, -- Shadowlotus Disciple (♀1582 / ♂1581)
  { looktypes = {1598,1597}, bonuses = { [SHIELD] = { value = 2 } } }, -- Ancient Aucar (♀1598 / ♂1597)
  { looktypes = {1613,1612}, bonuses = { [FISHING] = { value = 2 } } }, -- Frost Tracer (♀1613 / ♂1612)
  { looktypes = {1619,1618}, bonuses = { [FIST] = { value = 1 } } }, -- Armoured Archer (♀1619 / ♂1618)
  { looktypes = {1663,1662}, bonuses = { [DISTANCE] = { value = 1 } } }, -- Decaying Defender (♀1663 / ♂1662)
  { looktypes = {1676,1675}, bonuses = { [MAGIC] = { value = 1 } } }, -- Darklight Evoker (♀1676 / ♂1675)
  { looktypes = {1681,1680}, bonuses = { [SWORD] = { value = 1 } } }, -- Rotten Blood (♀1681 / ♂1680)
  { looktypes = {1714,1713}, bonuses = { [MAGIC] = { value = 1 } } }, -- Doom Knight (♀1714 / ♂1713)
  { looktypes = {1723,1722}, bonuses = { [SHIELD] = { value = 2 } } }, -- Draccoon Herald (♀1723 / ♂1722)
  { looktypes = {1726,1725}, bonuses = { [FISHING] = { value = 2 } } }, -- Celestial Avenger (♀1726 / ♂1725)
  { looktypes = {1746,1745}, bonuses = { [AXE] = { value = 1 } } }, -- Blade Dancer (♀1746 / ♂1745)

  -- Outfits Especiais e Promocionais Avançados
  { looktypes = {1846,1845}, bonuses = { [MAXHP]={value=300}, [MAXMP]={value=300}, [CRIT]={value=3} } }, -- Necromancer (♀1846 / ♂1845)
  { looktypes = {1848,1847}, bonuses = { [MAXHP]={value=140}, [MAXMP]={value=140}, [CRIT]={value=2} } }, -- Diamond (♀1848 / ♂1847)
  { looktypes = {1849},      bonuses = { [MAXHP]={value=90},  [MAXMP]={value=90},  [CRIT]={value=1} } }, -- Platinum (1849)

  { looktypes = {1775,1774}, bonuses = { [CLUB]    = { value = 1 } } }, -- Rootwalker (♀1775 / ♂1774)
  { looktypes = {1777,1776}, bonuses = { [SHIELD]  = { value = 1 } } }, -- Beekeeper (♀1777 / ♂1776)
  { looktypes = {1825,1824}, bonuses = { [FISHING] = { value = 1 } } }, -- Monk (♀1825 / ♂1824)
  { looktypes = {1808,1809}, bonuses = { [SWORD]   = { value = 1 } } }, -- Fiend Slayer (♀1808 / ♂1809)
  { looktypes = {1832,1831}, bonuses = { [AXE]     = { value = 1 } } }, -- Winged Druid (♀1832 / ♂1831)
  { looktypes = {1838,1837}, bonuses = { [DISTANCE]= { value = 1 } } }, -- Martial Artist (♀1838 / ♂1837)

  -- Outfits de Eventos Especiais
  { looktypes = {1858,1859}, bonuses = { [SWORD] = { value = 1 } } }, -- Angel Knight (♀1858 / ♂1859)
  { looktypes = {1868},      bonuses = { [MAGIC] = { value = 1 } } }, -- Angel (1868)
  { looktypes = {1866},      bonuses = { [SHIELD]= { value = 2 } } }, -- Demon Lancer (1866)
  { looktypes = {1869},      bonuses = { [FISHING]={ value = 2 } } }, -- Angel Wizard (1869)
  { looktypes = {1862},      bonuses = { [MAXHP]={value=15},  [MAXMP]={value=15} } }, -- Red Demon (1862)
  { looktypes = {1864},      bonuses = { [MAXHP]={value=15},  [MAXMP]={value=15} } }, -- Green Demon (1864)
  { looktypes = {1863},      bonuses = { [MAXHP]={value=15},  [MAXMP]={value=15} } }, -- White Demon (1863)
  { looktypes = {1865},      bonuses = { [MAXHP]={value=15},  [MAXMP]={value=15} } }, -- Blue Demon (1865)

}
