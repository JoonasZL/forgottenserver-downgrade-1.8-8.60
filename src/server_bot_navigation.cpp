// Copyright 2023 The Forgotten Server Authors. All rights reserved.
// Use of this source code is governed by the GPL-2.0 License that can be found in the LICENSE file.

#include "otpch.h"

#include "server_bot_manager.h"

#include "game.h"
#include "instance_utils.h"
#include "scriptmanager.h"
#include "spells.h"
#include "tools.h"

extern Game g_game;

ServerBotManager::WalkResult ServerBotManager::walkTo(Player& bot, const Position& destination,
                                                       int32_t maxSearchDistance, bool enterDestination, bool replacePath)
{
	if (!bot.isServerControlled() || bot.isRemoved()) {
		return {};
	}
	if (replacePath) {
		bot.stopWalk();
	}
	const Position origin = bot.getPosition();
	if (origin == destination) {
		return {true, false};
	}
	if (origin.z != destination.z) {
		return {};
	}
	if (bot.hasAutoWalk() && !replacePath) {
		return {true, false};
	}

	if (enterDestination && origin.isInRange(destination, 1, 1, 0)) {
		const Direction direction = getDirectionTo(origin, destination, true);
		const Tile* tile = g_game.map.getTile(destination);
		if (!tile || direction > DIRECTION_LAST) {
			return {};
		}
		if (tile->queryAdd(0, bot, 1, FLAG_IGNOREFIELDDAMAGE) != RETURNVALUE_NOERROR) {
			return {false, tile->getCreatureCount() > 0, destination};
		}
		bot.startAutoWalk(direction);
		return {true, false};
	}

	FindPathParams params;
	// A stair or hole changes floors when entered. Approach its edge first.
	params.minTargetDist = enterDestination ? 1 : 0;
	params.maxTargetDist = 1;
	params.fullPathSearch = true;
	params.clearSight = false;
	params.maxSearchDist = maxSearchDistance;
	std::vector<Direction> directions;
	++g_serverBotManager.metrics.walkPathSearches;
	if (!bot.getPathTo(destination, directions, params)) {
		params.ignoreCreatures = true;
		directions.clear();
		++g_serverBotManager.metrics.walkPathSearches;
		const bool reachable = bot.getPathTo(destination, directions, params);
  if (reachable && !directions.empty()) {
   const Position next = getNextPosition(directions.back(),origin);
   const Tile* nextTile = g_game.map.getTile(next);
   if (nextTile && nextTile->queryAdd(0,bot,1,0) == RETURNVALUE_NOERROR) {
    bot.startAutoWalk(directions.back());
    return {true,false};
   }
  }
		return {false, reachable, reachable && !directions.empty() ? std::optional<Position>(getNextPosition(directions.back(),origin)) : std::nullopt};
	}
	if (!directions.empty()) {
		g_game.playerAutoWalk(bot.getID(), directions);
	}
	return {true, false};
}

ServerBotManager::WalkResult ServerBotManager::walkWithIntent(Player& bot, std::string_view purpose,
                                                               const Position& destination, bool enterDestination)
{
	const auto id = bot.getID();
	auto session = sessions.find(id);
	if (session == sessions.end()) {
		return {};
	}
	const auto generation = session->second.generation;
	auto& intent = session->second.walkIntent;
	const Position origin = bot.getPosition();
	const auto now = OTSYS_TIME();
	const bool changed = !intent || intent->purpose != purpose || intent->destination != destination ||
	                     intent->enterDestination != enterDestination;
	if (changed) {
		intent = WalkIntent{std::string(purpose), destination, origin, enterDestination, 0, {}};
	} else if (origin == intent->lastOrigin && now < intent->retryAt) {
		++metrics.walkRetriesSkipped;
		const auto cached = intent->lastResult;
		if (cached.temporarilyBlocked && cached.blockedStep) pushRetreatBlocker(bot,*cached.blockedStep,destination,now);
		return cached;
	}

	++metrics.walkAttempts;
	if (intent && origin != intent->lastOrigin) intent->failures = 0;
	const auto result = walkTo(bot, destination, 50, enterDestination, changed);
	if (!result.started) ++metrics.walkFailures;
	session = sessions.find(id);
	if (session != sessions.end() && session->second.generation == generation) {
		if (auto& updated = session->second.walkIntent;
		    updated && updated->purpose == purpose && updated->destination == destination &&
		    updated->enterDestination == enterDestination) {
			updated->lastOrigin = origin;
			updated->lastResult = result;
			if (result.started) {
				updated->failures = 0;
				updated->retryAt = 0;
			} else {
				updated->failures = std::min<uint8_t>(updated->failures + 1, 5);
				const int64_t base = result.temporarilyBlocked ? 200 : 450;
				updated->retryAt = now + std::min<int64_t>(result.temporarilyBlocked ? 800 : 4000, base * (1LL << (updated->failures - 1)));
			}
		}
	}
	if (result.temporarilyBlocked && result.blockedStep) pushRetreatBlocker(bot,*result.blockedStep,destination,now);
	return result;
}

