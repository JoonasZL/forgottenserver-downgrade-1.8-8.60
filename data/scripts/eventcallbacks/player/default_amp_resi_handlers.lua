-- Damage math is handled in src/game.cpp, so runes, spells and weapons all
-- use the same path. The callbacks below stay as no-ops to avoid applying
-- amplification/resilience twice if they are registered on a player.

local function applyAmplification(attacker, damage, combatType)
    if not attacker or damage <= 0 then
        return damage
    end

    local bonus = AMP_RESI.getDamageBonusPercent(attacker, combatType)
    if bonus <= 0 then
        return damage
    end

    return math.floor(damage * (1 + (bonus / 100)))
end

local function applyResilience(target, damage, combatType)
    if not target or damage <= 0 then
        return damage
    end

    local reduce = AMP_RESI.getDefenseReductionPercent(target, combatType)
    if reduce <= 0 then
        return damage
    end

    return math.floor(damage * math.max(0, 1 - (reduce / 100)))
end

local ampResiDamageHealth = CreatureEvent("AmpResi_DmgHP")

function ampResiDamageHealth.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
    return primaryDamage, primaryType, secondaryDamage, secondaryType
end

ampResiDamageHealth:register()

local ampResiDamageMana = CreatureEvent("AmpResi_DmgMP")

function ampResiDamageMana.onManaChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
    return primaryDamage, primaryType, secondaryDamage, secondaryType
end

ampResiDamageMana:register()

local ampResiDefenseHealth = CreatureEvent("AmpResi_DefHP")

function ampResiDefenseHealth.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
    return primaryDamage, primaryType, secondaryDamage, secondaryType
end

ampResiDefenseHealth:register()

local ampResiDefenseMana = CreatureEvent("AmpResi_DefMP")

function ampResiDefenseMana.onManaChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
    return primaryDamage, primaryType, secondaryDamage, secondaryType
end

ampResiDefenseMana:register()

local ampResiLogin = CreatureEvent("AmpResi_Login")

function ampResiLogin.onLogin(player)
    player:registerEvent("AmpResi_DmgHP")
    player:registerEvent("AmpResi_DmgMP")
    player:registerEvent("AmpResi_DefHP")
    player:registerEvent("AmpResi_DefMP")
    player:registerEvent("AmpResi_PrepareDeath")
    player:registerEvent("AmpResi_Death")
    player:registerEvent("AmpResi_Logout")
    return true
end

ampResiLogin:register()

local ampResiLogout = CreatureEvent("AmpResi_Logout")

function ampResiLogout.onLogout(player)
    if AMP_RESI.RESETS_ON_DISCONNECT then
        AMP_RESI.clearAll(player)
    end
    return true
end

ampResiLogout:register()

local ampResiPrepareDeath = CreatureEvent("AmpResi_PrepareDeath")

function ampResiPrepareDeath.onPrepareDeath(creature, killer)
    if creature and creature:isPlayer() and AMP_RESI.RESETS_ON_DEATH then
        AMP_RESI.clearAll(creature)
    end
    return true
end

ampResiPrepareDeath:register()

local ampResiDeath = CreatureEvent("AmpResi_Death")

function ampResiDeath.onDeath(creature, corpse, killer, mostDamageKiller, unjustified, mostDamageUnjustified)
    if creature and creature:isPlayer() and AMP_RESI.RESETS_ON_DEATH then
        AMP_RESI.clearAll(creature)
    end
    return true
end

ampResiDeath:register()
