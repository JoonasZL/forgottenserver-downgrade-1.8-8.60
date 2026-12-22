--[[
Reserved storage ranges:
- 300000 to 301000+ reserved for achievements
- 20000 to 21000+ reserved for achievement progress
- 10000000 to 20000000 reserved for outfits and mounts on source
- 40000 to 45000+ reserved for house protection system
]]

PlayerStorageKeys = {
    annihilatorReward = 30015,
    promotion = 30018,
    delayLargeSeaShell = 30019,
    firstRod = 30020,
    delayWallMirror = 30021,
    madSheepSummon = 30023,
    crateUsable = 30024,

    houseProtectionBase = 40000,
    houseGuestListBase = 41000,

    achievementsBase = 300000,
    achievementsCounter = 20000,

    ExerciseDummyExhaust = 30029,
    isCasting = 30030,
    isCastingPassword = 30031,

    rewardExercise = 90705,

    guildBroadcastCooldown = 50000,
    guildLeaderChatCooldown = 50001,

    expColor = 50100,
    healthDisplay = 50101,
    emoteSpells = 50102,

    taskBoardBountyKillBoostUntil = 50200,
    taskBoardWeeklyKillBoostUntil = 50201,
    taskBoardWeeklyReducedItemsUntil = 50202,

    dailyRewardLastDay = 90720,
    dailyRewardIndex = 90721,
    dailyRewardStreak = 90722,
    dailyRewardJokerTokens = 90723,

    -- Permanent death-loss reduction granted by item 54827 (maximum 30%).
    deathReduction = 90724,

    -- Next paid weapon element change (!elemento).
    weaponElementCooldown = 90740,

    -- Rotten Blood diaria (20h-21h no horario de Brasilia).
    rottenDailyCompletions = 90750, -- cada conclusao soma +0,1% de dano permanente
    rottenDailyRewardDate = 90751, -- YYYYMMDD da ultima recompensa
    rottenDailyBakragoreCooldown = 90752, -- proxima meia-noite em epoch UTC
    rottenDailyStageDate = 90753, -- YYYYMMDD em Brasilia do checkpoint da quest
    rottenDailyStage = 90754, -- fase atual: 1 Murcion ate 5 Bakragore
    rottenDailyMurcionDate = 90755, -- YYYYMMDD da vitoria sobre Murcion
    rottenDailyVemiathDate = 90756, -- YYYYMMDD da vitoria sobre Vemiath
    rottenDailyChagorzDate = 90757, -- YYYYMMDD da vitoria sobre Chagorz
    rottenDailyIchgahalDate = 90758, -- YYYYMMDD da vitoria sobre Ichgahal

    -- Battle Pass
    -- The detailed state is persisted in player KV under the "battlepass" scope.
    -- This numeric storage is reserved for the active reward timer.
    battlePassDoubleSkillUntil = 90731,

    -- Forge system
    forgeDust = 10000,
    forgeDustLimit = 10001,
    lunarAscensionOrbs = 90760, -- saldo virtual, individual por personagem

    -- Influenced creatures
    influencedSpawnTime = 10050,

    -- House Construction
    constructionCooldown = 45001,

    -- The Oracle NPC
    oracleVisits = 90001,
    oracleTrialWisdom = 90002,
    oracleTrialCourage = 90003,
    oracleTrialPatience = 90004,
    oracleRiddleId = 90005,
    oracleRewardGiven = 90006,
}

STORAGE_EXP_COLOR = PlayerStorageKeys.expColor
STORAGE_HEALTH_DISPLAY = PlayerStorageKeys.healthDisplay
STORAGE_EMOTE_SPELLS = PlayerStorageKeys.emoteSpells

GlobalStorageKeys = {
    workbench = 30050,
    workbenchOwner = 30051,

    boostedCreatureIndex = 90001,
    boostedCreatureDay = 90002,

    battlePassSeasonEpoch = 90500,
    battlePassSeasonStartedAt = 90501,
}

AccountStorageKeys = {}

local currentPlayerStorageKeys = PlayerStorageKeys
local currentGlobalStorageKeys = GlobalStorageKeys
local currentAccountStorageKeys = AccountStorageKeys

dofile("data/lib/core/storages_quest_compat.lua")

