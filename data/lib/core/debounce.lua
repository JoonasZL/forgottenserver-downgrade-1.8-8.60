-- Debounce util: garante no máx. 1 addEvent ativo por chave
__DEBOUNCE = __DEBOUNCE or {}

-- delay em ms. retorna o eventId atual (opcional)
function debounce(key, delay, fn, ...)
  local args = { ... }
  local slot = __DEBOUNCE[key]
  if slot and slot.eventId then
    -- cancela o agendado anterior
    stopEvent(slot.eventId)
  end
  local eid = addEvent(function()
    __DEBOUNCE[key] = nil
    fn(table.unpack(args))
  end, delay)
  __DEBOUNCE[key] = { eventId = eid }
  return eid
end
