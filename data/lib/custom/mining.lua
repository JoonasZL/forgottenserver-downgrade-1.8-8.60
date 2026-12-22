-- data/lib/custom/mining.lua

configMining = {
  msg = {
    naoLocal      = "Você não pode minerar aqui.",
    naoPick       = "Você consegue minerar somente com pick.",
    minerouWin    = "Você ganhou uma %s.",
    dano          = "As pedras desabaram e você levou um hit.",
    fail          = "Falha!",
    upNivel       = "Você subiu de nível na mineração! Agora você é %s. Parabéns!",
    usarEspecial  = true,
    especial      = "[PREMIUM]",
    exhaust       = "Você está exausto para minerar agora.", -- SMALL
    success       = "Sucesso!", -- MESSAGE_EVENT_ADVANCE (verde)
  },

  -- EXHAUST em milissegundos via CONDITION_EXHAUST
  exhaust = {
    active        = true,
    ms            = 800,
    subId         = 81058,
    onSuccessOnly = false
  },

  level = {
    active = true,
    -- Os tries seguem a mesma curva de Fishing. O primeiro nível de Mining
    -- equivale ao Fishing 10, mas a interface apresenta Mining de 1 a 100.
    maxLevel = 100,
    -- 9 tries a cada 5.12 s: do Mining 1 ao 100 leva 15 dias contínuos.
    triesPerCycle = 9,
    cycleMilliseconds = 5120,
    storageTentativas = 81056,
    storageNivel      = 81057,
    storageMigration  = 81059,
  },

  -- As chances representam a probabilidade de cada item por ciclo de mineração.
  -- A pick especial aplica o multiplicador configurado em specialPickRewardMultiplier.
  itens = {
    {itemid = 16122, chance = 0.10, level = 1},    -- green crystal splinter
    {itemid = 16123, chance = 0.10, level = 1},    -- brown crystal splinter
    {itemid = 16124, chance = 0.10, level = 1},    -- blue crystal splinter
    {itemid = 3043,  chance = 0.05, level = 2},    -- crystal coin
    {itemid = 16125, chance = 0.05, level = 15},   -- cyan crystal fragment
    {itemid = 16126, chance = 0.05, level = 15},   -- red crystal fragment
    {itemid = 16127, chance = 0.05, level = 15},   -- green crystal fragment
    {itemid = 22516, chance = 0.005, level = 40},  -- silver token
    {itemid = 14112, chance = 0.0005, level = 100}, -- bar of gold (1kk)
  },

  hit = {
    active = true,
    healthPercent = 5,
    chance        = 0.10
  },

  -- ===== PICKS =====
  normalPickIds  = { 19249, 3456 }, -- thawing ice pick + pick comum (3456)
  specialPickIds = { 32711 },       -- luminescent crystal pickaxe
  specialPickRewardMultiplier = 2.0, -- +100% de chance para cada recompensa

  -- Retrocompat (para scripts antigos):
  idPick         = 19249,
  idPickEspecial = 32711,

  pedras = {
    itemIds   = { 27506 }, -- IDs das pedras/tiles
    actionIds = { 32554 }, -- AIDs válidos
  },
}

-- ===== Helpers (opcionais, mas úteis) =====
local function _contains(list, val)
  if not list then return false end
  for _, v in ipairs(list) do
    if v == val then return true end
  end
  return false
end

function configMining._isNormalPick(itemId)
  return _contains(configMining.normalPickIds, itemId)
end

function configMining._isSpecialPick(itemId)
  return _contains(configMining.specialPickIds, itemId)
end

function configMining._isAnyPick(itemId)
  return configMining._isNormalPick(itemId) or configMining._isSpecialPick(itemId)
end

function configMining._isValidRock(target)
  if not target then return false end
  -- use "." no teste e ":" na chamada
  local tid = target.itemid or (target.getId and target:getId()) or 0
  local aid = target.actionid or (target.getActionId and target:getActionId()) or 0
  if configMining.pedras then
    if _contains(configMining.pedras.itemIds, tid) then return true end
    if _contains(configMining.pedras.actionIds, aid) then return true end
  end
  return false
end
