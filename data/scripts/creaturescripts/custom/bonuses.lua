-- data/scripts/talkactions/custom/bonuses.lua
-- !bonuses -> páginas 1 e 2 (Próximo / Fechar)
-- Pág.1: Montarias, Addons, Resets, Castelos (apenas WOE/WAR), Poção, Premium, AMMO, Totais
-- Pág.2: Cast + Potions Amplification/Resilience
-- DEBUG: "!bonuses debug on/off"

---------------------------------------
-- ========== CONFIG VISUAL ==========
---------------------------------------
local BONUS_UI = {
  WIN_MAIN = 1200,
  WIN_P2   = 1201,
  BTN_CLOSE= 1,
  BTN_NEXT = 2,
}
BonusPagerCache = BonusPagerCache or {}  -- [guid] = { p1="...", p2="..." }
BonusesDebug    = BonusesDebug    or {}  -- [guid] = true/false

---------------------------------------
-- ====== CONFIG lógicas ======
---------------------------------------
-- Castelos (WT/24H REMOVIDOS)
local DEFAULT_WOE_BONUS = 0.30   -- se CASTLE_BONUS.EXPERIENCE_BONUS não existir
local DEFAULT_WAR_BONUS = 0.30

-- Premium
local PREMIUM_BONUS = 0.25

-- Itens AMMO com bônus
local AMMO_BONUS_ITEMS = {
  [51531] = { name = "Soul Mage Skull",     bonus = 0.10 },
  [51539] = { name = "Soul Pally Radiance", bonus = 0.10 },
  [51545] = { name = "Falcon Kina Honour",  bonus = 0.10 },
}

-- Storages da poção de EXP
local POT_STOR = { type = 58901, value = 58902, expire = 58903 }

-- Storages de reset
local STORAGE_RESET_COUNT   = 10003
local STORAGE_BONUS_HP      = 10001
local STORAGE_BONUS_MP      = 10002
local STORAGE_BONUS_HEALING = 10004

-- Storage de CAST (fallback caso não exista em Storage)
local STORAGE_IS_CASTING = (Storage and Storage.isCasting) or 51199

---------------------------------------
-- ====== Helpers / DEBUG =====
---------------------------------------
local function fmtSigned(n) return (n >= 0 and ("+"..n) or tostring(n)) end
local function round(x, p) local m = 10^(p or 2); return math.floor(x*m+0.5)/m end
local function fmtMul(x) return string.format("x%.2f", round(x, 2)) end
local function fmtPctVal(x) return math.floor(x * 100 + 0.5) end
local function fmtPct(x) return string.format("+%d%%", fmtPctVal(x)) end
local function wrapCommaList(items, maxChars)
  local lines, line = {}, ""
  for _, s in ipairs(items or {}) do
    local add = (line == "" and s) or (line .. ", " .. s)
    if #add > (maxChars or 40) then table.insert(lines, line); line = s else line = add end
  end
  if line ~= "" then table.insert(lines, line) end
  return lines
end
local function sortByNameFromMap(map)
  local arr = {}
  for id, info in pairs(map or {}) do
    table.insert(arr, {id=id, name=(info and info.name) or tostring(id), info=info})
  end
  table.sort(arr, function(a,b) return a.name:lower() < b.name:lower() end)
  return arr
end
local function isDebugOn(player) return BonusesDebug[player:getGuid()] == true end
local function dbg(player, msg)
  if isDebugOn(player) then
    player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, "[!bonuses:debug] "..tostring(msg))
  end
end

-- monta lista sem nils (evita que ipairs pare)
local function packKeys(...)
  local out, n = {}, select("#", ...)
  for i=1,n do
    local k = select(i, ...)
    if k ~= nil then table.insert(out, k) end
  end
  return out
end

---------------------------------------
-- ====== Addons/Mounts libs (opcional) ======
---------------------------------------
-- HP/MP KEYS (numéricos e string; cobrindo mapeamentos comuns)
local HP_KEYS = packKeys(
  _G.CONDITION_PARAM_STAT_MAXHITPOINTS,
  _G.CONDITION_PARAM_MAXHITPOINTS,
  6, 27, "6", "27", 10012, "10012", "HP", "MaxHP", "MAXHP", "maxhp", "max_hitpoints"
)
local MP_KEYS = packKeys(
  _G.CONDITION_PARAM_STAT_MAXMANAPOINTS,
  _G.CONDITION_PARAM_MAXMANAPOINTS,
  7, 28, "7", "28", 10013, "10013", "MP", "MaxMP", "MAXMP", "maxmp", "max_manapoints"
)

