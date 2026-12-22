// Copyright 2026 The Forgotten Server Authors. All rights reserved.
// Use of this source code is governed by the GPL-2.0 License in LICENSE.
#include "../otpch.h"
#include "../events.h"
#include "../game.h"
#include "../scriptmanager.h"
#include "../player.h"
#include "../tasks.h"
#include "../teleport.h"
#include "../tile.h"
#include "test_support.h"

namespace {
Tile& floorAt(const Position& pos, uint32_t flags = 0)
{
	auto tile = std::make_unique<StaticTile>(pos.x, pos.y, pos.z);
	tile->setGround(std::make_shared<Item>(0));
	tile->setFlag(flags);
	g_game.map.setTile(pos, std::move(tile));
	return *g_game.map.getTile(pos);
}

struct Fixture {
	std::shared_ptr<Player> player = std::make_shared<Player>(nullptr);
	Fixture()
	{
		player->setID();
		player->setGroup(std::make_shared<Group>());
		player->setServerControlled(true);
	}
	~Fixture()
	{
		if (Tile* tile = player->getTile()) {
			const Position pos = tile->getPosition();
			g_game.map.getQTNode(pos.x, pos.y)->removeCreature(player.get());
			tile->removeThing(player.get(), 0);
			player->setParent(nullptr);
		}
	}
};

TEST_CASE(pk_blocks_steps_and_forced_queries_but_not_normal_ground)
{
	Fixture f;
	const auto& pz = floorAt({2000, 2000, 7}, TILESTATE_PROTECTIONZONE);
	const auto& outside = floorAt({2001, 2000, 7});
	for (auto skull : {SKULL_WHITE, SKULL_RED, SKULL_BLACK}) {
		f.player->setSkull(skull);
		CHECK(!f.player->isPzLocked());
		CHECK(pz.queryAdd(0, *f.player, 1, 0) == RETURNVALUE_PLAYERISPZLOCKED);
		CHECK(pz.queryAdd(0, *f.player, 1, FLAG_NOLIMIT) == RETURNVALUE_PLAYERISPZLOCKED);
		CHECK(pz.queryAdd(0, *f.player, 1, FLAG_PATHFINDING) == RETURNVALUE_PLAYERISPZLOCKED);
		CHECK(outside.queryAdd(0, *f.player, 1, 0) == RETURNVALUE_NOERROR);
	}
}

TEST_CASE(clean_bots_party_icons_and_players_keep_existing_rules)
{
	Fixture f;
	const auto& pz = floorAt({2100, 2100, 7}, TILESTATE_PROTECTIONZONE);
	for (auto skull : {SKULL_NONE, SKULL_YELLOW, SKULL_GREEN}) {
		f.player->setSkull(skull);
		CHECK(pz.queryAdd(0, *f.player, 1, 0) == RETURNVALUE_NOERROR);
	}
	f.player->setServerControlled(false);
	f.player->setSkull(SKULL_RED);
	CHECK(pz.queryAdd(0, *f.player, 1, 0) == RETURNVALUE_NOERROR);
	CHECK(pz.queryAdd(0, *f.player, 1, FLAG_NOLIMIT) == RETURNVALUE_NOERROR);
}

TEST_CASE(lock_without_skull_blocks_even_forced_teleport)
{
	Fixture f;
	auto& origin = floorAt({2200, 2200, 7});
	auto& pz = floorAt({2201, 2200, 7}, TILESTATE_PROTECTIONZONE);
	CHECK(g_game.map.placeCreature(origin.getPosition(), f.player.get()));
	f.player->addInFightTicks(true);
	CHECK(f.player->getSkull() == SKULL_NONE && f.player->isPzLocked());
	CHECK(pz.queryAdd(0, *f.player, 1, 0) == RETURNVALUE_PLAYERISPZLOCKED);
	CHECK(g_game.internalTeleport(f.player.get(), pz.getPosition(), true, 0, CONST_ME_NONE) == RETURNVALUE_PLAYERISPZLOCKED);
	CHECK(f.player->getTile() == &origin);
}

TEST_CASE(raw_move_cannot_skip_the_final_tile_check)
{
	Fixture f;
	auto& origin = floorAt({2300, 2300, 7});
	auto& pz = floorAt({2301, 2300, 7}, TILESTATE_PROTECTIONZONE);
	CHECK(g_game.map.placeCreature(origin.getPosition(), f.player.get()));
	f.player->setSkull(SKULL_WHITE);
	g_game.map.moveCreature(*f.player, pz, true);
	CHECK(f.player->getTile() == &origin);
}

TEST_CASE(portal_cannot_skip_the_final_tile_check)
{
	Fixture f;
	auto& origin = floorAt({2350, 2350, 7});
	auto& pz = floorAt({2351, 2350, 7}, TILESTATE_PROTECTIONZONE);
	CHECK(g_game.map.placeCreature(origin.getPosition(), f.player.get()));
	f.player->setSkull(SKULL_WHITE);
	Teleport portal(0);
	portal.setDestPos(pz.getPosition());
	portal.addThing(f.player.get());
	CHECK(f.player->getTile() == &origin);
	CHECK(f.player->getSkull() == SKULL_WHITE);
}

TEST_CASE(forced_login_uses_only_an_open_tile_outside_the_temple)
{
	Fixture f;
	const auto& pz = floorAt({2400, 2400, 7}, TILESTATE_PROTECTIONZONE);
	floorAt({2399, 2400, 7}, TILESTATE_TELEPORT);
	auto& open = floorAt({2401, 2400, 7});
	f.player->setSkull(SKULL_BLACK);
	CHECK(g_game.map.placeCreature(pz.getPosition(), f.player.get(), true, true));
	CHECK(f.player->getTile() == &open);
	CHECK(f.player->getSkull() == SKULL_BLACK);
}

TEST_CASE(no_unsafe_fallback_when_no_outside_spawn_exists)
{
	Fixture f;
	const auto& pz = floorAt({2500, 2500, 7}, TILESTATE_PROTECTIONZONE);
	f.player->setSkull(SKULL_RED);
	CHECK(!g_game.map.placeCreature(pz.getPosition(), f.player.get(), true, true));
	CHECK(!f.player->getTile());
	f.player->setSkull(SKULL_NONE);
	CHECK(g_game.map.placeCreature(pz.getPosition(), f.player.get(), true, true));
	CHECK(f.player->getTile() == &pz);
}

TEST_CASE(stairs_do_not_redirect_a_pk_to_a_protected_floor)
{
	Fixture f;
	auto& origin = floorAt({2600, 2600, 7});
	auto& stairs = floorAt({2601, 2600, 7}, TILESTATE_FLOORCHANGE_NORTH);
	floorAt({2601, 2599, 6}, TILESTATE_PROTECTIONZONE);
	CHECK(g_game.map.placeCreature(origin.getPosition(), f.player.get()));
	f.player->setSkull(SKULL_WHITE);
	CHECK(g_game.internalMoveCreature(*f.player, stairs) == RETURNVALUE_NOERROR);
	CHECK(f.player->getTile() == &stairs);
}

TEST_CASE(death_preserves_persistent_pk_and_uses_an_open_spawn)
{
	Fixture f;
	auto& origin = floorAt({2710, 2700, 7});
	auto& temple = floorAt({2700, 2700, 7}, TILESTATE_PROTECTIONZONE);
	auto& open = floorAt({2701, 2700, 7});
	CHECK(g_game.map.placeCreature(origin.getPosition(), f.player.get()));
	f.player->setServerBotSpawnPosition(temple.getPosition());
	f.player->setSkull(SKULL_BLACK);
	f.player->setHealth(0);
	f.player->onDeath();
	CHECK(f.player->getHealth() > 0);
	CHECK(f.player->getSkull() == SKULL_BLACK);
	CHECK(f.player->getTile() == &open);
}
} // namespace

int main()
{
	// Moving a creature between zones invokes the event interface even
	// when there are no Lua handlers. No map file, login or DB is needed.
	Events events;
	Events* previous = std::exchange(g_events, &events);
	g_dispatcher.start();
	int result = EXIT_FAILURE;
	g_dispatcher.addTask([&result] {
		result = tfs::tests::run();
		g_dispatcher.shutdown();
	});
	g_reactor.runLoop();
	g_events = previous;
	return result;
}
