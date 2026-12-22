-- Godbreaker Unificado (RevScript único) - TFS 1.x
-- Reúne: Estátua Parte 1 (clique), Portal Parte 2 (AID 48892) com check de storage,
-- e Elixires sempre ativos (P2 exige storage da P1).

Godbreaker = Godbreaker or {}

-- ================== CONFIG (mantida dos seus arquivos) ==================
Godbreaker.cfg = {
  -- Estátuas
  estatua = {               -- Parte 1 (clique)
    idItem = 22180,
    aid    = 48888,         -- AID da estátua P1
    -- pos opcional, não é necessário para o Action
  },
  estatuaFinalP2 = {        -- Parte 2 (final) – mantém premiações
    idItem = 24875,
    aid    = 48889,
  },

  -- Storages / Prêmios
  premios = {
    parte1 = {
      storageConcluida = 60001, -- marca Parte 1 concluída
      idMontaria       = 24, -- Shadow Draptor; Midnight Panther e exclusiva dos Gold Tokens.
    },
    parte2 = {
      storageFinal     = 60002, -- marca Parte 2 (final)
      idMontaria       = 71, -- Glooth Glider; Scorpion King e exclusivo dos Gold Tokens.
      storageAvatarOk  = 60003,
    },
  },

  -- Acesso
  acesso = {
    exigirParte1NaFase2 = true, -- Parte 2 só entra com storage da P1
  },

  -- Portais (destinos de entrada das fases)
  destinos = {
    [1] = Position(32164, 32047, 8),   -- Fase 1
    [2] = Position(33775, 32895, 14),  -- Fase 2
  },

  -- AIDs relevantes
  aids = {
    teleEntradaP2 = 48892, -- portal de ENTRADA da Parte 2 (mapa já tem pelo RME)
  },

  -- Elixires (itens consumíveis que levam ao início de cada parte)
  elixir = {
    itemParte1 = 44045,
    itemParte2 = 44046,
    destinos = {
      [1] = Position(33204, 31506, 13),
      [2] = Position(34107, 32051, 13),
    },
  },

  -- (Opcional) Promo/Avatar iguais aos seus scripts
  avatar = {
    stageStorages = { steel=51010, light=51011, nature=51012, storm=51013 },
    vocParaChave  = { [8]="steel", [7]="light", [6]="nature", [5]="storm" },
  },
}

-- ================== HELPERS DE PREMIAÇÃO (mantidos) ==================
function Godbreaker.grantAvatarStage1(player)
  local vocId = player:getVocation():getId()
  local key = Godbreaker.cfg.avatar.vocParaChave[vocId]
  if not key then return false end
  local sId = Godbreaker.cfg.avatar.stageStorages[key]
  if sId then player:setStorageValue(sId, 1) return true end
  return false
end

-- ================== ESTÁTUA PARTE 1 (clique) ==================
do
  local act = Action()

  local function darParte1(player)
    local cfg = Godbreaker.cfg.premios.parte1
    if player:getStorageValue(cfg.storageConcluida) == 1 then
      player:sendCancelMessage("Você já concluiu a Parte 1.")
      return true
    end
    player:setStorageValue(cfg.storageConcluida, 1)
    if cfg.idMontaria and cfg.idMontaria > 0 then
      player:addMount(cfg.idMontaria)
    end
    player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Parte 1 concluída! Você recebeu a montaria especial.")
    player:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
    return true
  end

  function act.onUse(player, item, fromPos, target, toPos, isHotkey)
    if item:getActionId() ~= Godbreaker.cfg.estatua.aid then
      player:sendCancelMessage("Nada acontece.")
      return true
    end
    return darParte1(player)
  end

  act:aid(Godbreaker.cfg.estatua.aid) -- 48888
  act:register()
end

