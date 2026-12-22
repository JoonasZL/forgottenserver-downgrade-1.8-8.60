local event = Event()
event.onLookInTrade = function(self, partner, item, distance, description)
	
	-- Imbuements --
	if item:isItem() and type(getImbuementDisplay) == "function" then
		local imbuementDisplay = getImbuementDisplay(item)
		if imbuementDisplay ~= "" then
			description = string.gsub(description, "(You see [^\n]*)", "%1\n" .. imbuementDisplay)
			--description = string.gsub(description, "It weighs", imbuementDisplay .. "\nIt weighs")
		end
	end
	
	return description
end

event:register()
