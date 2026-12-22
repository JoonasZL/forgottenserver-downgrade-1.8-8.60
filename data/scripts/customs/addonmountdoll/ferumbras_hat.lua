-- Ferumbras Hat: unlock the full Mage outfit for both sexes.
local hat = Action()
function hat.onUse(player, item, fromPosition, target, toPosition, isHotkey)
  local owner = item:getTopParent()
  if not owner or owner:getId() ~= player:getId() or item:getId() ~= 5903 then
    player:popupFYI("O Ferumbras Hat precisa estar com voce para ser usado.")
    return true
  end
  if player:hasOutfit(138, 3) and player:hasOutfit(130, 3) then
    player:popupFYI("Voce ja possui os dois addons do Mage. Seu Ferumbras Hat foi preservado.")
    return true
  end
  for _, lookType in ipairs({138, 130}) do
    if not player:hasOutfit(lookType, 0) and not player:addOutfit(lookType) then
      player:popupFYI("Nao foi possivel liberar o Mage. Seu Ferumbras Hat foi preservado.")
      return true
    end
  end
  for _, lookType in ipairs({138, 130}) do
    if not player:hasOutfit(lookType, 3) then player:addOutfitAddon(lookType, 3) end
  end
  if not player:hasOutfit(138, 3) or not player:hasOutfit(130, 3) then
    player:popupFYI("Nao foi possivel liberar todos os addons. Seu Ferumbras Hat foi preservado.")
    return true
  end
  item:remove(1)
  player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
  player:popupFYI("Voce recebeu o outfit Mage com os addons 1 e 2 completos!")
  return true
end
hat:id(5903)
hat:register()
