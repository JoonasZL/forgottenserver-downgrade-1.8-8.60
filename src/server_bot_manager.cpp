// Copyright 2023 The Forgotten Server Authors. All rights reserved.
// Use of this source code is governed by the GPL-2.0 License that can be found in the LICENSE file.

#include "otpch.h"
#include <bit>

#include "server_bot_manager.h"

#include "chat.h"
#include "configmanager.h"
#include "game.h"
#include "logger.h"
#include "instance_utils.h"
#include "scheduler.h"
#include "script.h"
#include "scriptmanager.h"
#include "server_bot_timing.h"
#include "tools.h"

#include <chrono>
#ifdef __linux__
#include <time.h>
#endif

extern Game g_game;
ServerBotManager g_serverBotManager;

namespace {
constexpr std::array<int64_t, 3> workIntervals{250, 200, 2000};
constexpr size_t maxJobsPerWake = 48;
constexpr size_t maxStrategiesPerWake = 4;

int64_t botThreadCpuUs() noexcept
{
#ifdef __linux__
	timespec cpu{};
	if (clock_gettime(CLOCK_THREAD_CPUTIME_ID, &cpu) == 0) {
		return static_cast<int64_t>(cpu.tv_sec) * 1'000'000 + cpu.tv_nsec / 1000;
	}
#endif
	return -1;
}

std::string_view trimChatSpaces(std::string_view text)
{
	const auto first = text.find_first_not_of(" \t");
	if (first == std::string_view::npos) {
		return {};
	}
	return text.substr(first, text.find_last_not_of(" \t") - first + 1);
}

std::string_view botReply(std::string_view text)
{
	const std::string message = asLowerCaseString(trimChatSpaces(text));
	if (message == "oi" || message == "ola" || message == "olá" || message == "opa") {
		return "[Bot] Olá! Sou um personagem controlado pelo servidor.";
	}
	if (message == "ajuda" || message == "help") {
		return "[Bot] Posso responder a cumprimentos e informar minha situação. Para suporte, abra o canal Help.";
	}
	if (message == "status") {
		return "[Bot] Estou ativo no jogo.";
	}
	return {};
}
} // namespace

void ServerBotManager::setPolicy(int32_t scriptId, CombatProfiles profiles, uint8_t healthPercent, uint8_t manaPercent)
{
	cancelTimer();
	const int32_t oldPolicy = std::exchange(policyScriptId, scriptId);
	if (oldPolicy >= 0) {
		g_scripts->getScriptInterface().removeEvent(oldPolicy);
	}
	// A script reload replaces the Lua route definitions. Remove old sessions
	// through Game, so no character remains attached to a retired policy.
	auto oldSessions = std::move(sessions);
	sessions.clear();
	jobs.clear();
	strategies.clear();
	metrics = {};
	wallTargetCooldowns.clear();
	nextDiagnosticsAt = 0;
	combatProfiles = std::make_shared<const CombatProfiles>(std::move(profiles));
	healthRetreatPercent = healthPercent;
	manaRetreatPercent = manaPercent;
	for (const auto& entry : oldSessions) {
		if (const auto player = g_game.getPlayerByID(entry.first); player && player->isServerControlled()) {
			g_game.removeCreature(player.get());
		}
	}
}

bool ServerBotManager::track(uint32_t playerId, uint32_t scriptIndex)
{
	if (policyScriptId < 0) {
		return false;
	}
	const auto player = g_game.getPlayerByID(playerId);
	if (!player || player->isRemoved() || !player->isServerControlled()) {
		return false;
	}
	if (auto existing = sessions.find(playerId); existing != sessions.end()) {
		return existing->second.scriptIndex == scriptIndex;
	}

	auto& session = sessions.try_emplace(playerId).first->second;
	session.scriptIndex = scriptIndex;
	session.observedPosition = player->getPosition();
	session.lastMovementAt = OTSYS_TIME();
	session.generation = ++sessionGeneration;
	const auto now = ServerBotTiming::now();
	for (size_t i = 0; i < workIntervals.size(); ++i) {
		if (i == static_cast<size_t>(Work::Attack)) {
			continue; // Activated by the current combat target.
		}
		const int64_t phase = (static_cast<int64_t>(playerId) * 1543) % workIntervals[i];
		session.deadlines[i] = now + phase;
		(i == static_cast<size_t>(Work::Strategy) ? strategies : jobs).emplace(Job{session.deadlines[i], static_cast<Work>(i), playerId});
	}
	arm();
	return true;
}

