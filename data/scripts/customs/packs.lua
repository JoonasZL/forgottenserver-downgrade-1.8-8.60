-- packs.lua (refactor: organizado e robusto)
-- Packs (backpack cheia), Item de Montarias, Item de Addons full
-- e BOXES que dão 1 item aleatório por pesos (raridade) com escala por nível.

----------------------------------
-- Config / Flags
----------------------------------
local DEBUG = false

local function logDebug(msg)
  if DEBUG then
    print("[packs.lua] " .. msg)
  end
end

----------------------------------
-- PACKS (backpack com itens)
----------------------------------
local PACKS = {
  -- Mage / Knight / Paladin (mesmos IDs do script original)
  [51532] = {51526, 51595, 51596, 51527, 51530, 51529, 51525, 51531, 51528}, -- Mage
  [51546] = {51561, 51562, 51563, 51542, 51544, 51543, 51541, 51545, 51564}, -- Knight
  [51540] = {51534, 51556, 51535, 51557, 51538, 51537, 51533, 51539, 51536}, -- Paladin
}
local BACKPACK_ID = 2854

----------------------------------
-- Itens especiais (montarias / addons)
----------------------------------
local MOUNT_ITEM_ID = 44052
local ADDON_ITEM_ID = 51315

-- Montarias únicas
local MOUNT_IDS = {
  1727, 1682, 1810, 1018, 1743, 1169, 1181, 1687, 1744, 1334, 1677, 1286,
  644,  1285, 1091, 1453, 1092, 629,  1742, 1448, 1459, 1191, 1269, 1321,
  1019, 1577, 1431, 883
}

-- Looktypes para addons full
local OUTFIT_IDS = {
  -- Citizen
  136, 128,
  -- Hunter
  137, 129,
  -- Mage
  138, 130,
  -- Knight
  139, 131,
  -- Nobleman
  140, 132,
  -- Summoner
  141, 133,
  -- Warrior
  142, 134,
  -- Wizard
  149, 145,
  -- Assassin
  156, 152,
  -- Brotherhood of Bones
  279, 278,
  -- Beggar
  157, 153,
  -- Crystal Warlord
  513, 512,
  -- Demon Hunter
  288, 289,
  -- Demon
  542, 541,
  -- Insectoid
  466, 465,
  -- Jester
  270, 273,
  -- Nightmare
  269, 268,
  -- Norseman
  252, 251,
  -- Retro Warrior
  963, 962,
  -- Retro Summoner
  965, 964,
  -- Retro Nobleman
  967, 966,
  -- Retro Mage
  969, 968,
  -- Retro Knight
  971, 970,
  -- Retro Hunter
  973, 972,
  -- Retro Citizen
  975, 974
}

----------------------------------
-- Utilitários
----------------------------------
local function uniqueInts(list)
  local seen, out = {}, {}
  for _, v in ipairs(list) do
    if not seen[v] then
      seen[v] = true
      table.insert(out, v)
    end
  end
  return out
end
local ALL_MOUNTS  = uniqueInts(MOUNT_IDS)
local ALL_OUTFITS = uniqueInts(OUTFIT_IDS)

