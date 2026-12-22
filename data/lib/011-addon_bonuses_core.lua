-- data/lib/011-addon_bonuses_core.lua
-- Sistema SÓ dos ADDONS (outfits com addon 3)
-- Requer: data/lib/010-unified_bonuses_bonusmap.lua (tabela AddonBonuses)

AddonOnly = AddonOnly or {}
BonusState = BonusState or {} -- cache por playerId p/ UI (!bonuses)

-- ================ CONFIG ================
local DEBUG = false
local TAG = "[AddonOnly]"

-- SUBIDs exclusivos p/ não empilhar
local SUBID_ATTR_ADDON  = 77211
local SUBID_REGEN_ADDON = 77213

-- Se quiser que HP/Mana de addons virem REGEN (em vez de Max HP/Mana), ligue isto:
local USE_REGEN_FOR_HPMP = false   -- <<< troque para true se quiser usar params 6/7 (mana) e 4/5 (hp)
local REGEN_TICKS_MS     = 2000    -- intervalo de ticks p/ regen quando USE_REGEN_FOR_HPMP = true

-- Fallbacks (se sua source não tiver esses params)
CONDITION_PARAM_SKILL_CRITICAL_HIT_DAMAGE = CONDITION_PARAM_SKILL_CRITICAL_HIT_DAMAGE or 10001
CONDITION_PARAM_SKILL_LIFE_LEECH_AMOUNT   = CONDITION_PARAM_SKILL_LIFE_LEECH_AMOUNT   or 10002
CONDITION_PARAM_SKILL_MANA_LEECH_AMOUNT   = CONDITION_PARAM_SKILL_MANA_LEECH_AMOUNT   or 10003

local CRIT       = CONDITION_PARAM_SKILL_CRITICAL_HIT_DAMAGE
local LIFE_LEECH = CONDITION_PARAM_SKILL_LIFE_LEECH_AMOUNT
local MANA_LEECH = CONDITION_PARAM_SKILL_MANA_LEECH_AMOUNT

local function dprint(fmt, ...) if DEBUG then print(("%s %s"):format(TAG, fmt:format(...))) end end

local PARAM_NAME = {
  [CONDITION_PARAM_SKILL_SHIELD]       = "Shielding",
  [CONDITION_PARAM_SKILL_FISHING]      = "Fishing",
  [CONDITION_PARAM_SKILL_FIST]         = "Fist",
  [CONDITION_PARAM_SKILL_CLUB]         = "Club",
  [CONDITION_PARAM_SKILL_SWORD]        = "Sword",
  [CONDITION_PARAM_SKILL_AXE]          = "Axe",
  [CONDITION_PARAM_SKILL_DISTANCE]     = "Distance",
  [CONDITION_PARAM_STAT_MAGICPOINTS]   = "Magic",
  [CRIT]                               = "Crit Dmg",
  [LIFE_LEECH]                         = "Life Leech",
  [MANA_LEECH]                         = "Mana Leech",
  [CONDITION_PARAM_STAT_MAXHITPOINTS]  = "HP Max",
  [CONDITION_PARAM_STAT_MAXMANAPOINTS] = "Mana Max",
  [CONDITION_PARAM_HEALTHGAIN]         = "HP Regen",
  [CONDITION_PARAM_HEALTHTICKS]        = "HP Regen Ticks",
  [CONDITION_PARAM_MANAGAIN]           = "Mana Regen",
  [CONDITION_PARAM_MANATICKS]          = "Mana Regen Ticks",
}

local function add(acc, k, v) acc[k] = (acc[k] or 0) + (v or 0) end

local function buildAttrCondition(map)
  local cond = Condition(CONDITION_ATTRIBUTES)
  cond:setParameter(CONDITION_PARAM_TICKS, -1)
  cond:setParameter(CONDITION_PARAM_SUBID, SUBID_ATTR_ADDON)
  for k, v in pairs(map) do
    cond:setParameter(k, v)
    dprint("  setParameter %s(%d) = %d", PARAM_NAME[k] or tostring(k), k, v)
  end
  return cond