-- somador tolerante num<->str com debug
local function sumByKeys(t, keys, player, label)
  local s = 0
  for _, k in ipairs(keys) do
    local v = t[k]
    if v == nil and type(k) == "number" then
      v = t[tostring(k)]
    elseif v == nil and type(k) == "string" and k:match("^%d+$") then
      v = t[tonumber(k)]
    end
    if v ~= nil then
      s = s + (tonumber(v) or 0)
      dbg(player, string.format("Somando %s key=%s val=%s", label or "?", tostring(k), tostring(v)))
    end
  end
  return s
end

local function ensureLibsLoaded(player)
  local ok1 = true; if not AddonBonuses then ok1 = pcall(function() dofile('data/lib/010-unified_bonuses_bonusmap.lua') end) end
  local ok2 = true; if not AddonOnly   then ok2 = pcall(function() dofile('data/lib/011-addon_bonuses_core.lua') end) end
  local ok3 = true; if not MountOnly   then ok3 = pcall(function() dofile('data/lib/012-mount_bonuses_core.lua') end) end
  dbg(player, "Libs: bonusmap="..tostring(ok1).." addon_core="..tostring(ok2).." mount_core="..tostring(ok3))
end

---------------------------------------
-- ====== Addons / Mounts ======
---------------------------------------
local function recomputeAddonsDirect(player)
  ensureLibsLoaded(player)
  local totals, fullCount = {}, 0
  local parts = {}
  if type(AddonBonuses) ~= "table" then
    return { full=0, hp=0, mp=0, parts={} }
  end
  for _, entry in ipairs(AddonBonuses) do
    local hasFull = false
    for _, lt in ipairs(entry.looktypes or {}) do
      local ok = false; pcall(function() ok = player:hasOutfit(lt, 3) end)
      if ok then hasFull = true; break end
    end
    if hasFull then
      fullCount = fullCount + 1
      for param, cfg in pairs(entry.bonuses or {}) do
        local v = (type(cfg) == "table") and (cfg.value or 0) or tonumber(cfg) or 0
        totals[param] = (totals[param] or 0) + v
      end
    end
  end
  local skillsList = {
    { key = _G.CONDITION_PARAM_SKILL_FIST,       label = "Fist" },
    { key = _G.CONDITION_PARAM_SKILL_CLUB,       label = "Club" },
    { key = _G.CONDITION_PARAM_SKILL_SWORD,      label = "Sword" },
    { key = _G.CONDITION_PARAM_SKILL_AXE,        label = "Axe" },
    { key = _G.CONDITION_PARAM_SKILL_DISTANCE,   label = "Distance" },
    { key = _G.CONDITION_PARAM_SKILL_SHIELD,     label = "Shielding" },
    { key = _G.CONDITION_PARAM_SKILL_FISHING,    label = "Fishing" },
    { key = _G.CONDITION_PARAM_STAT_MAGICPOINTS, label = "Magic" },
  }
  for _, it in ipairs(skillsList) do
    local v = totals[it.key] or 0
    if v ~= 0 then table.insert(parts, string.format("%s +%d", it.label, v)) end
  end
  local hp = sumByKeys(totals, HP_KEYS, player, "ADDON_HP")
  local mp = sumByKeys(totals, MP_KEYS, player, "ADDON_MP")
  return { full = fullCount, hp = hp, mp = mp, parts = parts }
end

local function recomputeMountsDirect(player)
  ensureLibsLoaded(player)
  local totals, mCount = {}, 0
  if type(MountBonuses) ~= "table" then
    return { count=0, hp=0, mp=0 }
  end
  for _, entry in ipairs(MountBonuses) do
    local id = entry.mount_id
    local has = false; pcall(function() has = player:hasMount(id) end)
    if has then
      mCount = mCount + 1
      for param, cfg in pairs(entry.bonuses or {}) do
        local v = (type(cfg) == "table") and (cfg.value or 0) or tonumber(cfg) or 0
        totals[param] = (totals[param] or 0) + v
      end
    end
  end
  local hp = sumByKeys(totals, HP_KEYS, player, "MOUNT_HP")
  local mp = sumByKeys(totals, MP_KEYS, player, "MOUNT_MP")
  return { count = mCount, hp = hp, mp = mp }
end

