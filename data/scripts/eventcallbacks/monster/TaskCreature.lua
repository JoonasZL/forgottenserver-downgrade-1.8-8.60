local ec = EventCallback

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

function ec.onSpawn(monster, position, startup, artificial)
    local data = getTaskDataByMonsterName(monster:getName():lower())
    if data then
        monster:registerEvent("TaskCreature")
    end
    return true
end

ec:register()
