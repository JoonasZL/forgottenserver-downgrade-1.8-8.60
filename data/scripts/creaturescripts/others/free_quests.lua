local STORAGE_FREE_QUESTS = (Storage and Storage.FreeQuests) or 987654 -- Storage de controle para não repetir

local questTable = {
	-- Bigfoot Burden (exemplo, adicione mais conforme necessário)
	{storage = Storage.BigfootBurden.QuestLine, storageValue = 93},
	{storage = Storage.BigfootBurden.Shooting, storageValue = 6},
	{storage = Storage.BigfootBurden.QuestLineComplete, storageValue = 2},
	{storage = Storage.BigfootBurden.Rank, storageValue = 1440},
	{storage = Storage.BigfootBurden.Warzone1Access, storageValue = 2},
	{storage = Storage.BigfootBurden.Warzone2Access, storageValue = 2},
	{storage = Storage.BigfootBurden.Warzone3Access, storageValue = 2},

	-- Dangerous Depths
	{storage = Storage.DangerousDepths.Questline, storageValue = 10},
	{storage = Storage.DangerousDepths.Access.LavaPumpWarzoneVI, storageValue = 10},
	{storage = Storage.DangerousDepths.Access.LavaPumpWarzoneV, storageValue = 10},
	{storage = Storage.DangerousDepths.Access.LavaPumpWarzoneIV, storageValue = 30},
	{storage = Storage.DangerousDepths.Dwarves.Status, storageValue = 10},
	{storage = Storage.DangerousDepths.Scouts.Status, storageValue = 10},
	{storage = Storage.DangerousDepths.Gnomes.Status, storageValue = 10},
	{storage = Storage.DangerousDepths.Dwarves.Home, storageValue = 2},
	{storage = Storage.DangerousDepths.Dwarves.Subterranean, storageValue = 2},
	{storage = Storage.DangerousDepths.Gnomes.Measurements, storageValue = 2},
	{storage = Storage.DangerousDepths.Gnomes.Ordnance, storageValue = 3},
	{storage = Storage.DangerousDepths.Gnomes.Charting, storageValue = 2},
	{storage = Storage.DangerousDepths.Scouts.Growth, storageValue = 2},
	{storage = Storage.DangerousDepths.Scouts.Diremaw, storageValue = 2},
    { storage = Storage.DjinnWar.Faction.Greeting, storageValue = 2 },
	{ storage = Storage.DjinnWar.Faction.MaridDoor, storageValue = 2 },
	{ storage = Storage.DjinnWar.Faction.EfreetDoor, storageValue = 2 },
	{ storage = Storage.DjinnWar.EfreetFaction.Start, storageValue = 1 },
	{ storage = Storage.DjinnWar.EfreetFaction.Mission01, storageValue = 3 },
	{ storage = Storage.DjinnWar.EfreetFaction.Mission02, storageValue = 3 },
	{ storage = Storage.DjinnWar.EfreetFaction.Mission03, storageValue = 3 },
	{ storage = Storage.DjinnWar.MaridFaction.Start, storageValue = 1 },
	{ storage = Storage.DjinnWar.MaridFaction.Mission01, storageValue = 2 },
	{ storage = Storage.DjinnWar.MaridFaction.Mission02, storageValue = 2 },
	{ storage = Storage.DjinnWar.MaridFaction.RataMari, storageValue = 2 },
	{ storage = Storage.DjinnWar.MaridFaction.Mission03, storageValue = 3 },
    { storage = Storage.DjinnWar.EfreetFaction.DoorToLamp, storageValue = 1 },
	{ storage = Storage.DjinnWar.EfreetFaction.DoorToMaridTerritory, storageValue = 1 },
	{ storage = Storage.DjinnWar.MaridFaction.DoorToLamp, storageValue = 1 },
	{ storage = Storage.DjinnWar.MaridFaction.DoorToEfreetTerritory, storageValue = 1 },

   {storage = Storage.InServiceofYalahar.Questline, storageValue = 51},
	{storage = Storage.InServiceofYalahar.Mission01, storageValue = 6},
	{storage = Storage.InServiceofYalahar.Mission02, storageValue = 8},
	{storage = Storage.InServiceofYalahar.Mission03, storageValue = 6},
	{storage = Storage.InServiceofYalahar.Mission04, storageValue = 6},
	{storage = Storage.InServiceofYalahar.Mission05, storageValue = 8},
	{storage = Storage.InServiceofYalahar.Mission06, storageValue = 5},
	{storage = Storage.InServiceofYalahar.Mission07, storageValue = 5},
	{storage = Storage.InServiceofYalahar.Mission08, storageValue = 4},
	{storage = Storage.InServiceofYalahar.Mission09, storageValue = 2},
	{storage = Storage.InServiceofYalahar.Mission10, storageValue = 1},
	{storage = Storage.InServiceofYalahar.SewerPipe01, storageValue = 1},
	{storage = Storage.InServiceofYalahar.SewerPipe02, storageValue = 1},
	{storage = Storage.InServiceofYalahar.SewerPipe03, storageValue = 1},
	{storage = Storage.InServiceofYalahar.SewerPipe04, storageValue = 1},
	{storage = Storage.InServiceofYalahar.DiseasedDan, storageValue = 1},
	{storage = Storage.InServiceofYalahar.DiseasedBill, storageValue = 1},
	{storage = Storage.InServiceofYalahar.DiseasedFred, storageValue = 1},
	{storage = Storage.InServiceofYalahar.AlchemistFormula, storageValue = 1},
	{storage = Storage.InServiceofYalahar.BadSide, storageValue = 1},
	{storage = Storage.InServiceofYalahar.GoodSide, storageValue = 1},
	{storage = Storage.InServiceofYalahar.MrWestDoor, storageValue = 1},
	{storage = Storage.InServiceofYalahar.MrWestStatus, storageValue = 1},
	{storage = Storage.InServiceofYalahar.TamerinStatus, storageValue = 1},
	{storage = Storage.InServiceofYalahar.MorikSummon, storageValue = 1},
	{storage = Storage.InServiceofYalahar.QuaraState, storageValue = 1},
	{storage = Storage.InServiceofYalahar.QuaraSplasher, storageValue = 1},
	{storage = Storage.InServiceofYalahar.QuaraSharptooth, storageValue = 1},
	{storage = Storage.InServiceofYalahar.QuaraInky, storageValue = 1},
	{storage = Storage.InServiceofYalahar.MatrixState, storageValue = 1},
	{storage = Storage.InServiceofYalahar.NotesPalimuth, storageValue = 1},
	{storage = Storage.InServiceofYalahar.NotesAzerus, storageValue = 1},
	{storage = Storage.InServiceofYalahar.DoorToAzerus, storageValue = 1},
	{storage = Storage.InServiceofYalahar.DoorToBog, storageValue = 1},
	{storage = Storage.InServiceofYalahar.DoorToLastFight, storageValue = 1},
	{storage = Storage.InServiceofYalahar.DoorToMatrix, storageValue = 1},
	{storage = Storage.InServiceofYalahar.DoorToQuara, storageValue = 1},

   -- Children of the Revolution --
	{storage = Storage.ChildrenoftheRevolution.Questline, storageValue = 21},
	{storage = Storage.ChildrenoftheRevolution.Mission00, storageValue = 2},
	{storage = Storage.ChildrenoftheRevolution.Mission01, storageValue = 3},
	{storage = Storage.ChildrenoftheRevolution.Mission02, storageValue = 5},
	{storage = Storage.ChildrenoftheRevolution.Mission03, storageValue = 3},
	{storage = Storage.ChildrenoftheRevolution.Mission04, storageValue = 6},
	{storage = Storage.ChildrenoftheRevolution.Mission05, storageValue = 4},
	{storage = Storage.ChildrenoftheRevolution.SpyBuilding01, storageValue = 1},
	{storage = Storage.ChildrenoftheRevolution.SpyBuilding02, storageValue = 1},
	{storage = Storage.ChildrenoftheRevolution.SpyBuilding03, storageValue = 1},
	{storage = Storage.ChildrenoftheRevolution.StrangeSymbols, storageValue = 3},
	{storage = Storage.ChildrenoftheRevolution.teleportAccess, storageValue = 1},
	
	-- The Ape City --
	{storage = Storage.TheApeCity.Started, storageValue = 1},
	{storage = Storage.TheApeCity.Questline, storageValue = 18},
	{storage = Storage.TheApeCity.DworcDoor, storageValue = 1},
	{storage = Storage.TheApeCity.ChorDoor, storageValue = 1},
	{storage = Storage.TheApeCity.ParchmentDecyphering, storageValue = 1},
	{storage = Storage.TheApeCity.CasksDoor, storageValue = 1},
	{storage = Storage.TheApeCity.Casks, storageValue = 3},
	{storage = Storage.TheApeCity.HolyApeHair, storageValue = 1},
	{storage = Storage.TheApeCity.SnakeDestroyer, storageValue = 1},
	{storage = Storage.Quest.U8_54.TheNewFrontier.Questline, storageValue = 29},
	
	-- The New Frontier --
	{storage = Storage.Quest.U8_54.TheNewFrontier.Mission01, storageValue = 3},
	{storage = Storage.Quest.U8_54.TheNewFrontier.Mission02[1], storageValue = 4},
	{storage = Storage.Quest.U8_54.TheNewFrontier.Mission03, storageValue = 3},
	{storage = Storage.Quest.U8_54.TheNewFrontier.Mission04, storageValue = 2},
	{storage = Storage.Quest.U8_54.TheNewFrontier.Mission05[1], storageValue = 2},
	{storage = Storage.Quest.U8_54.TheNewFrontier.Mission06, storageValue = 5},
	{storage = Storage.Quest.U8_54.TheNewFrontier.Mission07[1], storageValue = 2},
	{storage = Storage.Quest.U8_54.TheNewFrontier.Mission08, storageValue = 2},
	{storage = Storage.Quest.U8_54.TheNewFrontier.Mission09[1], storageValue = 3},
	{storage = Storage.Quest.U8_54.TheNewFrontier.Mission10[1], storageValue = 2},
	{storage = Storage.Quest.U8_54.TheNewFrontier.Mission10.MagicCarpetDoor, storageValue = 1},
	{storage = Storage.Quest.U8_54.TheNewFrontier.TomeofKnowledge, storageValue = 12},
	{storage = Storage.Quest.U8_54.TheNewFrontier.Mission02.Beaver1, storageValue = 1},
	{storage = Storage.Quest.U8_54.TheNewFrontier.Mission02.Beaver2, storageValue = 1},
	{storage = Storage.Quest.U8_54.TheNewFrontier.Mission02.Beaver3, storageValue = 1},
	{storage = Storage.Quest.U8_54.TheNewFrontier.Mission05.KingTibianus, storageValue = 1},
	{storage = Storage.Quest.U8_54.TheNewFrontier.Mission05.Leeland, storageValue = 1},
	{storage = Storage.Quest.U8_54.TheNewFrontier.Mission05.Angus, storageValue = 1},
	{storage = Storage.Quest.U8_54.TheNewFrontier.Mission05.Wyrdin, storageValue = 1},
	{storage = Storage.Quest.U8_54.TheNewFrontier.Mission05.Telas, storageValue = 1},
	{storage = Storage.Quest.U8_54.TheNewFrontier.Mission05.Humgolf, storageValue = 1},
	
	-- The Inquisition --
	{storage = Storage.TheInquisition.Questline, storageValue = 18},
	{storage = Storage.TheInquisition.Mission01, storageValue = 7},
	{storage = Storage.TheInquisition.Mission02, storageValue = 3},
	{storage = Storage.TheInquisition.Mission03, storageValue = 6},
	{storage = Storage.TheInquisition.Mission04, storageValue = 3},
	{storage = Storage.TheInquisition.Mission05, storageValue = 3},	
	{storage = Storage.TheInquisition.Mission06, storageValue = 1},	
	{storage = Storage.TheInquisition.GrofGuard, storageValue = 1},
	{storage = Storage.TheInquisition.KulagGuard, storageValue = 1},
	{storage = Storage.TheInquisition.TimGuard, storageValue = 1},
	{storage = Storage.TheInquisition.WalterGuard, storageValue = 1},
	{storage = Storage.TheInquisition.StorkusVampiredust, storageValue = 20},

    -- The Order Of The Lion --
	{storage = Storage.Quest.U12_40.TheOrderOfTheLion.AccessEastSide, storageValue = 1},
	{storage = Storage.Quest.U12_40.TheOrderOfTheLion.AccessSouthernSide, storageValue = 1},
	{storage = Storage.Quest.U12_70.AdventuresOfGalthen.AccessDoor, storageValue = 1},

    	-- Kilmaresh --
	{storage = Storage.Kilmaresh.AccessDoor, storageValue = 1},
	{storage = Storage.Kilmaresh.CatacombDoors, storageValue = 1},

   -- Cults of Tibia --
	{storage = Storage.CultsOfTibia.Questline, storageValue = 7},
	{storage = Storage.CultsOfTibia.Minotaurs.JamesfrancisTask, storageValue = 1},
	{storage = Storage.CultsOfTibia.Minotaurs.Mission, storageValue = 1},
	{storage = Storage.CultsOfTibia.Minotaurs.BossTimer, storageValue = 1},
	{storage = Storage.CultsOfTibia.MotA.Mission, storageValue = 1},
	{storage = Storage.CultsOfTibia.MotA.Stone1, storageValue = 1},
	{storage = Storage.CultsOfTibia.MotA.Stone2, storageValue = 1},
	{storage = Storage.CultsOfTibia.MotA.Stone3, storageValue = 1},
	{storage = Storage.CultsOfTibia.MotA.Answer, storageValue = 1},
	{storage = Storage.CultsOfTibia.MotA.QuestionId, storageValue = 1},
	{storage = Storage.CultsOfTibia.Barkless.Mission, storageValue = 1},
	{storage = Storage.CultsOfTibia.Barkless.sulphur, storageValue = 4},
	{storage = Storage.CultsOfTibia.Barkless.Tar, storageValue = 3},
	{storage = Storage.CultsOfTibia.Barkless.Ice, storageValue = 3},
	{storage = Storage.CultsOfTibia.Barkless.Objects, storageValue = 1},
	{storage = Storage.CultsOfTibia.Barkless.Temp, storageValue = 1},
	{storage = Storage.CultsOfTibia.Barkless.BossTimer, storageValue = 1},
	{storage = Storage.CultsOfTibia.Orcs.Mission, storageValue = 1},
	{storage = Storage.CultsOfTibia.Orcs.LookType, storageValue = 1},
	{storage = Storage.CultsOfTibia.Orcs.BossTimer, storageValue = 1},
	{storage = Storage.CultsOfTibia.Life.Mission, storageValue = 7},
	{storage = Storage.CultsOfTibia.Life.BossTimer, storageValue = 1},
	{storage = Storage.CultsOfTibia.Humans.Mission, storageValue = 1},
	{storage = Storage.CultsOfTibia.Humans.Vaporized, storageValue = 1},
	{storage = Storage.CultsOfTibia.Humans.Decaying, storageValue = 1},
	{storage = Storage.CultsOfTibia.Humans.BossTimer, storageValue = 1},
	{storage = Storage.CultsOfTibia.Misguided.Mission, storageValue = 1},
	{storage = Storage.CultsOfTibia.Misguided.Monsters, storageValue = 1},
	{storage = Storage.CultsOfTibia.Misguided.Exorcisms, storageValue = 1},
	{storage = Storage.CultsOfTibia.Misguided.Time, storageValue = 1},
	{storage = Storage.CultsOfTibia.Misguided.BossTimer, storageValue = 1},
	
	
	{storage = Storage.WrathoftheEmperor.Questline, storageValue = 29},
{storage = Storage.WrathoftheEmperor.Mission01, storageValue = 3},
{storage = Storage.WrathoftheEmperor.Mission02, storageValue = 3},
{storage = Storage.WrathoftheEmperor.Mission03, storageValue = 3},
{storage = Storage.WrathoftheEmperor.Mission04, storageValue = 3},
{storage = Storage.WrathoftheEmperor.Mission05, storageValue = 3},
{storage = Storage.WrathoftheEmperor.Mission06, storageValue = 4},
{storage = Storage.WrathoftheEmperor.Mission07, storageValue = 6},
{storage = Storage.WrathoftheEmperor.Mission08, storageValue = 2},
{storage = Storage.WrathoftheEmperor.Mission09, storageValue = 2},
{storage = Storage.WrathoftheEmperor.Mission10, storageValue = 1},
	
	{storage = Storage.Quest.U11_40.ThreatenedDreams.QuestLine, storageValue = 1},
{storage = Storage.Quest.U11_40.ThreatenedDreams.Mission01[1], storageValue = 16},
{storage = Storage.Quest.U11_40.ThreatenedDreams.Mission02.KroazurAccess, storageValue = 1},
	-- A Pirates Tail --
	{storage = Storage.Quest.U12_60.APiratesTail.TentuglyDoor, storageValue = 1},
	{storage = Storage.Quest.U12_60.APiratesTail.RascacoonShortcut, storageValue = 1},
	
	-- The Dream Courts --
	{storage = Storage.Quest.U12_00.TheDreamCourts.AccessDoors, storageValue = 1},
	{storage = Storage.Quest.U12_00.TheDreamCourts.HauntedHouseAccess, storageValue = 1},
	{storage = Storage.Quest.U12_00.TheDreamCourts.BuriedCathedralAccess, storageValue = 1},
	{storage = Storage.Quest.U12_00.TheDreamCourts.DreamScarAccess, storageValue = 1},
	{storage = Storage.Quest.U12_00.TheDreamCourts.AndrewDoor, storageValue = 1},

}