void ServerBotManager::onRemoved(uint32_t playerId)
{
	auto session = sessions.find(playerId);
	if (session == sessions.end()) {
		return;
	}
	const auto index = session->second.scriptIndex;
	for (size_t i = 0; i < workIntervals.size(); ++i) {
		(i == static_cast<size_t>(Work::Strategy) ? strategies : jobs).erase(Job{session->second.deadlines[i], static_cast<Work>(i), playerId});
	}
	sessions.erase(session);
	arm();
	runPolicy(playerId, index, Work::Removed);
}

void ServerBotManager::recordVirtualRuneUse(uint32_t playerId)
{
 if (sessions.contains(playerId)) ++metrics.virtualRuneUses;
}

void ServerBotManager::recordPushSuccess(uint32_t playerId)
{
 if (sessions.contains(playerId)) ++metrics.pushSuccesses;
}

void ServerBotManager::cancelTimer()
{
	if (timerId != 0) {
		g_scheduler.stopEvent(std::exchange(timerId, 0));
		++timerGeneration;
	}
}

void ServerBotManager::arm()
{
	if (processing) {
		return;
	}
	if (jobs.empty() && strategies.empty()) {
		cancelTimer();
		return;
	}

	const auto now = OTSYS_TIME();
	const auto first = strategies.empty() || (!jobs.empty() && *jobs.begin() < *strategies.begin())
	                       ? jobs.begin()->deadline : strategies.begin()->deadline;
	const int64_t deadline = std::max<int64_t>(first, now + (sessions.size() > 100 ? 5 : MIN_TASK_INTERVAL));
	// A target change must not keep postponing an already armed wake.
	if (timerId != 0 && timerDeadline <= deadline) {
		return;
	}
	cancelTimer();
	timerDeadline = deadline;
	timerId = g_scheduler.addEvent(createSchedulerTaskWithStats(
	    static_cast<uint32_t>(deadline - now), [generation = ++timerGeneration] {
		    if (generation == g_serverBotManager.timerGeneration) {
			    g_serverBotManager.timerId = 0;
			    g_serverBotManager.drain();
		    }
	    }, "ServerBotManager", "bot deadlines"));
}

void ServerBotManager::drain()
{
	processing = true;
	const auto end = std::chrono::steady_clock::now() + std::chrono::milliseconds(2);
	size_t strategiesRun = 0;
	for (size_t count = 0; count < maxJobsPerWake; ++count) {
		const auto startedAt = std::chrono::steady_clock::now();
		if (count && startedAt >= end) {
			break;
		}
		const auto now = ServerBotTiming::now(startedAt);
		// Separate ordered queues avoid scanning the same overdue strategies
		// for every attack. Reserve a turn for recovery even under overload.
		const bool strategyDue = !strategies.empty() && strategies.begin()->deadline <= now;
		const bool combatDue = !jobs.empty() && jobs.begin()->deadline <= now;
		if (!combatDue && (!strategyDue || strategiesRun >= maxStrategiesPerWake)) {
			break;
		}
		const bool strategy = strategyDue && strategiesRun < maxStrategiesPerWake &&
		    (!combatDue || (count % 4 != 0 && *strategies.begin() < *jobs.begin()));
		auto& queue = strategy ? strategies : jobs;
		const Job job = *queue.begin();
		queue.erase(queue.begin());
		// Times the whole job, including the Lua policy, on every exit path.
		struct JobTimer {
			Metrics& metrics;
			const Job& job;
			std::chrono::steady_clock::time_point start;
			int64_t cpuStart = botThreadCpuUs();
			~JobTimer()
			{
				const auto us = static_cast<uint64_t>(std::chrono::duration_cast<std::chrono::microseconds>(
				                                          std::chrono::steady_clock::now() - start)
				                                          .count());
				if (us >= 50'000) {
					++metrics.slowJobs;
				}
				if (us > metrics.slowestJobUs) {
					const int64_t cpuEnd = botThreadCpuUs();
					metrics.slowestJobUs = us;
					metrics.slowestJobCpuUs = cpuStart >= 0 && cpuEnd >= cpuStart ? cpuEnd - cpuStart : -1;
					metrics.slowestJobPlayer = job.playerId;
					metrics.slowestJobWork = static_cast<uint8_t>(job.work);
				}
			}
		} jobTimer{metrics, job, startedAt};
		auto session = sessions.find(job.playerId);
		if (session == sessions.end()) {
			continue;
		}

		if (job.work == Work::Strategy) {
			++strategiesRun;
			std::erase_if(session->second.targetCooldowns,
			              [now](const auto& entry) { return entry.second <= now; });
		}

		const auto player = g_game.getPlayerByID(job.playerId);
		if (!player || player->isRemoved() || !player->isServerControlled()) {
			onRemoved(job.playerId);
			continue;
		}

		if (job.work == Work::Strategy && session->second.observedPosition != player->getPosition()) {
			session->second.observedPosition = player->getPosition();
			session->second.lastMovementAt = now;
		}
		const auto index = session->second.scriptIndex;
		const auto generation = session->second.generation;
		const auto work = static_cast<size_t>(job.work);
		session->second.deadlines[work] = -1;
		if (!player->isDead() && job.work == Work::Attack) {
			attack(*player, session->second, now);
		} else if (!player->isDead() &&
		           (job.work == Work::Strategy || needsRetreatPolicy(*player, session->second)) &&
		           !runPolicy(job.playerId, index, job.work)) {
			if (auto active = sessions.find(job.playerId);
			    active != sessions.end() && active->second.generation == generation) {
				if (!g_game.removeCreature(player.get())) {
					onRemoved(job.playerId);
				}
			}
			continue;
		}

		// Lua may log the bot out or reload the policy during the callback.
		session = sessions.find(job.playerId);
		if (session == sessions.end() || session->second.generation != generation) {
			continue;
		}
		if (job.work == Work::Attack) {
			const auto finishedAt = ServerBotTiming::now();
			const auto delay = ServerBotTiming::rearmDelay(job.deadline, finishedAt, job.playerId);
			metrics.delayedRearms += delay != 0;
			refreshAttackDeadline(*player, session->second, finishedAt, delay);
			continue;
		}
		if (job.work == Work::Recovery && !player->isDead()) {
			recover(*player, session->second, now);
			session = sessions.find(job.playerId);
			if (session == sessions.end() || session->second.generation != generation) {
				continue;
			}
			processPendingDisplacement(*player, now);
			session = sessions.find(job.playerId);
			if (session == sessions.end() || session->second.generation != generation) continue;
			runTactics(*player, session->second, now);
			session = sessions.find(job.playerId);
			if (session == sessions.end() || session->second.generation != generation) continue;
		}
		const auto finishedAt = ServerBotTiming::now();
		const auto delay = ServerBotTiming::rearmDelay(job.deadline, finishedAt, job.playerId);
		metrics.delayedRearms += delay != 0;
		session->second.deadlines[work] = finishedAt + workIntervals[work] + delay;
		queue.emplace(Job{session->second.deadlines[work], job.work, job.playerId});
	}
	processing = false;
	reportDiagnostics(ServerBotTiming::now());
	arm();
}

