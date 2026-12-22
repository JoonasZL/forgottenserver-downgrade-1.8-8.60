local general = ChatChannel(4, "Geral")
general:public(true)

function general.onSpeak(player, type, message)
	if type == TALKTYPE_CHANNEL_Y then
		return true
	end
	return TALKTYPE_CHANNEL_Y
end

general:register()
