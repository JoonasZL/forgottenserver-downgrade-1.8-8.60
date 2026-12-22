-- task_kill.lua (TFS 1.5, revscriptsys)
-- Regras:
--  * Cada task exige 50.000 mortes do respectivo monstro.
--  * Cada task pode ser concluída no máximo 10 vezes por jogador.
--  * Contadores:
--      - storage        : indica se a task está ativa (0 = ativa/liberada neste modelo).
--      - killStorage    : total de mortes acumuladas na rodada atual da task.
--      - timesStorage   : quantidade de vezes que o jogador já concluiu essa task.

local MAX_TIMES_PER_TASK = 10
local KILLS_REQUIRED = 50000

local taskKill = CreatureEvent("TaskKill")

function taskKill.onKill(creature, target)
    if not target:isMonster() then
        return true
    end

    local player = creature:getPlayer()
    if not player then
        return true
    end

    -- Lista das tasks (todas com 50k kills)
    local tasks = {
        --           name              activeStor  killStor  timesStor
        {monster = "rotworm",          storage = 9000, killStorage = 9001, timesStorage = 9101},
        {monster = "cyclops",          storage = 9002, killStorage = 9003, timesStorage = 9103},
        {monster = "demon vip",        storage = 9004, killStorage = 9005, timesStorage = 9105},
        {monster = "ferumbras vip",    storage = 9006, killStorage = 9007, timesStorage = 9107},
        {monster = "frost dragon vip", storage = 9008, killStorage = 9009, timesStorage = 9109},
        {monster = "grim reaper vip",  storage = 9010, killStorage = 9011, timesStorage = 9111},
        {monster = "hydra vip",        storage = 9012, killStorage = 9013, timesStorage = 9113},
        {monster = "medusa vip",       storage = 9014, killStorage = 9015, timesStorage = 9115},
        {monster = "warlock vip",      storage = 9016, killStorage = 9017, timesStorage = 9117},
    }

    local targetName = target:getName():lower()

    for _, t in ipairs(tasks) do
        -- Task "ativa" e monstro correspondente?
        if player:getStorageValue(t.storage) == 0 and targetName == t.monster then
            local timesDone = math.max(0, player:getStorageValue(t.timesStorage))
            if timesDone >= MAX_TIMES_PER_TASK then
                -- Limite atingido: não conta mais kills
                player:sendTextMessage(MESSAGE_STATUS_WARNING,
                    string.format("[Task Vip City - Monster: %s] Você já concluiu esta task %dx (limite: %dx).",
                                  t.monster, timesDone, MAX_TIMES_PER_TASK))
                return true
            end

            local currentKills = math.max(0, player:getStorageValue(t.killStorage))
            local newKills = currentKills + 1
            player:setStorageValue(t.killStorage, newKills)

            if newKills < KILLS_REQUIRED then
                player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE,
                    string.format("[Task Vip City - Monster: %s] %d/%d mortos.",
                                  t.monster, newKills, KILLS_REQUIRED))
            else
                -- Concluiu a rodada atual da task
                timesDone = timesDone + 1
                player:setStorageValue(t.timesStorage, timesDone)

                -- Opcional: travar novas contagens até o NPC pagar a recompensa.
                -- Aqui não travamos; apenas avisamos e zera o killStorage para nova rodada,
                -- SE ainda não atingiu o limite de 10x. Se preferir, comente o reset.
                if timesDone < MAX_TIMES_PER_TASK then
                    player:setStorageValue(t.killStorage, 0) -- reset para próxima rodada
                end

                -- Mensagens
                if timesDone >= MAX_TIMES_PER_TASK then
                    player:sendTextMessage(MESSAGE_STATUS_WARNING,
                        string.format("Você completou a task de %s %dx (LIMITE ALCANÇADO). Fale com o NPC para receber sua recompensa.",
                                      t.monster, timesDone))
                else
                    player:sendTextMessage(MESSAGE_STATUS_WARNING,
                        string.format("Você completou a task de %s! (%dx de %dx) Fale com o NPC para receber sua recompensa.",
                                      t.monster, timesDone, MAX_TIMES_PER_TASK))
                end
            end

            -- Só uma task casa com o monstro morto; pode sair do loop
            break
        end
    end

    return true
end

taskKill:register()

-- Auto-registro no login
local loginEvent = CreatureEvent("TaskLogin")
function loginEvent.onLogin(player)
    player:registerEvent("TaskKill")
    return true
end
loginEvent:register()