PlayerStorageKeys = currentPlayerStorageKeys or PlayerStorageKeys
GlobalStorageKeys = currentGlobalStorageKeys or GlobalStorageKeys
AccountStorageKeys = currentAccountStorageKeys or AccountStorageKeys

local function ensureStoragePath(root, ...)
    local current = root
    for _, key in ipairs({ ... }) do
        current[key] = current[key] or {}
        current = current[key]
    end
    return current
end

local function shallowCopyStorage(source)
    local target = {}
    if source then
        for key, value in pairs(source) do
            target[key] = value
        end
    end
    return target
end

Storage.Quest = Storage.Quest or {}

Storage.WhatAFoolishQuest = Storage.WhatAFoolishQuest or Storage.WhatAFoolish
if Storage.WhatAFoolishQuest then
    Storage.WhatAFoolishQuest.Questlog = Storage.WhatAFoolishQuest.Questlog or Storage.WhatAFoolishQuest.Questline
    ensureStoragePath(Storage.Quest, "U8_1").WhatAFoolishQuest = Storage.WhatAFoolishQuest
    Storage.Quest.U8_1.WhatAFoolish = Storage.Quest.U8_1.WhatAFoolishQuest
end

if Storage.ExplorerSociety then
    local explorerSocietyQuest = shallowCopyStorage(Storage.ExplorerSociety)
    local oldGiantSmithHammer = Storage.ExplorerSociety.GiantSmithHammer
    local oldSkullOfRatha = Storage.ExplorerSociety.SkullOfRatha

    explorerSocietyQuest.GiantSmithHammer = explorerSocietyQuest.GiantSmithHammer or {}
    if type(explorerSocietyQuest.GiantSmithHammer) ~= "table" then
        explorerSocietyQuest.GiantSmithHammer = {}
    end
    explorerSocietyQuest.GiantSmithHammer.Hammer = explorerSocietyQuest.GiantSmithHammer.Hammer
        or (Storage.Quest.U7_24 and Storage.Quest.U7_24.GiantSmithhammer and Storage.Quest.U7_24.GiantSmithhammer.Hammer)
        or oldGiantSmithHammer
    explorerSocietyQuest.GiantSmithHammer.Hamer = explorerSocietyQuest.GiantSmithHammer.Hamer
        or explorerSocietyQuest.GiantSmithHammer.Hammer

    explorerSocietyQuest.SkullOfRatha = explorerSocietyQuest.SkullOfRatha or {}
    if type(explorerSocietyQuest.SkullOfRatha) ~= "table" then
        explorerSocietyQuest.SkullOfRatha = {}
    end
    explorerSocietyQuest.SkullOfRatha.Bag1 = explorerSocietyQuest.SkullOfRatha.Bag1
        or (Storage.Quest.U7_24 and Storage.Quest.U7_24.SkullOfRatha and Storage.Quest.U7_24.SkullOfRatha.Bag1)
        or oldSkullOfRatha
    explorerSocietyQuest.SkullOfRatha.Bag2 = explorerSocietyQuest.SkullOfRatha.Bag2
        or (Storage.Quest.U7_24 and Storage.Quest.U7_24.SkullOfRatha and Storage.Quest.U7_24.SkullOfRatha.Bag2)
        or oldSkullOfRatha
    explorerSocietyQuest.ExplorerBrooch = explorerSocietyQuest.ExplorerBrooch
        or (Storage.Quest.U6_1 and Storage.Quest.U6_1.ExplorerBrooch and Storage.Quest.U6_1.ExplorerBrooch.Brooch)
        or 40033

    ensureStoragePath(Storage.Quest, "U7_6").ExplorerSociety = explorerSocietyQuest
end

if Storage.CultsOfTibia then
    if Storage.CultsOfTibia.Minotaurs then
        Storage.CultsOfTibia.Minotaurs.BossAccessDoor = Storage.CultsOfTibia.Minotaurs.BossAccessDoor or 50206
        Storage.CultsOfTibia.Minotaurs.bossTimer = Storage.CultsOfTibia.Minotaurs.bossTimer or Storage.CultsOfTibia.Minotaurs.BossTimer
        Storage.CultsOfTibia.Minotaurs.jamesfrancisTask = Storage.CultsOfTibia.Minotaurs.jamesfrancisTask or Storage.CultsOfTibia.Minotaurs.JamesfrancisTask
    end
    ensureStoragePath(Storage.Quest, "U11_40").CultsOfTibia = Storage.CultsOfTibia
