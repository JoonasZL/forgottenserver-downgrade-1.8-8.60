#include "../otpch.h"

#include "../chat.h"
#include "../configmanager.h"
#include "../container.h"
#include "../database.h"
#include "../databasemanager.h"
#include "../depotchest.h"
#include "../events.h"
#include "../game.h"
#include "../globalevent.h"
#include "../house.h"
#include "../housetile.h"
#include "../inbox.h"
#include "../iologindata.h"
#include "../iomapserialize.h"
#include "../item.h"
#include "../kv/kv.h"
#include "../logger.h"
#include "../player.h"
#include "../save_manager.h"
#include "../scriptmanager.h"
#include "../tasks.h"
#include "../thread_pool.h"
#include "../tile.h"
#include "../vocation.h"
#include "disposable_database.h"
#include "test_support.h"

#include <atomic>
#include <chrono>
#include <cstdlib>
#include <filesystem>
#include <future>
#include <iostream>
#include <thread>

extern Game g_game;
extern Vocations g_vocations;
extern Chat* g_chat;
extern Events* g_events;
extern GlobalEvents* g_globalEvents;

struct TaskReactorTestAccess
{
	static void runOnceAsOwner(TaskReactor& reactor)
	{
		const auto previous = TaskReactor::currentReactor;
		TaskReactor::currentReactor = &reactor;
		reactor.runOnce();
		TaskReactor::currentReactor = previous;
	}
};

struct KVStoreTestAccess
{
	static void setAbsentKeyTtl(KVStore& kv, std::chrono::steady_clock::duration ttl)
	{
		std::scoped_lock lock(kv.mutex_);
		kv.absentKeyTtl_ = ttl;
	}

	static uint64_t epoch(KVStore& kv)
	{
		std::scoped_lock lock(kv.mutex_);
		return kv.mutationEpoch_;
	}

	static void rememberAbsent(KVStore& kv, const std::string& key, uint64_t epoch)
	{
		std::scoped_lock lock(kv.mutex_);
		kv.rememberAbsentLocked(key, epoch);
	}

	static size_t absentCount(KVStore& kv)
	{
		std::scoped_lock lock(kv.mutex_);
		return kv.absentKeys_.size();
	}
};

struct SaveManagerTestAccess
{
	static bool writeWal(SaveManager& manager, uint32_t guid, IOLoginData::PlayerSaveSnapshot& snapshot)
	{
		return manager.savePendingFlushToDB(guid, snapshot);
	}

	// Same sequence saveAll() runs: defer every WAL, commit them together, then dispatch.
	static uint32_t scheduleBatched(SaveManager& manager, const std::vector<Player*>& players)
	{
		manager.deferWal = true;
		for (Player* player : players) {
			CHECK(manager.schedulePlayerFlush(player, false));
		}
		CHECK(manager.deferredWal.size() <= players.size());
		return manager.flushDeferredWal();
	}

	static void queueScheduledPlayers(SaveManager& manager, const std::vector<Player*>& players)
	{
		manager.deferWal = true;
		for (Player* player : players) {
			CHECK(manager.schedulePlayerFlush(player, true));
		}
		manager.queueScheduledWal();
	}

	static bool isDeferringWal(const SaveManager& manager) { return manager.deferWal || !manager.deferredWal.empty(); }

	static bool hasPendingQueued(const SaveManager& manager, uint32_t guid)
	{
		return manager.pendingFlushes.contains(guid);
	}

	static void injectStuckSaveCycle(SaveManager& manager, uint32_t guid)
	{
		manager.saving.store(true, std::memory_order_release);
		manager.pendingSaveFlushes.fetch_add(1, std::memory_order_release);
		manager.flushInFlight.insert(guid);
	}

	static void clearStuckSaveCycle(SaveManager& manager, uint32_t guid)
	{
		manager.flushInFlight.erase(guid);
		manager.pendingSaveFlushes.store(0, std::memory_order_release);
		manager.saving.store(false, std::memory_order_release);
	}
};