local function computeAddons(player)
  ensureLibsLoaded(player)
  local pack = (AddonOnly and AddonOnly.compute and AddonOnly.compute(player)) or { totals={}, sums={}, fullAddonCount=0 }
  local totals = pack.totals or {}
  local sums   = pack.sums   or {}

  local hp = sums.hp or sumByKeys(totals, HP_KEYS, player, "ADDON_HP")
  local mp = sums.mp or sumByKeys(totals, MP_KEYS, player, "ADDON_MP")

  local parts = {}
  local skillsList = {
    { key = _G.CONDITION_PARAM_SKILL_FIST,       label = "Fist" },
    { key = _G.CONDITION_PARAM_SKILL_CLUB,       label = "Club" },
    { key = _G.CONDITION_PARAM_SKILL_SWORD,      label = "Sword" },
    { key = _G.CONDITION_PARAM_SKILL_AXE,        label = "Axe" },
    { key = _G.CONDITION_PARAM_SKILL_DISTANCE,   label = "Distance" },
    { key = _G.CONDITION_PARAM_SKILL_SHIELD,     label = "Shielding" },
    { key = _G.CONDITION_PARAM_SKILL_FISHING,    label = "Fishing" },
    { key = _G.CONDITION_PARAM_STAT_MAGICPOINTS, label = "Magic" },
  }
  for _, it in ipairs(skillsList) do
    local v = totals[it.key] or 0
    if v ~= 0 then table.insert(parts, string.format("%s +%d", it.label, v)) end
  end

  if (hp == 0 and mp == 0) then
    return recomputeAddonsDirect(player)
  end
  return { full = pack.fullAddonCount or 0, hp = hp, mp = mp, parts = parts }
end

local function computeMounts(player)
  ensureLibsLoaded(player)
  local pack = (MountOnly and MountOnly.compute and MountOnly.compute(player)) or { totals={}, mountsCount=0, sums={} }
  local totals = pack.totals or {}
  local sums   = pack.sums   or {}

  local hp = sums.hp or sumByKeys(totals, HP_KEYS, player, "MOUNT_HP")
  local mp = sums.mp or sumByKeys(totals, MP_KEYS, player, "MOUNT_MP")
  if (hp == 0 and mp == 0) then
    return recomputeMountsDirect(player)
  end
  return { count = pack.mountsCount or 0, hp = hp, mp = mp }
end

---------------------------------------
-- ====== DB / Castelos (WOE/WAR) / Poção / Premium / AMMO / Reset ======
---------------------------------------
local function dbNow()
  local q = db.storeQuery("SELECT UNIX_TIMESTAMP() AS now;")
  if not q then return 0 end
  local n = result.getNumber(q, "now") or 0
  result.free(q)
  return n
end

-- SÓ WOE
local function checkCastleWOE(player)
  local guild = player:getGuild()
  if not guild then return false, nil, 1.0 end
  local gid = guild:getId()
  if CASTLE_BONUS and CASTLE_BONUS.checkDominantGuild then
    local active, _ = CASTLE_BONUS.checkDominantGuild(gid, "WOE")
    if active then
      local mult = CASTLE_BONUS.EXPERIENCE_BONUS or (1 + DEFAULT_WOE_BONUS)
      return true, ("WOE "..fmtPct(mult-1)), mult
    end
  end
  return false, nil, 1.0
end

-- SÓ WAR
local function checkCastleWAR(player)
  local guild = player:getGuild()
  if not guild then return false, nil, 1.0 end
  local gid = guild:getId()
  local q = db.storeQuery("SELECT `guild_id` FROM `castle_war` WHERE `active` = 1")
  if not q then return false, nil, 1.0 end
  local dbGuildId = result.getDataInt(q, "guild_id")
  result.free(q)
  if dbGuildId == gid then
    local mult = 1 + DEFAULT_WAR_BONUS
    return true, ("WAR "..fmtPct(mult-1)), mult
  end
  return false, nil, 1.0
end

local function computeCastles(player)
  local lines, total = {}, 1.0
  local ok1, txt1, m1 = checkCastleWOE(player)
  if ok1 then table.insert(lines, "• "..txt1); total = total * m1 end
  local ok3, txt3, m3 = checkCastleWAR(player)
  if ok3 then table.insert(lines, "• "..txt3); total = total * m3 end
  if #lines == 0 then table.insert(lines, "• Inativos") end
  return { lines = lines, totalMult = total }
end

