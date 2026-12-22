-- data/scripts/custom/mounts_doll.lua
-- Revscript: Action + ModalWindow + CreatureEvent + onLogin

local MODAL_ID_MOUNT_DOLL = 9010
local BTN_OK, BTN_CLOSE = 1, 2
local MOUNTS_DOLL_ITEMID = 36019

local DISPLAY_MOUNTS = {
  "Lady Bug","Shadow Draptor",
}

local MOUNT_NAME_TO_ID = {
  ["Lady Bug"]=27,["Shadow Draptor"]=24,
}

local MOUNT_DOLL_CHOICES = {}  -- [playerId] = { [choiceId] = mountName }

local mounts_doll = Action()

local function openMountDoll(player)
  local window = ModalWindow(MODAL_ID_MOUNT_DOLL, "Mount Doll", "Choose a mount")
  local map = {}

  for _, name in ipairs(DISPLAY_MOUNTS) do
    local mountId = MOUNT_NAME_TO_ID[name]
    if mountId then
      window:addChoice(mountId, name)  -- choiceId = mountId
      map[mountId] = name
    end
  end

  window:addButton(BTN_OK, "OK")
  window:addButton(BTN_CLOSE, "Close")
  window:setDefaultEnterButton(BTN_OK)
  window:setDefaultEscapeButton(BTN_CLOSE)

  MOUNT_DOLL_CHOICES[player:getId()] = map
  window:sendToPlayer(player)
end

function mounts_doll.onUse(player, item, fromPosition, target, toPosition, isHotkey)
  local parent = item:getTopParent()
  if not parent or type(parent) ~= "userdata" or not Player(parent) or parent:getId() ~= player:getId() then
    return true
  end
  if item:getId() ~= MOUNTS_DOLL_ITEMID then
    return true
  end
  openMountDoll(player)
  return true
end

mounts_doll:id(MOUNTS_DOLL_ITEMID)
mounts_doll:register()

local mountHandler = CreatureEvent("MountDollModalHandler")

function mountHandler.onModalWindow(player, modalId, buttonId, choiceId)
  if modalId ~= MODAL_ID_MOUNT_DOLL then
    return true
  end

  local map = MOUNT_DOLL_CHOICES[player:getId()]
  MOUNT_DOLL_CHOICES[player:getId()] = nil

  if buttonId ~= BTN_OK or not choiceId or choiceId == 0 then
    return true
  end

  local mountId = choiceId
  local mountName = (map and map[mountId]) or ("Mount "..tostring(mountId))
  local item = player:getItemById(MOUNTS_DOLL_ITEMID, true)
  if not item then
    player:popupFYI("Erro: o item Mount Doll não está com você.")
    return true
  end

  if player:hasMount(mountId) then
    player:popupFYI("You already have this mount.")
    return true
  end

  local granted = player:addMount(mountId) or player:addMount(mountName)
  if not granted then
    player:popupFYI("Falha ao adicionar a montaria.")
    return true
  end

  item:remove()
  player:popupFYI(("You received the mount: %s"):format(mountName))
  return true
end

mountHandler:register()

local loginMount = CreatureEvent("RegisterMountDollOnLogin")
function loginMount.onLogin(player)
  player:registerEvent("MountDollModalHandler")
  return true
end
loginMount:register()