-- roleta ponderada por "chance"
local function rollWeighted(entries)
  local total = 0
  for _, e in ipairs(entries) do
    total = total + (tonumber(e.chance) or 0)
  end
  if total <= 0 then return nil end
  local r = math.random(1, total)
  local acc = 0
  for _, e in ipairs(entries) do
    acc = acc + (tonumber(e.chance) or 0)
    if r <= acc then
      return e
    end
  end
  return entries[#entries]
end

----------------------------------
-- Raridades e Itens (pool base)
----------------------------------
local RARITY = {
  COMMON   = "common",
  UNCOMMON = "uncommon",
  RARE     = "rare",
  EPIC     = "epic",
  MYTHIC   = "mythic",
}

-- Peso base: o “quanto” esse item pesa quando Box=Lv3 (ponto de equilíbrio).
-- As boxes aplicam multiplicadores por raridade, deixando Lv1 mais difícil e Lv6 mais fácil.
local BASE_POOL = {
  -- ===== COMMON =====
  {id=51600, rarity=RARITY.COMMON,   base=80}, -- stamina refil
  {id=8153,  rarity=RARITY.COMMON,   base=75}, -- cave pass (1h, non-stack)
  {id=50320, rarity=RARITY.COMMON,   base=70}, -- alcove light
  {id=5803,  rarity=RARITY.COMMON,   base=65}, -- arbalest
  {id=3288,  rarity=RARITY.COMMON,   base=60}, -- magic sword
  {id=3387,  rarity=RARITY.COMMON,   base=60}, -- demon helmet
  {id=3388,  rarity=RARITY.COMMON,   base=60}, -- demon armor

  -- ===== UNCOMMON =====
  {id=3341,  rarity=RARITY.UNCOMMON, base=40}, -- arcane staff
  {id=8096,  rarity=RARITY.UNCOMMON, base=40}, -- hellforged axe
  {id=8060,  rarity=RARITY.UNCOMMON, base=38}, -- master archer's armor
  {id=8102,  rarity=RARITY.UNCOMMON, base=38}, -- emerald sword
  {id=8053,  rarity=RARITY.UNCOMMON, base=38}, -- fireborn giant armor
  {id=47370, rarity=RARITY.UNCOMMON, base=35}, -- amber bludgeon
  {id=47375, rarity=RARITY.UNCOMMON, base=35}, -- amber axe
  {id=47368, rarity=RARITY.UNCOMMON, base=35}, -- amber slayer
  {id=47371, rarity=RARITY.UNCOMMON, base=35}, -- amber bow
  {id=47372, rarity=RARITY.UNCOMMON, base=35}, -- amber wand

  -- Cobra set
  {id=30395, rarity=RARITY.UNCOMMON, base=32}, -- cobra club
  {id=30396, rarity=RARITY.UNCOMMON, base=32}, -- cobra axe
  {id=30398, rarity=RARITY.UNCOMMON, base=32}, -- cobra sword

  -- Gnome set
  {id=27648, rarity=RARITY.UNCOMMON, base=30}, -- gnome armor
  {id=27649, rarity=RARITY.UNCOMMON, base=30}, -- gnome legs
  {id=27650, rarity=RARITY.UNCOMMON, base=30}, -- gnome shield
  {id=27651, rarity=RARITY.UNCOMMON, base=30}, -- gnome sword

  -- ===== RARE =====
  {id=49520, rarity=RARITY.RARE,     base=18}, -- inferniarch bow
  {id=49522, rarity=RARITY.RARE,     base=18}, -- inferniarch arbalest
  {id=49523, rarity=RARITY.RARE,     base=18}, -- inferniarch battleaxe
  {id=49530, rarity=RARITY.RARE,     base=18}, -- inferniarch slayer
  {id=6527,  rarity=RARITY.RARE,     base=12}, -- the avenger
  {id=6529,  rarity=RARITY.RARE,     base=10}, -- soft boots (brand-new)

  -- Seasonal blades
  {id=29421, rarity=RARITY.RARE,     base=28}, -- summer blade
  {id=29422, rarity=RARITY.RARE,     base=28}, -- winter blade

  -- Lion set
  {id=34253, rarity=RARITY.RARE,     base=16}, -- lion axe
  {id=34155, rarity=RARITY.RARE,     base=16}, -- lion longsword
  {id=34154, rarity=RARITY.RARE,     base=16}, -- lion shield
  {id=34157, rarity=RARITY.RARE,     base=14}, -- lion plate
  {id=34152, rarity=RARITY.RARE,     base=14}, -- lion wand
  {id=34153, rarity=RARITY.RARE,     base=14}, -- lion spellbook

  -- ===== EPIC =====
  {id=51634, rarity=RARITY.EPIC,     base=6},  -- power helmet
  {id=51635, rarity=RARITY.EPIC,     base=6},  -- power armor
  {id=51636, rarity=RARITY.EPIC,     base=6},  -- power legs
  {id=51637, rarity=RARITY.EPIC,     base=6},  -- Power Boots
  {id=51646, rarity=RARITY.EPIC,     base=6},  -- power mage helmet
  {id=51647, rarity=RARITY.EPIC,     base=6},  -- power mage armor
  {id=51649, rarity=RARITY.EPIC,     base=6},  -- power mage legs
  {id=51648, rarity=RARITY.EPIC,     base=6},  -- Light Mage Boots

  {id=34092, rarity=RARITY.EPIC,     base=5},  -- soulshanks
  {id=34093, rarity=RARITY.EPIC,     base=5},  -- soulstrider
  {id=34091, rarity=RARITY.EPIC,     base=5},  -- soulhexer
  {id=34090, rarity=RARITY.EPIC,     base=4},  -- soultainter
  {id=34084, rarity=RARITY.EPIC,     base=4},  -- soulbiter
  {id=34085, rarity=RARITY.EPIC,     base=4},  -- souleater

  -- ===== MYTHIC =====
  {id=34109, rarity=RARITY.MYTHIC,   base=4},  -- bag you desire

  -- VIP / Especiais (mitificados – continuam raros)
  {id=51764, rarity=RARITY.MYTHIC,   base=2},  -- Blessing Amulet
  {id=51766, rarity=RARITY.MYTHIC,   base=2},  -- Olympic Flame
  {id=51763, rarity=RARITY.MYTHIC,   base=2},  -- Cover Amulet
  {id=51765, rarity=RARITY.MYTHIC,   base=2},  -- Super Backpack
  {id=9086,  rarity=RARITY.MYTHIC,   base=3},  -- BlessedSteak

  -- Kina VIP set
  {id=51739, rarity=RARITY.MYTHIC,   base=2},
  {id=51740, rarity=RARITY.MYTHIC,   base=2},
  {id=51741, rarity=RARITY.MYTHIC,   base=2},
  {id=51742, rarity=RARITY.MYTHIC,   base=2},
  {id=51751, rarity=RARITY.MYTHIC,   base=2},
  {id=51757, rarity=RARITY.MYTHIC,   base=2},

  -- Mage VIP set
  {id=51743, rarity=RARITY.MYTHIC,   base=2},
  {id=51744, rarity=RARITY.MYTHIC,   base=2},
  {id=51745, rarity=RARITY.MYTHIC,   base=2},
  {id=51746, rarity=RARITY.MYTHIC,   base=2},
  {id=51752, rarity=RARITY.MYTHIC,   base=2},
  {id=51759, rarity=RARITY.MYTHIC,   base=2},

  -- Pala VIP set
  {id=51747, rarity=RARITY.MYTHIC,   base=2},
  {id=51748, rarity=RARITY.MYTHIC,   base=2},
  {id=51749, rarity=RARITY.MYTHIC,   base=2},
  {id=51750, rarity=RARITY.MYTHIC,   base=2},
  {id=51753, rarity=RARITY.MYTHIC,   base=2},
  {id=51762, rarity=RARITY.MYTHIC,   base=2},

  -- VIP weapons
  {id=51756, rarity=RARITY.MYTHIC,   base=2},  -- Vip Sword
  {id=51755, rarity=RARITY.MYTHIC,   base=2},  -- Vip Axe
  {id=51754, rarity=RARITY.MYTHIC,   base=2},  -- Vip Club
  {id=51758, rarity=RARITY.MYTHIC,   base=2},  -- Vip Wand
  {id=51760, rarity=RARITY.MYTHIC,   base=2},  -- Vip CrossBow
  {id=51761, rarity=RARITY.MYTHIC,   base=2},  -- Vip Bow

  -- Passes / Elixires
  {id=51693, rarity=RARITY.MYTHIC,   base=3},  -- One Roullete Pass
  {id=51606, rarity=RARITY.MYTHIC,   base=1},  -- Eternal Elixir
}

----------------------------------
-- Multiplicadores por nível de Box
-- Lv1 é mais difícil; Lv6 é mais fácil.
----------------------------------
local BOX_LEVELS = {
  --           common  uncmn   rare   epic  mythic
  [51656] = { 1.00,   0.70,   0.45,  0.25, 0.12 }, -- Box Lv1
  [51657] = { 1.00,   0.85,   0.60,  0.35, 0.15 }, -- Box Lv2
  [51658] = { 1.00,   1.00,   0.75,  0.45, 0.20 }, -- Box Lv3
  [51659] = { 1.00,   1.10,   0.90,  0.60, 0.25 }, -- Box Lv4
  [51660] = { 1.00,   1.20,   1.10,  0.80, 0.35 }, -- Box Lv5
  [51661] = { 1.00,   1.30,   1.30,  1.00, 0.50 }, -- Box Lv6
}

local RARITY_INDEX = {
  [RARITY.COMMON]   = 1,
  [RARITY.UNCOMMON] = 2,
  [RARITY.RARE]     = 3,
  [RARITY.EPIC]     = 4,
  [RARITY.MYTHIC]   = 5,
}

local function scaledChance(base, mult)
  local v = math.floor((base or 0) * (mult or 0))
  if v < 1 then v = 1 end
  return v
end

-- Constrói as pools finais das boxes com chance escalada
local function buildBoxes()
  local out = {}
  for boxId, row in pairs(BOX_LEVELS) do
    local pool = {}
    for _, it in ipairs(BASE_POOL) do
      local idx = RARITY_INDEX[it.rarity] or 1
      local mult = row[idx] or 1.0
      local chance = scaledChance(it.base, mult)
      table.insert(pool, { id = it.id, chance = chance })
    end
    out[boxId] = pool
    logDebug(string.format("BOX %d construída com %d itens.", boxId, #pool))
  end
  return out
end

local BOXES = buildBoxes()

----------------------------------
-- Helpers: dar packs / boxes / montarias / addons
----------------------------------
local function givePackToPlayer(player, packId)
  local list = PACKS[packId]
  if not list then return false end

  local bpItem = Game.createItem(BACKPACK_ID, 1)
  if not bpItem or not bpItem:isContainer() then
    if bpItem then bpItem:remove() end
    player:sendCancelMessage("Backpack inválida (ID "..BACKPACK_ID..").")
    return false
  end

  for _, id in ipairs(list) do
    local added = bpItem:addItem(id, 1)
    if not added then
      bpItem:remove()
      player:sendCancelMessage("Falha ao inserir o item ID "..id.." (items.xml).")
      return false
    end
  end

  local ret = player:addItemEx(bpItem, true)
  if ret ~= RETURNVALUE_NOERROR then
    bpItem:remove()
    player:sendCancelMessage(Game.getReturnMessage(ret))
    return false
  end
  return true
end

local function openWeightedBox(player, boxId)
  local pool = BOXES[boxId]
  if not pool or #pool == 0 then
    player:sendCancelMessage("Esta box não possui recompensas configuradas.")
    return false
  end

  local picked = rollWeighted(pool)
  if not picked or not picked.id then
    player:sendCancelMessage("Falha ao sortear a recompensa da box.")
    return false
  end

  local ok = player:addItem(picked.id, 1, false)
  if not ok then
    player:sendCancelMessage("Sem espaço para receber o item. Libere espaço e tente novamente.")
    return false
  end

  local name = ItemType(picked.id):getName() or ("item " .. picked.id)
  player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You received from Random Surprise Box: 1 " .. name .. "!")
  player:getPosition():sendMagicEffect(CONST_ME_GIFT_WRAPS)
  return true
end

local function grantAllMounts(player)
  local added, already = 0, 0
  for _, id in ipairs(ALL_MOUNTS) do
    local ok, res = pcall(function() return player:addMount(id) end)
    if ok and res then added = added + 1 else already = already + 1 end
  end
  return added, already
end

local function grantFullAddons(player)
  local newOutfits, newAddons = 0, 0
  for _, lookType in ipairs(ALL_OUTFITS) do
    local okAddOutfit, addedOutfit = pcall(function() return player:addOutfit(lookType) end)
    if okAddOutfit and addedOutfit then newOutfits = newOutfits + 1 end
    local okA1, a1 = pcall(function() return player:addOutfitAddon(lookType, 1) end)
    local okA2, a2 = pcall(function() return player:addOutfitAddon(lookType, 2) end)
    if (okA1 and a1) or (okA2 and a2) then newAddons = newAddons + 1 end
  end
  return newOutfits, newAddons
end

----------------------------------
-- Action principal
----------------------------------
local promoPack = Action()

function promoPack.onUse(player, item, fromPosition, target, toPosition, isHotkey)
  local itemId = item:getId()

  -- Montarias
  if itemId == MOUNT_ITEM_ID then
    local added, already = grantAllMounts(player)
    item:remove(1)
    player:sendTextMessage(
      MESSAGE_INFO_DESCR,
      string.format("You received %d new mount(s). %d already owned.", added, already)
    )
    player:getPosition():sendMagicEffect(CONST_ME_GIFT_WRAPS)
    return true
  end

  -- Addons full
  if itemId == ADDON_ITEM_ID then
    local newOutfits, newAddons = grantFullAddons(player)
    item:remove(1)
    player:sendTextMessage(
      MESSAGE_EVENT_ADVANCE,
      string.format("Addons Pack: %d outfit(s) added. Addons applied to %d looktype(s).", newOutfits, newAddons)
    )
    player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
    return true
  end

  -- BOX (1 item aleatório via peso)
  if BOXES[itemId] then
    if openWeightedBox(player, itemId) then
      item:remove(1)
    end
    return true
  end

  -- PACK
  if PACKS[itemId] then
    if givePackToPlayer(player, itemId) then
      item:remove(1)
      player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You opened the Pack and received the items in a backpack!")
    end
    return true
  end

  player:sendCancelMessage("This item is not a valid pack/box/promo.")
  return true
end

-- Registros
promoPack:id(51532)
promoPack:id(51546)
promoPack:id(51540)
promoPack:id(MOUNT_ITEM_ID)
promoPack:id(ADDON_ITEM_ID)
promoPack:id(51656)
promoPack:id(51657)
promoPack:id(51658)
promoPack:id(51659)
promoPack:id(51660)
promoPack:id(51661)
promoPack:register()