-- Poção
local function computePotion(player)
  local now    = os.time()
  local typ    = player:getStorageValue(POT_STOR.type)   or 0
  local expire = player:getStorageValue(POT_STOR.expire) or 0
  local valK   = player:getStorageValue(POT_STOR.value)  or 0
  local mult   = (valK > 0) and (valK / 1000) or 1.0
  local function fmtDur(sec)
    if not sec or sec <= 0 then return "0s" end
    local d = math.floor(sec/86400); sec = sec%86400
    local h = math.floor(sec/3600);  sec = sec%3600
    local m = math.floor(sec/60);    sec = sec%60
    local out = {}
    if d > 0 then table.insert(out, d.."d") end
    if h > 0 then table.insert(out, h.."h") end
    if m > 0 then table.insert(out, m.."m") end
    if #out == 0 then table.insert(out, sec.."s") end
    return table.concat(out, " ")
  end
  if typ > 0 and expire > now and mult > 1.0 then
    local left  = expire - now
    return { active = true, text = string.format("• Poção ativa: %s (restam %s)", fmtPct(mult-1), fmtDur(left)), mult = mult }
  end
  return { active = false, text = "• Poção: Inativa", mult = 1.0 }
end

-- Premium
local function computePremium(player)
  local q = db.storeQuery("SELECT UNIX_TIMESTAMP() AS now, `premium_ends_at` FROM `accounts` WHERE `id` = " .. db.escapeString(player:getAccountId()) .. " LIMIT 1;")
  if not q then return { active = false, text = "• Premium: Indisponível", mult = 1.0 } end
  local now  = result.getNumber(q, "now") or 0
  local pend = result.getNumber(q, "premium_ends_at") or 0
  result.free(q)
  local function fmtDur(sec)
    if not sec or sec <= 0 then return "0s" end
    local d = math.floor(sec/86400); sec = sec%86400
    local h = math.floor(sec/3600);  sec = sec%3600
    local m = math.floor(sec/60);    sec = sec%60
    local out = {}
    if d > 0 then table.insert(out, d.."d") end
    if h > 0 then table.insert(out, h.."h") end
    if m > 0 then table.insert(out, m.."m") end
    if #out == 0 then table.insert(out, sec.."s") end
    return table.concat(out, " ")
  end
  if pend > now then
    local left = pend - now
    local mult = 1 + PREMIUM_BONUS
    return { active = true, text = string.format("• Premium: %s (expira em %s)", fmtPct(mult-1), fmtDur(left)), mult = mult }
  end
  return { active = false, text = "• Premium: Conta FREE (sem bônus)", mult = 1.0 }
end

-- AMMO
local function computeAmmoItem(player)
  local it = player:getSlotItem(CONST_SLOT_AMMO)
  if not it then
    return { active = false, text = "• AMMO: Nenhum item de bônus", mult = 1.0 }
  end
  local cfg = AMMO_BONUS_ITEMS[it:getId()]
  if not cfg then
    return { active = false, text = "• AMMO: Nenhum item de bônus", mult = 1.0 }
  end
  local mult = 1 + (cfg.bonus or 0.10)
  return { active = true, text = string.format("• AMMO: %s (%s)", cfg.name or "Item", fmtPct(mult-1)), mult = mult }
end

-- Reset
local function getResetConfig()
  return _G.resetLevel or {
    {min = 1,  max = 20, level = 700, cost = 1000000},
    {min = 21, max = 40, level = 750, cost = 1500000},
    {min = 41, max = 60, level = 800, cost = 2000000},
    {min = 61, max = 90, level = 850, cost = 2500000},
    {min = 91, max = 100, level = 900, cost = 3000000},
  }
end
local function getStageIndexByResets(resets, resetCfg)
  for i, row in ipairs(resetCfg) do
    if resets >= row.min and resets <= (row.max or math.huge) then
      return i
    end
  end
  return #resetCfg
