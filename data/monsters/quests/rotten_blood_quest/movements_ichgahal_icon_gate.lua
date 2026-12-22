-- A cruz branca da Putrefactory usa storage proprio (100 pontos no maximo).
-- Validar tambem no destino cobre teleportes nativos do mapa.
local portalPosition = Position(34065, 31716, 15)
local leverEntrance = Position(32971, 32336, 15)
local returnPosition = Position(34099, 31679, 13)
local requiredCount = 100
local storage = Storage.Quest.U13_20.RottenBlood.PutrefactoryTask

local ichgahalPortalGate = MoveEvent()
function ichgahalPortalGate.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if not player then
		return true
	end

	local kv = player:kv():scoped("rotten-blood-area-icons")
	local hasTodaysProgress = RottenBloodDaily and kv:get("putrefactoryDate") == RottenBloodDaily.today()
	if not hasTodaysProgress or math.max(0, player:getStorageValue(storage)) < requiredCount then
		player:teleportTo(returnPosition, true)
		returnPosition:sendMagicEffect(CONST_ME_POFF)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, RottenBloodLocale.text(player, "reservoirPoints"))
		return true
	end

	if position == portalPosition and player:getPosition() == portalPosition then
		player:teleportTo(leverEntrance, true)
		leverEntrance:sendMagicEffect(CONST_ME_TELEPORT)
	end
	return true
end

ichgahalPortalGate:type("stepin")
ichgahalPortalGate:position(portalPosition)
ichgahalPortalGate:position(leverEntrance)
ichgahalPortalGate:register()
