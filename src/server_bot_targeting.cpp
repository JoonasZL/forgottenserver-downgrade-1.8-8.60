// Copyright 2023 The Forgotten Server Authors. All rights reserved.
// Use of this source code is governed by the GPL-2.0 License that can be found in the LICENSE file.

#include "otpch.h"

#include "server_bot_manager.h"

#include "combat.h"
#include "game.h"
#include "instance_utils.h"
#include "tools.h"

#include <tuple>

extern Game g_game;

namespace {
constexpr int32_t botVisionX = 8;
constexpr int32_t botVisionY = 6;
constexpr size_t maxRejectedTargets = 128;

uint32_t botGuildId(const Player& player)
{
	const auto guild = player.getGuild();
	return guild ? guild->getId() : 0;
}

int64_t botTargetHealth(const Creature& target)
{
	return static_cast<int64_t>(target.getHealth()) * 100 / std::max(1, target.getMaxHealth());
}

int32_t botTargetDistance(const Position& from, const Position& to)
{
	return std::max(from.getDistanceX(to), from.getDistanceY(to));
}
} // namespace

bool ServerBotManager::targetOnCooldown(uint32_t playerId, uint32_t targetId) const
{
	const auto session = sessions.find(playerId);
	if (session == sessions.end()) {
		return false;
	}
	const auto expiry = session->second.targetCooldowns.find(targetId);
	return expiry != session->second.targetCooldowns.end() && expiry->second > OTSYS_TIME();
}

void ServerBotManager::setTargetCooldown(uint32_t playerId, uint32_t targetId, uint32_t milliseconds)
{
	const auto session = sessions.find(playerId);
	if (session == sessions.end() || targetId == 0) {
		return;
	}
	auto& cooldowns = session->second.targetCooldowns;
	if (cooldowns.size() >= maxRejectedTargets && !cooldowns.contains(targetId)) {
		const auto oldest = std::ranges::min_element(cooldowns, {}, [](const auto& item) { return item.second; });
		cooldowns.erase(oldest);
	}
	cooldowns.insert_or_assign(targetId, OTSYS_TIME() + milliseconds);
}

void ServerBotManager::clearTargetCooldowns(uint32_t playerId)
{
	if (auto session = sessions.find(playerId); session != sessions.end()) {
		session->second.targetCooldowns.clear();
	}
}

bool ServerBotManager::validPlayerTarget(const Player& bot, const Creature* candidate)
{
	if (!candidate || candidate == &bot || candidate->isRemoved() || candidate->isDead() ||
	    !bot.canSeeCreature(candidate)) {
		return false;
	}
	const auto* target = candidate->getPlayer();
	if (!target || !target->getGroup() || !InstanceUtils::canInteract(&bot, target) ||
	    !target->isAttackable() || bot.isPartner(target) ||
	    (!target->isServerControlled() && (target->isAccessPlayer() || target->isInGhostMode() ||
	     target->getProtectionTime() > 0 || Combat::isProtected(&bot, target)))) {
		return false;
	}
	const auto guild = botGuildId(bot);
	if (guild != 0 && guild == botGuildId(*target)) {
		return false;
	}
	const auto* originTile = bot.getTile();
	const auto* targetTile = target->getTile();
	return originTile && targetTile && g_game.getWorldType() != WORLD_TYPE_NO_PVP &&
	       !originTile->hasFlag(TILESTATE_PROTECTIONZONE) && !targetTile->hasFlag(TILESTATE_PROTECTIONZONE) &&
	       !originTile->hasFlag(TILESTATE_NOPVPZONE) && !targetTile->hasFlag(TILESTATE_NOPVPZONE);
}

bool ServerBotManager::validMonsterTarget(const Player& bot, const Creature* candidate)
{
	if (!candidate || !candidate->getMonster() || candidate->isRemoved() || candidate->isDead() ||
	    candidate->getMaster() || !bot.canSeeCreature(candidate)) {
		return false;
	}
	const auto* tile = candidate->getTile();
	return tile && !tile->hasFlag(TILESTATE_PROTECTIONZONE);
}

