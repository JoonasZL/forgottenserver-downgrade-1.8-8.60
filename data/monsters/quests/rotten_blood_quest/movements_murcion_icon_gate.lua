-- O teleporte nativo do mapa roda antes dos movimentos da origem. Por isso a
-- checagem tambem existe no destino, impedindo acesso a sala da alavanca.
local portalPosition = Position(33905, 31693, 15)
local leverEntrance = Position(32970, 32369, 15)
local returnPosition = Position(33904, 31693, 15)
local requiredCount = 100

local function hasMurcionIconProgress(player)
	local kv = player:kv():scoped("rotten-blood-area-icons")
	if not RottenBloodDaily or kv:get("counterDate") ~= RottenBloodDaily.today() then
		return false
	end
	return (kv:get("upperLeftCount") or 0) >= requiredCount
end

local murcionPortalGate = MoveEvent()
function murcionPortalGate.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if not player then
		return true
	end

	if not hasMurcionIconProgress(player) then
		player:teleportTo(returnPosition, true)
		returnPosition:sendMagicEffect(CONST_ME_POFF)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE,
			RottenBloodLocale.text(player, "murcionIconRequired", requiredCount))
		return true
	end

	-- Se o mapa ainda nao tiver um teleporte nativo, a origem tambem funciona.
	if position == portalPosition and player:getPosition() == portalPosition then
		player:teleportTo(leverEntrance, true)
		leverEntrance:sendMagicEffect(CONST_ME_TELEPORT)
	end
	return true
end

murcionPortalGate:type("stepin")
murcionPortalGate:position(portalPosition)
murcionPortalGate:position(leverEntrance)
murcionPortalGate:register()