namespace {

constexpr uint32_t ACCOUNT_EMPTY = 910001;
constexpr uint32_t ACCOUNT_DATA_A = 910002;
constexpr uint32_t ACCOUNT_DATA_B = 910003;
constexpr uint32_t PLAYER_A = 910011;
constexpr uint32_t PLAYER_B = 910012;
constexpr uint32_t HOUSE_ID = 9101;

uint64_t queryNumber(std::string_view query)
{
	auto row = Database::getInstance().storeQuery(query);
	CHECK(row != nullptr);
	return row->getNumber<uint64_t>("value");
}

void execSql(std::string_view query)
{
	CHECK(Database::getInstance().executeQuery(query));
}

void dispatch(const std::function<void()>& callback)
{
	std::exception_ptr failure;
	bool ran = false;
	CHECK(g_dispatcher.addTask([&] {
		ran = true;
		try {
			callback();
		} catch (...) {
			failure = std::current_exception();
		}
	}));
	TaskReactorTestAccess::runOnceAsOwner(g_reactor);
	CHECK(ran);
	if (failure) {
		std::rethrow_exception(failure);
	}
}

void drainReactorUntil(const std::function<bool()>& done, size_t maxMillis = 5000)
{
	for (size_t i = 0; i < maxMillis && !done(); ++i) {
		TaskReactorTestAccess::runOnceAsOwner(g_reactor);
		std::this_thread::sleep_for(std::chrono::milliseconds(1));
	}
	CHECK(done());
}

void initPlayer(Player& player, uint32_t guid, std::string_view name, uint32_t townId)
{
	player.setGUID(guid);
	player.setName(name);
	player.setGroup(g_game.groups.getSharedGroup(1));
	player.setTown(g_game.map.towns.getSharedTown(townId));
	CHECK(player.setVocation(0));
	player.setBankBalance(1000);
	player.setLastDepotId(townId);
}

struct RuntimeGuard
{
	~RuntimeGuard()
	{
		g_threadPool.shutdown();
		g_dispatcher.stop();
		g_reactor.drain();
		g_dispatcher.shutdown();
		shutdownLogger();
	}
};

struct WorldEventsGuard
{
	GlobalEvents globalEvents;
	Events events;
	Chat chat;
	GlobalEvents* previousGlobalEvents = g_globalEvents;
	Events* previousEvents = g_events;
	Chat* previousChat = g_chat;
	WorldEventsGuard()
	{
		g_globalEvents = &globalEvents;
		g_events = &events;
		g_chat = &chat;
	}
	~WorldEventsGuard()
	{
		g_globalEvents = previousGlobalEvents;
		g_events = previousEvents;
		g_chat = previousChat;
	}
};

} // namespace

