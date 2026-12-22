-- Hunting Instances / Dimensional Hunt RevScript Bindings
-- Connects PacketHandler(0x5C), Player:onPositionChange, lifecycle CreatureEvents,
-- 1-second active slot budget enforcer, and GOD-only /hiadmin diagnostics.

local packet = PacketHandler(HuntingInstances.OPCODE)
function packet.onReceive(player, msg)
	HuntingInstances.handleClientPacket(player, msg)
end
packet:register()

local posEvent = Event()
function posEvent.onPositionChange(player, oldPosition, newPosition, _teleport)
	HuntingInstances.onPlayerPositionChange(player, oldPosition, newPosition)
end
posEvent:register()

local loginEvent = CreatureEvent("HuntingInstancePlayerLogin")
function loginEvent.onLogin(player)
	player:registerEvent("HuntingInstancePlayerPrepareDeath")
	HuntingInstances.onPlayerLogin(player)
	return true
end
loginEvent:register()

local logoutEvent = CreatureEvent("HuntingInstancePlayerLogout")
function logoutEvent.onLogout(player)
	HuntingInstances.onPlayerLogout(player)
	return true
end
logoutEvent:register()

local prepareDeathEvent = CreatureEvent("HuntingInstancePlayerPrepareDeath")
function prepareDeathEvent.onPrepareDeath(creature, _killer)
	local player = creature:getPlayer()
	if player then
		HuntingInstances.onPlayerPrepareDeath(player)
	end
	return true
end
prepareDeathEvent:register()

local monsterDeathEvent = CreatureEvent("HuntingInstanceMonsterDeath")
function monsterDeathEvent.onDeath(creature, _corpse, _lastHitKiller, _mostDamageKiller, _lastHitUnjustified, _mostDamageUnjustified)
	local monster = creature:getMonster()
	if monster then
		HuntingInstances.onPrivateMonsterDeath(monster)
	end
	return true
end
monsterDeathEvent:register()

local startupEvent = GlobalEvent("HuntingInstanceStartup")
function startupEvent.onStartup()
	HuntingInstances.initialize(true)
	return true
end
startupEvent:type("startup")
startupEvent:register()

local shutdownEvent = GlobalEvent("HuntingInstanceShutdown")
function shutdownEvent.onShutdown()
	HuntingInstances.onServerShutdown()
	return true
end
shutdownEvent:type("shutdown")
shutdownEvent:register()

local tickEvent = GlobalEvent("HuntingInstanceTick")
function tickEvent.onThink(_interval)
	HuntingInstances.onPeriodicTick()
	return true
end
tickEvent:interval(1000)
tickEvent:register()

-- Administrative diagnostic command (GOD only): /hiadmin [status|reload|resetdaily <name>|addtestspawn <monster>]
local adminTalk = TalkAction("/hiadmin")
function adminTalk.onSay(player, _words, param)
	if not player:getGroup():getAccess() or player:getAccountType() < ACCOUNT_TYPE_GOD then
		return true
	end

	local args = {}
	for token in (param or ""):gmatch("%S+") do
		args[#args + 1] = token
	end
	local sub = (args[1] or "status"):lower()

	if sub == "reload" then
		HuntingInstances.reloadConfig()
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, "[HuntingInstances] Configuration and spawns reloaded.")
		return false
	elseif sub == "resetdaily" then
		local targetName = table.concat(args, " ", 2)
		local target = targetName ~= "" and Player(targetName) or player
		if not target then
			player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, "[HuntingInstances] Target player is not online.")
			return false
		end
		HuntingInstances.writeDailyUsedSeconds(target, 0)
		local slot = HuntingInstances.ownerSlot[HuntingInstances.getOwnerKey(target)]
		if slot then
			slot.dailyUsedSec = 0
			slot.accruedMs = 0
			slot.lastTickMs = os.mtime()
		end
		HuntingInstances.pushPlayerSnapshot(target, 0, HuntingInstances.TRANSITION_NONE)
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE,
			string.format("[HuntingInstances] Daily time reset for %s.", target:getName()))
		return false
	end

	HuntingInstances.initialize(false)
	local lines = { "[HuntingInstances] Active Areas:" }
	for _, area in ipairs(HuntingInstances.orderedAreas) do
		local activeCount, resCount = 0, 0
		for i = 1, area.maxSlots do
			local st = area.slots[i] and area.slots[i].state or "free"
			if st == "active" then activeCount = activeCount + 1
			elseif st == "reserved" then resCount = resCount + 1 end
		end
		lines[#lines + 1] = string.format(
			"  #%d '%s' (%d,%d,%d -> %d,%d,%d): slots=%d active / %d reserved / %d max | queue=%d | spawns=%d | -%d%% XP / -%d%% loot",
			area.id, area.name,
			area.boundsFrom.x, area.boundsFrom.y, area.boundsFrom.z,
			area.boundsTo.x, area.boundsTo.y, area.boundsTo.z,
			activeCount, resCount, area.maxSlots, #area.queue, #area.resolvedSpawns,
			area.expReduction, area.lootReduction)
	end
	player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, table.concat(lines, "\n"))
	return false
end
adminTalk:separator(" ")
adminTalk:register()
