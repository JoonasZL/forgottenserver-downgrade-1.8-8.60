-- ============================================================
-- CORE.LUA UNIFICADO
-- TFS 1.8 / Baiak
-- ============================================================

local CORE_PATH = CORE_DIRECTORY .. "/lib/core/"

local function loadCoreLibrary(filename)
	dofile(CORE_PATH .. filename .. ".lua")
end

-- ============================================================
-- BIBLIOTECAS BASE
-- Devem ser carregadas antes das demais.
-- ============================================================

-- Storages precisam ser carregadas primeiro.
loadCoreLibrary("storages")

loadCoreLibrary("constants")
loadCoreLibrary("class")
loadCoreLibrary("string")
loadCoreLibrary("vector")
loadCoreLibrary("object_types")

-- ============================================================
-- SISTEMAS PRINCIPAIS
-- ============================================================

loadCoreLibrary("achievements")
loadCoreLibrary("actionids")
loadCoreLibrary("combat")
loadCoreLibrary("container")
loadCoreLibrary("creature")
loadCoreLibrary("doors")
loadCoreLibrary("echo")
loadCoreLibrary("exercise_training")
loadCoreLibrary("game")
loadCoreLibrary("house_autowrap")
loadCoreLibrary("item")
loadCoreLibrary("itemtype")
loadCoreLibrary("item_price_registry")
loadCoreLibrary("json")
loadCoreLibrary("packet_handler")
loadCoreLibrary("lever")
loadCoreLibrary("imbuing")
loadCoreLibrary("party")
loadCoreLibrary("player")
loadCoreLibrary("reward_boss_compat")
loadCoreLibrary("imbuing_modal")
loadCoreLibrary("position")
loadCoreLibrary("quests")
loadCoreLibrary("raids")
loadCoreLibrary("spectators")
loadCoreLibrary("spells")
loadCoreLibrary("stamina_training")
loadCoreLibrary("task_board")
loadCoreLibrary("workbench")
loadCoreLibrary("cip_progression")
loadCoreLibrary("hunting_instances")
loadCoreLibrary("teleport")
loadCoreLibrary("tile")
loadCoreLibrary("vocation")

-- ============================================================
-- BIBLIOTECAS PERSONALIZADAS
-- ============================================================

loadCoreLibrary("elixir_logger")
loadCoreLibrary("tabelas")
loadCoreLibrary("custom_functions")

-- mounts.lua contém um auxiliar legado para consultar mounts.xml.
