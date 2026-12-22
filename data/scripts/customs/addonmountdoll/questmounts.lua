-- data/scripts/customs/addonmountdoll/questmounts.lua
-- RevScript: chests de montaria por actionid (1x por personagem)

local STORAGE_BASE = 62759

local MOUNT_CHESTS = {
  [37464] = { mountId = 190, name = "Gloomwurm" },
  [52101] = { mountId = 235, name = "Pearl Locust" },
  [45864] = { mountId = 238, name = "Soul Phoenix" },
  [44320] = { mountId = 164, name = "Snow Strider" },
  [35691] = { mountId = 187, name = "Dandelion" },
}

local function storageKeyForAid(aid)
  return STORAGE_BASE + (tonumber(aid) or 0)
end

local function rewardText(cfg)
  local name = cfg.name or ("mount #" .. tostring(cfg.mountId))
  return "Você recebeu a montaria: " .. name .. "!"
end

local function playerHasMount(player, mountId)
  local ok, hasMount = pcall(function()
    return player:hasMount(mountId)
  end)
  return ok and hasMount == true
end

local function giveMount(player, mountId)
  local ok, added = pcall(function()
    return player:addMount(mountId)
  end)
  if not ok then
    return false, tostring(added)
  end
  return added == true
end

local mountChest = Action()

function mountChest.onUse(player, item, fromPosition, target, toPosition, isHotkey)
  local aid = item:getActionId()
  local cfg = MOUNT_CHESTS[aid]
  if not cfg then
    player:sendCancelMessage("Este baú de montaria não está configurado.")
    player:getPosition():sendMagicEffect(CONST_ME_POFF)
    return true
  end

  local storageKey = storageKeyForAid(aid)
  if player:getStorageValue(storageKey) == 1 then
    player:sendCancelMessage("Você já coletou a recompensa deste baú.")
    player:getPosition():sendMagicEffect(CONST_ME_POFF)
    return true
  end

  if playerHasMount(player, cfg.mountId) then
    player:setStorageValue(storageKey, 1)
    player:sendCancelMessage("Você já possui esta montaria.")
    player:getPosition():sendMagicEffect(CONST_ME_POFF)
    return true
  end

  local ok, err = giveMount(player, cfg.mountId)
  if not ok then
    if err then
      print(string.format("[MountChest] Failed to add mount %d for %s on aid %d: %s", cfg.mountId, player:getName(), aid, err))
    end
    player:sendCancelMessage("Não foi possível conceder a montaria. Informe a staff.")
    player:getPosition():sendMagicEffect(CONST_ME_POFF)
    return true
  end

  player:setStorageValue(storageKey, 1)
  player:sendTextMessage(MESSAGE_EVENT_ADVANCE, rewardText(cfg))
  player:say("Montaria desbloqueada!", TALKTYPE_MONSTER_SAY)
  player:getPosition():sendMagicEffect(CONST_ME_FIREWORK_RED)
  return true
end

for aid in pairs(MOUNT_CHESTS) do
  mountChest:aid(aid)
end

mountChest:register()
