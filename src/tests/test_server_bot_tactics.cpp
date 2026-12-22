#include "server_bot_tactics.h"
#include "server_bot_timing.h"
#include <cassert>
#include <iostream>
using namespace ServerBotTactics;
int main()
{
	static_assert(ServerBotTiming::rearmDelay(1000, 1049, 268435601) == 0);
	static_assert(ServerBotTiming::rearmDelay(1000, 1050, 268435601) > 0);
	static_assert(ServerBotTiming::rearmDelay(1000, 1253, 268435601) !=
	              ServerBotTiming::rearmDelay(1000, 1253, 268435641));
	std::array<bool, 41> rearmBuckets{};
	for (uint32_t id = 268435457; id < 268435657; ++id) {
		const auto delay = ServerBotTiming::rearmDelay(1000, 1253, id);
		assert(delay >= 0 && static_cast<size_t>(delay) < rearmBuckets.size());
		rearmBuckets[delay] = true;
	}
	for (const auto used : rearmBuckets) {
		assert(used);
	}

	Motion motion;
	motion.observe(10,{2,0,7},{0,0,7},1000);
	motion.observe(10,{3,0,7},{1,0,7},1500);
	assert(!motion.fleeing(1500));
	motion.observe(10,{4,0,7},{2,0,7},2000);
	assert(motion.fleeing(2000) && motion.heading.x==1);
	motion.observe(10,{3,0,7},{2,0,7},2500);
	assert(!motion.fleeing(2500)); // running towards the bot is not flight
	motion.observe(10,{20,0,7},{2,0,7},3000);
	assert(!motion.fleeing(3000)); // teleport-sized jump
	motion.observe(11,{21,0,7},{2,0,7},3500);
	assert(!motion.fleeing(3500)); // target change
	motion.observe(11,{22,0,7},{2,0,7},4000);
	motion.observe(11,{23,0,7},{2,0,7},4500);
	assert(motion.fleeing(4500));
	motion.observe(11,{23,0,7},{2,0,7},6500);
	assert(!motion.fleeing(6500)); // a stationary target must not keep an old heading
	motion.observe(11,{24,0,6},{2,0,7},7000);
	assert(!motion.fleeing(7000));
	Duel duel;
	assert(!duel.observe(1,100,100,1000));
	assert(!duel.observe(1,95,95,90000));
	assert(duel.observe(1,100,100,91000));
	assert(!duel.observe(2,100,100,92000));
	assert(!duel.observe(2,80,100,181000)); // meaningful damage extends the fight
	assert(!duel.observe(2,75,100,200000));
	assert(duel.observe(2,85,100,271000)); // healed stalemate, not endless pursuit
	Duel cycling;
 cycling.observe(3,100,100,1000);
 assert(!cycling.observe(3,80,100,2000));
 assert(!cycling.observe(3,100,80,3000));
 assert(!cycling.observe(3,80,100,5000));
 assert(cycling.observe(3,100,80,93000));
	Grid grid; grid.center={100,100,7}; grid.open.fill(true);
	assert(grid.cardinalExits(grid.center)==4);
	grid.open[2*Grid::side+3]=false;
	assert(grid.cardinalExits(grid.center)==3);
	assert(!grid.passable({104,100,7}) && !grid.passable({100,100,6}));
	assert(!grid.passable({-1,100,7}));
	std::cout << "TACTICS_UNIT_OK motion, teleport/target/floor reset, duel progress, bounded terrain\n";
}
