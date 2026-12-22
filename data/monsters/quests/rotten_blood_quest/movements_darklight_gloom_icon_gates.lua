-- Rotten Charges sao individuais por area; a cruz vermelha em Gloom Pillars
-- representa a energia perigosa e nao serve como requisito de acesso.
local requiredCount = 100
local gates = {
	{
		boss = "Vemiath",
		origin = Position(34002, 31820, 15),
		destination = Position(33071, 32336, 15),
		returnPosition = Position(34119, 31877, 14),
		countKey = "darklightCount",
	},
	{
		boss = "Chagorz",
		origin = Position(33902, 31881, 15),
		destination = Position(33071, 32370, 15),
		returnPosition = Position(33809, 31816, 13),
		countKey = "gloomCount",
	},
}

for _, config in ipairs(gates) do
	local gate = MoveEvent()
	function gate.onStepIn(creature, item, position, fromPosition)
		local player = creature:getPlayer()
		if not player then
			return true
		end

		local kv = player:kv():scoped("rotten-blood-area-icons")
		local count = 0
		if RottenBloodDaily and kv:get("counterDate") == RottenBloodDaily.today() then
			count = kv:get(config.countKey) or 0
		end
		if count < requiredCount then
			player:teleportTo(config.returnPosition, true)
			config.returnPosition:sendMagicEffect(CONST_ME_POFF)
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE,
				RottenBloodLocale.text(player, "rottenChargeRequired", requiredCount, config.boss, count))
			return true
		end

		-- Um TP nativo dispara antes desta action; a checagem do destino cobre
		-- esse caso. Se a origem for somente piso, fazemos o transporte aqui.
		if position == config.origin and player:getPosition() == config.origin then
			player:teleportTo(config.destination, true)
			config.destination:sendMagicEffect(CONST_ME_TELEPORT)
		end
		return true
	end
	gate:type("stepin")
	gate:position(config.origin)
	gate:position(config.destination)
	gate:register()
end
