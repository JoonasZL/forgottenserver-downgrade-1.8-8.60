local talkaction = TalkAction("/reload")

function talkaction.onSay(player, words, param)
	logCommand(player, words, param)
	player:sendTextMessage(MESSAGE_INFO_DESCR,
		"A recarga em tempo real foi desativada. Atualizacoes exigem shutdown controlado e restart do TFS.")
	return false
end

talkaction:separator(" ")
talkaction:accountType(6)
talkaction:access(true)
talkaction:register()
