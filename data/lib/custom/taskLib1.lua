taskConfiguration = {
{name = "Dragons",
monsters = {'dragon', 'dragon lord', 'dragon hatchling', 'dragon lord hatchling'},
level = 1,
color = 28,
total = 350,
times = 3,
storage = 190008,
storagecount = 190009,
rewards = {{"exp", 12000},{"points", 8},{2160, 15},},
},
{name = "Frost Dragons",
monsters = {'frost dragon', 'frost dragon hatchling'},
level = 80,
color = 28,
total = 550,
times = 3,
storage = 190010,
storagecount = 190011,
rewards = {{"exp", 36000},{"points", 13},{2160, 20},},
},
{name = "Wyrms",
monsters = {'wyrm', 'elder wyrm'},
level = 80,
color = 28,
total = 650,
times = 3,
storage = 190012,
storagecount = 190013,
rewards = {{"exp", 30000},{"points", 15},{2160, 15},},
},
{name = "Library Books",
monsters = {'burning book', 'icecold book', 'energetic book', 'cursed book'},
level = 300,
color = 28,
total = 800,
times = 3,
storage = 190024,
storagecount = 190025,
rewards = {{"exp", 30000}, {"points", 50},},
},
{name = "Demons Holy Icon",
monsters = {'demon'},
level = 200,
color = 28,
total = 6666,
times = 1,
storage = 190030,
storagecount = 190031,
rewards = {{"exp", 60000},{"points", 80},{10305, 1},},
},
{name = "Necromancer - soul stone",
monsters = {'necromancer'},
level = 40,
color = 28,
total = 4000,
times = 1,
storage = 190037,
storagecount = 190038,
rewards = {{"exp", 6000},{"points", 30},{5809, 1},},
},
{name = "Minotauros",
monsters = {'minotaur'},
level = 40,
color = 28,
total = 5000,
times = 1,
storage = 190039,
storagecount = 190040,
rewards = {{"exp", 6000},{"points", 30},{5804, 1},},
},
{name = "Bonebeasts",
monsters = {'bonebeast'},
level = 50,
color = 28,
total = 300,
times = 1,
storage = 190041,
storagecount = 190042,
rewards = {{"exp", 6000},{"points", 30},{13291, 1},},
},
{name = "Giant Spiders",
monsters = {'giant spider'},
level = 80,
color = 28,
total = 500,
times = 1,
storage = 190043,
storagecount = 190044,
rewards = {{"exp", 6000},{"points", 30},{13307, 1},},
},
{name = "Lizard Chosen",
monsters = {'lizard chosen'},
level = 100,
color = 28,
total = 15000,
times = 5,
storage = 190047,
storagecount = 190048,
rewards = {{"exp", 200000},{"points", 30}},
},
{name = "Drakens",
monsters = {'draken warmaster','draken elite','draken spellweaver','draken abomination'},
level = 100,
color = 28,
total = 20000,
times = 5,
storage = 190049,
storagecount = 190050,
rewards = {{"exp", 400000},{"points", 30}},
},
{name = "Medusas",
monsters = {'medusa'},
level = 100,
color = 28,
total = 5000,
times = 5,
storage = 190051,
storagecount = 190052,
rewards = {{"exp", 15000},{"points", 25}},
},
{name = "Hydras",
monsters = {'hydra'},
level = 100,
color = 28,
total = 5000,
times = 5,
storage = 190053,
storagecount = 190054,
rewards = {{"exp", 15000},{"points", 25}},
},
{name = "Eternal Guardian",
monsters = {'eternal guardian'},
level = 100,
color = 28,
total = 5000,
times = 5,
storage = 190055,
storagecount = 190056,
rewards = {{"exp", 15000},{"points", 25}},
},
{name = "Serpent Spawn",
monsters = {'serpent spawn'},
level = 100,
color = 28,
total = 5000,
times = 5,
storage = 190059,
storagecount = 190060,
rewards = {{"exp", 15000},{"points", 25}},
},
{name = "Sea Serpent",
monsters = {'sea serpent','young sea serpent'},
level = 100,
color = 28,
total = 10000,
times = 5,
storage = 190061,
storagecount = 190062,
rewards = {{"exp", 15000},{"points", 25}},
},
{name = "Undead Dragon",
monsters = {'undead dragon'},
level = 200,
color = 28,
total = 5000,
times = 5,
storage = 190081,
storagecount = 190082,
rewards = {{"exp", 250000},{"points", 25}},
},
{name = "Plaguesmith",
monsters = {'plaguesmith'},
level = 200,
color = 28,
total = 5000,
times = 5,
storage = 190083,
storagecount = 190084,
rewards = {{"exp", 250000},{"points", 25}},
},
{name = "Fury & Destroyer",
monsters = {'fury','destroyer'},
level = 200,
color = 28,
total = 5000,
times = 5,
storage = 190085,
storagecount = 190086,
rewards = {{"exp", 250000},{"points", 25}},
},
{name = "Juggernaut",
monsters = {'juggernaut'},
level = 200,
color = 28,
total = 5000,
times = 5,
storage = 190087,
storagecount = 190088,
rewards = {{"exp", 250000},{"points", 25}},
},
{name = "Rotworm",
monsters = {'rotworm'},
level = 8,
color = 28,
total = 3500,
times = 5,
storage = 190097,
storagecount = 190098,
rewards = {{"exp", 5000},{"points", 25},{2480, 1},},
},
 
}
taskConfShop = {
{"Demodras", 200, "storage", Storage.KillingInTheNameOf.DemodrasTeleport, 1},
{"bonebeast Boss", 130, "storage", 34107, 1},
{"Giant Spider Boss", 150, "storage", 34110, 1},
{"legion helmet", 100, "item", 2480, 1},
}
dailyTaskWaitTime = 20 * 60 * 60
squareWaitTime = 5000
taskQuestLog = 300487 -- A storage so you get the quest log
totalTasksTakenStorage = 300488
maxTasksStorage = 300489
taskPointsStorage = 300490
maxTasksDefault = 3
function Player.getCustomTaskPoints(self)
local points = self:getStorageValue(taskPointsStorage)
if points == -1 then
self:addCustomTaskPoints(1)
points = points + 1
end
return points
end
function Player.addCustomTaskPoints(self, value)
return self:setStorageValue(taskPointsStorage, self:getStorageValue(taskPointsStorage) + value)
end
function Player.getCustomActiveTasksName(self)
local player = self
if not player then
return false
end
local tasks = {}
for i, data in pairs(taskConfiguration) do
if player:getStorageValue(data.storagecount) ~= -1 then
tasks[#tasks + 1] = data.name
end
end
return #tasks > 0 and tasks or false
end
function Player.getTotalTasksTaken(self)
return self:getStorageValue(totalTasksTakenStorage) + 1
end
function Player.getMaxTasks(self)
return maxTasksDefault + self:getStorageValue(maxTasksStorage) + 1
end
function getTaskByStorage(storage)
for i, data in pairs (taskConfiguration) do
if data.storage == tonumber(storage) then
return data
end
end
return false
end
function getTaskByMonsterName(name)
for i, data in pairs(taskConfiguration) do
if isInArray(data.monsters, name:lower()) then
return data
end
end
return false
end
function Player.startTask(self, storage)
local player = self
if not player then
return false
end
local data = getTaskByStorage(storage)
if data == false then
return false
end
if player:getStorageValue(taskQuestLog) == -1 then
player:setStorageValue(taskQuestLog, 1)
end
player:setStorageValue(totalTasksTakenStorage, player:getStorageValue(totalTasksTakenStorage) + 1)
player:setStorageValue(storage, player:getStorageValue(storage) + 1)
player:setStorageValue(data.storagecount, 0)
return true
end
function Player.canStartCustomTask(self, storage)
local player = self
if not player then
return false
end
local data = getTaskByStorage(storage)
if data == false then
return false
end
if data.times == -1 then
return os.time() >= player:getStorageValue(storage)
elseif data.times == 0 then
return true
else
return player:getStorageValue(storage) < (data.times - 1)
end
end
function Player.endTask(self, storage, prematurely)
local player = self
if not player then
return false
end
local data = getTaskByStorage(storage)
if data == false then
return false
end
if prematurely then
if data.times == -1 then
player:setStorageValue(storage, -1)
else
player:setStorageValue(storage, player:getStorageValue(storage) - 1)
end
else
if data.times == -1 and prematurely == false then
player:setStorageValue(storage, os.time() + dailyTaskWaitTime)
end
end
player:setStorageValue(totalTasksTakenStorage, player:getStorageValue(totalTasksTakenStorage) - 1)
player:setStorageValue(data.storagecount, -1)
return true
end
function Player.hasStartedTask(self, storage)
local player = self
if not player then
return false
end
local data = getTaskByStorage(storage)
if data == false then
return false
end
return player:getStorageValue(data.storagecount) ~= -1
end
function Player.getTaskKills(self, storage)
local player = self
if not player then
return false
end
return player:getStorageValue(storage)
end
function Player.addTaskKill(self, storagecount, count, data)
  local player = self
  if not player or not data then
    --print("[DEBUG] addTaskKill - Erro: Nenhum player ou data fornecido")
    return false
  end
  local kills = player:getStorageValue(storagecount) or 0
  --print("[DEBUG] addTaskKill - Jogador: " .. player:getName() .. ", Task: " .. data.name .. ", Kills atuais: " .. kills .. ", Storagecount: " .. storagecount)
  if kills >= data.total then
    --print("[DEBUG] addTaskKill - Task já concluída, kills: " .. kills .. " >= " .. data.total)
    return false
  end
  if kills + count >= data.total then
    player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, "[Task System] VocÃª concluiu a tarefa " .. data.name .. "! Use !tasks para coletar suas recompensas.")
    local success = player:setStorageValue(storagecount, data.total)
    --print("[DEBUG] addTaskKill - Task concluída, novo valor: " .. data.total .. ", Success: " .. tostring(success))
    return success
  end
  local success = player:setStorageValue(storagecount, kills + count)
  player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, "[Task System] Total de monstros caçados: [".. (kills + count) .."/".. data.total .."] "..data.name ..".")
  --print("[DEBUG] addTaskKill - Novo valor de kills: " .. (kills + count) .. ", Success: " .. tostring(success))
  return success
end