function endTaskModalWindow(player, storage)
  local data = getTaskByStorage(storage)
  if not data then
    errorModalWindow(player, "Tarefa não encontrada para o identificador " .. (storage or "nil"))
    return
  end
  local kills = player:getTaskKills(data.storagecount)
  local newmessage
  local completion = kills >= data.total
  if not completion then
    newmessage = "Você ainda não concluiu a tarefa.\nProgresso: "..kills.."/".. data.total .." monstros derrotados."
  else
    newmessage = "Você concluiu a tarefa. Clique em 'Get Reward' para coletar suas recompensas."
  end
  local window = ModalWindow {
    title = "Task Manager",
    message = newmessage,
  }
  if not completion then
    local function cancelCallback(button, choice)
      if player:hasStartedTask(storage) then
        cancelTaskModalWindow(player, true)
        player:endTask(storage, true)
      else
        cancelTaskModalWindow(player, false)
      end
    end
    window:addButton("Cancel", cancelCallback)
  else
    local function rewardCallback(button, choice)
      for _, info in pairs(data.rewards) do
        if info[1] == "exp" then
          player:addExperience(info[2]) -- Entrega experi�ncia diretamente
          player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, "- Experiencia: " .. info[2])
        elseif info[1] == "points" then
          player:addCustomTaskPoints(info[2])
          player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, "- Task Points: " .. info[2])
        elseif info[1] == "storage" then
          player:setStorageValue(info[1], info[2])
        elseif tonumber(info[1]) then
          player:addItem(info[1], info[2])
          player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, "- " .. info[2] .. " " .. ItemType(info[1]):getName())
        elseif tostring(info[1]) then
          player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, "- " .. info[1])
        end
      end
      player:endTask(storage, false)
      sendTaskModalWindow(player)
    end
    window:addButton("Get Reward", rewardCallback)
  end
  window:addButton("Back", function(button, choice) sendTaskModalWindow(player) end)
  window:sendToPlayer(player)
end
function acceptedTaskModalWindow(player)
local window = ModalWindow {
  title = "Task Manager",
  message = "Você aceitou a tarefa.",
}
window:addButton("Back", function(button, choice) sendTaskModalWindow(player) end)
window:sendToPlayer(player)
end
function confirmTaskModalWindow(player, storage)
local window = ModalWindow {
  title = "Task Manager",
  message = "Confira os detalhes da tarefa.",
}
local data = getTaskByStorage(storage)
if not data then
  errorModalWindow(player, "Tarefa não encontrada para o identificador " .. (storage or "nil"))
  return
end
--print("[DEBUG] confirmTaskModalWindow - Storage: " .. storage .. ", Task: " .. data.name)
window:addChoice("Nível: "..data.level)
window:addChoice("Tarefa: "..data.name)
window:addChoice("Monstros:")
for i=1, #data.monsters do
  window:addChoice("- "..data.monsters[i])
end
window:addChoice("Monstros a derrotar: "..data.total)
if data.times == -1 then
  window:addChoice("Repetição: Diariamente")
else
  window:addChoice("Repetição: ".. (data.times == 0 and "Sempre" or (data.times == 1 and "Uma vez" or data.times .." vezes")))
end
if data.rewards then
  window:addChoice("Recompensas:")
  for _, info in pairs(data.rewards) do
    if info[1] == "exp" then
      window:addChoice("- Experience : "..info[2])
    elseif info[1] == "points" then
      window:addChoice("- Task Points : "..info[2])
    elseif type(info[1]) == "number" then
      window:addChoice("- " .. info[2] .. " ".. ItemType(info[1]):getName())
    elseif tostring(info[1]) and info[1] ~= "storage" then
      window:addChoice("- "..info[1])
    end
  end
end
local function confirmCallback(button, choice)
  if player:getLevel() < data.level then
    errorModalWindow(player, "Seu nível é insuficiente para iniciar esta tarefa.")
  elseif player:hasStartedTask(storage) then
    errorModalWindow(player, "Você já iniciou esta tarefa.")
  elseif not player:canStartCustomTask(storage) then
    errorModalWindow(player, "Você já atingiu o limite de conclusões desta tarefa.")
  elseif player:getTotalTasksTaken() >= player:getMaxTasks() then
    errorModalWindow(player, "Você atingiu o limite de tarefas ativas. Conclua ou cancele uma tarefa antes de iniciar outra.")
  else
    acceptedTaskModalWindow(player)
    player:startTask(storage)
  end
end
window:addButton("Accept", confirmCallback)
window:addButton("Back", function(button, choice) sendTaskModalWindow(player) end)
window:sendToPlayer(player)
end
function errorModalWindow(player, error)
local window = ModalWindow {
  title = "Task Manager",
  message = "Você não pode iniciar esta tarefa.\n\nMotivo:\n"..error..".",
}
window:addButton("Back", function(button, choice) sendTaskModalWindow(player) end)
window:sendToPlayer(player)
end
function cancelTaskModalWindow(player, managed)
local newmessage
if managed then
  newmessage = "Você cancelou a tarefa."
else
  newmessage = "Você ainda não iniciou a tarefa."
