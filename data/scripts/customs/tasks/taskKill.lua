local taskCreature = CreatureEvent("TaskCreature")

if type(getTaskByMonsterName) ~= "function" then
  pcall(dofile, "data/lib/custom/taskLib.lua")
end

local function getTaskDataByMonsterName(monsterName)
  if type(getTaskByMonsterName) ~= "function" then
    return false
  end

  local ok, data = pcall(getTaskByMonsterName, monsterName)
  if not ok then
    print("[TaskCreature] getTaskByMonsterName failed: " .. tostring(data))
    return false
  end

  return data
end

function taskCreature.onDeath(creature, corpse, killer, mostDamageKiller, lastHitUnjustified, mostDamageUnjustified)
  local player = nil
  if killer then
    if killer:isPlayer() then
      player = killer
    else
      local master = killer:getMaster()
      if master and master:isPlayer() then
        player = master
      end
    end
  end

  if not player then
    return true
  end

  local data = getTaskDataByMonsterName(creature:getName():lower())
  if data and player:hasStartedTask(data.storage) then
    player:addTaskKill(data.storagecount, 1, data)
  end

  return true
end

taskCreature:register()

local taskCreatureStartup = GlobalEvent("TaskCreatureStartup")
function taskCreatureStartup.onStartup()
  return true
end
taskCreatureStartup:register()

local taskCreatureReload = GlobalEvent("TaskCreatureReload")
function taskCreatureReload.onThink(interval)
  return true
end
taskCreatureReload:interval(60000)
taskCreatureReload:register()
