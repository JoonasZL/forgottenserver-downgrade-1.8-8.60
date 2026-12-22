-- Objetos da Darklight Core: cada uso concede cargas ao icone da fase 2.
-- O proprio objeto fica indisponivel por tres minutos para todos os jogadores.
local ACTIVE_TO_INACTIVE = {
	[43792] = 43793,
	[43794] = 43795,
	[43796] = 43797,
	[43798] = 43799,
	[43800] = 43801,
}
local INACTIVE_TO_ACTIVE = {}
for activeId, inactiveId in pairs(ACTIVE_TO_INACTIVE) do
	INACTIVE_TO_ACTIVE[inactiveId] = activeId
end

local CHARGES_PER_USE = 10
local COOLDOWN_SECONDS = 3 * 60
local READY_ATTRIBUTE = "darklight_reservoir_ready_at"

local function restoreObject(pos, inactiveId, readyAt)
	local tile = Tile(pos)
	local inactive = tile and tile:getItemById(inactiveId)
	if inactive and inactive:getCustomAttribute(READY_ATTRIBUTE) == readyAt and readyAt <= os.time() then
		inactive:transform(INACTIVE_TO_ACTIVE[inactiveId])
	end
end

local darklightReservoir = Action()
function darklightReservoir.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	local pos = item:getPosition()
	if not RottenBloodDarklightCharges or not RottenBloodDarklightCharges.contains(pos)
		or not RottenBloodDarklightCharges.contains(player:getPosition()) then
		return false
	end

	local activeId = INACTIVE_TO_ACTIVE[item.itemid]
	if activeId then
		local readyAt = item:getCustomAttribute(READY_ATTRIBUTE) or 0
		if readyAt > os.time() then
			player:sendCancelMessage("Este objeto ainda precisa se recuperar.")
		else
			item:transform(activeId)
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "O objeto voltou a ficar ativo. Clique novamente para coleta-lo.")
		end
		return true
	end

	local inactiveId = ACTIVE_TO_INACTIVE[item.itemid]
	if not inactiveId then
		return false
	end
	if not RottenBloodDarklightCharges.add(player, CHARGES_PER_USE) then
		player:sendCancelMessage("Suas cargas de Darklight Core ja estao no maximo.")
		return true
	end

	local readyAt = os.time() + COOLDOWN_SECONDS
	item:transform(inactiveId)
	item:setCustomAttribute(READY_ATTRIBUTE, readyAt)
	pos:sendMagicEffect(CONST_ME_GREEN_RINGS)
	addEvent(restoreObject, COOLDOWN_SECONDS * 1000, pos, inactiveId, readyAt)
	return true
end
darklightReservoir:id(43792, 43793, 43794, 43795, 43796, 43797, 43798, 43799, 43800, 43801)
darklightReservoir:register()
