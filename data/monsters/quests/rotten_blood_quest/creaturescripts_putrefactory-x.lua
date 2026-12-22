local config = {
	positions = {
		Position(34081, 31704, 14),
		Position(34013, 31744, 14),
		Position(34044, 31712, 14),
		Position(34051, 31706, 15),
		Position(34060, 31735, 15),
		Position(34095, 31684, 15),
	},

	ticksPerUse = 20,
	cooldown = 20,

	exhaustStorageBase = Storage.Quest.U13_20.RottenBlood.PutrefactoryTask + 100,

	effect = 241,
}

local function getPositionIndex(pos)
	for index, validPos in ipairs(config.positions) do
		if pos.x == validPos.x and pos.y == validPos.y and pos.z == validPos.z then
			return index
		end
	end
	return nil
end

local putrefactoryClick = Action()

function putrefactoryClick.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	local posIndex = getPositionIndex(toPosition)
	if not posIndex then
		return false
	end

	local exhaustStorage = config.exhaustStorageBase + posIndex

	local now = os.time()
	local exhaust = player:getStorageValue(exhaustStorage)

	if exhaust > now then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, RottenBloodLocale.text(player, "reservoirExhausted"))
		return true
	end

	if RottenBloodPutrefactoryCharges.add(player, config.ticksPerUse) then
		player:setStorageValue(exhaustStorage, now + config.cooldown)
		toPosition:sendMagicEffect(config.effect)
	end

	return true
end

putrefactoryClick:aid(47953)
putrefactoryClick:register()