end
local function getExpAndDmgStageBonus(stageIndex)
  local expTable = _G.resetExpBonus or {2, 4, 6, 8, 10}
  local b = expTable[stageIndex] or expTable[#expTable] or 0
  return b, b
end
local function computeResetBonuses(player)
  local resetCfg  = getResetConfig()
  local resets    = math.max(player:getStorageValue(STORAGE_RESET_COUNT) or 0, 0)
  local resetStat       = _G.resetStat or 1   -- +X% por reset acumulado
  local healingHPMPPct  = resets * resetStat
  local stageIndex      = getStageIndexByResets(math.max(resets, 1), resetCfg)
  local expStage, dmgStage = getExpAndDmgStageBonus(stageIndex)
  local expMult = 1 + (expStage / 100.0)
  local lines = {
    string.format("• Resets: %d", resets),
    string.format("• Acumulado: +%d%% Healing / +%d%% HP/MP", healingHPMPPct, healingHPMPPct),
    string.format("• Estágio atual: +%d%% EXP, +%d%% Damage", expStage, dmgStage),
  }
  return { lines = lines, expMult = expMult }
end

---------------------------------------
-- ====== POTIONS MAPS (auto-load + fallback) ======
---------------------------------------
local function ensurePotionsMaps(player)
  if _G.potions_amplification and _G.potions_resilience then return end
  local candidates = {
    'data/lib/custom/potions_amp_resi.lua',
    'data/lib/potions_amp_resi.lua',
    'data/scripts/lib/potions_amp_resi.lua',
    'data/scripts/actions/custom/potions_amp_resi.lua',
    'data/scripts/actions/potions_amp_resi.lua',
  }
  for _, path in ipairs(candidates) do
    local ok = pcall(function() dofile(path) end)
    dbg(player, "Carregando potions: "..path.." ok="..tostring(ok))
    if _G.potions_amplification and _G.potions_resilience then break end
  end
  if not _G.potions_amplification then
    potions_amplification = {
      [36736] = { storage = Storage and Storage.STORAGEVALUE_FIREAMPLIFICATION,    name = "Fire Amplification" },
      [36737] = { storage = Storage and Storage.STORAGEVALUE_ICEAMPLIFICATION,     name = "Ice Amplification" },
      [36738] = { storage = Storage and Storage.STORAGEVALUE_EARTHAMPLIFICATION,   name = "Earth Amplification" },
      [36739] = { storage = Storage and Storage.STORAGEVALUE_ENERGYAMPLIFICATION,  name = "Energy Amplification" },
      [36740] = { storage = Storage and Storage.STORAGEVALUE_HOLYAMPLIFICATION,    name = "Holy Amplification" },
      [36741] = { storage = Storage and Storage.STORAGEVALUE_DEATHAMPLIFICATION,   name = "Death Amplification" },
      [36742] = { storage = Storage and Storage.STORAGEVALUE_PHYSICALAMPLIFICATION,name = "Physical Amplification" },
    }
  end
  if not _G.potions_resilience then
    potions_resilience = {
      [36729] = { storage = Storage and Storage.STORAGEVALUE_FIRERESILIENCE,     name = "Fire Resilience" },
      [36730] = { storage = Storage and Storage.STORAGEVALUE_ICERESILIENCE,      name = "Ice Resilience" },
      [36731] = { storage = Storage and Storage.STORAGEVALUE_EARTHRESILIENCE,    name = "Earth Resilience" },
      [36732] = { storage = Storage and Storage.STORAGEVALUE_ENERGYRESILIENCE,   name = "Energy Resilience" },
      [36733] = { storage = Storage and Storage.STORAGEVALUE_HOLYRESILIENCE,     name = "Holy Resilience" },
      [36734] = { storage = Storage and Storage.STORAGEVALUE_DEATHRESILIENCE,    name = "Death Resilience" },
      [36735] = { storage = Storage and Storage.STORAGEVALUE_PHYSICALRESILIENCE, name = "Physical Resilience" },
    }
  end
end

---------------------------------------
-- ====== PÁGINAS ======
---------------------------------------
local function buildPage1(player, mounts, addons, castles, potion, premium, ammoItem, resetPack)
  local lines = {}
  table.insert(lines, "— Seus Bônus (1/2) —\n")
  table.insert(lines, "[Montarias]")
  table.insert(lines, string.format("• Quantidade: %d", mounts.count))
  table.insert(lines, string.format("• HP/Mana: %s HP / %s Mana\n", fmtSigned(mounts.hp), fmtSigned(mounts.mp)))

  table.insert(lines, "[Outfits (Addons completos)]")
  table.insert(lines, string.format("• Quantidade: %d", addons.full))
  table.insert(lines, string.format("• HP/Mana: %s HP / %s Mana", fmtSigned(addons.hp), fmtSigned(addons.mp)))
  local parts = wrapCommaList(addons.parts, 40)
  if #parts > 0 then
    table.insert(lines, "• Skills:")
    for _, ln in ipairs(parts) do table.insert(lines, "  – " .. ln) end
  end
  table.insert(lines, "")

  table.insert(lines, "[Bônus de Reset]")
  for _, ln in ipairs(resetPack.lines) do table.insert(lines, ln) end
  table.insert(lines, "")

  table.insert(lines, "[Experiência — Castelos (apenas WOE/WAR)]")
  for _, ln in ipairs(castles.lines) do table.insert(lines, ln) end
  table.insert(lines, "")

  table.insert(lines, "[Experiência — Poção]")
  table.insert(lines, potion.text)
  table.insert(lines, "")

  table.insert(lines, "[Experiência — Premium]")
  table.insert(lines, premium.text)
  table.insert(lines, "")

  table.insert(lines, "[Experiência — AMMO]")
  table.insert(lines, ammoItem.text)
  table.insert(lines, "")

  -- ======= RESUMO EM % (sem 'Base') =======
  local pctCastles = fmtPctVal(castles.totalMult - 1)        -- ex.: 30%
  local pctPotion  = fmtPctVal(potion.mult - 1)              -- ex.: 150%
  local pctPremium = fmtPctVal(premium.mult - 1)             -- ex.: 20%
  local pctAmmo    = fmtPctVal(ammoItem.mult - 1)            -- ex.: 10%
  local pctReset   = fmtPctVal(resetPack.expMult - 1)        -- ex.: 2%

  table.insert(lines, "[Experiência — Resumo (% por fonte)]")
  table.insert(lines, string.format("• Castelos: %d%%", pctCastles))
  table.insert(lines, string.format("• Poção:    %d%%", pctPotion))
  table.insert(lines, string.format("• Premium:  %d%%", pctPremium))
  table.insert(lines, string.format("• AMMO:     %d%%", pctAmmo))
  table.insert(lines, string.format("• Reset:    %d%%", pctReset))

  -- soma simples e total real (multiplicativo)
  local simpleSum = pctCastles + pctPotion + pctPremium + pctAmmo + pctReset
  local realMult  = castles.totalMult * potion.mult * premium.mult * ammoItem.mult * resetPack.expMult
  local realPct   = fmtPctVal(realMult - 1)

  table.insert(lines, "")
  table.insert(lines, string.format("Soma simples: +%d%%", simpleSum))
  table.insert(lines, string.format("Total real (multiplicativo): +%d%%  (%s)", realPct, fmtMul(realMult)))

  -- Totais de Atributo
  local totalHP2 = (mounts.hp or 0) + (addons.hp or 0)
  local totalMP2 = (mounts.mp or 0) + (addons.mp or 0)
  table.insert(lines, "")
  table.insert(lines, "[Totais de Atributo]")
  table.insert(lines, string.format("• Teto extra: %s HP / %s Mana", fmtSigned(totalHP2), fmtSigned(totalMP2)))

  return table.concat(lines, "\n")
end

local function buildPage2(player)
  ensurePotionsMaps(player)
  local lines = {}
  local percentPerStack = (AMP_RESI and AMP_RESI.PERCENT_PER_STACK) or 1
  table.insert(lines, "— Seus Bônus (2/2) — Cast & Potions —\n")

  -- CAST
  if player:getStorageValue(STORAGE_IS_CASTING) == 1 then
    table.insert(lines, "Cast System: On.")
    table.insert(lines, "[+] Exp Bonus: +10%.\n")
  else
    table.insert(lines, "Cast System: Off.\n")
  end

  -- Potions Amplification
  if _G.potions_amplification and next(_G.potions_amplification) then
    table.insert(lines, "[Potions Amplification]")
    for _, row in ipairs(sortByNameFromMap(_G.potions_amplification)) do
      local info = row.info
      if info and info.storage then
        local v = player:getStorageValue(info.storage) or 0
        if v < 0 then v = 0 end
        local percent = v * percentPerStack
        table.insert(lines, string.format("[+] %s: %d%% (%d/%d).", info.name or row.name, percent, v, info.maxIncrease or 10))
      end
    end
    table.insert(lines, "")
  else
    table.insert(lines, "[Potions Amplification]\n(Nenhum mapeamento encontrado.)\n")
  end

  -- Potions Resilience
  if _G.potions_resilience and next(_G.potions_resilience) then
    table.insert(lines, "[Potions Resilience]")
    for _, row in ipairs(sortByNameFromMap(_G.potions_resilience)) do
      local info = row.info
      if info and info.storage then
        local v = player:getStorageValue(info.storage) or 0
        if v < 0 then v = 0 end
        local percent = v * percentPerStack
        table.insert(lines, string.format("[+] %s: %d%% (%d/%d).", info.name or row.name, percent, v, info.maxIncrease or 10))
      end
    end
  else
    table.insert(lines, "[Potions Resilience]\n(Nenhum mapeamento encontrado.)")
  end

  return table.concat(lines, "\n")
end

---------------------------------------
-- ====== TALK: !bonuses ======
---------------------------------------
_G.BONUS_FULL_DEBUG = true

local function bonusTrace(player, message)
  if not _G.BONUS_FULL_DEBUG then
    return
  end

  local text = "[!bonus:debug] " .. tostring(message)
  print(text)

  if player then
    pcall(function()
      player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, text)
    end)
  end