end

do
    local secretLibrary = ensureStoragePath(Storage.Quest, "U11_80", "TheSecretLibrary")
    secretLibrary.Questlog = secretLibrary.Questlog or 46001
    secretLibrary.LibraryPermission = secretLibrary.LibraryPermission or 46002
    secretLibrary.SmallIslands = secretLibrary.SmallIslands or { Questline = 46003 }
    secretLibrary.LiquidDeath = secretLibrary.LiquidDeath or { Questline = 46004 }
    secretLibrary.Asuras = secretLibrary.Asuras or { Questline = 46005 }
    secretLibrary.FalconBastion = secretLibrary.FalconBastion or { Questline = 46006 }
    secretLibrary.Darashia = secretLibrary.Darashia or { Questline = 46007 }
    secretLibrary.MoTA = secretLibrary.MoTA or { Questline = 46008 }
end

-- Preserva a tabela Storage caso outra biblioteca já tenha criado ela.
Storage = Storage or {}
Storage.SvargrondArena = Storage.SvargrondArena or {}
Storage.SvargrondArena.Arena = Storage.SvargrondArena.Arena or 51710
Storage.SvargrondArena.PitDoor = Storage.SvargrondArena.PitDoor or 51711
Storage.SvargrondArena.QuestLogGreenhorn = Storage.SvargrondArena.QuestLogGreenhorn or 51712
Storage.SvargrondArena.QuestLogScrapper = Storage.SvargrondArena.QuestLogScrapper or 51713
Storage.SvargrondArena.QuestLogWarlord = Storage.SvargrondArena.QuestLogWarlord or 51714
Storage.SvargrondArena.RewardGreenhorn = Storage.SvargrondArena.RewardGreenhorn or 51715
Storage.SvargrondArena.RewardScrapper = Storage.SvargrondArena.RewardScrapper or 51716
Storage.SvargrondArena.RewardWarlord = Storage.SvargrondArena.RewardWarlord or 51717
Storage.SvargrondArena.TrophyGreenhorn = Storage.SvargrondArena.TrophyGreenhorn or 51718
Storage.SvargrondArena.TrophyScrapper = Storage.SvargrondArena.TrophyScrapper or 51719
Storage.SvargrondArena.TrophyWarlord = Storage.SvargrondArena.TrophyWarlord or 51720
Storage.SvargrondArena.GreenhornDoor = Storage.SvargrondArena.GreenhornDoor or 51721
Storage.SvargrondArena.ScrapperDoor = Storage.SvargrondArena.ScrapperDoor or 51722
Storage.SvargrondArena.WarlordDoor = Storage.SvargrondArena.WarlordDoor or 51723

