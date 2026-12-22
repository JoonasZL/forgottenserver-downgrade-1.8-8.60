// Copyright 2023 The Forgotten Server Authors. All rights reserved.
// Use of this source code is governed by the GPL-2.0 License that can be found in the LICENSE file.

#include "otpch.h"

#include "server_bot_manager.h"

#include "game.h"
#include "scriptmanager.h"
#include "server_bot_spell_scope.h"
#include "server_bot_timing.h"
#include "spells.h"
#include "tools.h"

extern Game g_game;

namespace {
bool castBotOffense(Player& bot, const Creature& target, const ServerBotManager::Attack& action)
{
	if (!g_spells || action.words.empty() || bot.getZone() == ZONE_PROTECTION) {
		return false;
	}
	auto* instant = g_spells->getExactInstantSpell(action.words);
	if (!instant || instant->getHasParam()) {
		return false;
	}
	const Spell& spell = *instant;
	const auto secondary = spell.getSecondaryGroup();
	if (!spell.isEnabled() || !spell.getAggressive() || spell.getGroup() != SPELLGROUP_ATTACK ||
	    !spell.hasVocationSpellMap(bot.getVocationId()) || bot.getLevel() < spell.getLevel() ||
	    bot.getMagicLevel() < spell.getMagicLevel() || bot.getMana() < spell.getManaCost(&bot) ||
	    bot.hasCondition(CONDITION_SPELLCOOLDOWN, spell.getId()) ||
	    (secondary != SPELLGROUP_NONE && bot.hasCondition(CONDITION_SPELLGROUPCOOLDOWN, secondary))) {
		return false;
	}
	const auto aim = target.getPosition();
	const auto range = spell.getRange();
	if ((range > 0 && !bot.getPosition().isInRange(aim, range, range, 0)) ||
	    (action.radius && !bot.getPosition().isInRange(aim, action.radius, action.radius, 0))) {
		return false;
	}
	// playerSaySpell also reports handled failures. Use the actual cast result,
	// and give position-based barrages the current target tile, not our feet.
	std::string param;
	{
		ServerBotSpellScope scope(bot.getID(), spell);
		if (!instant->playerCastInstant(&bot, param, false, instant->getNeedPosition() ? aim : Position{})) {
			return false;
		}
	}
	if (!bot.isRemoved() && !bot.isDead()) {
		g_game.internalCreatureSay(&bot, TALKTYPE_SAY, action.words, false, nullptr, nullptr, false, true);
	}
	return true;
}
} // namespace

void ServerBotManager::setCombatState(uint32_t playerId, Route route, bool allowRetaliation, bool retreating,
                                      uint32_t retaliationTarget, bool navigationPaused)
{
	const auto session = sessions.find(playerId);
	if (session == sessions.end()) {
		return;
	}
	auto& combat = session->second.combat;
	combat.route = route;
	combat.allowRetaliation = allowRetaliation;
	combat.retreating = retreating;
	combat.navigationPaused = navigationPaused;
	combat.retaliationTarget = retaliationTarget;
	if (retreating) {
		combat.nextAttackAt = OTSYS_TIME() + 1200;
	}
	if (const auto bot = g_game.getPlayerByID(playerId)) {
		refreshAttackDeadline(*bot, session->second, OTSYS_TIME());
	}
	arm();
}

void ServerBotManager::resetCombatCooldowns(uint32_t playerId)
{
	if (const auto session = sessions.find(playerId); session != sessions.end()) {
		auto& combat = session->second.combat;
		combat.nextAttackAt = 0;
		combat.nextPotionAt = 0;
		combat.nextRecoverySpellAt = 0;
	}
}

