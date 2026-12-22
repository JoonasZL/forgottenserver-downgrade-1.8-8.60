local CONFIG = {
    maxInfluenced    = 24,
    maxFiendish      = 7,
    spawnInterval    = 270,   -- 4min30s between spawns
    expireTime       = 3600,  -- 1 hour without death = expire
    sliverItemId     = 37109,
    starLevels = {
        [1] = { hpMult = 1.50, dmgMult = 1.35, sliverMin = 1,  sliverMax = 3, chanceMult = 75.00},
        [2] = { hpMult = 1.65, dmgMult = 1.45, sliverMin = 2,  sliverMax = 6, chanceMult = 82.25},
        [3] = { hpMult = 1.80, dmgMult = 1.55, sliverMin = 3,  sliverMax = 9, chanceMult = 95.30},
        [4] = { hpMult = 1.95, dmgMult = 1.65, sliverMin = 4,  sliverMax = 12, chanceMult = 120.75},
        [5] = { hpMult = 2.10, dmgMult = 1.75, sliverMin = 5,  sliverMax = 15, chanceMult = 150.55},
    },
    fiendish = {
        hpMult      = 3.00,  -- 3x health
        dmgMult     = 1.80,  -- 1.8x damage
        expMult     = 3.00,  -- 3x experience
        dustMin     = 10,    -- Min dust rewarded
        dustMax     = 25,    -- Max dust rewarded
        spawnChance = 30,   -- 30% chance to spawn on each interval tick if below limit
    },
}

local blockedNameParts = {
    "trainer",
    "training",
    "dummy",
}

-- Helper Functions
local function getFreeTile(pos, radius)
    for r = 1, radius do
        for dx = -r, r do
            for dy = -r, r do
                if math.abs(dx) == r or math.abs(dy) == r then
                    local testPos = Position(pos.x + dx, pos.y + dy, pos.z)
                    local tile = Tile(testPos)
                    if tile and not tile:hasFlag(TILESTATE_BLOCKSOLID) and not tile:getTopCreature() then
                        return testPos
                    end
                end
            end
        end
    end
    return nil
end

local function hasBlockedName(name)
    local lowerName = name:lower()
    for _, part in ipairs(blockedNameParts) do
        if lowerName:find(part, 1, true) then
            return true
        end
    end
    return false
end

local function isCommonForgeMonster(monster)
    if not monster or monster:getMaster() then
        return false
    end

    local monsterType = monster:getType()
    if not monsterType then
        return false
    end

    if monsterType:isBoss() or monsterType:isRewardBoss() then
        return false
    end

    if not monsterType:isAttackable() or not monsterType:isHostile() then
        return false
    end

    if monsterType:experience() <= 0 then
        return false
    end

    return not hasBlockedName(monster:getName())
end

local function isForgeCandidate(monster)
    return not monster:isInfluenced() and not monster:isFiendish() and isCommonForgeMonster(monster)
end

-- Clones the first usable candidate in the given order, starting at `first`.
-- Returns the new monster, its name and the next index to try.
local function cloneFirstCandidate(monsters, first)
    for index = first, #monsters do
        local source = monsters[index]
        if source and isForgeCandidate(source) then
            local freePos = getFreeTile(source:getPosition(), 2)
            if freePos then
                local name = source:getName()
                local created = Game.createMonster(name, freePos, true, true)
                if created then
                    return created, name, index + 1
                end
            end
        end
    end
    return nil, nil, #monsters + 1
end

-- The world holds ~144k monsters. Materialising all of them as Lua userdata on
-- every tick froze the dispatcher for 1.2-2.4 s, so one native pass returns ids:
-- the influenced and fiendish lists plus a uniformly random sample, which is a
-- prefix of a random permutation of every monster. Taking the first usable
-- candidate of that prefix is the same choice as shuffling every candidate.
local SAMPLE_SIZE = 64
local scan = { sample = nil, next = 1 }