TEST_CASE(save_system_audit_database_regressions)
{
	connectDisposableDatabase();
	CHECK(initLogger());
	const auto root = std::filesystem::path(__FILE__).parent_path().parent_path().parent_path();
	std::filesystem::current_path(root);

	CHECK(ScriptingManager::getInstance().loadPreItems());
	CHECK(Item::items.loadFromOtb("data/items/items.otb"));
	CHECK(Item::items.loadFromXml());
	CHECK(g_vocations.loadFromXml());
	CHECK(g_game.groups.load());

	auto town = std::make_shared<Town>(1);
	town->setName("AuditTown");
	town->setTemplePos(Position(100, 100, 7));
	g_game.map.towns.addTown(1, town);

	g_dispatcher.start();
	g_threadPool.start(1);
	RuntimeGuard runtime;
	WorldEventsGuard world;

	// Seed accounts and players in the disposable database.
	execSql(fmt::format("INSERT IGNORE INTO `accounts` (`id`, `name`, `password`) VALUES "
	                    "({}, 'audit_acc_empty', 'x'), ({}, 'audit_acc_a', 'x'), ({}, 'audit_acc_b', 'x')",
	                    ACCOUNT_EMPTY, ACCOUNT_DATA_A, ACCOUNT_DATA_B));
	execSql(fmt::format("INSERT IGNORE INTO `players` (`id`, `name`, `account_id`, `town_id`, `conditions`) VALUES "
	                    "({}, 'AuditPlayerA', {}, 1, ''), ({}, 'AuditPlayerB', {}, 1, '')",
	                    PLAYER_A, ACCOUNT_DATA_A, PLAYER_B, ACCOUNT_DATA_B));

	auto playerA = std::make_shared<Player>(nullptr);
	initPlayer(*playerA, PLAYER_A, "AuditPlayerA", 1);
	playerA->setID();

	// Saving world state is selective and must still persist edits and deletions.
	dispatch([&] {
		constexpr uint32_t activeHouseId = 9106;
		auto house = g_game.map.houses.addHouse(activeHouseId);
		house->setName("First name");
		house->setTownId(1);
		house->setRent(500);
		CHECK(IOMapSerialize::saveHouseInfo());

		// A real database change after a save must be reconciled from the live house.
		execSql("UPDATE `houses` SET `name`='obsolete', `bid`=321 WHERE `id`=9106");
		execSql("INSERT INTO `houses` (`id`, `owner`, `name`) VALUES (9107,0,'Removed from map')");
		execSql("INSERT INTO `house_lists` (`house_id`, `listid`, `list`) VALUES (9107,256,'Orphan')");
		execSql("INSERT INTO `tile_store` (`house_id`, `data`) VALUES (9107,X'010203')");
		house->setAccessList(GUEST_LIST, "AuditPlayerA");
		CHECK(IOMapSerialize::saveHouseInfo());
		CHECK(queryNumber("SELECT COUNT(*) AS value FROM `houses` WHERE `id`=9106 AND `name`='First name' AND `bid`=321") == 1);
		CHECK(queryNumber("SELECT COUNT(*) AS value FROM `house_lists` WHERE `house_id`=9106 AND `list`='AuditPlayerA'") == 1);
		CHECK(queryNumber("SELECT COUNT(*) AS value FROM `house_lists` WHERE `house_id`=9107") == 0);

		auto tile = std::make_shared<HouseTile>(101, 100, 7, house);
		house->addTile(tile);
		auto coins = Item::CreateItem(ITEM_GOLD_COIN, 75);
		CHECK(coins);
		tile->internalAddThing(0, coins.get());
		CHECK(IOMapSerialize::saveHouse(house.get()));
		const auto contents = queryNumber("SELECT CRC32(`data`) AS value FROM `tile_store` WHERE `house_id`=9106");
		CHECK(IOMapSerialize::saveHouseItems());
		CHECK(queryNumber("SELECT COUNT(*) AS value FROM `tile_store` WHERE `house_id`=9107") == 0);
		CHECK(queryNumber("SELECT CRC32(`data`) AS value FROM `tile_store` WHERE `house_id`=9106") == contents);

		coins->setItemCount(25);
		CHECK(IOMapSerialize::saveHouseItems());
		const auto newContents = queryNumber("SELECT CRC32(`data`) AS value FROM `tile_store` WHERE `house_id`=9106");
		CHECK(newContents != contents);
		CHECK(IOMapSerialize::saveHouseItems());
		CHECK(queryNumber("SELECT CRC32(`data`) AS value FROM `tile_store` WHERE `house_id`=9106") == newContents);
		CHECK(IOMapSerialize::saveHouseInfo());
		house->setAccessList(GUEST_LIST, "");
		CHECK(IOMapSerialize::saveHouseInfo());
		CHECK(queryNumber("SELECT COUNT(*) AS value FROM `house_lists` WHERE `house_id`=9106") == 0);
	});

	dispatch([&] {
		auto& kv = KVStore::getInstance();
		const std::string key = "audit.save.dirty";
		CHECK(kv.save(key, ValueWrapper(int32_t{10})));
		CHECK(kv.get(key).has_value());
		execSql("DELETE FROM `kv_store` WHERE `key_name`='audit.save.dirty'");
		CHECK(kv.saveAll());
		CHECK(queryNumber("SELECT COUNT(*) AS value FROM `kv_store` WHERE `key_name`='audit.save.dirty'") == 0);

		kv.set(key, ValueWrapper(int32_t{25}));
		execSql("CREATE TRIGGER audit_kv_fail BEFORE INSERT ON `kv_store` FOR EACH ROW "
		        "SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='audit: forced KV failure'");
		CHECK(!kv.saveAll());
		execSql("DROP TRIGGER audit_kv_fail");
		CHECK(queryNumber("SELECT COUNT(*) AS value FROM `kv_store` WHERE `key_name`='audit.save.dirty'") == 0);
		CHECK(kv.saveAll());
		CHECK(queryNumber("SELECT COUNT(*) AS value FROM `kv_store` WHERE `key_name`='audit.save.dirty'") == 1);
		kv.remove(key);
		CHECK(kv.saveAll());
		CHECK(queryNumber("SELECT COUNT(*) AS value FROM `kv_store` WHERE `key_name`='audit.save.dirty'") == 0);

		g_game.setStorageValue(9108, 50);
		CHECK(g_game.saveGameStorageValues());
		CHECK(queryNumber("SELECT `value` AS value FROM `game_storage` WHERE `key`=9108") == 50);
		g_game.setStorageValue(9108, std::nullopt);
		CHECK(g_game.saveGameStorageValues());
		CHECK(queryNumber("SELECT COUNT(*) AS value FROM `game_storage` WHERE `key`=9108") == 0);
	});

	// 1. Monotonic WAL generation prevents ABA collision (S1 -> S2 -> S3 with identical SQL to S1).
	dispatch([&] {
		playerA->setBankBalance(1000);
		auto s1 = IOLoginData::buildPlayerSave(playerA.get());
		CHECK(s1.has_value());
		CHECK(SaveManagerTestAccess::writeWal(g_saveManager, PLAYER_A, *s1));

		playerA->setBankBalance(2000);
		auto s2 = IOLoginData::buildPlayerSave(playerA.get());
		CHECK(s2.has_value());
		CHECK(SaveManagerTestAccess::writeWal(g_saveManager, PLAYER_A, *s2));

		// Revert to identical SQL state as S1.
		playerA->setBankBalance(1000);
		auto s3 = IOLoginData::buildPlayerSave(playerA.get());
		CHECK(s3.has_value());
		CHECK(SaveManagerTestAccess::writeWal(g_saveManager, PLAYER_A, *s3));
		CHECK(s1->walClearQuery != s3->walClearQuery);

		// Executing S1 must NOT delete S3's newer WAL generation.
		CHECK(IOLoginData::flushPlayerSaveChecked(*s1) == IOLoginData::FlushResult::Committed);
		CHECK(queryNumber(fmt::format("SELECT COUNT(*) AS value FROM `player_save_async_pending` WHERE `guid`={}", PLAYER_A)) > 0);

		// Executing S3 clears its own matching WAL generation.
		CHECK(IOLoginData::flushPlayerSaveChecked(*s3) == IOLoginData::FlushResult::Committed);
		CHECK(queryNumber(fmt::format("SELECT COUNT(*) AS value FROM `player_save_async_pending` WHERE `guid`={}", PLAYER_A)) == 0);
	});

	// 2. 100 rapid saves coalesce cleanly with final balance, nested container, and stackable count preserved.
	{
		std::promise<void> releaseGate;
		auto gate = releaseGate.get_future().share();
		auto blocker = g_threadPool.submit_task([gate] { gate.wait(); });

		dispatch([&] {
			auto bag = Item::CreateItem(ITEM_BAG);
			CHECK(bag != nullptr);
			auto coins = Item::CreateItem(ITEM_GOLD_COIN, 75);
			CHECK(coins != nullptr);
			bag->getContainer()->internalAddThing(coins.get());
			static_cast<Cylinder&>(*playerA).internalAddThing(CONST_SLOT_BACKPACK, bag.get());

			for (uint64_t i = 1; i <= 100; ++i) {
				playerA->setBankBalance(10000 + i);
				CHECK(g_saveManager.savePlayer(playerA.get()));
			}
		});

		releaseGate.set_value();
		blocker.get();
		drainReactorUntil([&] { return !g_saveManager.hasPendingPlayerSave(PLAYER_A); });

		dispatch([&] {
			CHECK(queryNumber(fmt::format("SELECT `balance` AS value FROM `players` WHERE `id`={}", PLAYER_A)) == 10100);
			CHECK(queryNumber(fmt::format("SELECT COALESCE(SUM(`count`),0) AS value FROM `player_items` WHERE `player_id`={} AND `itemtype`={}",
			                              PLAYER_A, static_cast<uint16_t>(ITEM_GOLD_COIN))) == 75);
			CHECK(queryNumber(fmt::format("SELECT COUNT(*) AS value FROM `player_save_async_pending` WHERE `guid`={}", PLAYER_A)) == 0);
		});
	}

	// 3. Offline savePlayerSync while an async flush is in flight must reject WITHOUT queueing stale state.
	{
		std::promise<void> releaseGate;
		auto gate = releaseGate.get_future().share();
		auto blocker = g_threadPool.submit_task([gate] { gate.wait(); });

		dispatch([&] {
			playerA->setBankBalance(55555);
			CHECK(g_saveManager.savePlayer(playerA.get()));
			CHECK(g_saveManager.hasPendingPlayerSave(PLAYER_A));

			Player staleOffline(nullptr);
			CHECK(staleOffline.isOffline());
			initPlayer(staleOffline, PLAYER_A, "AuditPlayerA", 1);
			staleOffline.setBankBalance(11111);

			// Must return false and MUST NOT overwrite pendingFlushes/WAL with stale offline state.
			CHECK(!g_saveManager.savePlayerSync(&staleOffline));
			CHECK(!SaveManagerTestAccess::hasPendingQueued(g_saveManager, PLAYER_A));
		});

		releaseGate.set_value();
		blocker.get();
		drainReactorUntil([&] { return !g_saveManager.hasPendingPlayerSave(PLAYER_A); });

		dispatch([&] {
			CHECK(queryNumber(fmt::format("SELECT `balance` AS value FROM `players` WHERE `id`={}", PLAYER_A)) == 55555);
		});
	}

	// 4. DepotChest modified directly (without opening DepotLocker) must still persist to player_depotitems.
	dispatch([&] {
		Player depotPlayer(nullptr);
		initPlayer(depotPlayer, PLAYER_B, "AuditPlayerB", 1);
		DepotChest* chest = depotPlayer.getDepotChest(1, true);
		CHECK(chest != nullptr);
		auto gold = Item::CreateItem(ITEM_GOLD_COIN, 42);
		CHECK(gold != nullptr);
		CHECK(g_game.internalAddItem(chest, gold.get(), INDEX_WHEREEVER, FLAG_NOLIMIT) == RETURNVALUE_NOERROR);
		CHECK(g_saveManager.savePlayerSync(&depotPlayer));
		CHECK(queryNumber(fmt::format("SELECT COALESCE(SUM(`count`),0) AS value FROM `player_depotitems` WHERE `player_id`={} AND `itemtype`={}",
		                              PLAYER_B, static_cast<uint16_t>(ITEM_GOLD_COIN))) == 42);

		// Removing the item must also persist (no ghost depot dupe on relog).
		CHECK(g_game.internalRemoveItem(gold.get(), 42) == RETURNVALUE_NOERROR);
		CHECK(g_saveManager.savePlayerSync(&depotPlayer));
		CHECK(queryNumber(fmt::format("SELECT COUNT(*) AS value FROM `player_depotitems` WHERE `player_id`={}", PLAYER_B)) == 0);
	});

	// 4b. Game::saveGameState reentrancy guard ignores nested calls cleanly.
	dispatch([&] {
		g_game.saveGameState(false, "manual");
		CHECK(!g_game.isSavingGameState());
	});

	// Keep the SQL worker blocked while the scheduled save captures state. Both
	// the dispatcher and its login barrier must remain usable before SQL starts.
	{
		auto playerB = std::make_shared<Player>(nullptr);
		initPlayer(*playerB, PLAYER_B, "AuditPlayerB", 1);
		std::promise<void> releaseGate;
		auto gate = releaseGate.get_future().share();
		auto blocker = g_threadPool.submit_task([gate] {
			return gate.wait_for(std::chrono::seconds(4)) == std::future_status::ready;
		});
		bool loginMayContinue = false;
		dispatch([&] {
			g_game.setStorageValue(9110, 100);
			playerA->setBankBalance(443210);
			playerB->setBankBalance(443211);
			g_game.saveGameState(false, "scheduled-hourly");
			CHECK(g_saveManager.isSaving());
			SaveManagerTestAccess::queueScheduledPlayers(g_saveManager, {playerA.get(), playerB.get()});
			g_saveManager.drainPlayerFlushAsync(PLAYER_A, [&](bool ok) { loginMayContinue = ok; });
		});
		dispatch([&] {
			CHECK(g_saveManager.isSaving());
			CHECK(!loginMayContinue);
			CHECK(queryNumber("SELECT COUNT(*) AS value FROM game_storage WHERE `key`=9110") == 0);
			g_game.setStorageValue(9110, 200);
		});

		// A newer logout save must not be overwritten by the older scheduled WAL.
		releaseGate.set_value();
		CHECK(blocker.get());
		dispatch([&] {
			playerA->setBankBalance(443212);
			CHECK(g_saveManager.savePlayer(playerA.get()));
		});
		drainReactorUntil([&] {
			return loginMayContinue && !g_saveManager.isSaving() && !g_saveManager.hasPendingPlayerSave(PLAYER_A);
		});
		dispatch([&] {
			CHECK(queryNumber("SELECT `value` AS value FROM game_storage WHERE `key`=9110") == 100);
			CHECK(queryNumber(fmt::format("SELECT balance AS value FROM players WHERE id={}", PLAYER_A)) == 443212);
			CHECK(queryNumber(fmt::format("SELECT balance AS value FROM players WHERE id={}", PLAYER_B)) == 443211);
			CHECK(queryNumber(fmt::format(
			    "SELECT COUNT(*) AS value FROM player_save_async_pending WHERE guid IN ({},{})", PLAYER_A, PLAYER_B)) == 0);
			CHECK(g_game.saveGameStorageValues());
			CHECK(queryNumber("SELECT `value` AS value FROM game_storage WHERE `key`=9110") == 200);
		});
	}

	// 5. Daily reward storage save while async flush is in flight routes through ordered SaveManager queue.
	{
		std::promise<void> releaseGate;
		auto gate = releaseGate.get_future().share();
		auto blocker = g_threadPool.submit_task([gate] { gate.wait(); });

		dispatch([&] {
			playerA->setStorageValue(STORAGE_DAILY_REWARD_STREAK, 1);
			CHECK(g_saveManager.savePlayer(playerA.get()));

			playerA->setStorageValue(STORAGE_DAILY_REWARD_STREAK, 2);
			CHECK(IOLoginData::savePlayerDailyRewardStorages(playerA.get()));
		});

		releaseGate.set_value();
		blocker.get();
		drainReactorUntil([&] { return !g_saveManager.hasPendingPlayerSave(PLAYER_A); });

		dispatch([&] {
			CHECK(queryNumber(fmt::format("SELECT `value` AS value FROM `player_storage` WHERE `player_id`={} AND `key`={}",
			                              PLAYER_A, static_cast<uint32_t>(STORAGE_DAILY_REWARD_STREAK))) == 2);
		});
	}

	// 6. Account storage save does not break on empty account map + mandatory degraded saveAll still persists world state.
	dispatch([&] {
		// Create an empty entry for ACCOUNT_EMPTY and non-empty entries for A and B.
		g_game.setAccountStorageValue(ACCOUNT_EMPTY, 500, 1);
		g_game.setAccountStorageValue(ACCOUNT_EMPTY, 500, -1);
		g_game.setAccountStorageValue(ACCOUNT_DATA_A, 501, 111);
		g_game.setAccountStorageValue(ACCOUNT_DATA_B, 502, 222);
		g_game.setStorageValue(91001, 777);
		g_game.setStorageValue(91002, 888);
		KVStore::getInstance().set("audit.degraded.key", ValueWrapper(int32_t{4242}));

		// Inject a stuck earlier save cycle and trigger mandatory saveAll.
		SaveManagerTestAccess::injectStuckSaveCycle(g_saveManager, 999999);
		g_saveManager.saveAll("shutdown", true);
		SaveManagerTestAccess::clearStuckSaveCycle(g_saveManager, 999999);

		CHECK(queryNumber(fmt::format("SELECT `value` AS value FROM `account_storage` WHERE `account_id`={} AND `key`=501", ACCOUNT_DATA_A)) == 111);
		CHECK(queryNumber(fmt::format("SELECT `value` AS value FROM `account_storage` WHERE `account_id`={} AND `key`=502", ACCOUNT_DATA_B)) == 222);
		CHECK(queryNumber("SELECT `value` AS value FROM `game_storage` WHERE `key`=91001") == 777);
		CHECK(queryNumber("SELECT `value` AS value FROM `game_storage` WHERE `key`=91002") == 888);
		CHECK(queryNumber("SELECT COUNT(*) AS value FROM `kv_store` WHERE `key_name`='audit.degraded.key'") == 1);
	});

	// 7. House transfer aborts cleanly if offline owner has a pending async save, and payHouses updates online owners directly.
	{
		std::promise<void> releaseGate;
		auto gate = releaseGate.get_future().share();
		auto blocker = g_threadPool.submit_task([gate] { gate.wait(); });

		auto house = std::make_shared<House>(HOUSE_ID);
		house->setName("Audit House");
		house->setTownId(1);
		house->setRent(500);
		house->setPaidUntil(1);
		execSql(fmt::format("INSERT IGNORE INTO `houses` (`id`, `owner`, `paid`, `warnings`, `name`, `rent`, `town_id`, `size`, `beds`) "
		                    "VALUES ({}, {}, 1, 0, 'Audit House', 500, 1, 1, 0)", HOUSE_ID, PLAYER_B));

		dispatch([&] {
			CHECK(house->setOwner(PLAYER_B, false));
			auto playerB = std::make_shared<Player>(nullptr);
			initPlayer(*playerB, PLAYER_B, "AuditPlayerB", 1);
			playerB->setID();
			playerB->setBankBalance(7777);
			CHECK(g_saveManager.savePlayer(playerB.get()));
			// Offline owner PLAYER_B has an async save in flight: setOwner(0, true) must abort before touching DB.
			CHECK(!house->setOwner(0, true));
			CHECK(house->getOwner() == PLAYER_B);
			CHECK(queryNumber(fmt::format("SELECT `owner` AS value FROM `houses` WHERE `id`={}", HOUSE_ID)) == PLAYER_B);
		});

		releaseGate.set_value();
		blocker.get();
		drainReactorUntil([&] { return !g_saveManager.hasPendingPlayerSave(PLAYER_B); });
	}

	// 8. Login barrier (drainPlayerFlushAsync) waits for in-flight flush and WAL recovery is idempotent.
	{
		std::promise<void> releaseGate;
		auto gate = releaseGate.get_future().share();
		auto blocker = g_threadPool.submit_task([gate] { gate.wait(); });

		std::atomic<bool> barrierFired{false};
		bool barrierResult = false;
		dispatch([&] {
			playerA->setBankBalance(88888);
			CHECK(g_saveManager.savePlayer(playerA.get()));
			g_saveManager.drainPlayerFlushAsync(PLAYER_A, [&](bool ok) {
				barrierResult = ok;
				barrierFired.store(true, std::memory_order_release);
			});
		});

		TaskReactorTestAccess::runOnceAsOwner(g_reactor);
		CHECK(!barrierFired.load(std::memory_order_acquire));

		releaseGate.set_value();
		blocker.get();
		drainReactorUntil([&] { return barrierFired.load(std::memory_order_acquire); });
		CHECK(barrierResult);
		CHECK(queryNumber(fmt::format("SELECT `balance` AS value FROM `players` WHERE `id`={}", PLAYER_A)) == 88888);

		// Leave a durable WAL row and verify recoverPendingFlushes replays it idempotently.
		dispatch([&] {
			playerA->setBankBalance(99999);
			auto snap = IOLoginData::buildPlayerSave(playerA.get());
			CHECK(snap.has_value());
			CHECK(SaveManagerTestAccess::writeWal(g_saveManager, PLAYER_A, *snap));

			SaveManager recovered;
			recovered.recoverPendingFlushes();
			CHECK(!recovered.hasFailedRecovery(PLAYER_A));
			CHECK(queryNumber(fmt::format("SELECT `balance` AS value FROM `players` WHERE `id`={}", PLAYER_A)) == 99999);
			CHECK(queryNumber(fmt::format("SELECT COUNT(*) AS value FROM `player_save_async_pending` WHERE `guid`={}", PLAYER_A)) == 0);
		});
	}

	// 9. saveAll batches the WAL: every generation is durable before any worker runs,
	//    a repeated GUID keeps only its newest snapshot, and each worker clears its own WAL.
	{
		std::promise<void> releaseGate;
		auto gate = releaseGate.get_future().share();
		auto blocker = g_threadPool.submit_task([gate] { gate.wait(); });

		auto playerB = std::make_shared<Player>(nullptr);
		initPlayer(*playerB, PLAYER_B, "AuditPlayerB", 1);
		playerB->setID();

		dispatch([&] {
			playerA->setBankBalance(123400);
			playerB->setBankBalance(123402);
			CHECK(SaveManagerTestAccess::scheduleBatched(g_saveManager, {playerA.get(), playerB.get()}) == 0);
			CHECK(!SaveManagerTestAccess::isDeferringWal(g_saveManager));
			CHECK(queryNumber(fmt::format(
			    "SELECT COUNT(*) AS value FROM `player_save_async_pending` WHERE `guid` IN ({},{}) AND `query_index`=0",
			    PLAYER_A, PLAYER_B)) == 2);
		});

		releaseGate.set_value();
		blocker.get();
		drainReactorUntil([&] {
			return !g_saveManager.hasPendingPlayerSave(PLAYER_A) && !g_saveManager.hasPendingPlayerSave(PLAYER_B);
		});

		dispatch([&] {
			CHECK(queryNumber(fmt::format("SELECT `balance` AS value FROM `players` WHERE `id`={}", PLAYER_A)) == 123400);
			CHECK(queryNumber(fmt::format("SELECT `balance` AS value FROM `players` WHERE `id`={}", PLAYER_B)) == 123402);
			CHECK(queryNumber(fmt::format("SELECT COUNT(*) AS value FROM `player_save_async_pending` WHERE `guid` IN ({},{})",
			                              PLAYER_A, PLAYER_B)) == 0);
		});

		// Duplicate GUID inside one batch: the deferred entry is replaced, never written twice.
		std::promise<void> releaseGate2;
		auto gate2 = releaseGate2.get_future().share();
		auto blocker2 = g_threadPool.submit_task([gate2] { gate2.wait(); });
		dispatch([&] {
			g_saveManager.saveAll("audit-noop-guard"); // no online players: must not leave deferral on
			CHECK(!SaveManagerTestAccess::isDeferringWal(g_saveManager));
			playerA->setBankBalance(500001);
			auto duplicate = std::make_shared<Player>(nullptr);
			initPlayer(*duplicate, PLAYER_A, "AuditPlayerA", 1);
			duplicate->setBankBalance(500002);
			CHECK(SaveManagerTestAccess::scheduleBatched(g_saveManager, {playerA.get(), duplicate.get(), playerB.get()}) == 0);
			CHECK(queryNumber(fmt::format(
			    "SELECT COUNT(*) AS value FROM `player_save_async_pending` WHERE `guid`={} AND `query_index`=0", PLAYER_A)) == 1);
		});
		releaseGate2.set_value();
		blocker2.get();
		drainReactorUntil([&] {
			return !g_saveManager.hasPendingPlayerSave(PLAYER_A) && !g_saveManager.hasPendingPlayerSave(PLAYER_B) &&
			       !g_saveManager.isSaving();
		});
		dispatch([&] {
			CHECK(queryNumber(fmt::format("SELECT `balance` AS value FROM `players` WHERE `id`={}", PLAYER_A)) == 500002);
			CHECK(queryNumber(fmt::format("SELECT COUNT(*) AS value FROM `player_save_async_pending` WHERE `guid` IN ({},{})",
			                              PLAYER_A, PLAYER_B)) == 0);
		});
	}

	// 10. KV negative cache: a confirmed miss is served from RAM, set()/remove() and
	//     forceLoad keep their meaning.
	dispatch([&] {
		auto& kv = KVStore::getInstance();
		const std::string missing = "audit.negative.cache";
		const std::string later = "audit.negative.cache.later";
		execSql("DELETE FROM `kv_store` WHERE `key_name` IN ('audit.negative.cache','audit.negative.cache.later')");

		CHECK(!kv.get(missing).has_value());
		// Written behind the cache (bypassing set()): proves the miss no longer reaches SQL.
		CHECK(kv.save(missing, ValueWrapper(int32_t{7})));
		CHECK(!kv.get(missing).has_value());
		const auto forced = kv.get(missing, true);
		CHECK(forced.has_value() && forced->get<IntType>() == 7);
		CHECK(kv.get(missing).has_value());

		CHECK(!kv.get(later).has_value());
		kv.set(later, ValueWrapper(int32_t{9}));
		const auto afterSet = kv.get(later);
		CHECK(afterSet.has_value() && afterSet->get<IntType>() == 9);
		kv.remove(later);
		CHECK(!kv.get(later).has_value());
		execSql("DELETE FROM `kv_store` WHERE `key_name` IN ('audit.negative.cache','audit.negative.cache.later')");
	});

	// 11. An absence mark expires, so a row written by another process is read once
	//     the TTL passes; a miss read across a store mutation is never cached.
	dispatch([&] {
		using namespace std::chrono_literals;
		auto& kv = KVStore::getInstance();
		const std::string external = "audit.negative.external";
		const std::string raced = "audit.negative.raced";
		const std::string other = "audit.negative.other";
		execSql("DELETE FROM `kv_store` WHERE `key_name` LIKE 'audit.negative.%'");

		KVStoreTestAccess::setAbsentKeyTtl(kv, 50ms);
		CHECK(!kv.get(external).has_value());
		CHECK(kv.save(external, ValueWrapper(int32_t{11}))); // another writer, behind the cache
		CHECK(!kv.get(external).has_value());                // mark still trusted
		std::this_thread::sleep_for(120ms);
		const auto expired = kv.get(external);
		CHECK(expired.has_value() && expired->get<IntType>() == 11);

		const uint64_t before = KVStoreTestAccess::epoch(kv);
		kv.set(other, ValueWrapper(int32_t{1})); // mutation while "SQL" was being read
		const size_t marks = KVStoreTestAccess::absentCount(kv);
		KVStoreTestAccess::rememberAbsent(kv, raced, before);
		CHECK(KVStoreTestAccess::absentCount(kv) == marks);
		CHECK(kv.save(raced, ValueWrapper(int32_t{5})));
		const auto racedValue = kv.get(raced);
		CHECK(racedValue.has_value() && racedValue->get<IntType>() == 5);

		KVStoreTestAccess::setAbsentKeyTtl(kv, KVStore::ABSENT_KEY_TTL);
		kv.remove(other);
		execSql("DELETE FROM `kv_store` WHERE `key_name` LIKE 'audit.negative.%'");
	});
}

int main()
{
	if (!std::getenv("TFS_TEST_DB_NAME")) {
		std::cout << "[SKIP] TFS_TEST_DB_NAME is required for real MySQL save-system tests\n";
		return 77;
	}
	return tfs::tests::run();
}