void ServerBotManager::refreshAttackDeadline(const Player& bot, Session& session, int64_t now, int64_t additionalDelay)
{
	auto& deadline = session.deadlines[static_cast<size_t>(Work::Attack)];
	const auto& combat = session.combat;
	const bool canAttack = !bot.isDead() && combat.route != Route::None && !combat.retreating &&
	                       bot.getAttackedCreatureShared();
	if (deadline >= 0 && !canAttack) {
		jobs.erase(Job{deadline, Work::Attack, bot.getID()});
		deadline = -1;
	} else if (deadline < 0 && canAttack) {
		deadline = std::max(now + 200 + additionalDelay, combat.nextAttackAt);
		jobs.emplace(Job{deadline, Work::Attack, bot.getID()});
	}
}

void ServerBotManager::attack(Player& bot, Session& session, int64_t now)
{
	const CombatState state = session.combat;
	if (state.retreating || state.route == Route::None || now < state.nextAttackAt) {
		return;
	}
	const auto target = bot.getAttackedCreatureShared();
	if (!target || !bot.getVocation()) {
		return;
	}
	const bool nearby = bot.getPosition().isInRange(target->getPosition(), 8, 6, 0);
	const bool monster = nearby && validMonsterTarget(bot, target.get());
	if (!monster) {
		if (!validPlayerTarget(bot, target.get())) {
			return;
		}
		if (state.route == Route::Pvp) {
			if (!nearby) {
				return;
			}
		} else if (!state.allowRetaliation ||
		           (target->getID() != state.retaliationTarget &&
		            target != bot.getRecentServerBotPlayerAttacker(10'000))) {
			return;
		}
	}

	if (bot.hasCondition(CONDITION_SPELLGROUPCOOLDOWN, SPELLGROUP_ATTACK)) {
		session.combat.nextAttackAt = now + 250;
		return;
	}
	if (!g_game.map.isSightClear(bot.getPosition(), target->getPosition(), true, bot.getInstanceID())) {
		session.combat.nextAttackAt = now + 500;
		return;
	}

	// Keep the profile valid if an action reloads the policy or removes the bot.
	const auto profiles = combatProfiles;
	const auto profile = profiles->find(bot.getVocation()->getBaseVocationId());
	if (profile == profiles->end() || profile->second.attacks.empty()) {
		return;
	}
	const auto& actions = profile->second.attacks;
	const auto generation = session.generation;
	const auto botId = bot.getID();
	const auto vocation = profile->first;
	// The Lua loader admits at most 32 actions. Draw without replacement,
	// including the existing rune option. No allocations or timers per cast.
	std::array<uint8_t, 32> choices;
	size_t remaining = 0;
	for (size_t i = 0; i < actions.size() && i < choices.size(); ++i) {
		if (bot.getLevel() >= actions[i].minimumLevel) {
			choices[remaining++] = static_cast<uint8_t>(i);
		}
	}
	while (remaining) {
		const auto pick = uniform_random(0, static_cast<int32_t>(remaining) - 1);
		const auto index = choices[pick];
		choices[pick] = choices[--remaining];
		const auto& action = actions[index];
		auto active = sessions.find(botId);
		if (active == sessions.end() || active->second.generation != generation ||
		    bot.isRemoved() || bot.isDead() || !bot.isServerControlled() || target->isRemoved() ||
		    target->isDead() || bot.getAttackedCreatureShared() != target || active->second.combat.retreating) {
			return;
		}
		const bool used = action.itemId != 0
		    ? g_game.playerUseServerControlledItemOnTarget(&bot, action.itemId, target.get())
		    : castBotOffense(bot, *target, action);
		if (used) {
			active = sessions.find(botId);
			if (active != sessions.end() && active->second.generation == generation) {
				active->second.combat.nextAttackAt = ServerBotTiming::now() + action.cooldownMs;
				if (!action.itemId && vocation < metrics.casts.size()) {
					++metrics.casts[vocation];
					metrics.spellMasks[vocation] |= uint32_t{1} << index;
				}
			}
			return;
		}
	}
	if (auto active = sessions.find(botId); active != sessions.end() && active->second.generation == generation) {
		active->second.combat.nextAttackAt = now + 250;
	}
}
