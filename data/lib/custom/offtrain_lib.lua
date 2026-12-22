-- ============================================================================
-- OFFLINE TRAINING (via LIB + REV) - sem mexer no source
-- Arquivo: data/lib/offtrain_lib.lua
-- Contém: storages, config e função Offtrain_grantAndClear(player)
-- ============================================================================

-- Storages (use um range livre no seu servidor)
OFFTRAIN_ST_ACTIVE   = 75001  -- 1 = tem treino pendente
OFFTRAIN_ST_SKILL    = 75002  -- qual skill foi escolhido (SKILL_*)
OFFTRAIN_ST_START_TS = 75003  -- os.time() quando saiu pra “treinar offline”

-- Config de limites e “ganhos por minuto”
Offtrain_Config = {
  -- minutos máximos que contam por sessão (evita explorações se o char ficar dias)
  MAX_MINUTES_PER_SESSION = 480, -- 8h

  -- ganhos por minuto por skill:
  -- * skills marciais usam addSkillTries
  -- * magic level usa addManaSpent (valor em "mana" por minuto)
  PER_MINUTE = {
    [SKILL_SWORD]    = { tries = 60 },  -- ~ 1 try/seg (ajuste ao seu stage)
    [SKILL_AXE]      = { tries = 60 },
    [SKILL_CLUB]     = { tries = 60 },
    [SKILL_DISTANCE] = { tries = 60 },
    -- caso queira ativar shield/fishing, é só adicionar no seu mapa de estátuas e aqui:
    [SKILL_SHIELD]   = { tries = 50 },
    [SKILL_FISHING]  = { tries = 30 },
    -- para magic level, usa mana spent (padrão aproximado)
    [SKILL_MAGLEVEL] = { manaPerMin = 1200 }, -- 1200 mana/min (~20 mana/s)
  },

  -- mensagem ao entregar treino
  MSG_TEMPLATE = {
    ok   = "Você treinou offline por ~%d min em %s.",
    zero = "Você acabou de voltar — tempo offline insuficiente para treinar.",
    cap  = "Limite de %d minutos por sessão atingido. (%d min contabilizados)"
  }
}

local function _skillName(skillId)
  return getSkillName(skillId) or "skill"
end

-- Entrega e limpa o estado de treino
function Offtrain_grantAndClear(player)
  if not player or player:isRemoved() then
    return false
  end

  local isActive = tonumber(player:getStorageValue(OFFTRAIN_ST_ACTIVE)) or 0
  if isActive ~= 1 then
    return false
  end

  local skill = tonumber(player:getStorageValue(OFFTRAIN_ST_SKILL)) or -1
  local start = tonumber(player:getStorageValue(OFFTRAIN_ST_START_TS)) or 0
  if skill < 0 or start <= 0 then
    -- estado inválido -> limpa
    player:setStorageValue(OFFTRAIN_ST_ACTIVE, -1)
    player:setStorageValue(OFFTRAIN_ST_SKILL, -1)
    player:setStorageValue(OFFTRAIN_ST_START_TS, -1)
    return false
  end

  local elapsed = os.time() - start
  local minutes = math.floor(elapsed / 60)

  if minutes <= 0 then
    player:sendTextMessage(MESSAGE_INFO_DESCR, Offtrain_Config.MSG_TEMPLATE.zero)
    -- limpa mesmo assim (sessão foi curtíssima)
    player:setStorageValue(OFFTRAIN_ST_ACTIVE, -1)
    player:setStorageValue(OFFTRAIN_ST_SKILL, -1)
    player:setStorageValue(OFFTRAIN_ST_START_TS, -1)
    return true
  end

  -- aplica limite por sessão
  local capped = false
  local maxMin = Offtrain_Config.MAX_MINUTES_PER_SESSION
  if minutes > maxMin then
    minutes = maxMin
    capped = true
  end

  local perMin = Offtrain_Config.PER_MINUTE[skill]
  if not perMin then
    -- skill não mapeado -> limpa silencioso
    player:setStorageValue(OFFTRAIN_ST_ACTIVE, -1)
    player:setStorageValue(OFFTRAIN_ST_SKILL, -1)
    player:setStorageValue(OFFTRAIN_ST_START_TS, -1)
    return false
  end

  -- Aplica ganhos
  if perMin.tries then
    local totalTries = minutes * perMin.tries * (player:isPremium() and 1.10 or 1)
    if totalTries > 0 then
      player:addSkillTries(skill, totalTries)
    end
  elseif perMin.manaPerMin then
    local totalMana = minutes * perMin.manaPerMin * (player:isPremium() and 1.10 or 1)
    if totalMana > 0 then
      player:addManaSpent(totalMana)
    end
  end

  -- Mensagens
  if capped then
    player:sendTextMessage(
      MESSAGE_EVENT_ADVANCE,
      string.format(Offtrain_Config.MSG_TEMPLATE.cap, maxMin, minutes)
    )
  end
  player:sendTextMessage(
    MESSAGE_EVENT_ADVANCE,
    string.format(Offtrain_Config.MSG_TEMPLATE.ok, minutes, _skillName(skill))
  )

  -- limpa estado
  player:setStorageValue(OFFTRAIN_ST_ACTIVE, -1)
  player:setStorageValue(OFFTRAIN_ST_SKILL, -1)
  player:setStorageValue(OFFTRAIN_ST_START_TS, -1)
  return true
end