bool ServerBotManager::runPolicy(uint32_t id, uint32_t scriptIndex, Work work)
{
	if (policyScriptId < 0 || !LuaScriptInterface::reserveScriptEnv()) {
		return false;
	}
	auto& interface = g_scripts->getScriptInterface();
	auto* state = interface.getLuaState();
	const int top = lua_gettop(state);
	if (!interface.pushFunction(policyScriptId)) {
		lua_settop(state, top);
		LuaScriptInterface::resetScriptEnv();
		return false;
	}
	LuaScriptInterface::getScriptEnv()->setScriptId(policyScriptId, &interface);
	lua_pushinteger(state, id);
	lua_pushinteger(state, scriptIndex);
	lua_pushinteger(state, static_cast<uint8_t>(work));
	return interface.callFunction(3);
}

void ServerBotManager::respondToChat(const Player& speaker, std::string_view text, uint16_t channelId)
{
	if (speaker.isServerControlled() || speaker.isRemoved() ||
	    !getBoolean(ConfigManager::SERVER_PLAYER_BOTS_CHAT_ENABLED) ||
	    !text.starts_with('@') || text.size() > 100) {
		return;
	}
	const auto colon = text.find(':');
	if (colon == std::string_view::npos || colon < 2 || colon > 30) {
		return;
	}
	const auto now = OTSYS_TIME();
	if (now < nextChannelReplyAt) {
		return;
	}
	const auto reply = botReply(text.substr(colon + 1));
	if (reply.empty()) {
		return;
	}
	auto bot = g_game.getPlayerByName(trimChatSpaces(text.substr(1, colon - 1)));
	if (!bot || !bot->isServerControlled() || bot->isRemoved() || bot->isDead() || bot->isInGhostMode() ||
	    !InstanceUtils::canInteract(&speaker, bot.get()) || !speaker.canSeeCreature(bot.get()) || bot->isMuted()) {
		return;
	}
	auto session = sessions.find(bot->getID());
	if (session == sessions.end() || now < session->second.nextReplyAt) {
		return;
	}
	if (channelId == CHANNEL_GENERAL) {
		auto* channel = g_chat->getChannel(*bot, channelId);
		if (!channel || (!channel->hasUser(*bot) && !g_chat->addUserToChannel(*bot, channelId))) {
			return;
		}
	} else if (!speaker.getPosition().isInRange(bot->getPosition(), 8, 6, 0)) {
		return;
	}
	session->second.nextReplyAt = now + 10'000;
	nextChannelReplyAt = now + 2'000;
	if (channelId == CHANNEL_GENERAL) {
		g_game.playerSay(bot->getID(), channelId, TALKTYPE_CHANNEL_Y, {}, reply);
	} else {
		g_game.internalCreatureSay(bot.get(), TALKTYPE_SAY, reply, true);
	}
}

