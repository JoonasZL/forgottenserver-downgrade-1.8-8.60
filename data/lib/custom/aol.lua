-- data/lib/custom/aol.lua
-- Lib AOL com depuração + resgate no próximo login via posição salva

AOL = AOL or {}

-- === CONFIG ===
AOL.DEBUG = true
AOL.LOG_TO_FILE = false
AOL.LOG_FILE_PATH = "data/logs/aol_debug.log"

-- Storages
AOL.STORAGE_RESCUE   = 900001
AOL.STORAGE_DEATH_X  = 900002
AOL.STORAGE_DEATH_Y  = 900003
AOL.STORAGE_DEATH_Z  = 900004

-- IDs dos colares “infinitos”
AOL.NECKLACES = {
    [51541] = true, -- Knight
    [51525] = true, -- Mage
    [51533] = true, -- Paladin
}

-- ===== util de log com arquivo:linha =====
local function where(n)
    local info = debug.getinfo(n or 3, "Sl")
    local src = (info and info.short_src) or "?"
    local line = (info and info.currentline) or 0
    return string.format("%s:%d | ", src, line)
end

local function _file_append(msg)
    if not AOL.LOG_TO_FILE then return end
    local ok, fh = pcall(io.open, AOL.LOG_FILE_PATH, "a")
    if ok and fh then
        fh:write(os.date("[%Y-%m-%d %H:%M:%S] ") .. msg .. "\n")
        fh:close()
    end
end

function AOL.log(msg)
    local line = where(3) .. "[AOL] " .. tostring(msg)
    if AOL.DEBUG then
        print(line)
    end
    _file_append(line)
end

-- ===== checagens de colar =====
function AOL.hasInfiniteNecklace(player)
    if not player or not player:isPlayer() then
        AOL.log("hasInfiniteNecklace: não é player.")
        return false
    end
    local amulet = player:getSlotItem(CONST_SLOT_NECKLACE)
    if not amulet then
        AOL.log("hasInfiniteNecklace: sem amuleto equipado.")
        return false
    end
    local id = amulet:getId()
    local ok = AOL.NECKLACES[id] or false
    AOL.log(("hasInfiniteNecklace: amuleto %s id=%d -> %s"):format(amulet:getName() or "?", id, tostring(ok)))
    return ok
end

-- ===== marca / posição da morte =====
function AOL.markRescue(player, on)
    if not player then return end
    player:setStorageValue(AOL.STORAGE_RESCUE, on and 1 or -1)
    AOL.log(("markRescue(%s): %s"):format(player:getName(), on and "ON" or "OFF"))
end

function AOL.needsRescue(player)
    if not player then return false end
    return (player:getStorageValue(AOL.STORAGE_RESCUE) or -1) == 1
end

function AOL.saveDeathPosition(player)
    local pos = player:getPosition()
    player:setStorageValue(AOL.STORAGE_DEATH_X, pos.x)
    player:setStorageValue(AOL.STORAGE_DEATH_Y, pos.y)
    player:setStorageValue(AOL.STORAGE_DEATH_Z, pos.z)
    AOL.log(("saveDeathPosition(%s): %d,%d,%d"):format(player:getName(), pos.x, pos.y, pos.z))
end

function AOL.readDeathPosition(player)
    local x = player:getStorageValue(AOL.STORAGE_DEATH_X)
    local y = player:getStorageValue(AOL.STORAGE_DEATH_Y)
    local z = player:getStorageValue(AOL.STORAGE_DEATH_Z)
    if type(x) ~= "number" or x <= 0 then return nil end
    if type(y) ~= "number" or y <= 0 then return nil end
    if type(z) ~= "number" or z < 0  then return nil end
    return Position(x, y, z)
end

function AOL.clearDeathPosition(player)
    player:setStorageValue(AOL.STORAGE_DEATH_X, -1)
    player:setStorageValue(AOL.STORAGE_DEATH_Y, -1)
    player:setStorageValue(AOL.STORAGE_DEATH_Z, -1)
end

-- ===== proteção tentativa “antes da morte” (se core respeitar) =====
function AOL.applyDeathProtection(player)
    player:setDropLoot(false)
    AOL.log(("applyDeathProtection: setDropLoot(false) em %s"):format(player:getName()))
    player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, "[AOL] Seus itens foram protegidos pelo colar.")
    player:getPosition():sendMagicEffect(CONST_ME_HOLYAREA)
end

-- ===== mover todos itens do container para inbox =====
local function moveAllToInbox(player, container)
    local inbox = player:getInbox()
    if not inbox then
        AOL.log("moveAllToInbox: player sem inbox")
        return 0
    end
    local moved, tries = 0, 0
    while container:getSize() > 0 do
        tries = tries + 1
        if tries > 2000 then break end
        local it = container:getItem(0)
        if not it then break end
        local ret = inbox:addItemEx(it, true)
        if ret ~= RETURNVALUE_NOERROR then
            local ok = it:moveTo(inbox)
            if not ok then
                AOL.log(("moveAllToInbox: falha item %d via addItemEx(%s) e moveTo")
                    :format(it:getId(), Game.getReturnMessage and Game.getReturnMessage(ret) or tostring(ret)))
                break
            end
        end
        moved = moved + 1
    end
    return moved
end

-- ===== resgate por tile/posição no login =====
function AOL.rescueFromSavedPosition(player)
    local pos = AOL.readDeathPosition(player)
    if not pos then
        AOL.log(("rescueFromSavedPosition: %s sem posição salva"):format(player:getName()))
        return false, "no_pos"
    end

    local tile = Tile(pos)
    if not tile then
        AOL.log(("rescueFromSavedPosition: tile nil em %d,%d,%d"):format(pos.x, pos.y, pos.z))
        return false, "no_tile"
    end

    -- procura o corpse do jogador naquela tile
    local guid = player:getGuid()
    local foundCorpse = nil
    for i = 0, tile:getThingCount() - 1 do
        local thing = tile:getThing(i)
        if thing and thing:isContainer() then
            local owner = thing:getCorpseOwner()
            if owner and owner == guid then
                foundCorpse = thing
                break
            end
        end
    end

    if not foundCorpse then
        AOL.log(("rescueFromSavedPosition: sem corpse do %s em %d,%d,%d (talvez já decaiu)")
            :format(player:getName(), pos.x, pos.y, pos.z))
        return false, "no_corpse"
    end

    local moved = moveAllToInbox(player, foundCorpse)
    AOL.log(("rescueFromSavedPosition: movidos %d itens para inbox de %s"):format(moved, player:getName()))
    return moved > 0, moved
end