Storage.BigfootBurden = Storage.BigfootBurden or {}
Storage.BigfootBurden.QuestLine = Storage.BigfootBurden.QuestLine or 50660
Storage.BigfootBurden.Test = Storage.BigfootBurden.Test or 50661
Storage.BigfootBurden.Shooting = Storage.BigfootBurden.Shooting or 50662
Storage.BigfootBurden.QuestLineComplete = Storage.BigfootBurden.QuestLineComplete or 50663
Storage.BigfootBurden.MelodyTone1 = Storage.BigfootBurden.MelodyTone1 or 50664
Storage.BigfootBurden.MelodyTone2 = Storage.BigfootBurden.MelodyTone2 or 50665
Storage.BigfootBurden.MelodyTone3 = Storage.BigfootBurden.MelodyTone3 or 50666
Storage.BigfootBurden.MelodyTone4 = Storage.BigfootBurden.MelodyTone4 or 50667
Storage.BigfootBurden.MelodyTone5 = Storage.BigfootBurden.MelodyTone5 or 50668
Storage.BigfootBurden.MelodyTone6 = Storage.BigfootBurden.MelodyTone6 or 50669
Storage.BigfootBurden.MelodyTone7 = Storage.BigfootBurden.MelodyTone7 or 50670
Storage.BigfootBurden.MelodyStatus = Storage.BigfootBurden.MelodyStatus or 50671
Storage.BigfootBurden.Rank = Storage.BigfootBurden.Rank or 50672
Storage.BigfootBurden.MissionCrystalKeeper = Storage.BigfootBurden.MissionCrystalKeeper or 50673
Storage.BigfootBurden.CrystalKeeperTimout = Storage.BigfootBurden.CrystalKeeperTimout or 50674
Storage.BigfootBurden.RepairedCrystalCount = Storage.BigfootBurden.RepairedCrystalCount or 50675
Storage.BigfootBurden.MissionRaidersOfTheLostSpark = Storage.BigfootBurden.MissionRaidersOfTheLostSpark or 50676
Storage.BigfootBurden.ExtractedCount = Storage.BigfootBurden.ExtractedCount or 50677
Storage.BigfootBurden.RaidersOfTheLostSparkTimeout = Storage.BigfootBurden.RaidersOfTheLostSparkTimeout or 50678
Storage.BigfootBurden.MissionExterminators = Storage.BigfootBurden.MissionExterminators or 50679
Storage.BigfootBurden.ExterminatedCount = Storage.BigfootBurden.ExterminatedCount or 50680
Storage.BigfootBurden.ExterminatorsTimeout = Storage.BigfootBurden.ExterminatorsTimeout or 50681
Storage.BigfootBurden.MissionMushroomDigger = Storage.BigfootBurden.MissionMushroomDigger or 50682
Storage.BigfootBurden.MushroomCount = Storage.BigfootBurden.MushroomCount or 50683
Storage.BigfootBurden.MushroomDiggerTimeout = Storage.BigfootBurden.MushroomDiggerTimeout or 50684
Storage.BigfootBurden.MissionMatchmaker = Storage.BigfootBurden.MissionMatchmaker or 50685
Storage.BigfootBurden.MatchmakerStatus = Storage.BigfootBurden.MatchmakerStatus or 50686
Storage.BigfootBurden.MatchmakerIdNeeded = Storage.BigfootBurden.MatchmakerIdNeeded or 50687
Storage.BigfootBurden.MatchmakerTimeout = Storage.BigfootBurden.MatchmakerTimeout or 50688
Storage.BigfootBurden.MissionTinkersBell = Storage.BigfootBurden.MissionTinkersBell or 50689
Storage.BigfootBurden.GolemCount = Storage.BigfootBurden.GolemCount or 50690
Storage.BigfootBurden.TinkerBellTimeout = Storage.BigfootBurden.TinkerBellTimeout or 50691
Storage.BigfootBurden.MissionSporeGathering = Storage.BigfootBurden.MissionSporeGathering or 50692
Storage.BigfootBurden.SporeCount = Storage.BigfootBurden.SporeCount or 50693
Storage.BigfootBurden.SporeGatheringTimeout = Storage.BigfootBurden.SporeGatheringTimeout or 50694
Storage.BigfootBurden.MissionGrindstoneHunt = Storage.BigfootBurden.MissionGrindstoneHunt or 50695
Storage.BigfootBurden.GrindstoneStatus = Storage.BigfootBurden.GrindstoneStatus or 50696
Storage.BigfootBurden.GrindstoneTimeout = Storage.BigfootBurden.GrindstoneTimeout or 50697
Storage.BigfootBurden.WarzoneStatus = Storage.BigfootBurden.WarzoneStatus or 50698
Storage.BigfootBurden.Warzone1Access = Storage.BigfootBurden.Warzone1Access or 50699
Storage.BigfootBurden.Warzone2Access = Storage.BigfootBurden.Warzone2Access or 50700
Storage.BigfootBurden.Warzone3Access = Storage.BigfootBurden.Warzone3Access or 50701
Storage.BigfootBurden.Warzone1Reward = Storage.BigfootBurden.Warzone1Reward or 50702
Storage.BigfootBurden.Warzone2Reward = Storage.BigfootBurden.Warzone2Reward or 50703
Storage.BigfootBurden.Warzone3Reward = Storage.BigfootBurden.Warzone3Reward or 50704
Storage.BigfootBurden.BossKills = Storage.BigfootBurden.BossKills or 50705
Storage.BigfootBurden.DoorGoldenFruits = Storage.BigfootBurden.DoorGoldenFruits or 50706
Storage.BigfootBurden.BossWarzone1 = Storage.BigfootBurden.BossWarzone1 or 50707
Storage.BigfootBurden.BossWarzone2 = Storage.BigfootBurden.BossWarzone2 or 50708
Storage.BigfootBurden.BossWarzone3 = Storage.BigfootBurden.BossWarzone3 or 50709
Storage.BigfootBurden.GnomedixMsg = Storage.BigfootBurden.GnomedixMsg or 50710
Storage.BigfootBurden.NeedsBeer = Storage.BigfootBurden.NeedsBeer or 50711
Storage.BigfootBurden.Mouthpiece = Storage.BigfootBurden.Mouthpiece or 60114

