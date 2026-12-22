-- data/scripts/custom/addons_doll.lua
-- Revscript: Action + ModalWindow + CreatureEvent + onLogin

local MODAL_ID_ADDON_DOLL = 9020
local BTN_OK, BTN_CLOSE = 1, 2
local ADDON_DOLL_ITEMID = 8778

-- outfitKey -> {femaleLT, maleLT}
local available_outfits = {
["citizen"]={136,128},["hunter"]={137,129},["knight"]={139,131},["noblewoman"]={140,132},
["warrior"]={142,134},["barbarian"]={147,143},["druid"]={148,144},["wizard"]={149,145},
["oriental"]={150,146},["pirate"]={155,151},["assassin"]={156,152},["beggar"]={157,153},
["shaman"]={158,154},["norsewoman"]={252,251},["nightmare"]={269,268},["jester"]={270,273},
["brotherhood"]={279,278},["demonhunter"]={288,289},["yalaharian"]={324,325},["warmaster"]={336,335},
["wayfarer"]={366,367},["afflicted"]={431,430},["deepling"]={464,463},["insectoid"]={466,465},
["redbaron"]={471,472},["crystalwarlord"]={513,512},["soilguardian"]={514,516},
["entrepreneur"]={471,472},["caveexplorer"]={575,574},["dreamwarden"]={578,577},
["jersey"]={620,619},["champion"]={632,633},["ranger"]={683,684},["puppeteer"]={696,697},
["evoker"]={724,725},["recruiter"]={745,746},["seaweaver"]={732,733},["festive"]={929,931},
["pharaoh"]={956,955},["trophyhunter"]={958,957},["demon"]={542,541},["demon lancer"]={1866,1866},["conjurer"]={635,634},

-- ADDED FROM outfits.xml (entries that were missing)
["demolancer"]={1866,1866},
["discoverer"]={1095,1094},
["doom knight"]={1714,1713},
["draccoon herald"]={1723,1722},
["dragon knight"]={1445,1444},
["dragon slayer"]={1289,1288},
["dream warden"]={578,577},
["dream warrior"]={1147,1146},
["elementalist"]={433,432},
["falconer"]={1283,1282},
["fencer"]={1576,1575},
["fiend slayer"]={1808,1809},
["fire-fighter"]={1569,1568},
["forest warden"]={1416,1415},
["formal dress"]={1461,1460},
["frost tracer"]={1613,1612},
["ghost blade"]={1490,1489},
["glooth engineer"]={618,610},
["guidon bearer"]={1187,1186},
["herbalist"]={1020,1021},
["hand of the inquisition"]={1244,1243},
["herder"]={1280,1279},
["jouster"]={1332,1331},
["lion of war"]={1207,1206},
["lupine warden"]={900,899},
["merry garb"]={1383,1382},
["makeshift warrior"]={1043,1042},
["mercenary"]={1057,1056},
["monk"]={1825,1824},
["moth cape"]={1339,1338},
["newly wed"]={329,328},
["necromancer"]={1846,1845},
["nordic chieftain"]={1501,1500},
["orchsoberfest garb"]={1252,1251},
["percht raider"]={1162,1161},
["philosopher"]={874,873},
["pumpkin mummy"]={1128,1127},
["poltergeist"]={1271,1270},
["prospect"]={1103,1094},
["revenant"]={1323,1322},
["royal costume"]={1456,1457},
["royal pumpkin"]={759,760},
["royal advisor"]={1437,1436},
["sea dog"]={749,750},
["shadowlotus disciple"]={1582,1581},
["sinister archer"]={1103,1102},
["siege master"]={1050,1051},
["spirit caller"]={698,699},
["summoner"]={141,133},
["sun priest"]={1024,1023},
["trailblazer"]={1293,1292},
["veteran paladin"]={1205,1204},
["void master"]={1203,1202},
["winged druid"]={1832,1831},
["winter warden"]={852,853}
}