local function normalizeStorageKey(value)
	if type(value) == "number" then
		if value > 0 and value <= 2147483647 then
			return value
		end
		return nil
	end

	-- Compatibilidade com os nós virtuais criados pelo crystalcompat.
	if type(value) == "table" then
		local key = rawget(value, "__crystalStorageKey")
		if type(key) == "number" and key > 0 and key <= 2147483647 then
			return key
		end
	end

	return nil
end

-- Valida tudo durante a inicialização. Uma storage inválida é ignorada e
-- registrada no console, em vez de derrubar o timer do jogador.
local validatedQuestTable = {}

for index, quest in ipairs(questTable) do
	local key = normalizeStorageKey(quest.storage)
	if key then
		quest.storage = key
		validatedQuestTable[#validatedQuestTable + 1] = quest
	else
		print(string.format("[FreeQuest] Storage invalida ignorada no indice %d.", index))
	end
end

questTable = validatedQuestTable

local function playerFreeQuestStart(playerId, index)
	local player = Player(playerId)
	if not player then
		return
	end

	for i = 1, 5 do
		index = index + 1
		local quest = questTable[index]
		if not quest then
			player:setStorageValue(STORAGE_FREE_QUESTS, 1)
			player:sendTextMessage(MESSAGE_INFO_DESCR, "You received free missions with their accesses. Good luck!")
			return
		end

		if player:getStorageValue(quest.storage) ~= quest.storageValue then
			local success = player:setStorageValue(quest.storage, quest.storageValue)
			if success == false then
				print(string.format("[FreeQuest] Falha ao definir storage %d com valor %d para o jogador %s.", quest.storage, quest.storageValue, player:getName()))
			end
		end
	end

	addEvent(playerFreeQuestStart, 500, playerId, index)
end

local freeQuests = CreatureEvent("FreeQuest")

function freeQuests.onLogin(player)
	if player:getStorageValue(STORAGE_FREE_QUESTS) == 1 then
		return true
	end

	player:sendTextMessage(MESSAGE_INFO_DESCR, "You will receive free missions in a few moments...")
	addEvent(playerFreeQuestStart, 500, player:getId(), 0)
	return true
end

freeQuests:register()