end

local function bonusStep(player, label, callback)
  bonusTrace(player, "START " .. label)

  local ok, result = xpcall(callback, function(err)
    if debug and debug.traceback then
      return debug.traceback(tostring(err), 2)
    end
    return tostring(err)
  end)

  if not ok then
    bonusTrace(player, "ERRO " .. label .. ": " .. tostring(result))
    return nil, result
  end

  bonusTrace(player, "OK " .. label)
  return result, nil
end

local function sanitizeModalText(value)
  local text = tostring(value or "")
  local replacements = {
    {string.char(192), "A"}, {string.char(193), "A"}, {string.char(194), "A"}, {string.char(195), "A"}, {string.char(196), "A"},
    {string.char(199), "C"},
    {string.char(200), "E"}, {string.char(201), "E"}, {string.char(202), "E"}, {string.char(203), "E"},
    {string.char(204), "I"}, {string.char(205), "I"}, {string.char(206), "I"}, {string.char(207), "I"},
    {string.char(210), "O"}, {string.char(211), "O"}, {string.char(212), "O"}, {string.char(213), "O"}, {string.char(214), "O"},
    {string.char(217), "U"}, {string.char(218), "U"}, {string.char(219), "U"}, {string.char(220), "U"},
    {string.char(224), "a"}, {string.char(225), "a"}, {string.char(226), "a"}, {string.char(227), "a"}, {string.char(228), "a"},
    {string.char(231), "c"},
    {string.char(232), "e"}, {string.char(233), "e"}, {string.char(234), "e"}, {string.char(235), "e"},
    {string.char(236), "i"}, {string.char(237), "i"}, {string.char(238), "i"}, {string.char(239), "i"},
    {string.char(242), "o"}, {string.char(243), "o"}, {string.char(244), "o"}, {string.char(245), "o"}, {string.char(246), "o"},
    {string.char(249), "u"}, {string.char(250), "u"}, {string.char(251), "u"}, {string.char(252), "u"},
    {string.char(150), "-"}, {string.char(151), "-"}, {string.char(149), "-"}
  }

  for _, pair in ipairs(replacements) do
    text = text:gsub(pair[1], pair[2])
  end

  text = text:gsub("[\128-\255]", "")
  text = text:gsub("\t", " ")
  text = text:gsub("\r\n", "\n"):gsub("\r", "\n")
  return text