local DISPLAY_OUTFITS = {
  "citizen","hunter","knight","noblewoman","warrior","barbarian","druid","wizard","oriental",
"pirate","assassin","beggar","shaman","norsewoman","nightmare","jester","brotherhood",
"demonhunter","yalaharian","warmaster","wayfarer","afflicted","deepling","insectoid","redbaron",
"crystalwarlord","soilguardian","entrepreneur","caveexplorer","dreamwarden","jersey","champion",
"ranger","puppeteer","evoker","recruiter","seaweaver","festive","pharaoh","trophyhunter","demon lancer","conjurer","demon",


-- ADDED NAMES FROM outfits.xml (append)
"ancient aucar","angel","angel knight","angel wizard","arbalester","arena champion",
"armoured archer","battle mage","beastmaster","beekeeper","blade dancer",
"breezy garb","cave explorer","celestial avenger","ceremonial garb","decaying defender","demolancer",
"discoverer","doom knight","draccoon herald","dragon knight","dragon slayer","dream warden",
"dream warrior","elementalist","evoker","falconer","fencer","fiend slayer","fire-fighter",
"forest warden","formal dress","frost tracer","ghost blade","glooth engineer","guidon bearer",
"herbalist","hand of the inquisition","herder","jouster","jersey","lion of war","lupine warden",
"merry garb","makeshift warrior","mercenary","monk","moth cape","newly wed","necromancer",
"noblewoman","norsewoman","nordic chieftain","oriental","orchsoberfest garb","percht raider","pharaoh",
"philosopher","pumpkin mummy","puppeteer","poltergeist","prospect","recruiter","revenant","ranger",
"royal costume","royal pumpkin","royal advisor","sea dog","seaweaver","shadowlotus disciple",
"sinister archer","siege master","spirit caller","summoner","sun priest","trophy hunter","trailblazer",
"veteran paladin","void master","wayfarer","winged druid","winter warden","wizard","yalaharian"







}

local ADDON_DOLL_CHOICES = {}  -- [playerId] = { [choiceId] = {femaleLT, maleLT, key} }

local function ensureOutfitBase(player, lt)
  if player:hasOutfit(lt, 0) then
    return true
  end
  return player:addOutfit(lt)
end

local addon_doll = Action()

local function openAddonDoll(player)
  local window = ModalWindow(MODAL_ID_ADDON_DOLL, "Addon Doll", "Choose an outfit")
  local map = {}
  local cid = 100

  for _, key in ipairs(DISPLAY_OUTFITS) do
    local data = available_outfits[key]
    if data then
      local label = key:gsub("^%l", string.upper)
      window:addChoice(cid, label)
      map[cid] = { data[1], data[2], key }
      cid = cid + 1
    end
  end

  window:addButton(BTN_OK, "OK")
  window:addButton(BTN_CLOSE, "Close")
  window:setDefaultEnterButton(BTN_OK)
  window:setDefaultEscapeButton(BTN_CLOSE)

  ADDON_DOLL_CHOICES[player:getId()] = map
  window:sendToPlayer(player)
end

function addon_doll.onUse(player, item, fromPosition, target, toPosition, isHotkey)
  local parent = item:getTopParent()
  if not parent or type(parent) ~= "userdata" or not Player(parent) or parent:getId() ~= player:getId() then
    return true
  end
  if item:getId() ~= ADDON_DOLL_ITEMID then
    return true
  end
  openAddonDoll(player)
  return true
end

addon_doll:id(ADDON_DOLL_ITEMID)
addon_doll:register()

local addonHandler = CreatureEvent("AddonDollModalHandler")

function addonHandler.onModalWindow(player, modalId, buttonId, choiceId)
  if modalId ~= MODAL_ID_ADDON_DOLL then
    return true
  end

  local map = ADDON_DOLL_CHOICES[player:getId()]
  ADDON_DOLL_CHOICES[player:getId()] = nil

  if buttonId ~= BTN_OK or not choiceId or choiceId == 0 or not map or not map[choiceId] then
    return true
  end

  local entry = map[choiceId]
  local femaleLT, maleLT, key = entry[1], entry[2], entry[3]

  local item = player:getItemById(ADDON_DOLL_ITEMID, true)
  if not item then
    player:popupFYI("Erro: o item Addon Doll não está com você.")
    return true
  end

  -- Defense against any future alias pointing to Mage. Mage requires Ferumbras Hat.
  if femaleLT == 138 or maleLT == 130 then
    player:popupFYI("Use um Ferumbras Hat para receber os addons do Mage.")
    return true
  end
  local addons = 3
  local hasFullF = player:hasOutfit(femaleLT, addons)
  local hasFullM = player:hasOutfit(maleLT, addons)
  if hasFullF or hasFullM then
    player:popupFYI("You already have this outfit.")
    return true
  end

  ensureOutfitBase(player, femaleLT)
  ensureOutfitBase(player, maleLT)

  local okF = player:addOutfitAddon(femaleLT, addons)
  local okM = player:addOutfitAddon(maleLT, addons)

  if not okF and not okM then
    player:popupFYI("Falha ao conceder addon.")
    return true
  end

  item:remove()
  player:popupFYI(("You received the outfit: %s"):format(key))
  return true
end

addonHandler:register()

local loginAddon = CreatureEvent("RegisterAddonDollOnLogin")
function loginAddon.onLogin(player)
  player:registerEvent("AddonDollModalHandler")
  return true
end
loginAddon:register()
