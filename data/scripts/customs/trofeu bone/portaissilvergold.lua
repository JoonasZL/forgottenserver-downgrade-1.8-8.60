-- portals_requirements.lua
-- Portais com requisitos por AID (TFS 1.x)
-- Regras: level, premium, promoção, reborns/resets (players.reset) e consumo de itens.

-- ========== CONFIG ==========
local SILVER_TOKEN_ID = 22516   -- <-- SUBSTITUA pelo ID real do seu Silver Token
local GOLD_TOKEN_ID   = 22721   -- <-- SUBSTITUA pelo ID real do seu Gold Token

-- Tabela de regras por AID
-- Campos aceitos por regra:
--   minLevel          (number)
--   requirePremium    (boolean)
--   requirePromotion  (boolean)
--   minReset          (number)  -- lido do campo players.reset
--   items             (table)   -- [itemId] = quantidade a consumir
--   name              (string)  -- rótulo amigável para mensagens (opcional)
local PORTAL_RULES = {
  -- Portal Entrada quest soulwar
  [39988] = {
    name = "Entrada Soul War",
    minLevel = 600,
    requirePromotion = true,
    items = { [GOLD_TOKEN_ID] = 0 }
  },

  -- Portal Megalomania
  --[39989] = {
  --  name = "Megalomania",
  --  minLevel = 650,
  --  minReset = 5,
  --  items = { [GOLD_TOKEN_ID] = 50 }
  --},

  -- Issavi (2 tiles com mesmo AID)
  [39990] = {
    name = "Issavi",
    minLevel = 580
  },

  -- Livraria (2 tiles com mesmo AID)
  [39991] = {
    name = "Livraria",
    minLevel = 550
  },

  -- Krailos
  [39992] = {
    name = "Krailos",
    minLevel = 550,
    requirePromotion = true,
    items = { [SILVER_TOKEN_ID] = 0 }
  },

  -- Ferumbras Ascendant 1
  [39993] = {
    name = "Ferumbras Ascendant 1",
    minLevel = 600,
    requirePromotion = true,
    items = { [SILVER_TOKEN_ID] = 0 }
  },

  -- Ferumbras Ascendant 2
  [39994] = {
    name = "Ferumbras Ascendant 2",
    minLevel = 650,
    requirePromotion = true,
    items = { [GOLD_TOKEN_ID] = 0 }
  },

  -- POI (2 tiles com mesmo AID)
  [39995] = {
    name = "POI",
    minLevel = 400
  },

  -- Roshamuul
  [39996] = {
    name = "Roshamuul",
    minLevel = 550
  },

  -- Esgoto Oramond
  [39997] = {
    name = "Esgoto de Oramond",
    minLevel = 580
  },

  -- Skeletos
  [39998] = {
    name = "Skeletos",
    minLevel = 650
  },

  -- ENTRADA DONATE (3 tiles com mesmo AID)
  [39999] = {
    name = "Entrada Donate",
    requirePremium = true
  },
}
-- ========== /CONFIG ==========

local function sql(v) return db.escapeString(tostring(v)) end

-- Lê o valor de reborns/resets direto da tabela players.reset
local function getPlayerResetCount(player)
  local q = db.storeQuery("SELECT `reset` FROM `players` WHERE `id` = " .. sql(player:getGuid()) .. " LIMIT 1;")
  if not q then return 0 end
  local r = result.getNumber(q, "reset") or 0
  result.free(q)
  return r
end

-- Verifica se o player tem promoção (vocação promovida)
local function hasPromotion(player)
  -- 0) Se a build expõe player:isPromoted(), use diretamente.
  if player.isPromoted then
    return player:isPromoted()
  end

  local voc = player:getVocation()
  if not voc then return false end

  -- 1) TFS com getDemotionId() (mais fácil de tratar como número)
  if voc.getDemotionId and voc.getId then
    local demotionId = voc:getDemotionId() or 0
    local myId = voc:getId() or 0
    -- Base normalmente tem demotionId == 0.
    -- Promovido costuma ter demotionId = id da vocação base (? id atual).
    return demotionId ~= 0 and demotionId ~= myId
  end

  -- 2) TFS com getDemotion() (retorna Vocation userdata)
  if voc.getDemotion and voc.getId then
    local demotion = voc:getDemotion()
    if demotion and demotion.getId then
      return (demotion:getId() or 0) ~= 0 and (demotion:getId() ~= voc:getId())
    end
  end

  -- 3) Fallback seguro se só houver getPromotion() retornando userdata
  if voc.getPromotion and voc.getId then
    local promotion = voc:getPromotion()
    if promotion and promotion.getId then
      -- Se existir um "próximo" estágio de promoção diferente da vocação atual,
      -- consideramos que a atual já é promovida.
      return promotion:getId() ~= voc:getId()
    end
  end

  return false