end

local function addModalTextChoices(window, text, maxLines)
  local count = 0
  local normalized = sanitizeModalText(text) .. "\n"

  for line in normalized:gmatch("([^\n]*)\n") do
    local cleanLine = line:gsub("^%s+", ""):gsub("%s+$", "")
    if cleanLine ~= "" then
      if #cleanLine > 90 then
        cleanLine = cleanLine:sub(1, 87) .. "..."
      end

      count = count + 1
      window:addChoice(count, cleanLine)

      if count >= (maxLines or 70) then
        break
      end
    end
  end

  if count == 0 then
    count = 1
    window:addChoice(count, "Nenhum bonus encontrado.")
  end

  return count
end
local function handleBonusTalk(player, words, param)
  local playerName = "unknown"
  pcall(function() playerName = player:getName() end)

  bonusTrace(player, string.format("onSay disparou player=%s words=%s param=%s", playerName, tostring(words), tostring(param)))

  if tostring(words):lower() == "!bonustest" then
    local _, testErr = bonusStep(player, "send minimal ModalWindow", function()
      local mw = ModalWindow(1202, "Bonus Test", "Modal test OK.")
      mw:addChoice(1, "Teste simples")
      mw:addButton(1, "Fechar")
      mw:setDefaultEnterButton(1)
      mw:setDefaultEscapeButton(1)
      mw:sendToPlayer(player)
      return true
    end)
    return false
  end
  param = (param or ""):lower():gsub("^%s+",""):gsub("%s+$","")
  if param == "debug on" then
    _G.BONUS_FULL_DEBUG = false
    BonusesDebug[player:getGuid()] = false
    player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, "[!bÃ´nus] DEBUG ativado para vocÃª.")
    bonusTrace(player, "debug on confirmado")
    return false
  elseif param == "debug off" then
    player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, "[!bÃ´nus] DEBUG desativado para vocÃª.")
    BonusesDebug[player:getGuid()] = false
    _G.BONUS_FULL_DEBUG = false
    return false
  end

  local _, registerErr = bonusStep(player, "registerEvent BonusesPager", function()
    player:registerEvent("BonusesPager")
    return true
  end)
  if registerErr then return false end

  local addons, err = bonusStep(player, "computeAddons", function() return computeAddons(player) end)
  if err then return false end

  local mounts; mounts, err = bonusStep(player, "computeMounts", function() return computeMounts(player) end)
  if err then return false end

  local castles; castles, err = bonusStep(player, "computeCastles", function() return computeCastles(player) end)
  if err then return false end

  local potion; potion, err = bonusStep(player, "computePotion", function() return computePotion(player) end)
  if err then return false end

  local premium; premium, err = bonusStep(player, "computePremium", function() return computePremium(player) end)
  if err then return false end

  local ammoItem; ammoItem, err = bonusStep(player, "computeAmmoItem", function() return computeAmmoItem(player) end)
  if err then return false end

  local resetPack; resetPack, err = bonusStep(player, "computeResetBonuses", function() return computeResetBonuses(player) end)
  if err then return false end

  local p1; p1, err = bonusStep(player, "buildPage1", function()
    return buildPage1(player, mounts, addons, castles, potion, premium, ammoItem, resetPack)
  end)
  if err then return false end

  local p2; p2, err = bonusStep(player, "buildPage2", function() return buildPage2(player) end)
  if err then return false end

  bonusTrace(player, string.format("page sizes p1=%d p2=%d", #(p1 or ""), #(p2 or "")))

  local guid = player:getGuid()
  BonusPagerCache[guid] = { p1 = p1, p2 = p2 }
  bonusTrace(player, "cache salvo guid=" .. tostring(guid))

  local _, modalErr = bonusStep(player, "send main ModalWindow", function()
    local mw = ModalWindow(BONUS_UI.WIN_MAIN, "Seus Bonus (1/2)", "Selecione uma linha para ver os bonus.")
    local choiceCount = addModalTextChoices(mw, p1, 70)
    bonusTrace(player, "main modal choices=" .. tostring(choiceCount))
    mw:addButton(BONUS_UI.BTN_CLOSE, "Fechar")
    mw:addButton(BONUS_UI.BTN_NEXT,  "Proximo")
    mw:setDefaultEnterButton(BONUS_UI.BTN_NEXT)
    mw:setDefaultEscapeButton(BONUS_UI.BTN_CLOSE)
    mw:sendToPlayer(player)
    return true
  end)
  if modalErr then return false end

  bonusTrace(player, "fim OK")
  return false
end

local talk = TalkAction("!bonus", "!bonuses", "!bonustest")
function talk.onSay(player, words, param)
  return handleBonusTalk(player, words, param)
end
talk:separator(" ")
talk:register()
print('[!bonus:debug] script carregado e TalkAction registrada: !bonus, !bonuses')

---------------------------------------
-- ====== HANDLER: onModalWindow ======
---------------------------------------
local pager = CreatureEvent("BonusesPager")
function pager.onModalWindow(player, modalWindowId, buttonId, choiceId)
  bonusTrace(player, string.format("onModalWindow id=%s button=%s choice=%s", tostring(modalWindowId), tostring(buttonId), tostring(choiceId)))

  if modalWindowId == BONUS_UI.WIN_MAIN then
    if buttonId == BONUS_UI.BTN_NEXT then
      local _, err = bonusStep(player, "send page2 ModalWindow", function()
        local pg = BonusPagerCache[player:getGuid()]
        local text = (pg and pg.p2) or "-- Potions --\n(Nenhuma informacao encontrada.)"
        bonusTrace(player, "page2 cache=" .. tostring(pg ~= nil) .. " size=" .. tostring(#text))

        player:registerEvent("BonusesPager")
        local mw = ModalWindow(BONUS_UI.WIN_P2, "Seus Bonus (2/2) - Cast & Potions", "Selecione uma linha para ver os bonus.")
        local choiceCount = addModalTextChoices(mw, text, 70)
        bonusTrace(player, "page2 modal choices=" .. tostring(choiceCount))
        mw:addButton(BONUS_UI.BTN_CLOSE, "Fechar")
        mw:setDefaultEnterButton(BONUS_UI.BTN_CLOSE)
        mw:setDefaultEscapeButton(BONUS_UI.BTN_CLOSE)
        mw:sendToPlayer(player)
        return true
      end)

      if err then
        return true
      end
    end
    return true
  elseif modalWindowId == BONUS_UI.WIN_P2 then
    bonusTrace(player, "modal page2 fechado/confirmado")
    return true
  end

  bonusTrace(player, "modal ignorado id desconhecido")
  return true
end
pager:register()
print('[!bonus:debug] CreatureEvent BonusesPager registrado')