-- ================== ESTÁTUA PARTE 2 (final) – premiações mantidas ==================
-- (Opcional: só use se a parte 2 tiver uma estátua final com AID 48889 no mapa)
do
  local act = Action()

  local function darParte2(player)
    local p1 = Godbreaker.cfg.premios.parte1
    local p2 = Godbreaker.cfg.premios.parte2

    if Godbreaker.cfg.acesso.exigirParte1NaFase2 and player:getStorageValue(p1.storageConcluida) ~= 1 then
      player:sendCancelMessage("Você precisa ter concluído a Parte 1.")
      return true
    end

    if player:getStorageValue(p2.storageFinal) == 1 then
      player:sendCancelMessage("Você já concluiu a Parte 2.")
      return true
    end

    player:setStorageValue(p2.storageFinal, 1)
    if p2.idMontaria and p2.idMontaria > 0 then
      player:addMount(p2.idMontaria)
    end
    player:setStorageValue(p2.storageAvatarOk, 1)
    Godbreaker.grantAvatarStage1(player)
    player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Parte 2 concluída! Recompensas aplicadas.")
    player:getPosition():sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
    return true
  end

  function act.onUse(player, item, fromPos, target, toPos, isHotkey)
    if not Godbreaker.cfg.estatuaFinalP2 or item:getActionId() ~= Godbreaker.cfg.estatuaFinalP2.aid then
      return true
    end
    return darParte2(player)
  end

  if Godbreaker.cfg.estatuaFinalP2 and Godbreaker.cfg.estatuaFinalP2.aid then
    act:aid(Godbreaker.cfg.estatuaFinalP2.aid) -- 48889
    act:register()
  end
end

-- ================== PORTAL PARTE 2 (AID 48892) – exige storage da P1 ==================
do
  local mv = MoveEvent()

  function mv.onStepIn(creature, item, position, fromPosition)
    local player = creature:getPlayer()
    if not player then return true end

    if Godbreaker.cfg.acesso.exigirParte1NaFase2 then
      local st1 = Godbreaker.cfg.premios.parte1.storageConcluida
      if player:getStorageValue(st1) ~= 1 then
        player:sendCancelMessage("Você precisa concluir a Parte 1 para acessar a Parte 2.")
        player:getPosition():sendMagicEffect(CONST_ME_POFF)
        player:teleportTo(fromPosition, true)
        return true
      end
    end

    local dest = Godbreaker.cfg.destinos[2]
    if not dest then
      player:sendCancelMessage("Destino da Parte 2 não configurado.")
      player:getPosition():sendMagicEffect(CONST_ME_POFF)
      player:teleportTo(fromPosition, true)
      return true
    end

    player:teleportTo(dest, true)
    player:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
    return true
  end

  mv:type("stepin")
  mv:aid(Godbreaker.cfg.aids.teleEntradaP2) -- 48892
  mv:register()
end

-- ================== ELIXIRES 24/7 (P2 exige storage da P1) ==================
do
  local V_ALLOWED = {
    [5]=true,[6]=true,[7]=true,[8]=true,[10]=true
  }

  local function canUse(player, fase)
    -- apenas vocações promovidas (mantido do seu script)
    if not V_ALLOWED[player:getVocation():getId()] then
      player:sendCancelMessage("Apenas vocações promovidas podem usar este elixir.")
      return false
    end

    -- Parte 2: exige storage da Parte 1
    if fase == 2 and Godbreaker.cfg.acesso.exigirParte1NaFase2 then
      if player:getStorageValue(Godbreaker.cfg.premios.parte1.storageConcluida) ~= 1 then
        player:sendCancelMessage("Conclua a Parte 1 antes de usar o elixir da Parte 2.")
        return false
      end
    end
    return true
  end

  local function onUseElixir(player, item, fase)
    if not canUse(player, fase) then
      return true
    end
    local dest = Godbreaker.cfg.elixir.destinos[fase]
    if not dest then
      player:sendCancelMessage("Destino do elixir não configurado.")
      return true
    end
    player:teleportTo(dest, true)
    player:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
    item:remove(1) -- consome
    return true
  end

  -- Parte 1
  local a1 = Action()
  function a1.onUse(player, item, fromPos, target, toPos, isHotkey)
    return onUseElixir(player, item, 1)
  end
  a1:id(Godbreaker.cfg.elixir.itemParte1)
  a1:register()

  -- Parte 2
  local a2 = Action()
  function a2.onUse(player, item, fromPos, target, toPos, isHotkey)
    return onUseElixir(player, item, 2)
  end
  a2:id(Godbreaker.cfg.elixir.itemParte2)
  a2:register()
end

-- ================== FIM ==================
