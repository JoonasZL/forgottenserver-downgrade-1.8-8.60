-- Active sorcerer auras use the existing creature-icon transport for both clients.
local durationMs = 16000
local exposedUntil, sappedUntil = {}, {}
local exposed = {
	deadlines = exposedUntil,
	key = "sorcerer_aura_exposed_weakness",
	icon = CreatureIconModifications_HigherDamageReceived,
}
local sapped = {
	deadlines = sappedUntil,
	key = "sorcerer_aura_sapped_strength",
	icon = CreatureIconModifications_LowerDamageDealt,
}
local auras = {
	[STANCE_EXPOSE_WEAKNESS] = exposed,
	[STANCE_SAP_STRENGTH] = sapped,
}
local elemental = {
	[COMBAT_FIREDAMAGE] = true,
	[COMBAT_ENERGYDAMAGE] = true,
	[COMBAT_EARTHDAMAGE] = true,
	[COMBAT_ICEDAMAGE] = true,
	[COMBAT_HOLYDAMAGE] = true,
	[COMBAT_DEATHDAMAGE] = true,
}

local function expire(id, stance)
	local aura = auras[stance]
	local deadline = aura.deadlines[id]
	if not deadline then
		return
	end

	local monster = Monster(id)
	local remaining = deadline - os.mtime()
	if monster and remaining > 0 then
		addEvent(expire, remaining, id, stance)
		return
	end

	aura.deadlines[id] = nil
	if monster then
		monster:removeIcon(aura.key)
	end
end

local function apply(monster, id, stance, now)
	local aura = auras[stance]
	local scheduled = aura.deadlines[id] ~= nil
	aura.deadlines[id] = now + durationMs
	if not scheduled then
		monster:setIcon(aura.key, CreatureIconCategory_Modifications, aura.icon)
		addEvent(expire, durationMs, id, stance)
	end
end

local function adjustDamage(damage, combatType, weakened, exposedTarget)
	if damage == 0 or combatType == COMBAT_NONE or combatType == COMBAT_HEALING then
		return damage
	end
	local magnitude = math.abs(damage)
	if weakened then
		magnitude = math.floor(magnitude * 90 / 100)
	end
	if exposedTarget and elemental[combatType] then
		magnitude = math.floor(magnitude * 108 / 100)
	end
	magnitude = math.min(magnitude, 2147483647)
	return damage < 0 and -magnitude or magnitude
end

local event = CreatureEvent("SorcererAuraDebuffs")
function event.onHealthChange(target, attacker, primary, primaryType, secondary, secondaryType, origin)
	if not attacker or attacker == target or primaryType == COMBAT_HEALING or origin == ORIGIN_REFLECT
		or (primary == 0 and secondary == 0) then
		return primary, primaryType, secondary, secondaryType
	end

	local targetId = target:getId()
	local attackerId = attacker:getId()
	local exposedDeadline = exposedUntil[targetId]
	local sappedDeadline = sappedUntil[attackerId]
	local stance
	if (origin == ORIGIN_MELEE or origin == ORIGIN_RANGED or origin == ORIGIN_SPELL)
		and attacker:isPlayer() and target:isMonster() and not target:getMaster() then
		stance = attacker:getStance()
	end

	if not exposedDeadline and not sappedDeadline and not auras[stance] then
		return primary, primaryType, secondary, secondaryType
	end

	local now = os.mtime()
	local exposedTarget = exposedDeadline ~= nil and exposedDeadline > now
	local weakened = sappedDeadline ~= nil and sappedDeadline > now
	if exposedTarget or weakened then
		primary = adjustDamage(primary, primaryType, weakened, exposedTarget)
		secondary = adjustDamage(secondary, secondaryType, weakened, exposedTarget)
	end
	if auras[stance] and math.abs(primary) + math.abs(secondary) < target:getHealth() then
		apply(target, targetId, stance, now)
	end
	return primary, primaryType, secondary, secondaryType
end
event:register()

local function register(creature)
	creature:registerEvent("SorcererAuraDebuffs")
	return true
end

local spawn = Event()
spawn.onSpawn = register
spawn:register()

local login = CreatureEvent("SorcererAuraDebuffsLogin")
login.onLogin = register
login:register()

local startup = GlobalEvent("SorcererAuraDebuffsStartup")
function startup.onStartup()
	for _, monster in ipairs(Game.getMonsters()) do
		register(monster)
	end
	return true
end
startup:register()
