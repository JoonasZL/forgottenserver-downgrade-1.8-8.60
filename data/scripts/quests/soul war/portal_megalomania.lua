-- data/scripts/quests/soul war/portal_megalomania.lua
-- Portal da Megalomania com requisitos adicionais:
-- Level 650, 5 reborns, 50 Gold Tokens (22721) + checagem dos 5 Goshnar kills.

-- ===========================
-- CONFIG
-- ===========================
local LEVEL_MIN         = 500
local REBORNS_MIN       = 0
local GOLD_TOKEN_ID     = 22721
local GOLD_TOKEN_AMOUNT = 0
local CONSUME_TOKENS    = true -- se false, apenas exige; se true, remove 50 tokens

local DEST_POS = Position(33684, 31633, 14)  -- destino final do portal
local AID      = 57896                       -- action id do tile do portal

-- Storages dos bosses (precisam estar >= 0 / setados como concluídos)
local storagesTable = {
  {storage = Storage.U12_40.SoulWar.GoshnarMaliceKilled,  bossName = "Goshnar's Malice"},
  {storage = Storage.U12_40.SoulWar.GoshnarHatredKilled,  bossName = "Goshnar's Hatred"},
  {storage = Storage.U12_40.SoulWar.GoshnarSpiteKilled,   bossName = "Goshnar's Spite"},
  {storage = Storage.U12_40.SoulWar.GoshnarCrueltyKilled, bossName = "Goshnar's Cruelty"},
  {storage = Storage.U12_40.SoulWar.GoshnarGreedKilled,   bossName = "Goshnar's Greed"},
}

-- ===========================
-- HELPERS
-- ===========================

-- Lê o valor de reborns/resets direto da tabela players.reset
local function getPlayerResetCount(player)
  local guid = player:getGuid() -- número
  if not guid then return 0 end

  -- Como 'guid' é numérico, não precisa escapar/aspas
  local q = db.storeQuery("SELECT `reset` FROM `players` WHERE `id` = " .. guid .. " LIMIT 1;")
  if not q then
    return 0
  end

  -- Compat: algumas bases têm result.getNumber, outras result.getDataInt
  local r = 0
  if result.getNumber then
    r = result.getNumber(q, "reset") or 0
  elseif result.getDataInt then
    r = result.getDataInt(q, "reset") or 0
  end

  result.free(q)
  return r
end

local function failTeleport(player, fromPosition, msg)
  player:sendTextMessage(MESSAGE_EVENT_ADVANCE, msg)
  player:teleportTo(fromPosition, true)
  fromPosition:sendMagicEffect(CONST_ME_TELEPORT)
end

-- ===========================
-- MOVE EVENT
-- ===========================
local portalMegalomania = MoveEvent()

function portalMegalomania.onStepIn(creature, item, position, fromPosition)
  local player = creature:getPlayer()
  if not player then
    return false
  end

  -- 1) Requisitos básicos: Level e Reborns
  if player:getLevel() < LEVEL_MIN then
    failTeleport(player, fromPosition, "You need at least level " .. LEVEL_MIN .. " to enter.")
    return false
  end

  local resets = getPlayerResetCount(player)
  if resets < REBORNS_MIN then
    failTeleport(player, fromPosition, "You need at least " .. REBORNS_MIN .. " reborns to enter.")
    return false
  end

  -- 2) Gold Tokens
  local haveTokens = player:getItemCount(GOLD_TOKEN_ID)
  if haveTokens < GOLD_TOKEN_AMOUNT then
    failTeleport(player, fromPosition, "You need at least " .. GOLD_TOKEN_AMOUNT .. " Gold Tokens to enter.")
    return false
  end

  -- 3) Bosses pendentes
  local pending = {}
  for _, it in ipairs(storagesTable) do
    if player:getStorageValue(it.storage) < 0 then
      pending[#pending+1] = it.bossName
    end
  end

  if #pending > 0 then
    failTeleport(player, fromPosition, "You still need to defeat:\n- " .. table.concat(pending, "\n- "))
    return false
  end

  -- 4) Consumo dos tokens (se configurado)
  if CONSUME_TOKENS then
    if not player:removeItem(GOLD_TOKEN_ID, GOLD_TOKEN_AMOUNT) then
      -- Em caso de falha “improvável”, volta por segurança
      failTeleport(player, fromPosition, "An error occurred removing your Gold Tokens. Try again.")
      return false
    end
  end

  -- 5) Teleporta!
  player:teleportTo(DEST_POS, true)
  position:sendMagicEffect(CONST_ME_TELEPORT)
  DEST_POS:sendMagicEffect(CONST_ME_TELEPORT)
  player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Good luck!")
  return true
end

portalMegalomania:type("stepin")
portalMegalomania:aid(AID)
portalMegalomania:register()