end
local window = ModalWindow {
  title = "Task Manager",
  message = newmessage,
}
window:addButton("Back", function(button, choice) sendTaskModalWindow(player) end)
window:sendToPlayer(player)
end
function buyModalWindow(player, id)
local data = taskConfShop[id]
if not data then
  local window = ModalWindow {
    title = "Task Shop",
    message = "Não foi possível localizar a oferta. Entre em contato com a administração.",
  }
  window:addButton("Back", function(button, choice) sendShopModalWindow(player) end)
  window:sendToPlayer(player)
  return true
elseif player:getCustomTaskPoints() < data[2] then
  local window = ModalWindow {
    title = "Task Shop",
    message = "Você não tem pontos suficientes.",
  }
  window:addButton("Back", function(button, choice) sendShopModalWindow(player) end)
  window:sendToPlayer(player)
  return true
else
  local window = ModalWindow {
    title = "Task Shop",
    message = "Compra concluída com sucesso.",
  }
  window:addButton("Back", function(button, choice) sendShopModalWindow(player) end)
  player:addCustomTaskPoints(-(data[2]))
  if data[3] == "storage" then
    player:setStorageValue(data[4], data[5])
  elseif data[3] == "item" then
    player:addItem(data[4], data[5])
  end
  window:sendToPlayer(player)
end
end
function sendShopModalWindow(player)
local points = player:getCustomTaskPoints()
local window = ModalWindow {
  title = "Task Shop",
  message = "Troque seus pontos por recompensas.\n\nSeu saldo é de "..points.." pontos de tarefa.\n",
}
for i=1, #taskConfShop do
  window:addChoice(taskConfShop[i][1] .. " - " .. taskConfShop[i][2] .. " TP")
end
local function buyCallback(button, choice)
  if not choice then
    errorModalWindow(player, "Selecione um item antes de clicar em 'Buy'.")
    return
  end
  buyModalWindow(player, choice.id)
end
window:addButton("Buy", buyCallback)
window:addButton("Back", function(button, choice) sendTaskModalWindow(player) end)
window:sendToPlayer(player)
end

function sendTaskModalWindow(player)
--print("[DEBUG] sendTaskModalWindow - Iniciando para player: " .. player:getName())
local window = ModalWindow {
  title = "Task Manager",
  message = "Escolha uma tarefa da lista.\n\nTarefas aceitas: "..player:getTotalTasksTaken().."/"..player:getMaxTasks().." tarefas.\nSaldo: "..player:getCustomTaskPoints().." pontos de tarefa.\n",
}
local temptasks = {}
for i, data in ipairs(taskConfiguration) do
  --print("[DEBUG] Verificando task: " .. data.name .. ", Storage: " .. data.storage .. ", Times: " .. (data.times or "N/A") .. ", Storage Value: " .. player:getStorageValue(data.storage))
  if (player:hasStartedTask(data.storage) or data.times < 1 or player:getStorageValue(data.storage) + 1 < data.times or not player:canStartCustomTask(data.storage)) then
    --print("[DEBUG] Adicionando task: " .. data.name .. " ao temptasks, �ndice: " .. #temptasks + 1)
    temptasks[#temptasks + 1] = data.storage
    local name = data.name .. " [Lv " .. data.level .. "]"
    if player:hasStartedTask(data.storage) then
      window:addChoice(name .. " - [" .. (player:getTaskKills(data.storagecount) >= data.total and "RECOMPENSA DISPONÍVEL]" or player:getTaskKills(data.storagecount) .. "/" .. data.total .. "]"))
    elseif not player:canStartCustomTask(data.storage) then
      if data.times == -1 then
        window:addChoice(name .. " - CONCLUÍDA, DIÁRIA")
      else
        window:addChoice(name .. " - COMPLETADA")
      end
    else
      window:addChoice(name .. " - " .. data.total)
    end
    --print("[DEBUG] Adicionada choice: " .. name .. " na posi��o " .. #temptasks)
  end
end
--print("[DEBUG] Total de tasks em temptasks: " .. #temptasks)
local function confirmCallback(player, button, choice)
  --print("[DEBUG] confirmCallback - Bot�o: " .. tostring(button) .. ", Choice ID: " .. (choice and choice.id or "Nenhum"))
  if not choice then
    errorModalWindow(player, "Selecione uma tarefa antes de clicar em 'Details'.")
    return
  end
  local storage = temptasks[choice.id]
  --print("[DEBUG] confirmCallback - Storage selecionado: " .. (storage or "Nenhum") .. ", �ndice choice.id: " .. choice.id .. ", Tamanho temptasks: " .. #temptasks)
  if not storage then
    errorModalWindow(player, "Não foi possível identificar a tarefa selecionada. Código: " .. choice.id)
    return
  end
  if player:hasStartedTask(storage) then
    endTaskModalWindow(player, storage)
  else
    confirmTaskModalWindow(player, storage)
  end
end
window:addButton("Exit", function(button, choice) end)
window:addButton("Details", confirmCallback)
window:addButton("Shop", function(button, choice) sendShopModalWindow(player) end)
window:sendToPlayer(player)
end

local taskTalkaction = TalkAction("!tasks")
function taskTalkaction.onSay(player, words, param)
  --print("[DEBUG] taskTalkaction - Comando !tasks executado por: " .. player:getName())
  sendTaskModalWindow(player)
  return false
end
taskTalkaction:register()