end

local function buildRegenCondition(hpGain, hpTicks, mpGain, mpTicks)
  local cond = Condition(CONDITION_REGENERATION, CONDITIONID_DEFAULT)
  cond:setParameter(CONDITION_PARAM_TICKS, -1)
  cond:setParameter(CONDITION_PARAM_SUBID, SUBID_REGEN_ADDON)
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
function AddonOnly.compute(player)
  local totals, fullCount = {}, 0
  local regenHP, regenMP = 0, 0  -- só usados se USE_REGEN_FOR_HPMP = true

  for _, entry in ipairs(AddonBonuses or {}) do
    local hasFull = false
    for _, lt in ipairs(entry.looktypes) do
      if player:hasOutfit(lt, 3) then hasFull = true; break end
    end
    if hasFull then
      fullCount = fullCount + 1
      for param, obj in pairs(entry.bonuses) do
        local val = obj.value or 0
        if USE_REGEN_FOR_HPMP then
          -- se pediu para usar regen, converte HP/Mana Max em regen
          if param == CONDITION_PARAM_STAT_MAXHITPOINTS  then regenHP = regenHP + val
          elseif param == CONDITION_PARAM_STAT_MAXMANAPOINTS then regenMP = regenMP + val
          else add(totals, param, val) end
        else
          add(totals, param, val)
        end
      end
    end
  end

  local pack = {
    totals = totals,             -- atributos/leeches/skills (e também HP/Mana Max se USE_REGEN_FOR_HPMP=false)
    fullAddonCount = fullCount,  -- qtd outfits full
    sums = {
      hp        = totals[CONDITION_PARAM_STAT_MAXHITPOINTS]  or 0,
      mp        = totals[CONDITION_PARAM_STAT_MAXMANAPOINTS] or 0,
      lifeLeech = totals[LIFE_LEECH] or 0,
      manaLeech = totals[MANA_LEECH] or 0
    },
    regen = nil
  }

  if USE_REGEN_FOR_HPMP then
    pack.regen = { hp = regenHP, mp = regenMP, ticks = REGEN_TICKS_MS }
  end

  return pack
end

-- ================ APLICAÇÃO ================
function AddonOnly.apply(player, pack)
  local p = player; if not p then return end
  local c = pack or AddonOnly.compute(p)

  p:removeCondition(CONDITION_ATTRIBUTES,   CONDITIONID_DEFAULT, SUBID_ATTR_ADDON)
  p:removeCondition(CONDITION_REGENERATION, CONDITIONID_DEFAULT, SUBID_REGEN_ADDON)

  -- atributos (sempre)
  local cond = buildAttrCondition(c.totals or {})
  p:addCondition(cond)

  -- regen (opcional)
  if c.regen and ((c.regen.hp or 0) > 0 or (c.regen.mp or 0) > 0) then
    local creg = buildRegenCondition(c.regen.hp or 0, c.regen.ticks, c.regen.mp or 0, c.regen.ticks)
    p:addCondition(creg)
  end

  -- refill apenas do que este sistema adiciona COMO teto (se estiver usando regen, não faz refill)
  if not USE_REGEN_FOR_HPMP then
    local hpAdd = (c.totals or {})[CONDITION_PARAM_STAT_MAXHITPOINTS]  or 0
    local mpAdd = (c.totals or {})[CONDITION_PARAM_STAT_MAXMANAPOINTS] or 0
    if hpAdd > 0 then p:addHealth(hpAdd) end
    if mpAdd > 0 then p:addMana(mpAdd)   end
  end
end

-- ================ LOGIN HOOK ================
function AddonOnly.loginHook(player)
  dprint("Login ADDONS: %s (id=%s)", player:getName(), tostring(player:getId()))
  local pack = AddonOnly.compute(player)
  AddonOnly.apply(player, pack)
  BonusState[player:getId()] = BonusState[player:getId()] or {}
  BonusState[player:getId()].addon = pack      -- cache p/ !bonuses
  return true
end
