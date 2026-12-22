// Copyright 2023 The Forgotten Server Authors. All rights reserved.
// Use of this source code is governed by the GPL-2.0 License that can be found in the LICENSE file.

#ifndef FS_SERVER_BOT_MANAGER_H
#define FS_SERVER_BOT_MANAGER_H

#include "position.h"
#include "server_bot_path_cache.h"
#include "server_bot_tactics.h"

#include <array>
#include <compare>
#include <cstddef>
#include <cstdint>
#include <map>
#include <memory>
#include <optional>
#include <set>
#include <string>
#include <string_view>
#include <vector>

class Player;
class Creature;
class SpectatorVec;

// Dispatcher-owned. Jobs contain runtime IDs and are erased with their session.
class ServerBotManager
{
public:
	enum class Work : uint8_t { Recovery, Attack, Strategy, Removed };
	enum class Route : uint8_t { None, Pvp, Hunt };

	struct Attack {
		std::string words;
		uint16_t itemId = 0;
		uint32_t minimumLevel = 1;
		uint32_t cooldownMs = 1200;
		uint8_t radius = 0; // Maximum target distance for caster-centred attacks.
	};
	struct RecoveryAction {
		std::string words;
		uint16_t itemId = 0;
		uint32_t minimumLevel = 1;
		uint8_t belowPercent = 0;
		bool restoresHealth = false;
	};
	struct CombatProfile {
		std::vector<Attack> attacks;
		std::vector<RecoveryAction> recovery;
		bool manaShield = false;
		bool mageManaRetreat = false;
	};
	using CombatProfiles = std::map<uint16_t, CombatProfile>;

	void setPolicy(int32_t scriptId, CombatProfiles profiles, uint8_t healthRetreatPercent, uint8_t manaRetreatPercent);
	bool track(uint32_t playerId, uint32_t scriptIndex);
	[[nodiscard]] size_t activeCount() const { return sessions.size(); }
	void onRemoved(uint32_t playerId);
	void setCombatState(uint32_t playerId, Route route, bool allowRetaliation,
	                    bool retreating, uint32_t retaliationTarget, bool navigationPaused = false);
	void resetCombatCooldowns(uint32_t playerId);
	bool maintainManaShield(Player& bot);
	bool useVirtualPotion(Player& bot, uint16_t itemId);
	void recordVirtualRuneUse(uint32_t playerId);
	void recordPushSuccess(uint32_t playerId);
	struct WalkResult {
		bool started = false;
		bool temporarilyBlocked = false;
		std::optional<Position> blockedStep = std::nullopt;
	};
	static WalkResult walkTo(Player& bot, const Position& destination, int32_t maxSearchDistance,
	                         bool enterDestination, bool replacePath);
	WalkResult walkWithIntent(Player& bot, std::string_view purpose, const Position& destination, bool enterDestination);
	void clearWalkIntent(uint32_t playerId);
	void respondToChat(const Player& speaker, std::string_view text, uint16_t channelId);
	bool targetOnCooldown(uint32_t playerId, uint32_t targetId) const;
	void setTargetCooldown(uint32_t playerId, uint32_t targetId, uint32_t milliseconds);
	void clearTargetCooldowns(uint32_t playerId);
	struct PvpChoices {
		std::shared_ptr<Player> focus;
		std::shared_ptr<Player> opponent;
		uint32_t votingAllies = 0;
		uint32_t focusVotes = 0;
	};
	PvpChoices choosePvpTargets(const Player& bot, bool includeOpponent) const;
	std::shared_ptr<Creature> chooseMonsterTarget(const Player& bot) const;
	bool canReachTarget(const Player& bot, const Creature* target);
	std::pair<uint32_t, uint32_t> nearbyCombatState(const Player& bot) const;
	uint32_t countPlayerThreats(const Player& bot, const Position& center, uint8_t radius) const;
	static bool validPlayerTarget(const Player& bot, const Creature* candidate);
	static bool validMonsterTarget(const Player& bot, const Creature* candidate);

private:
	struct WalkIntent {
		std::string purpose;
		Position destination;
		Position lastOrigin;
		bool enterDestination;
		int64_t retryAt = 0;
		WalkResult lastResult;
		uint8_t failures = 0;
	};

