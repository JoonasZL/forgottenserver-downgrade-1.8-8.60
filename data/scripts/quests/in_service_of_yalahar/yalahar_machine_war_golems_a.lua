local config = {
	[23700] = {
		storage = GlobalStorage.InServiceOfYalahar.WarGolemsMachine1,
		machines = {
			{x = 32882, y = 31323, z = 10},
			{x = 32882, y = 31320, z = 10},
			{x = 32882, y = 31318, z = 10},
			{x = 32882, y = 31316, z = 10}
		}
	},
	[23701] = {
		storage = GlobalStorage.InServiceOfYalahar.WarGolemsMachine2,
		machines = {
			{x = 32869, y = 31322, z = 10},
			{x = 32869, y = 31320, z = 10},
			{x = 32869, y = 31318, z = 10},
			{x = 32869, y = 31316, z = 10}
		}
	}
}

local function disableMachine(storage)
	Game.setStorageValue(storage, -1)
end

local inServiceYalaharWarGolem = Action()
function inServiceYalaharWarGolem.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	local machineGroup = config[item.actionid]
	if not machineGroup then
		return true
	end

	if Game.getStorageValue(machineGroup.storage) == 1 then
		return true
	end

	if player:getItemCount(8775) < 4 then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, 'Você não possui engrenagens suficientes para ativar a máquina.')
		return true
	end

	Game.setStorageValue(machineGroup.storage, 1)
	addEvent(disableMachine, 60 * 60 * 1000, machineGroup.storage)
	player:removeItem(8775, 4)
	for i = 1, #machineGroup.machines do
		player:say('*CLIQUE*', TALKTYPE_MONSTER_YELL, false, player, machineGroup.machines[i])
	end

	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, 'Você inseriu as 4 engrenagens e ajustou o teletransportador para levá-lo ao andar inferior.')
	return true
end

inServiceYalaharWarGolem:aid(23700,23701)
inServiceYalaharWarGolem:register()