void ServerBotManager::reportDiagnostics(int64_t now)
{
 if (now < nextDiagnosticsAt || sessions.empty()) return;
 nextDiagnosticsAt = now + 30000;
 uint32_t engaged = 0, eligible = 0, aligned = 0, stationary = 0;
 int64_t oldest = 0, oldestDuel = 0;
 for (auto& [id, session] : sessions) {
  const auto bot = g_game.getPlayerByID(id);
  if (!bot || bot->isRemoved() || bot->isDead()) continue;
  if (session.observedPosition != bot->getPosition()) {
   session.observedPosition = bot->getPosition(); session.lastMovementAt = now;
  }
  const auto target = bot->getAttackedCreatureShared();
  if (validPlayerTarget(*bot, target.get())) {
   ++engaged;
   if (session.tactics.duel.targetId == target->getID()) oldestDuel = std::max(oldestDuel, now-session.tactics.duel.since);
   if (session.lastVoteAt && now - session.lastVoteAt <= 2 * workIntervals[2]) {
    ++eligible;
    if (session.lastFocusId == target->getID()) ++aligned;
   }
  }
  if (session.combat.route == Route::Pvp && !session.combat.navigationPaused && !session.combat.retreating &&
      !target && !bot->getFollowCreatureShared() && !bot->hasCondition(CONDITION_INFIGHT)) {
   const auto idle = std::max<int64_t>(0, now - session.lastMovementAt);
   if (idle >= 60000) { ++stationary; oldest = std::max(oldest, idle); }
  }
 }
 LOG_INFO(fmt::format("[ServerBotAI] active={} engaged={} coordinated={}/{} idle60s={} oldestIdleS={} "
                     "pathRequests={} pathSearches={} pathHits={} directReachHits={} walkAttempts={} retrySkipped={} walkFailures={} walkPathSearches={} perception={} perceptionHits={} perceptionOverflow={} wallCasts={} lureMoves={} pushAttempts={} trashMoveAttempts={} stalemates={} unreachableReleases={} oldestDuelS={} runeUses={} potionUses={} pushSuccesses={} wallAttempts={} slowestJobMs={:.1f} slowestJobWork={} slowestJobBot={} slowJobs50ms={} slowestJobCpuUs={} delayedRearms={}",
                     sessions.size(), engaged, aligned, eligible, stationary, oldest / 1000,
                     metrics.pathRequests, metrics.pathSearches, metrics.pathHits, metrics.directReachHits,
                     metrics.walkAttempts, metrics.walkRetriesSkipped, metrics.walkFailures, metrics.walkPathSearches, metrics.perceptionQueries, metrics.perceptionHits, metrics.perceptionOverflow, metrics.wallCasts, metrics.lureMoves, metrics.pushAttempts, metrics.trashMoves, metrics.stalemateReleases, metrics.unreachableReleases, oldestDuel/1000, metrics.virtualRuneUses, metrics.potionUses, metrics.pushSuccesses, metrics.wallAttempts,
                     metrics.slowestJobUs / 1000.0, metrics.slowestJobWork, metrics.slowestJobPlayer, metrics.slowJobs,
                     metrics.slowestJobCpuUs, metrics.delayedRearms));
 if (metrics.casts[1] || metrics.casts[2] || metrics.casts[3] || metrics.casts[4] || metrics.casts[9]) {
  LOG_INFO(fmt::format("[ServerBotSpells] casts/distinct MS={}/{} ED={}/{} RP={}/{} EK={}/{} Monk={}/{}",
                       metrics.casts[1], std::popcount(metrics.spellMasks[1]),
                       metrics.casts[2], std::popcount(metrics.spellMasks[2]),
                       metrics.casts[3], std::popcount(metrics.spellMasks[3]),
                       metrics.casts[4], std::popcount(metrics.spellMasks[4]),
                       metrics.casts[9], std::popcount(metrics.spellMasks[9])));
 }
 metrics = {};
}
