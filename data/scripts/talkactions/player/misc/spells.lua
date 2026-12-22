local spellsCommand = TalkAction("!spells")

local function formatMana(spell)
	if (spell.manapercent or 0) > 0 then
		return spell.manapercent .. "%"
	end
	return tostring(spell.mana or 0)
end

function spellsCommand.onSay(player, words, param)
	local spells = {}
	for _, spell in ipairs(player:getInstantSpells()) do
		if (spell.level or 0) > 0 then
			spells[#spells + 1] = spell
		end
	end

	table.sort(spells, function(a, b)
		if a.level == b.level then
			return (a.words or "") < (b.words or "")
		end
		return a.level < b.level
	end)

	if #spells == 0 then
		player:sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, "Nenhuma magia foi encontrada para a sua vocação.")
		return false
	end

	local lines = { "Magias disponiveis para " .. player:getVocation():getName() .. ":", "" }
	local previousLevel = -1
	for _, spell in ipairs(spells) do
		if spell.level ~= previousLevel then
			lines[#lines + 1] = string.format("Level %d:", spell.level)
			previousLevel = spell.level
		end

		local wordsText = spell.words or ""
		if (spell.params or 0) > 0 then
			wordsText = wordsText .. " [parametro]"
		end
		lines[#lines + 1] = string.format("%s - %s (mana: %s)", wordsText, spell.name or "", formatMana(spell))
	end

	-- Janela nativa de leitura do protocolo 8.60, igual a um spellbook.
	-- Possui scrollbar própria e evita o debug causado pelo popupFYI longo.
	player:showTextDialog(3059, table.concat(lines, "\n"))
	return false
end

spellsCommand:separator(" ")
spellsCommand:register()
