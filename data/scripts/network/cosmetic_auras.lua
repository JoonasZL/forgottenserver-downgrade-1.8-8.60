-- Cosmetic auras for the Baiak CIP client. IDs and RGB match cosmetic_auras.h.
-- Permissions and selection are per character and use the normal player save.
local grants, equipped = 96271, 96272
local colors = {0xFF5917, 0x51D9FF, 0xB66CFF, 0xFFD151, 0x38EBA7, 0xFF3469, 0xFF4825}
local all, marker, opcode = (1 << #colors) - 1, 0x31525541, 0x58

local function permissions(player)
	local n = player:getStorageValue(grants)
	return n and n > 0 and n <= all and n or 0
end

local function access(player)
	if player:isServerControlled() then return 0 end
	return player:getGroup():getAccess() and all or permissions(player)
end

local function allowed(mask, id)
	return id and colors[id] and (mask & (1 << (id - 1))) ~= 0
end

-- Recheck permissions on login and immediately after a grant changes.
local function reconcile(player, mask, login)
	local id = player:getStorageValue(equipped)
	if allowed(mask, id) then
		if login then player:setVisualStyle({aura = colors[id]}) end
		return id
	end
	if id and id > 0 then
		player:setStorageValue(equipped, -1)
		if not login then player:setVisualStyle({aura = false}) end
	end
	return 0
end

local function selectAura(player, mask, id)
	if id ~= 0 and not allowed(mask, id) then return false end
	if id == (player:getStorageValue(equipped) or -1) then return true end
	if not player:setVisualStyle({aura = colors[id] or false}) then return false end
	player:setStorageValue(equipped, id == 0 and -1 or id)
	return true
end

local function catalog(player, mask, id)
	local out <close> = NetworkMessage()
	out:addByte(opcode)
	out:addU16(8)
	out:addByte(1) -- CVI1
	out:addByte(8) -- private catalog
	out:addU32(marker)
	out:addByte(mask)
	out:addByte(id)
	out:sendToPlayer(player)
end

local login = CreatureEvent("BaiakCosmeticAuras")
function login.onLogin(player)
	if not player:isServerControlled() then reconcile(player, access(player), true) end
	return true
end
login:register()

local handler = PacketHandler(opcode)
function handler.onReceive(player, msg)
	local client = player:getClient()
	if not client or client.os ~= CLIENTOS_CUSTOM_DLL or client.version ~= 860
		or player:isServerControlled() or NetworkGuard.remaining(msg) ~= 5 or msg:getU32() ~= marker then return end
	local id = msg:getByte()
	if id > #colors and id ~= 255 then return end
	local query = id == 255
	if not NetworkGuard.cooldown(player, query and "aura-list" or "aura-set", query and 250 or 200) then return end
	local mask = access(player)
	local active = reconcile(player, mask, false)
	if not query and mask ~= 0 and active ~= id and selectAura(player, mask, id) then active = id end
	catalog(player, mask, active)
end
handler:register()

local function notify(player, message)
	player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, message)
	return false
end

local admin = TalkAction("/aura")
function admin.onSay(player, words, param)
	if not player:getGroup():getAccess() or player:getAccountType() < ACCOUNT_TYPE_GOD
		or player:isServerControlled() then return false end
	local name, op = param:match("^%s*([^,]-)%s*,%s*(%S+)%s*$")
	if not name or name == "" or not (op == "all" or op == "off" or
			(op:match("^%-?[1-9]$") and colors[math.abs(tonumber(op))])) then
		return notify(player, ("Use /aura Nome, all | off | 1 a %d | -1 a -%d"):format(#colors, #colors))
	end
	local target = Player(name)
	if not target or target:getName():lower() ~= name:lower() or target:isServerControlled() then
		return notify(player, "Use o nome completo de um personagem online. Bots nao recebem auras.")
	end
	if target:getGroup():getAccess() then return notify(player, "A equipe ja tem todas as auras.") end
	local mask = permissions(target)
	if op == "all" then
		mask = all
	elseif op == "off" then
		mask = 0
	else
		local n = tonumber(op)
		local bit = 1 << (math.abs(n) - 1)
		mask = n > 0 and (mask | bit) or (mask & ~bit)
	end
	target:setStorageValue(grants, mask == 0 and -1 or mask)
	reconcile(target, mask, false)
	notify(target, "Permissoes de auras atualizadas. Reabra Customise Character para conferir.")
	return notify(player, "Auras de " .. target:getName() .. " atualizadas (" .. op .. ").")
end
admin:accountType(ACCOUNT_TYPE_GOD)
admin:access(true)
admin:separator(" ")
admin:register()
