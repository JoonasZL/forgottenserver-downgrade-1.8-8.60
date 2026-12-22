-- Optional BPS1 notifications for the CIP client.
-- NPC/lib reloads must preserve extensions registered by revscripts (wheel, etc.).
CipProgression = CipProgression or {}
local categories = {
	Achievement = 0, Title = 1, QuestStarted = 2, QuestCompleted = 3,
	Outfit = 4, Addon = 5, Mount = 6, Proficiency = 7, EchoWarden = 8,
	Wheel = 0, Reward = 1, Forge = 2,
}
for name, value in pairs(categories) do
	CipProgression[name] = value
end

function CipProgression.supported(player)
	local client = player and player:getClient()
	return client and (client.progression == true or client.progression == 1)
end

local function send(player, kind, fields)
	local message <close> = NetworkMessage(player)
	local payload = string.pack("<I4BB", 0x31535042, 1, kind) .. fields
	if not message:addBytes(string.pack("<BI2", 0x37, #payload) .. payload) then
		return false
	end
	return message:sendToPlayer(player)
end

local missingWheelReported = false

function CipProgression.refreshWheel(player)
	local handler = CipProgression.wheel
	if type(handler) == "function" then
		return handler(player)
	end
	if not missingWheelReported and CipProgression.supported(player) then
		print("[CipProgression] Wheel handler unavailable. Check RevScript initialization.")
		missingWheelReported = true
	end
	return false
end

function CipProgression.banner(player, category, value, name)
	if not CipProgression.supported(player) then
		return false
	end
	return send(player, 7, string.pack("<BI4s2", category, value, name:gsub("%z", ""):sub(1, 100)))
end

function CipProgression.highlight(player, target, active)
	if not CipProgression.supported(player) then
		return false
	end
	return send(player, 8, string.char(target, active and 1 or 0))
end
