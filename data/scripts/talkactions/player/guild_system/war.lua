local war = TalkAction("/war")

local function applyGuildWarOutfit(leader)
	local guild = leader:getGuild()
	if not guild then
		leader:sendCancelMessage("Você precisa estar em uma guilda.")
		return false
	end

	if leader:getGuildLevel() < 3 then
		leader:sendCancelMessage("Apenas o líder da guilda pode usar este comando.")
		return false
	end

	local leaderOutfit = leader:getOutfit()
	local fullOutfitCount = 0
	local partialAddonCount = 0
	local colorOnlyCount = 0

	-- Server-controlled players are intentionally excluded by default. Include
	-- them here so guild bots receive the same war outfit as real members.
	for _, member in ipairs(Game.getPlayers(true)) do
		local memberGuild = member:getGuild()
		if memberGuild and memberGuild:getId() == guild:getId() then
			local outfit
			if member:canWearOutfit(leaderOutfit.lookType, 0) then
				-- Ownership of the outfit and of each addon is independent. Do not
				-- require addon 3 just because the leader is using both addons.
				local copiedAddons = 0
				if (leaderOutfit.lookAddons & 1) ~= 0 and member:canWearOutfit(leaderOutfit.lookType, 1) then
					copiedAddons = copiedAddons | 1
				end
				if (leaderOutfit.lookAddons & 2) ~= 0 and member:canWearOutfit(leaderOutfit.lookType, 2) then
					copiedAddons = copiedAddons | 2
				end

				-- The member owns the base look: copy it and only the addons that
				-- are available to that member.
				outfit = {
					lookType = leaderOutfit.lookType,
					lookTypeEx = leaderOutfit.lookTypeEx,
					lookHead = leaderOutfit.lookHead,
					lookBody = leaderOutfit.lookBody,
					lookLegs = leaderOutfit.lookLegs,
					lookFeet = leaderOutfit.lookFeet,
					lookAddons = copiedAddons,
					lookMount = leaderOutfit.lookMount,
				}
				if copiedAddons == leaderOutfit.lookAddons then
					fullOutfitCount = fullOutfitCount + 1
				else
					partialAddonCount = partialAddonCount + 1
				end
			else
				-- Never force a locked outfit: preserve the member's model and only
				-- synchronize its colors with the guild leader.
				local ownOutfit = member:getOutfit()
				outfit = {
					lookType = ownOutfit.lookType,
					lookTypeEx = ownOutfit.lookTypeEx,
					lookHead = leaderOutfit.lookHead,
					lookBody = leaderOutfit.lookBody,
					lookLegs = leaderOutfit.lookLegs,
					lookFeet = leaderOutfit.lookFeet,
					lookAddons = ownOutfit.lookAddons,
					lookMount = ownOutfit.lookMount,
				}
				colorOnlyCount = colorOnlyCount + 1
			end

			-- CONDITION_OUTFIT blocks manual changes made through the outfit
			-- window. Use the regular change instead, so each member may choose
			-- another unlocked outfit normally afterwards.
			if member:hasCondition(CONDITION_OUTFIT) then
				member:removeCondition(CONDITION_OUTFIT)
			end
			member:setOutfit(outfit)
		end
	end

	leader:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE,
		string.format("Outfit de guerra aplicado: %d completo, %d com addons disponiveis e %d somente com as cores da lideranca.",
			fullOutfitCount, partialAddonCount, colorOnlyCount))
	return false
end

local function showWarStatus(player, targetName)
	local guild = player:getGuild()
	if not guild then
		player:sendCancelMessage("Você precisa estar em uma guilda.")
		return false
	end

	local query = string.format([[SELECT w.id, w.name1, w.name2, w.status, w.ended, w.fraglimit,
		(SELECT COUNT(*) FROM guild_war_kills WHERE war_id = w.id AND killer_guild = w.guild1) AS kills1,
		(SELECT COUNT(*) FROM guild_war_kills WHERE war_id = w.id AND killer_guild = w.guild2) AS kills2
		FROM guild_wars w WHERE (w.guild1 = %d OR w.guild2 = %d) AND w.status IN (0, 1)]], guild:getId(), guild:getId())

	if targetName ~= "" then
		query = query .. string.format(" AND (LOWER(w.name1) = LOWER(%s) OR LOWER(w.name2) = LOWER(%s))", db.escapeString(targetName), db.escapeString(targetName))
	end

	local resultId = db.storeQuery(query)
	if not resultId then
		player:popupFYI("Sua guilda não possui convite ou guerra ativa.")
		return false
	end

	local status = result.getDataInt(resultId, "status")
	local name1 = result.getDataString(resultId, "name1")
	local name2 = result.getDataString(resultId, "name2")
	local kills1 = result.getDataInt(resultId, "kills1")
	local kills2 = result.getDataInt(resultId, "kills2")
	local fraglimit = result.getDataInt(resultId, "fraglimit")
	local ended = result.getDataLong(resultId, "ended")
	result.free(resultId)

	if status == 0 then
		player:popupFYI(string.format("Convite pendente\n\n%s vs %s\nLimite: %d frags\nExpira: %s", name1, name2, fraglimit, os.date("%d/%m/%Y %H:%M", ended)))
	else
		player:popupFYI(string.format("Guerra ativa\n\n%s: %d\n%s: %d\nLimite: %d frags\nTermina: %s", name1, kills1, name2, kills2, fraglimit, os.date("%d/%m/%Y %H:%M", ended)))
	end
	return false
end

function war.onSay(player, words, param)
	if param and param:lower():match("^%s*outfit%s*$") then
		return applyGuildWarOutfit(player)
	end

	if not param or param == "" then
		local text = "GUERRA DE GUILDS\n\n"
		
		local guild = player:getGuild()
		if guild then
			text = text .. "Banco da guilda: " .. guild:getBankBalance() .. " gold\n\n"
		end

		text = text .. "/war invite,Nome da Guild,frags,0,dias\nEx.: /war invite,Inimigos,100,0,3\n\n"
		text = text .. "/war accept,Nome da Guild\n/war reject,Nome da Guild\n/war cancel,Nome da Guild\n/war end,Nome da Guild\n\n"
		text = text .. "/war status [Nome da Guild]\nMostra placar, limite e término.\n\n"
		text = text .. "Apenas o líder pode gerenciar guerras. Use 0 no quarto campo: esta versão não usa aposta em gold."
		
		player:popupFYI(text)
		return false
	end

	local action, targetName = param:match("^%s*(%S+)%s*,?%s*(.-)%s*$")
	if action and action:lower() == "status" then
		return showWarStatus(player, targetName or "")
	end

	player:guildWar(param)
	return false
end

war:separator(" ")
war:register()