local function sampledMonsters()
    if scan.monsters == nil then
        scan.monsters = {}
        for _, id in ipairs(scan.sample or {}) do
            local monster = Monster(id)
            if monster and not monster:isRemoved() then
                scan.monsters[#scan.monsters + 1] = monster
            end
        end
    end
    return scan.monsters
end

local function spawnForgeMonster(spawnType)
    local newMonster, monsterName
    if scan.sample then
        -- A second spawn in the same tick continues after the first one's source.
        newMonster, monsterName, scan.next = cloneFirstCandidate(sampledMonsters(), scan.next)
    end

    if not newMonster then
        -- No usable candidate in the sample (or an old engine): scan everything.
        local allMonsters = Game.getMonsters()
        if #allMonsters == 0 then
            return false
        end

        local candidates = {}
        for _, m in ipairs(allMonsters) do
            if isForgeCandidate(m) then
                candidates[#candidates + 1] = m
            end
        end

        if #candidates == 0 then
            return false
        end

        for i = #candidates, 2, -1 do
            local j = math.random(i)
            candidates[i], candidates[j] = candidates[j], candidates[i]
        end

        newMonster, monsterName = cloneFirstCandidate(candidates, 1)
    end

    if not newMonster then
        return false
    end

    local now = os.time()
    newMonster:setStorageValue(PlayerStorageKeys.influencedSpawnTime, now)
    newMonster:registerEvent("InfluencedDeath")
    newMonster:registerEvent("InfluencedDamage")

    if spawnType == "fiendish" then
        newMonster:setFiendish(true)
        newMonster:rename(string.format("%s (Fiendish)", monsterName))

        local baseHP = newMonster:getMaxHealth()
        local newHP = math.floor(baseHP * CONFIG.fiendish.hpMult)
        newMonster:setMaxHealth(newHP)
        newMonster:setHealth(newHP)
    else
        local level = math.random(1, 5)
        newMonster:setInfluenced(true)
        newMonster:setInfluencedLevel(level)
        newMonster:rename(string.format("%s (Level %d)", monsterName, level))

        local starData = CONFIG.starLevels[level]
        local baseHP = newMonster:getMaxHealth()
        local newHP = math.floor(baseHP * starData.hpMult)
        newMonster:setMaxHealth(newHP)
        newMonster:setHealth(newHP)
    end

    return true
end

local function countFlagged(ids, flag)
    local count = 0
    for _, id in ipairs(ids) do
        local monster = Monster(id)
        if monster and monster[flag](monster) then
            count = count + 1
        end
    end
    return count
end

-- Previous behaviour, kept for an engine without Game.getForgeMonsterScan.
local function legacyThink(now)
    for _, monster in ipairs(Game.getInfluencedCreatures()) do
        local spawnTime = monster:getStorageValue(PlayerStorageKeys.influencedSpawnTime)
        if spawnTime and spawnTime > 0 and (now - spawnTime) >= CONFIG.expireTime then
            monster:setInfluenced(false)
            monster:remove()
        end
    end

    for _, monster in ipairs(Game.getFiendishCreatures()) do
        local spawnTime = monster:getStorageValue(PlayerStorageKeys.influencedSpawnTime)
        if spawnTime and spawnTime > 0 and (now - spawnTime) >= CONFIG.expireTime then
            monster:setFiendish(false)
            monster:remove()
        end
    end

    if #Game.getInfluencedCreatures() < CONFIG.maxInfluenced then
        spawnForgeMonster("influenced")
    end

    if #Game.getFiendishCreatures() < CONFIG.maxFiendish then
        if math.random(1, 100) <= CONFIG.fiendish.spawnChance then
            spawnForgeMonster("fiendish")
        end
    end
    return true
end

local influencedSpawn = GlobalEvent("InfluencedSpawn")
local pendingScan
local function continueScan(cursor)
    pendingScan = nil
    local influencedIds, fiendishIds, sampleIds = Game.getForgeMonsterScan(SAMPLE_SIZE, cursor)
    if type(influencedIds) == "number" then
        pendingScan = addEvent(continueScan, 50, influencedIds)
        return true
    end
    -- Re-resolve IDs and flags after the last slice. Never schedule userdata.
    local now = os.time()
    scan.sample, scan.monsters, scan.next = sampleIds, nil, 1

    for _, id in ipairs(influencedIds) do
        local monster = Monster(id)
        local spawnTime = monster and monster:isInfluenced() and monster:getStorageValue(PlayerStorageKeys.influencedSpawnTime)
        if spawnTime and spawnTime > 0 and (now - spawnTime) >= CONFIG.expireTime then
            monster:setInfluenced(false)
            monster:remove()
        end
    end

    -- Ignore monsters removed while the scan was running.
    for _, id in ipairs(fiendishIds) do
        local monster = Monster(id)
        local spawnTime = monster and monster:isFiendish() and monster:getStorageValue(PlayerStorageKeys.influencedSpawnTime)
        if spawnTime and spawnTime > 0 and (now - spawnTime) >= CONFIG.expireTime then
            monster:setFiendish(false)
            monster:remove()
        end
    end

    -- Count only live monsters that still have the flag.
    local influencedCount = countFlagged(influencedIds, "isInfluenced")
    if influencedCount < CONFIG.maxInfluenced then
        spawnForgeMonster("influenced")
    end

    -- The influenced spawn above creates an influenced (never fiendish) monster.
    local fiendishCount = countFlagged(fiendishIds, "isFiendish")
    if fiendishCount < CONFIG.maxFiendish then
        if math.random(1, 100) <= CONFIG.fiendish.spawnChance then
            spawnForgeMonster("fiendish")
        end
    end

    scan.sample, scan.monsters = nil, nil
    return true
end
function influencedSpawn.onThink(interval)
    if pendingScan or not configManager.getBoolean(configKeys.FORGE_SYSTEM_ENABLED) then
        return true
    end
    if type(Game.getForgeMonsterScan) ~= "function" then
        return legacyThink(os.time())
    end
    return continueScan(0)
end
influencedSpawn:interval(CONFIG.spawnInterval * 1000)
influencedSpawn:register()

local influencedDamage = CreatureEvent("InfluencedDamage")
function influencedDamage.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
    if not attacker or not attacker:isMonster() then
        return primaryDamage, primaryType, secondaryDamage, secondaryType
    end

    local monster = attacker:getMonster()
    if not monster then
        return primaryDamage, primaryType, secondaryDamage, secondaryType
    end

    if monster:isFiendish() then
        primaryDamage = math.floor(primaryDamage * CONFIG.fiendish.dmgMult)
        secondaryDamage = math.floor(secondaryDamage * CONFIG.fiendish.dmgMult)
        return primaryDamage, primaryType, secondaryDamage, secondaryType
    end

    if not monster:isInfluenced() then
        return primaryDamage, primaryType, secondaryDamage, secondaryType
    end

    local level = monster:getInfluencedLevel()
    if level < 1 or level > 5 then
        return primaryDamage, primaryType, secondaryDamage, secondaryType
    end

    local starData = CONFIG.starLevels[level]
    if not starData then
        return primaryDamage, primaryType, secondaryDamage, secondaryType
    end

    primaryDamage = math.floor(primaryDamage * starData.dmgMult)
    secondaryDamage = math.floor(secondaryDamage * starData.dmgMult)

    return primaryDamage, primaryType, secondaryDamage, secondaryType
end
influencedDamage:register()

local influencedDeath = CreatureEvent("InfluencedDeath")
local function getResponsiblePlayer(attacker)
    if not attacker then return nil end
    if attacker:isPlayer() then return attacker:getPlayer() end
    local master = attacker:getMaster()
    if master and master:isPlayer() then return master:getPlayer() end
    return nil
end

function influencedDeath.onDeath(creature, corpse, killer, mostDamageKiller, lastHitUnjustified, mostDamageUnjustified)
    if not configManager.getBoolean(configKeys.FORGE_SYSTEM_ENABLED) then
        return true
    end

    if not creature or not creature:isMonster() then
        return true
    end

    local monster = creature:getMonster()
    if not monster then
        return true
    end

    local player = getResponsiblePlayer(mostDamageKiller) or getResponsiblePlayer(killer)

    if not player then
        return true
    end

    if monster:isFiendish() then
        local dustAmount = math.random(CONFIG.fiendish.dustMin, CONFIG.fiendish.dustMax)
        local credited = player:addForgeDust(dustAmount, true)
        if type(credited) == "number" and credited > 0 then
            player:sendTextMessage(MESSAGE_INFO_DESCR, string.format("You killed a Fiendish monster and received %d Dust!", credited))
        elseif credited ~= 0 then
            print(string.format("[ForgeDust] Could not credit Fiendish reward to player %d.", player:getGuid()))
        end

        local baseExp = monster:getType():experience()
        if baseExp > 0 then
            local extraExp = math.floor(baseExp * (CONFIG.fiendish.expMult - 1))
            if extraExp > 0 then
                player:addExperience(extraExp, true)
                player:sendTextMessage(MESSAGE_EXPERIENCE, string.format("You gained %d extra experience points from the Fiendish monster.", extraExp))
            end
        end
        return true
    end

    if not monster:isInfluenced() then
        return true
    end

    if not isCommonForgeMonster(monster) then
        return true
    end

    local level = monster:getInfluencedLevel()
    if level < 1 or level > 5 then
        level = 1
    end

    local starData = CONFIG.starLevels[level]
    local chance = starData.chanceMult or 100
    if math.random(1, 10000) <= (chance * 100) then
        local sliverAmount = math.random(starData.sliverMin, starData.sliverMax)
        if corpse and corpse:isContainer() then
            if not corpse:addItem(CONFIG.sliverItemId, sliverAmount) then
                print(string.format("[ForgeDust] Could not add %d Sliver to corpse of %s.", sliverAmount, monster:getName()))
            end
        end
    end
    return true
end
influencedDeath:register()

local influencedLogin = CreatureEvent("InfluencedLogin")
function influencedLogin.onLogin(player)
    player:registerEvent("InfluencedDamage")
    return true
end
influencedLogin:register()
