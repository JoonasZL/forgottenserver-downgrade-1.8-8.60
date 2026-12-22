-- data/scripts/creaturescripts/custom/zzz_addon_mount_login.lua
local ev = CreatureEvent("AddonMountBonusesLogin")

function ev.onLogin(player)
  if not player or not player:isPlayer() then return false end

  BonusState = BonusState or {}

  if AddonOnly and AddonOnly.loginHook then
    AddonOnly.loginHook(player)
    -- guarda o pack aplicado para a UI
    local ap = AddonOnly.compute and AddonOnly.compute(player) or nil
    if ap then
      BonusState[player:getId()] = BonusState[player:getId()] or {}
      BonusState[player:getId()].addon = ap
    end
  else
    print("[AddonMountBonusesLogin] ERRO: AddonOnly não carregado (confira 011-addon_bonuses_core.lua).")
  end

  if MountOnly and MountOnly.loginHook then
    MountOnly.loginHook(player)
    local mp = MountOnly.compute and MountOnly.compute(player) or nil
    if mp then
      BonusState[player:getId()] = BonusState[player:getId()] or {}
      BonusState[player:getId()].mount = mp
    end
  else
    print("[AddonMountBonusesLogin] ERRO: MountOnly não carregado (confira 012-mount_bonuses_core.lua).")
  end

  return true
end

ev:register()
