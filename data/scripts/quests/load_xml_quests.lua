-- If you don't intend to use quests.xml, you can delete this file.
local xmlQuest = GlobalEvent("Load XML Quests")

local function xmlToBool(value)
	if value == nil then
		return false
	end
	value = tostring(value):lower()
	return value == "1" or value == "true" or value == "yes"
end

function xmlQuest.onStartup()
	if not XMLDocument or not Game.createQuest then
		io.write("[Warning - GlobalEvent::onStartup] XML quest loader skipped: Game.createQuest is not available in this source.\n")
		return true
	end

	local questDoc = XMLDocument("data/XML/quests.xml")
	if not questDoc then
		io.write("[Warning - GlobalEvent::onStartup] Could not load quests.xml.\n")
		return true
	end

	local quests = questDoc:child("quests")
	if not quests then
		io.write("[Warning - GlobalEvent::onStartup] quests.xml has no <quests> root.\n")
		return true
	end

	for questNode in quests:children() do
		local missions = {}
		for missionNode in questNode:children() do
			local mission = {
				name = missionNode:attribute("name") or "",
				storageId = tonumber(missionNode:attribute("storageid")),
				startValue = tonumber(missionNode:attribute("startvalue")),
				endValue = tonumber(missionNode:attribute("endvalue")),
				ignoreEndValue = xmlToBool(missionNode:attribute("ignoreendvalue")),
				description = missionNode:attribute("description")
			}

			if not mission.description then
				local description = {}
				for missionState in missionNode:children() do
					description[tonumber(missionState:attribute("id"))] =
						missionState:attribute("description") or ""
				end

				mission.description = description
			end

			missions[#missions + 1] = mission
		end

		Game.createQuest(questNode:attribute("name"), {
			storageId = tonumber(questNode:attribute("startstorageid")),
			storageValue = tonumber(questNode:attribute("startstoragevalue")),
			missions = missions
		}):register()
	end
	return true
end

xmlQuest:register()