void ServerBotManager::clearWalkIntent(uint32_t playerId)
{
	if (auto session = sessions.find(playerId); session != sessions.end()) {
		session->second.walkIntent.reset();
		session->second.pathCache.clear();
	}
}

bool ServerBotManager::canReachTarget(const Player& bot, const Creature* target)
{
 ++metrics.pathRequests;
 if (!bot.isServerControlled() || !target || target->isRemoved() || target->isDead() ||
     !InstanceUtils::canInteract(&bot, target) || bot.getPosition().z != target->getPosition().z) return false;
 const auto& origin = bot.getPosition();
 const auto& destination = target->getPosition();
 bool inAttackRange = origin.isInRange(destination, 1, 1, 0);
 if (const auto* weapon = bot.getWeapon(true); weapon &&
     (weapon->getWeaponType() == WEAPON_DISTANCE || weapon->getWeaponType() == WEAPON_WAND)) {
  const auto range = weapon->getShootRange();
  inAttackRange = inAttackRange || (range > 1 && origin.isInRange(destination, range, range, 0));
 }
 const auto profiles = combatProfiles;
 if (!inAttackRange && profiles && g_spells && bot.getVocation()) {
  if (const auto profile = profiles->find(bot.getVocation()->getBaseVocationId()); profile != profiles->end()) {
   for (const auto& action : profile->second.attacks) {
    if (action.itemId == 0 || bot.getLevel() < action.minimumLevel) continue;
    if (const auto* rune = g_spells->getRuneSpell(action.itemId)) {
     const auto range = rune->getRange();
     const auto rangeX = range < 0 ? Map::maxClientViewportX - 1 : range;
     const auto rangeY = range < 0 ? Map::maxClientViewportY - 1 : range;
     if (origin.isInRange(destination, rangeX, rangeY, 0)) { inAttackRange = true; break; }
    }
   }
  }
 }
 // Ranged bots can already fight without walking to a crowded melee square.
 if (inAttackRange && g_game.map.isSightClear(origin, destination, true, bot.getInstanceID())) {
  ++metrics.directReachHits;
  return true;
 }
 const ServerBotPathCache::Key key{target->getID(), bot.getInstanceID(), target->getInstanceID(), origin, destination};
 auto session = sessions.find(bot.getID());
 const auto generation = session == sessions.end() ? 0 : session->second.generation;
 const auto now = OTSYS_TIME();
 if (session != sessions.end()) {
  if (auto hit = session->second.pathCache.find(key, now); hit.has_value()) {
   ++metrics.pathHits; return *hit;
  }
 }
 FindPathParams params;
 params.minTargetDist = 1; params.maxTargetDist = 1;
 params.fullPathSearch = true; params.clearSight = false; params.maxSearchDist = 50;
 std::vector<Direction> directions;
 ++metrics.pathSearches;
 bool reachable = bot.getPathTo(destination, directions, params);
 if (!reachable) {
  // A teammate in a doorway is a temporary queue, not an unreachable enemy.
  params.ignoreCreatures = true; directions.clear(); ++metrics.pathSearches;
  reachable = bot.getPathTo(destination, directions, params);
 }
 // The path query is synchronous on the dispatcher and never retains target.
 session = sessions.find(bot.getID());
 if (session != sessions.end() && session->second.generation == generation)
  session->second.pathCache.store(key, reachable, now);
 return reachable;
}