	struct CombatState {
		Route route = Route::None;
		bool allowRetaliation = false;
		bool retreating = false;
		bool navigationPaused = false;
		uint32_t retaliationTarget = 0;
		int64_t nextAttackAt = 0;
		int64_t nextRecoverySpellAt = 0;
		int64_t nextPotionAt = 0;
		int64_t lastHealingSpellAt = -1000;
		int64_t nextManaShieldAt = 0;
	};

	struct Job {
		int64_t deadline;
		Work work;
		uint32_t playerId;
		auto operator<=>(const Job&) const = default;
	};

	struct LocalPerception {
		Position origin;
		uint32_t instanceId = 0;
		int64_t expiresAt = 0;
		size_t count = 0;
		std::array<uint32_t, 256> ids{};
	};

	struct PendingDisplacement {
		uint32_t blockerId;
		Position from, to;
		int64_t executeAt;
		uint16_t itemId = 0;
		uint8_t stack = 0;
	};

	struct Session {
		uint32_t scriptIndex;
		uint64_t generation;
		std::array<int64_t, 3> deadlines{-1, -1, -1};
		int64_t nextReplyAt = 0;
		std::map<uint32_t, int64_t> targetCooldowns;
		CombatState combat;
		ServerBotTactics::State tactics;
		std::optional<PendingDisplacement> pendingDisplacement;
		std::optional<WalkIntent> walkIntent;
		ServerBotPathCache pathCache;
		mutable LocalPerception perception;
		// Diagnostics consume the last real vote, never run another target search.
		mutable uint32_t lastFocusId = 0;
		mutable int64_t lastVoteAt = 0;
		Position observedPosition;
		int64_t lastMovementAt = 0;
	};

	void arm();
	void drain();
	bool runPolicy(uint32_t id, uint32_t scriptIndex, Work work);
	void attack(Player& bot, Session& session, int64_t now);
	void recover(Player& bot, const Session& session, int64_t now);
	void runTactics(Player& bot, Session& session, int64_t now);
	void processPendingDisplacement(Player& bot, int64_t now);
	void releaseTacticalTarget(Player& bot, uint32_t targetId, bool unreachable);
	void pushRetreatBlocker(Player& bot, const Position& blocked, const Position& destination, int64_t now);
	bool needsRetreatPolicy(const Player& bot, const Session& session) const;
	void refreshAttackDeadline(const Player& bot, Session& session, int64_t now, int64_t additionalDelay = 0);
	void cancelTimer();
	void reportDiagnostics(int64_t now);
	SpectatorVec nearbyCreatures(const Player& bot) const;
	struct Metrics {
		std::array<uint32_t, 10> casts{}, spellMasks{};
		uint64_t pathRequests = 0, pathSearches = 0, pathHits = 0, directReachHits = 0;
		uint64_t walkAttempts = 0, walkRetriesSkipped = 0, walkFailures = 0, walkPathSearches = 0;
		uint64_t perceptionQueries = 0, perceptionHits = 0, perceptionOverflow = 0;
		uint64_t virtualRuneUses = 0, potionUses = 0, pushSuccesses = 0, wallAttempts = 0;
		uint64_t wallCasts = 0, lureMoves = 0, pushAttempts = 0, trashMoves = 0, stalemateReleases = 0, unreachableReleases = 0;
		// CPU time for the same job as the wall-time maximum. Negative if unavailable.
		uint64_t slowestJobUs = 0, slowJobs = 0, delayedRearms = 0;
		int64_t slowestJobCpuUs = -1;
		uint32_t slowestJobPlayer = 0;
		uint8_t slowestJobWork = 0;
	};
	mutable Metrics metrics;
	std::map<uint32_t,int64_t> wallTargetCooldowns;
	int64_t nextDiagnosticsAt = 0;

	std::map<uint32_t, Session> sessions;
	std::set<Job> jobs;
	std::set<Job> strategies;
	uint64_t sessionGeneration = 0;
	uint64_t timerGeneration = 0;
	uint32_t timerId = 0;
	int64_t timerDeadline = 0;
	int64_t nextChannelReplyAt = 0;
	int32_t policyScriptId = -1;
	std::shared_ptr<const CombatProfiles> combatProfiles;
	uint8_t healthRetreatPercent = 35;
	uint8_t manaRetreatPercent = 10;
	bool processing = false;
};

extern ServerBotManager g_serverBotManager;

#endif
