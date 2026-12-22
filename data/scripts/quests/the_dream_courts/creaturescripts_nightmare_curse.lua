local spectreTime = 15 * 1000
local phantasmTime = 10 * 1000
local spectre = createConditionObject(CONDITION_OUTFIT)
setConditionParam(spectre, CONDITION_PARAM_TICKS, spectreTime)
addOutfitCondition(spectre, { lookType = 235 })
local phantasm = createConditionObject(CONDITION_OUTFIT)
setConditionParam(phantasm, CONDITION_PARAM_TICKS, phantasmTime)
addOutfitCondition(phantasm, { lookType = 241 })

local function resetArea()
	local spectators = Game.getSpectators(Position(32206, 32045, 15), false, true, 14, 14, 14, 14) or {}

	for _, p in pairs(spectators) do
		local player = Player(p:getId())
		if player then
			player:setStorageValue(Storage.Quest.U12_00.TheDreamCourts.DreamScar.LastBossCurse, 0)
		end
	end
end

local function advanceNightmareCurse(playerId)
	local player = Player(playerId)
	if player then
		player:setStorageValue(Storage.Quest.U12_00.TheDreamCourts.NightmareCurse, 2)
	end
end

local function expireNightmareCurse(playerId)
	local player = Player(playerId)
	if player and player:getCondition(CONDITION_OUTFIT, phantasm) then
		resetArea()
		Game.setStorageValue(Storage.Quest.U12_00.TheDreamCourts.DreamScarGlobal.LastBossCurse, 0)
		player:teleportTo(Position(32213, 32083, 15))
		player:setStorageValue(Storage.Quest.U12_00.TheDreamCourts.NightmareCurse, -1)
		player:unregisterEvent("nightmareCurse")
	end
end

local function sendNightmareEffect(playerId)
	local player = Player(playerId)
	if player then
		player:getPosition():sendMagicEffect(CONST_ME_SLEEP)
	end
end

local creaturescripts_nightmareCurse = CreatureEvent("nightmareCurse")

function creaturescripts_nightmareCurse.onThink(creature, interval)
	if not creature:isPlayer() then
		return true
	end

	local player = Player(creature)
	local stage = player:getStorageValue(Storage.Quest.U12_00.TheDreamCourts.NightmareCurse)

	if stage == 1 and not player:getCondition(CONDITION_OUTFIT, spectre) then
		doAddCondition(player, spectre)

		addEvent(advanceNightmareCurse, spectreTime, player:getId())
	elseif stage == 2 and not player:getCondition(CONDITION_OUTFIT, phantasm) then
		doAddCondition(player, phantasm)

		addEvent(expireNightmareCurse, phantasmTime, player:getId())
	elseif (stage == 1 or stage == 2) and (player:getCondition(CONDITION_OUTFIT, spectre) or player:getCondition(CONDITION_OUTFIT, phantasm)) then
		addEvent(sendNightmareEffect, 1 * 1000, player:getId())
	end

	return true
end

creaturescripts_nightmareCurse:register()