end

-- Monta texto amigável para itens faltando
local function formatItems(itemsTable)
  local parts = {}
  for id, cnt in pairs(itemsTable) do
    parts[#parts+1] = (cnt .. "x " .. ItemType(id):getName())
  end
  return table.concat(parts, ", ")
end

-- Checa se há itens suficientes; não remove ainda
local function hasAllItems(player, itemsTable)
  if not itemsTable then return true end
  for id, cnt in pairs(itemsTable) do
    if player:getItemCount(id) < cnt then
      return false
    end
  end
  return true
end

-- Remove os itens (consumo ao entrar)
local function consumeItems(player, itemsTable)
  if not itemsTable then return true end
  for id, cnt in pairs(itemsTable) do
    if cnt > 0 then
      if not player:removeItem(id, cnt) then
        return false
      end
    end
  end
  return true
end

-- Teleporta de volta e avisa
local function denyAndBounce(player, fromPos, reason)
  player:teleportTo(fromPos, true)
  fromPos:sendMagicEffect(CONST_ME_POFF)
  player:sendTextMessage(MESSAGE_INFO_DESCR, reason)
  player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, reason) -- também no server log
end

-- Aceita passagem (consumindo itens se houver) e aplica efeito
local function allowPass(player, itemsToConsume)
  if itemsToConsume and next(itemsToConsume) then
    consumeItems(player, itemsToConsume) -- já validado antes
  end
  player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
end

-- MoveEvent único, ligado a todos os AIDs acima
local me = MoveEvent()

function me.onStepIn(creature, item, position, fromPosition)
  local player = creature:getPlayer()
  if not player then
    return true
  end

  local aid = item.actionid
  local rule = PORTAL_RULES[aid]
  if not rule then
    return true
  end

  local whereName = rule.name and (" (" .. rule.name .. ")") or ""

  -- Level
  if rule.minLevel and player:getLevel() < rule.minLevel then
    return denyAndBounce(player, fromPosition,
      string.format("Você precisa ser nível %d para entrar%s.", rule.minLevel, whereName))
  end

  -- Premium
  if rule.requirePremium then
    local isPrem = player.isPremium and player:isPremium() or (player.getPremiumDays and player:getPremiumDays() > 0)
    if not isPrem then
      return denyAndBounce(player, fromPosition, "Apenas contas PREMIUM podem entrar" .. whereName .. ".")
    end
  end

  -- Promoção (vocation promovida)
  if rule.requirePromotion and not hasPromotion(player) then
    return denyAndBounce(player, fromPosition, "Você precisa ter promoção de vocação para entrar" .. whereName .. ".")
  end

  -- Resets/Reborns
  if rule.minReset and rule.minReset > 0 then
    local resets = getPlayerResetCount(player)
    if resets < rule.minReset then
      return denyAndBounce(player, fromPosition,
        string.format("Você precisa ter ao menos %d reborns para entrar%s. (Você tem %d)", rule.minReset, whereName, resets))
    end
  end

  -- Itens (tokens)
  if rule.items and next(rule.items) then
    if not hasAllItems(player, rule.items) then
      return denyAndBounce(player, fromPosition,
        "Itens insuficientes para entrar" .. whereName .. ". Necessário: " .. formatItems(rule.items) .. ".")
    end
  end

  -- Tudo ok: consome itens (se houver) e permite passagem
  allowPass(player, rule.items)
  return true
end

-- Amarra todos os AIDs da tabela
for aid, _ in pairs(PORTAL_RULES) do
  me:aid(aid)
end
me:type("stepin")
me:register()
