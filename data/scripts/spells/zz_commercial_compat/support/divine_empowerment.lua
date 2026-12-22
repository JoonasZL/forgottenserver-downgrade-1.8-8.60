-- Divine Empowerment (Paladin Wheel of Destiny revelation, blue domain).
--
-- Upstream (Canary) spawns a 3x3 ITEM_DIVINE_EMPOWERMENT field item and polls it every
-- second from PlayerWheel::onThink. This 8.60 engine has neither that item nor the C++ Wheel
-- think loop, so the same rule lives in Player (C++): the cast stores a 3x3 field owned by
-- the caster for 5 s, and every damage the caster deals while standing on it gets
-- +8/+10/+12% (stage I/II/III). The stage is read server-side from the Wheel KV state.
-- Stage II/III cooldown reductions (-4 s / -8 s) are applied by data/scripts/network/wheel/wheel.lua.

local FIELD_DURATION_MS = 5000

local function sendFieldEffect(center)
	for x = -1, 1 do
		for y = -1, 1 do
			local position = Position(center.x + x, center.y + y, center.z)
			local tile = Tile(position)
			if tile and not tile:hasFlag(TILESTATE_IMMOVABLEBLOCKSOLID) and not tile:hasFlag(TILESTATE_FLOORCHANGE) then
				position:sendMagicEffect(CONST_ME_DIVINE_EMPOWERMENT)
			end
		end
	end
end

local spell = Spell("instant")

function spell.onCastSpell(creature, var)
	if not creature or not creature:isPlayer() then
		return false
	end

	if type(creature.triggerWheelDivineEmpowerment) ~= "function" then
		creature:sendCancelMessage("Divine Empowerment is not available on this server yet.")
		creature:getPosition():sendMagicEffect(CONST_ME_POFF)
		return false
	end

	if creature:revelationStageWOD("Divine Empowerment") == 0 then
		creature:sendCancelMessage("You cannot cast this spell")
		creature:getPosition():sendMagicEffect(CONST_ME_POFF)
		return false
	end

	local position = creature:getPosition()
	if creature:triggerWheelDivineEmpowerment(position) == 0 then
		creature:sendCancelMessage("You cannot cast this spell")
		position:sendMagicEffect(CONST_ME_POFF)
		return false
	end

	sendFieldEffect(position)
	local playerId = creature:getId()
	addEvent(function()
		local player = Player(playerId)
		if player and player:getWheelDivineEmpowermentBonusPercent() > 0 then
			sendFieldEffect(position)
		end
	end, FIELD_DURATION_MS / 2)
	return true
end

spell:group("support")
spell:id(268)
spell:name("Divine Empowerment")
spell:words("utevo grav san")
spell:level(300)
spell:mana(500)
spell:isPremium(true)
spell:range(7)
spell:isSelfTarget(true)
spell:isAggressive(false)
spell:cooldown(32 * 1000)
spell:groupCooldown(2 * 1000)

spell:vocation("paladin;true", "royal paladin;true")
spell:register()