GlobalStorage = GlobalStorage or {}
GlobalStorage.BigfootBurden = GlobalStorage.BigfootBurden or {}
GlobalStorage.BigfootBurden.Warzones = GlobalStorage.BigfootBurden.Warzones or 60110
GlobalStorage.BigfootBurden.Weeper = GlobalStorage.BigfootBurden.Weeper or 60111
GlobalStorage.BigfootBurden.Versperoth = GlobalStorage.BigfootBurden.Versperoth or {}
GlobalStorage.BigfootBurden.Versperoth.Battle = GlobalStorage.BigfootBurden.Versperoth.Battle or 60112
GlobalStorage.BigfootBurden.Versperoth.Health = GlobalStorage.BigfootBurden.Versperoth.Health or 60113
GlobalStorage.BigfootBurden.Mouthpiece = GlobalStorage.BigfootBurden.Mouthpiece or 60114
Storage.U12_40 = Storage.U12_40 or {}

Storage.U12_40.SoulWar = {
    GoshnarMaliceTimer = 52407,
    GoshnarMaliceKilled = 52408,
    GoshnarMaliceTaint = 52427,

    GoshnarHatredTimer = 52409,
    GoshnarHatredKilled = 52410,
    GoshnarHatredTaint = 52428,

    GoshnarSpiteTimer = 52411,
    GoshnarSpiteKilled = 52412,
    GoshnarSpiteTaint = 52429,

    GoshnarCrueltyTimer = 52413,
    GoshnarCrueltyKilled = 52414,
    GoshnarCrueltyTaint = 52430,

    GoshnarGreedTimer = 52415,
    GoshnarGreedKilled = 52416,
    GoshnarGreedTaint = 52431,

    GoshnarMegalomaniaTimer = 52417,
    GoshnarMegalomaniaKilled = 52418,
    GoshnarMegalomaniaAccess = 52419,

    QuestReward = 987652,

    LastBossKilledTime = 52432,

    GoshnarTaints = {
        TaintI = 52420,
        TaintICooldown = 52421,
        TaintII = 52422,
        TaintIICooldown = 52423,
        TaintIII = 52424,
        TaintIV = 52425,
        TaintV = 52426,
    },
}

local function installStorageValidation(storageTable, tableName)
    local duplicates = {}

    for name, id in pairs(storageTable) do
        if type(id) == "number" then
            if duplicates[id] then
                error(
                    string.format(
                        "Duplicate storage ID %d in %s: '%s' and '%s'.",
                        id,
                        tableName,
                        duplicates[id],
                        name
                    )
                )
            end

            duplicates[id] = name
        end
    end

    setmetatable(storageTable, {
        __index = function(self, key)
            local value = rawget(self, key)

            if value == nil and type(debugPrint) == "function" then
                debugPrint(
                    string.format(
                        "Invalid storage key in %s: %s",
                        tableName,
                        tostring(key)
                    )
                )
            end

            return value
        end
    })
end

installStorageValidation(PlayerStorageKeys, "PlayerStorageKeys")
installStorageValidation(GlobalStorageKeys, "GlobalStorageKeys")

-- BEGIN ROTTEN BLOOD U13.20 COMPAT
-- Complemento para a quest portada de uma base mais recente.
dofile(CORE_DIRECTORY .. "/lib/core/rotten_blood_storages.lua")
-- END ROTTEN BLOOD U13.20 COMPAT