ServerBotManager::PvpChoices ServerBotManager::choosePvpTargets(const Player& bot, bool includeOpponent) const
{
	const auto origin = bot.getPosition();
	const auto guild = botGuildId(bot);
	const auto retaliator = includeOpponent ? bot.getRecentServerBotPlayerAttacker(10'000) : nullptr;
	const auto current = bot.getAttackedCreatureShared();
	const auto id = bot.getID();

	auto local = nearbyCreatures(bot);
	PvpChoices result;
	int64_t bestScore = std::numeric_limits<int64_t>::min();
	struct Vote {
		std::shared_ptr<Player> player;
		int count = 0;
	};
	std::map<uint32_t, Vote> votes;
	// Reuse the same local snapshot. A player's duel is not a focus order
	// for every other guildless bot on screen.
	struct Duel {
		std::shared_ptr<Player> player;
		unsigned attackers = 0;
	};
	std::map<uint32_t, Duel> duels;
	for (const auto& spectator : local.players()) {
		const auto candidate = std::static_pointer_cast<Player>(spectator);
		if (!candidate->isServerControlled()) {
			if (validPlayerTarget(bot, candidate.get()) && !targetOnCooldown(id, candidate->getID())) {
				duels[candidate->getID()].player = candidate;
			}
			continue;
		}
		const auto target = candidate->getAttackedCreatureShared();
		if (candidate.get() != &bot && target && target->getPlayer() && !target->getPlayer()->isServerControlled() &&
		    !candidate->isDead() && !candidate->isRemoved() && InstanceUtils::canInteract(&bot, candidate.get())) {
			++duels[target->getID()].attackers;
		}
		// Guilded bots assist their teammates. A guildless bot remains a rival
		// to everybody, but opportunistically chooses an already pressured foe.
		if (!candidate->isDead() && !candidate->isRemoved() && bot.canSeeCreature(candidate.get()) &&
		    (guild == 0 || guild == botGuildId(*candidate))) {
			if (target && target->getPlayer() && target->getPlayer()->isServerControlled() &&
			    validPlayerTarget(bot, target.get()) &&
			    origin.isInRange(target->getPosition(), botVisionX, botVisionY, 0) &&
			    !targetOnCooldown(id, target->getID())) {
				auto& vote = votes.try_emplace(target->getID(), Vote{std::static_pointer_cast<Player>(target)}).first->second;
				++vote.count;
				++result.votingAllies;
			}
		}
		if (includeOpponent && validPlayerTarget(bot, candidate.get()) && !targetOnCooldown(id, candidate->getID())) {
			const int64_t score = (100 - botTargetHealth(*candidate)) * 7 -
			                      botTargetDistance(origin, candidate->getPosition()) * 80 +
			                      (candidate == retaliator ? 450 : 0) + (candidate == current ? 250 : 0);
			if (!result.opponent || score > bestScore ||
			    (score == bestScore && candidate->getID() < result.opponent->getID())) {
				result.opponent = candidate;
				bestScore = score;
			}
		}
	}

	const auto recordVote = [&] {
		if (const auto it = sessions.find(id); it != sessions.end()) {
			it->second.lastVoteAt = result.votingAllies >= 2 ? OTSYS_TIME() : 0;
			it->second.lastFocusId = result.focus ? result.focus->getID() : 0;
		}
	};
	// Give an eligible player priority even when the bot already has a
	// monster or group target. Limit initiators, but allow self-defense.
	if (!duels.empty()) {
		const auto recent = includeOpponent ? retaliator : bot.getRecentServerBotPlayerAttacker(10'000);
		int bestDuel = -1;
		for (const auto& [_, duel] : duels) {
			const auto& human = duel.player;
			if (!human) continue;
			const bool defending = human == recent || human->getAttackedCreatureShared().get() == &bot;
			if (!defending && duel.attackers >= 2) continue;
			const int score = 10 - botTargetDistance(origin, human->getPosition()) +
			                  (defending ? 40 : 0) + (human == current ? 16 : 0) -
			                  static_cast<int>(std::min(duel.attackers, 1u)) * 2;
			if (score > bestDuel) {
				bestDuel = score;
				result.focus = human;
			}
		}
		if (result.focus) {
			recordVote();
			return result;
		}
	}

	// Shared tie-break, including the bot's own vote, prevents target swapping chains.
	int bestCount = 0;
	for (const auto& entry : votes) {
		const auto& vote = entry.second;
		const auto ordering = [](const Player& player) {
			return std::tuple{botTargetHealth(player), player.getLevel(), player.getID()};
		};
		if (!result.focus || vote.count > bestCount ||
		    (vote.count == bestCount && ordering(*vote.player) < ordering(*result.focus))) {
			result.focus = vote.player;
			bestCount = vote.count;
			result.focusVotes = static_cast<uint32_t>(bestCount);
		}
	}
	recordVote();
	return result;
}

std::shared_ptr<Creature> ServerBotManager::chooseMonsterTarget(const Player& bot) const
{
	auto local = nearbyCreatures(bot);
	const auto origin = bot.getPosition();
	std::shared_ptr<Creature> bestTarget;
	int64_t bestScore = std::numeric_limits<int64_t>::min();
	for (const auto& creature : local.monsters()) {
		if (!validMonsterTarget(bot, creature.get()) || targetOnCooldown(bot.getID(), creature->getID())) {
			continue;
		}
		const auto score = 300 - botTargetDistance(origin, creature->getPosition()) * 15 - botTargetHealth(*creature);
		if (score > bestScore) {
			bestTarget = creature;
			bestScore = score;
		}
	}
	return bestTarget;
}

std::pair<uint32_t, uint32_t> ServerBotManager::nearbyCombatState(const Player& bot) const
{
 auto local = nearbyCreatures(bot);
 uint32_t enemies = 0, wounded = 0;
 const auto guild = botGuildId(bot);
 for (const auto& creature : local) {
  if (validPlayerTarget(bot, creature.get()) || validMonsterTarget(bot, creature.get())) ++enemies;
  else if (const auto* ally = creature->getPlayer(); ally && ally != &bot && guild != 0 &&
           guild == botGuildId(*ally) && !ally->isRemoved() && !ally->isDead() &&
           InstanceUtils::canInteract(&bot, ally) && botTargetHealth(*ally) <= 65) ++wounded;
 }
 return {enemies, wounded};
}

uint32_t ServerBotManager::countPlayerThreats(const Player& bot, const Position& center, uint8_t radius) const
{
 ++metrics.perceptionQueries;
 SpectatorVec local;
 g_game.map.getSpectators(local, center, false, true, radius, radius, radius, radius);
 uint32_t count = 0;
 for (const auto& creature : local.players()) if (validPlayerTarget(bot, creature.get())) ++count;
 return count;
}

SpectatorVec ServerBotManager::nearbyCreatures(const Player& bot) const
{
 SpectatorVec local;
 const auto origin = bot.getPosition();
 const auto instance = bot.getInstanceID();
 const auto now = OTSYS_TIME();
 const auto session = sessions.find(bot.getID());
 if (session != sessions.end()) {
  auto& cache = session->second.perception;
  if (cache.expiresAt > now && cache.origin == origin && cache.instanceId == instance) {
   ++metrics.perceptionHits;
   for (size_t i = 0; i < cache.count; ++i) {
    auto creature = g_game.getCreatureByIDShared(cache.ids[i]);
    if (creature && !creature->isRemoved() &&
        origin.isInRange(creature->getPosition(), botVisionX, botVisionY, 0))
     local.emplace_back(std::move(creature));
   }
   local.partitionByType();
   return local;
  }
 }
 ++metrics.perceptionQueries;
 g_game.map.getSpectators(local, origin, false, false, botVisionX, botVisionX, botVisionY, botVisionY);
 if (session != sessions.end()) {
  auto& cache = session->second.perception;
  cache.count = 0;
  cache.expiresAt = 0;
  // Overflow uses the complete uncached result. No creature is silently lost
  // and the per-session storage never expands beyond its fixed ID array.
  if (local.size() <= cache.ids.size()) {
   for (const auto& creature : local) cache.ids[cache.count++] = creature->getID();
   cache.origin = origin;
   cache.instanceId = instance;
   cache.expiresAt = now + 100;
  } else ++metrics.perceptionOverflow;
 }
 return local;
}
