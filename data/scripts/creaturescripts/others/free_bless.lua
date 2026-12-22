local freeBless = {
	level = 100,
	blesses = {1, 2, 3, 4, 5}
}

local free_bless = CreatureEvent("free bless")
function free_bless.onLogin(player)
	if player:getLevel() <= freeBless.level then
		local received = false
		for i = 1, #freeBless.blesses do
			local blessing = freeBless.blesses[i]
			if not player:hasBlessing(blessing) then
				player:addBlessing(blessing)
				received = true
			end
		end
		if received then
			player:getPosition():sendMagicEffect(50)
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE,
				"Você recebeu as bênçãos gratuitas até o nível " .. freeBless.level .. ". Ao morrer como PK, você perde esse benefício.")
		end
	end
	return true
end
free_bless:register()

local freeblesspk = CreatureEvent("FreeBlessPK")
function freeblesspk.onKill(player, target)
	if target:isMonster() then
		return false
	end
	
	if target:getLevel() <= freeBless.level then
		if target:getSkull() == SKULL_WHITE or target:isPzLocked() then
			for i = 1, #freeBless.blesses do
				target:removeBlessing(freeBless.blesses[i])
			end
			target:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You lost the free bless for having PK or PZ.")
		end
	end
	return true
end

freeblesspk:register()
