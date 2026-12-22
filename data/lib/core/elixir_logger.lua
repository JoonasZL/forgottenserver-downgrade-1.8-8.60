-- data/lib/core/elixir_logger.lua
-- Utilitário para registrar logs de uso de elixirs com Shop Serial.

-- Cria diretório (cross-platform) se ainda não existir
local function ensureDir(path)
  local sep = package.config:sub(1,1)
  if sep == "\\" then
    -- Windows
    os.execute('if not exist "' .. path .. '" mkdir "' .. path .. '"')
  else
    -- Linux/macOS
    os.execute('mkdir -p "' .. path .. '"')
  end
end

-- Extrai o "Shop Serial: XXX" da descrição do item
local function extractShopSerial(item)
  local desc = item:getAttribute(ITEM_ATTRIBUTE_DESCRIPTION) or ""
  -- casa padrões como: Shop Serial: !ABCDE-123456 | Comprador: Fulano
  local serial = desc:match("Shop% s*Serial:%s*([!%w%-]+)")
  if not serial then
    -- fallback: tenta variação sem espaço ou com minúsculas
    serial = desc:match("[Ss]hop% s*[Ss]erial:%s*([!%w%-]+)")
  end
  return serial or "N/A"
end

-- Nome do item de forma amigável
local function getItemDisplayName(itemId)
  local it = ItemType(itemId)
  if it and it:getName() ~= "" then
    -- Capitaliza primeira letra para ficar bonito no log
    local name = it:getName()
    return (name:sub(1,1):upper() .. name:sub(2))
  end
  return "Item"
end

-- API pública: chamar no momento do uso do elixir
function logElixirUse(player, item)
  if not player or not item then
    return
  end

  local logsRoot = "data/logs/elixirs"
  ensureDir(logsRoot)

  -- arquivo por jogador
  local safeName = player:getName():gsub("[^%w%-%_ %.%(%)]", "_")
  local filePath = string.format("%s/%s.lua", logsRoot, safeName)

  local serial = extractShopSerial(item)
  local itemId = item:getId()
  local itemName = getItemDisplayName(itemId)
  local stamp = os.date("%Y-%m-%d %H:%M:%S")

  -- monta o bloco do log
  local block = table.concat({
    "nome: " .. player:getName(),
    "data e hora: " .. stamp,
    string.format("item usado: %s (%d)", itemName, itemId),
    "shop serial do item: " .. serial,
    "-------------------------\n"
  }, "\n")

  local f, err = io.open(filePath, "a+")
  if f then
    f:write(block)
    f:close()
  else
    print(string.format("[elixir_logger] Erro ao escrever em '%s': %s", filePath, err or "unknown"))
  end
end