local sacrificialPlate = Action()

function sacrificialPlate.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	local access = player:kv():scoped("rotten-blood-quest"):get("access") or 0
	if access > 3 then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, RottenBloodLocale.text(player, "alreadyAccess"))
		return true
	end

	if player:getItemCount(32594) < 1 then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, RottenBloodLocale.text(player, "sacrificeKeeper"))
		return false
	end

	if access == 1 then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, RottenBloodLocale.text(player, "sacrificeTear"))
		player:kv():scoped("rotten-blood-quest"):set("access", 2)
		return true
	end

	if player:removeItem(32594, 1) then
		if access == 2 then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, RottenBloodLocale.text(player, "sacrificeAccepted"))
		elseif access == 3 then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, RottenBloodLocale.text(player, "sacrificesAccepted"))
		end
		player:kv():scoped("rotten-blood-quest"):set("access", access + 1)
	end

	return true
end

sacrificialPlate:id(43891)
sacrificialPlate:register()
