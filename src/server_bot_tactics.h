#ifndef FS_SERVER_BOT_TACTICS_H
#define FS_SERVER_BOT_TACTICS_H

#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdlib>

namespace ServerBotTactics {
struct Point {
	int x = 0, y = 0, z = 0;
	bool operator==(const Point&) const = default;
};
inline int distance(Point a, Point b) { return std::max(std::abs(a.x-b.x), std::abs(a.y-b.y)); }
inline int sign(int n) { return (n > 0) - (n < 0); }

// Two genuine movement observations are required; facing alone is not flight.
struct Motion {
	uint32_t targetId = 0;
	Point previous, caster;
	int64_t observedAt = 0, movedAt = 0;
	int fleeingSteps = 0;
	Point heading;
	void observe(uint32_t id, Point current, Point bot, int64_t now) {
		if (targetId != id || current.z != previous.z || now-observedAt > 1500) {
			*this = {}; targetId = id; previous = current; caster = bot; observedAt = now; return;
		}
		const int dx = current.x-previous.x, dy = current.y-previous.y;
		if (dx || dy) {
			const int dot = dx*(previous.x-caster.x) + dy*(previous.y-caster.y);
			if (std::max(std::abs(dx),std::abs(dy)) <= 3 && dot > 0 && distance(current,bot) >= 2) {
				fleeingSteps = std::min(fleeingSteps+1, 3); heading = {sign(dx),sign(dy),0};
			} else { fleeingSteps = 0; heading = {}; }
			movedAt = now;
		} else if (now-movedAt > 1500) { fleeingSteps = 0; heading = {}; }
		previous = current; caster = bot; observedAt = now;
	}
	bool fleeing(int64_t now) const { return fleeingSteps >= 2 && now-movedAt <= 1200; }
};

struct Duel {
	uint32_t targetId = 0;
	int64_t since = 0;
	int targetHealth = 0, ownHealth = 0;
	bool observe(uint32_t id, int target, int own, int64_t now) {
		if (id != targetId) {
			targetId = id; since = now; targetHealth = target; ownHealth = own; return false;
		}
		// Keep independent low-water marks: alternating damage/heals is not new progress.
		if (target <= targetHealth-15) { targetHealth = target; since = now; }
		if (own <= ownHealth-15) { ownHealth = own; since = now; }
		return now-since >= 90000;
	}
};

// Fixed local terrain snapshot: no global scan, heap grid or pathfinding.
struct Grid {
	static constexpr int radius = 3, side = 7;
	Point center;
	std::array<bool, side*side> open{};
	bool contains(Point p) const { return p.z == center.z && distance(p,center) <= radius; }
	bool passable(Point p) const {
		return contains(p) && open[(p.y-center.y+radius)*side + p.x-center.x+radius];
	}
	int cardinalExits(Point p) const {
		int count = 0;
		for (auto step : std::array<Point,4>{{{1,0,0},{-1,0,0},{0,1,0},{0,-1,0}}})
			count += passable({p.x+step.x,p.y+step.y,p.z});
		return count;
	}
};

struct State {
	Motion motion;
	Duel duel;
	int64_t nextThinkAt = 0, nextWallAt = 0, nextLureAt = 0, nextPushAt = 0;
	int64_t nextReachCheckAt = 0, noSightSince = 0;
	Point noSightOrigin;
	uint32_t pushBlockerId = 0;
	Point pushOrigin;
};
} // namespace ServerBotTactics
#endif
