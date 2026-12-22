// Copyright 2023 The Forgotten Server Authors. All rights reserved.
// Use of this source code is governed by the GPL-2.0 License that can be found in the LICENSE file.

#include "otpch.h"

#include "server_bot_manager.h"

#include "game.h"
#include "tools.h"

extern Game g_game;

namespace {
constexpr int64_t botRecoveryCooldown = 1000;

struct BotRestoreAmount {
	int32_t health = 0;
	int32_t mana = 0;
};

int32_t botRandomHeal(double low, double high)
{
	const auto bounded = [](double value) {
		return static_cast<int32_t>(std::clamp(value, 0.0, static_cast<double>(INT32_MAX)));
	};
	return uniform_random(bounded(low), bounded(high));
}

BotRestoreAmount botSpellRestore(const Player& bot, std::string_view words)
{
	const double level = bot.getLevel();
	const double magic = bot.getMagicLevel();
	if (words == "exura vita") {
		return {botRandomHeal(level / 5 + magic * 6.8 + 42, level / 5 + magic * 12.9 + 90), -160};
	}
	if (words == "exura gran san" || words == "exura gran tio") {
		const double factor = words == "exura gran san" ? 1.25 : 250.0 / 220;
		return {botRandomHeal((level * 0.2 + magic * 12 + 75) * factor,
		                      (level * 0.2 + magic * 20 + 125) * factor), -210};
	}
	if (words == "exura med ico") {
		const double base = level * 0.4 + bot.getSkillLevel(SKILL_SHIELD) * 2.5 + 225;
		return {botRandomHeal(base + magic * 8.0, base + magic * 15.9), -135};
	}
	if (words == "exura ico") {
		const double base = level * 0.2 + bot.getSkillLevel(SKILL_SHIELD) + 70;
		return {botRandomHeal(base + magic * 4.0, base + magic * 7.95), -60};
	}
	return {};
}

BotRestoreAmount botPotionRestore(const Player& bot, uint16_t itemId)
{
	BotRestoreAmount amount;
	switch (itemId) {
		case 23373:
			amount.mana = uniform_random(450, 550);
			break;
		case 23374:
			amount.health = uniform_random(450, 550);
			amount.mana = uniform_random(200, 250);
			break;
		case 23375:
			amount.health = uniform_random(900, 1050);
			break;
		default:
			return amount;
	}
	const auto bonus = bot.getLevel() / 2;
	const auto scaled = [&bot, bonus](int32_t value) {
		if (value == 0) {
			return 0;
		}
		const auto total = value + static_cast<int64_t>(bonus);
		const auto result = bot.hasTopVocationBonus() ? total * 105 / 100 : total;
		return static_cast<int32_t>(std::min<int64_t>(result, INT32_MAX));
	};
	return {scaled(amount.health), scaled(amount.mana)};
}
} // namespace

bool ServerBotManager::needsRetreatPolicy(const Player& bot, const Session& session) const
{
	if (session.combat.retreating ||
	    100 * static_cast<int64_t>(bot.getHealth()) / std::max(1, bot.getMaxHealth()) <= healthRetreatPercent) {
		return true;
	}
	if (!bot.getVocation() ||
	    100 * static_cast<int64_t>(bot.getMana()) / std::max<uint32_t>(1, bot.getMaxMana()) > manaRetreatPercent) {
		return false;
	}
	const auto profile = combatProfiles->find(bot.getVocation()->getBaseVocationId());
	return profile != combatProfiles->end() && profile->second.mageManaRetreat;
}

void ServerBotManager::recover(Player& bot, const Session& session, int64_t now)
{
	const auto profiles = combatProfiles;
	if (!bot.getVocation() || (bot.getHealth() >= bot.getMaxHealth() && bot.getMana() >= bot.getMaxMana())) {
		return;
	}
	const auto profile = profiles->find(bot.getVocation()->getBaseVocationId());
	if (profile == profiles->end()) {
		return;
	}
	const auto botId = bot.getID();
	const auto generation = session.generation;
	for (const auto& action : profile->second.recovery) {
		auto active = sessions.find(botId);
		if (active == sessions.end() || active->second.generation != generation || bot.isDead()) {
			return;
		}
		const auto& combat = active->second.combat;
		const bool potion = action.itemId != 0;
		const int64_t health = 100 * static_cast<int64_t>(bot.getHealth()) / std::max(1, bot.getMaxHealth());
		const int64_t mana = 100 * static_cast<int64_t>(bot.getMana()) / std::max<uint32_t>(1, bot.getMaxMana());
		if (now < (potion ? combat.nextPotionAt : combat.nextRecoverySpellAt) ||
		    bot.getLevel() < action.minimumLevel ||
		    (action.restoresHealth ? health : mana) > action.belowPercent ||
		    (potion && action.restoresHealth && health > 45 &&
		     now - combat.lastHealingSpellAt < botRecoveryCooldown)) {
			continue;
		}
		const auto amount = potion ? botPotionRestore(bot, action.itemId) : botSpellRestore(bot, action.words);
		if ((amount.health <= 0 && amount.mana <= 0) ||
		    !g_game.playerRestoreServerControlledBot(&bot, amount.health, amount.mana, CONST_ME_MAGIC_BLUE)) {
			continue;
		}
		active = sessions.find(botId);
		if (active == sessions.end() || active->second.generation != generation) {
			return;
		}
		auto& updated = active->second.combat;
		if (potion) {
			updated.nextPotionAt = now + botRecoveryCooldown;
			++metrics.potionUses;
		} else {
			updated.nextRecoverySpellAt = now + botRecoveryCooldown;
			if (action.restoresHealth) {
				updated.lastHealingSpellAt = now;
			}
		}
	}
}

bool ServerBotManager::useVirtualPotion(Player& bot, uint16_t itemId)
{
 const auto now = OTSYS_TIME();
 auto session = sessions.find(bot.getID());
 if (session==sessions.end() || !bot.getVocation() || bot.isDead() || now<session->second.combat.nextPotionAt) return false;
 const auto profiles = combatProfiles;
 const auto profile = profiles->find(bot.getVocation()->getBaseVocationId());
 if (profile==profiles->end() || std::none_of(profile->second.recovery.begin(),profile->second.recovery.end(),[&](const auto& a){return a.itemId==itemId && bot.getLevel()>=a.minimumLevel;})) return false;
 const auto amount = botPotionRestore(bot,itemId);
 const auto generation = session->second.generation;
 if ((amount.health<=0 && amount.mana<=0) || !g_game.playerRestoreServerControlledBot(&bot,amount.health,amount.mana,CONST_ME_MAGIC_BLUE)) return false;
 session = sessions.find(bot.getID());
 if (session!=sessions.end() && session->second.generation==generation) session->second.combat.nextPotionAt=now+botRecoveryCooldown;
 ++metrics.potionUses;
 return true;
}

bool ServerBotManager::maintainManaShield(Player& bot)
{
	auto session = sessions.find(bot.getID());
	if (session == sessions.end() || !bot.getVocation() || bot.hasCondition(CONDITION_MANASHIELD)) {
		return false;
	}
	const auto profiles = combatProfiles;
	const auto profile = profiles->find(bot.getVocation()->getBaseVocationId());
	const auto now = OTSYS_TIME();
	if (profile == profiles->end() || !profile->second.manaShield || now < session->second.combat.nextManaShieldAt) {
		return false;
	}
	session->second.combat.nextManaShieldAt = now + 2000;
	return g_game.playerCastServerControlledSpell(&bot, "utamo vita");
}
