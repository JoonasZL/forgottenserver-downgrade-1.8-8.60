local archive = {}
local limit = 7800 -- Below the existing 8192-byte CYC1 frame limit.
local headerSize = 21
local internalIncantations = {
	["greedy eye beam"] = true,
	["cruelty transform elemental"] = true,
	["megalomania transform elemental"] = true,
	["megalomania blue"] = true,
	["soulsnatcher-lifedrain-beam"] = true,
	["soulsnatcher-lifedrain-missile"] = true,
	["soulsnatcher-manadrain-ball"] = true,
	["tentuglys head wave t"] = true,
}

-- Instant spells registered by monster scripts share the same native
-- registry. A player incantation starts with a letter and can contain
-- spaces, accents and punctuation after it. Internal ### names are not casts.
function archive.playerInstant(spell)
	local words = spell:words()
	return spell:isEnabled() and words and words:match("^%s*[%a\128-\255]") ~= nil
		and not internalIncantations[words:lower():gsub("%s+", " "):match("^%s*(.-)%s*$")]
end

local function vocationBit(vocation)
	while vocation do
		local client = vocation:getClientId()
		if client >= 1 and client <= 5 then
			return 1 << (client - 1)
		end
		vocation = vocation:getDemotion()
	end
	return 0
end

local function playerRuneItem(spell)
	if not spell:isEnabled() then return end
	local item = ItemType(spell:runeId())
	-- The registry also carries monster casts whose internal IDs resolve to map items.
	if item and item:isRune() and item:getClientId() > 0 then
		return item:getClientId()
	end
end

-- These casts check a Revelation stage before executing. Spells merely
-- improved by the Wheel (e.g. Divine Grenade and Great Death Beam) stay available.
local revelationByCast = {
	["uteta res eq"] = "Avatar of Steel",
	["uteta res sac"] = "Avatar of Light",
	["uteta res ven"] = "Avatar of Storm",
	["uteta res dru"] = "Avatar of Nature",
	["uteta res mon"] = "Avatar of Balance",
	["uteta res tio"] = "Avatar of Balance",
	["exori amp kor"] = "Executioner's Throw",
	["utevo grav san"] = "Divine Empowerment",
	["exevo ulus frigo"] = "Twin Bursts",
	["exevo ulus tera"] = "Twin Bursts",
	["exori gran mas nia"] = "Spiritual Outburst",
}

local function restrictions(spell, actual, bits)
	local names = spell:vocation() or {}
	if #names == 0 then return 31, true end
	local mask, allowed = 0, false
	for _, name in ipairs(names) do
		local key = name:lower()
		if bits[key] == nil then bits[key] = vocationBit(Vocation(name)) end
		mask = mask | bits[key]
		allowed = allowed or actual == key
	end
	return mask, allowed
end

local function describe(player, spell, item, vocation, bits)
	local rune = item ~= nil
	local mask, allowed = restrictions(spell, vocation, bits)
	local name = spell:name()
	local words = rune and "" or spell:words()
	local learned = rune or not spell:needLearn() or player:hasLearnedSpell(name)
	local revelation = revelationByCast[words:lower()]
	if revelation then
		learned = learned and player:revelationStageWOD(revelation) > 0
	end
	local flags = (learned and 1 or 0) | (allowed and 2 or 0)
		| (spell:isPremium() and 4 or 0) | (rune and 8 or 0)
	local _, secondaryGroup = spell:group()
	local charges = rune and spell:charges() or 0
	return {
		spell:id(), flags, mask, spell:group(), spell:level(), spell:magicLevel(),
		spell:mana(), spell:manaPercent(), spell:soul(), spell:cooldown(), spell:groupCooldown(),
		math.max(-1, spell:range()) + 1, item or 0, charges, name, words, secondaryGroup or 0,
	}
end

function archive.send(player, response, serial, version)
	version = version or 1
	local records, lengths, bits, incantations = {}, {}, {}, {}
	local vocation = player:getVocation()
	local name = vocation:getName():lower()
	for _, spell in ipairs(Game.getInstantSpells()) do
		if archive.playerInstant(spell) then
			local words = spell:words():lower():gsub("%s+", " "):match("^%s*(.-)%s*$")
			if not incantations[words] then
				incantations[words] = true
				records[#records + 1] = describe(player, spell, nil, name, bits)
			end
		end
	end
	for _, spell in ipairs(Game.getRuneSpells()) do
		local item = playerRuneItem(spell)
		if item then
			records[#records + 1] = describe(player, spell, item, name, bits)
		end
	end
	local reportError = function(text)
		local out = response(player, 26)
		out:addByte(0) -- Serial and diagnostic, with no snapshot data.
		out:addU32(serial)
		out:addString(text)
		return out:sendToPlayer(player)
	end
	if #records > 4096 then return reportError("The spell archive exceeds the catalog limit.") end

	for i, row in ipairs(records) do
		if #row[15] > 2048 or #row[16] > 2048 then
			return reportError("A spell in the archive exceeds the text limit.")
		end
		lengths[i] = 39 + (version == 2 and 1 or 0) + #row[15] + #row[16]
	end
	local offset = 0
	repeat
		local count, size = 0, headerSize
		while offset + count < #records and size + lengths[offset + count + 1] <= limit do
			count = count + 1
			size = size + lengths[offset + count]
		end
		local out = response(player, 26)
		out:addByte(version)
		out:addU32(serial)
		out:addU16(#records)
		out:addU16(offset)
		out:addU16(count)
		out:addU32(player:getLevel())
		out:addU16(player:getMagicLevel())
		out:addByte(vocationBit(vocation))
		out:addByte(player:isPremium() and 1 or 0)
		for i = offset + 1, offset + count do
			local row = records[i]
			out:addU32(row[1])
			out:addByte(row[2])
			out:addByte(row[3])
			out:addByte(row[4])
			if version == 2 then out:addByte(row[17]) end
			out:addU32(row[5])
			out:addU16(row[6])
			out:addU32(row[7])
			out:addU16(row[8])
			out:addU16(row[9])
			out:addU32(row[10])
			out:addU32(row[11])
			out:addU16(row[12])
			out:addU16(row[13])
			out:addU16(row[14])
			out:addString(row[15])
			out:addString(row[16])
		end
		if not out:sendToPlayer(player) then return false end
		offset = offset + count
	until offset == #records
	return true
end

return archive
