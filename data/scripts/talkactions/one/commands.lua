local MW_PAGE1 = 7301
local MW_PAGE2 = 7302
local MW_PAGE3 = 7303
local MW_PAGE4 = 7304

local EVENT_NAME = "CommandsPager4"
local exhaust = {}
local EXHAUST = 2

local page1 = {
	"[Player]",
	"!aol - Compra AOL (50k)",
	"!bless - Todas Bless (100k)",
	"!bp - Backpack (1 min)",
	"!tools - Tools/rope/shovel",
	"!serverinfo - Informacoes",
	"!online - Players online",
	"!bonus - Informacao Completa",
	"!spawnrate - Spawn rate",
	"!frags - Kills total/week",
	"!cast - Enable cast",
	"!emotespell - Emote ON/OFF",
	"!id/!clientid - Item id",
	"!tradeoff - Sell item",
	"!questlist/!quest - Quests list",
	"!oldwall - Old/New MW",
	"!eternalcave - time",
	"!sellpoints valor - transferencia",
	"!potbonus",
}

local page2 = {
	"[Player cont.]",
	"!boostedcreature - Boosted mob",
	"[Party]",
	"!party - Info/exp/shared",
	"!partyinvite - Invite",
	"!partyjoin - Accept invite",
	"!partykick - Kick member",
	"!partyleave - Leave party",
	"!partybc - Party broadcast",
	"[House]",
	"!buyhouse - Buy",
	"!leavehouse - Sell",
	"!sellhouse - Trade sell",
	"!aleta sio - Invite",
	"!alana sio - Kick",
}

local page3 = {
	"[Guild]",
	"/createguild \"name\" - Create guild",
	"!guild accept \"name\" - Accept invite",
	"!guild decline \"name\" - Decline invite",
	"/guildinfo - Details popup",
	"/guildstatus - Brief status",
	"/guildmembers - Members popup",
	"/guildonline - Online popup",
	"/guildstats - Stats popup",
	"/guildleave - Leave guild",
	"/guildhelp - Help popup",
	"[Guild Mgmt VL+]",
	"/guildinvite <name>",
	"/guildcancel <name>",
	"/guildinvites",
	"/guildkick <name>",
	"/guildnick <name>,<nick>",
	"/guildmotd <message>",
	"/clearmotd",
	"[Leader]",
	"/guildpromote <name>",
	"/guilddemote <name>",
	"/renamerank <old>,<new>",
	"/transferleadership <name>",
	"/disbandguild",
}

local page4 = {
	"[War]",
	"/war invite - Invite (L)",
	"/war status - Status",
	"/war kick - Kick (L/VL)",
	"/war outfit - Outfit all (L)",
}

local pages = {
	[1] = { id = MW_PAGE1, choices = page1 },
	[2] = { id = MW_PAGE2, choices = page2 },
	[3] = { id = MW_PAGE3, choices = page3 },
	[4] = { id = MW_PAGE4, choices = page4 },
}

local function addModalButton(window, id, text)
	window:addButton(id, "  " .. text .. "  ")
end

local function openPage(player, index)
	local page = pages[index] or pages[1]
	local window = ModalWindow(page.id, string.format("Commands (%d/4)", index), "Commands list:")

	for choiceId, line in ipairs(page.choices) do
		window:addChoice(choiceId, line)
	end

	addModalButton(window, 1, "Next")
	addModalButton(window, 2, "Close")
	window:setDefaultEnterButton(1)
	window:setDefaultEscapeButton(2)

	player:unregisterEvent(EVENT_NAME)
	player:registerEvent(EVENT_NAME)
	window:sendToPlayer(player)
	return true
end

local pager = CreatureEvent(EVENT_NAME)

function pager.onModalWindow(player, modalId, buttonId, choiceId)
	if buttonId ~= 1 then
		player:unregisterEvent(EVENT_NAME)
		return true
	end

	if modalId == MW_PAGE1 then
		return openPage(player, 2)
	elseif modalId == MW_PAGE2 then
		return openPage(player, 3)
	elseif modalId == MW_PAGE3 then
		return openPage(player, 4)
	elseif modalId == MW_PAGE4 then
		return openPage(player, 1)
	end
	return true
end

pager:type("modalwindow")
pager:register()

local commands = TalkAction("!commands", "!commandos", "/commands", "!command", "!comando", "!comandos", "/comandos")

function commands.onSay(player, words, param)
	local playerId = player:getId()
	local now = os.time()

	if exhaust[playerId] and exhaust[playerId] > now then
		player:sendCancelMessage("This command is on cooldown. (0." .. (exhaust[playerId] - now) .. "s).")
		return false
	end

	exhaust[playerId] = now + EXHAUST
	openPage(player, 1)
	return false
end

commands:separator(" ")
commands:register()
