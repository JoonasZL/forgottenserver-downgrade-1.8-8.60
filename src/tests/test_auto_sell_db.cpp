#include "../otpch.h"

#include "../auto_sell.h"
#include "../chat.h"
#include "../configmanager.h"
#include "../events.h"
#include "../game.h"
#include "../globalevent.h"
#include "../iologindata.h"
#include "../logger.h"
#include "../movement.h"
#include "../player.h"
#include "../scriptmanager.h"
#include "../store/store_catalog.h"
#include "../store/store_service.h"
#include "../storeinbox.h"
#include "../tasks.h"
#include "../thread_pool.h"
#include "../tile.h"
#include "../vocation.h"
#include "disposable_database.h"

extern Game g_game;
extern Vocations g_vocations;
extern Chat* g_chat;
extern GlobalEvents* g_globalEvents;

struct TaskReactorTestAccess
{
	static void run(TaskReactor& reactor)
	{
		const auto previous = TaskReactor::currentReactor;
		TaskReactor::currentReactor = &reactor;
		reactor.runOnce();
		TaskReactor::currentReactor = previous;
	}
};

namespace {
struct Runtime
{
	Chat chat;
	GlobalEvents globalEvents;
	Events events;
	Chat* previousChat = std::exchange(g_chat, &chat);
	GlobalEvents* previousGlobalEvents = std::exchange(g_globalEvents, &globalEvents);
	Events* previousEvents = std::exchange(g_events, &events);

	Runtime()
	{
		g_dispatcher.start();
		g_threadPool.start(1);
	}

	~Runtime()
	{
		g_threadPool.shutdown();
		g_dispatcher.stop();
		g_reactor.drain();
		g_dispatcher.shutdown();
		g_chat = previousChat;
		g_globalEvents = previousGlobalEvents;
		g_events = previousEvents;
	}
};

void runOnDispatcher(const std::function<void()>& body)
{
	std::exception_ptr error;
	bool ran = false;
	CHECK(g_dispatcher.addTask([&] {
		ran = true;
		try { body(); } catch (...) { error = std::current_exception(); }
	}));
	TaskReactorTestAccess::run(g_reactor);
	CHECK(ran);
	if (error) std::rethrow_exception(error);
}

void sql(std::string_view query) { CHECK(Database::getInstance().executeQuery(query)); }

uint64_t number(std::string_view query)
{
	const auto row = Database::getInstance().storeQuery(query);
	CHECK(row != nullptr);
	return row->getNumber<uint64_t>("value");
}

void checkPurchaseState(uint64_t coins, uint64_t purchases)
{
	CHECK(number("SELECT tibia_coins AS value FROM accounts WHERE id=920001") == coins);
	CHECK(number("SELECT COUNT(*) AS value FROM shop_history WHERE account=920001") == purchases);
}
} // namespace

TEST_CASE(auto_sell_purchase_and_loot)
{
	connectDisposableDatabase();
	CHECK(initLogger());
	CHECK(ScriptingManager::getInstance().loadPreItems());
	struct LuaMovementCleanup {
		~LuaMovementCleanup() { g_moveEvents.reset(); }
	} luaMovementCleanup;
	CHECK(Item::items.loadFromOtb("data/items/items.otb"));
	CHECK(Item::items.loadFromXml());
	CHECK(g_game.groups.load());
	CHECK(g_vocations.loadFromXml());
	CHECK(g_game.map.towns.addTown(1, std::make_shared<Town>(1)));
	CHECK(StoreManager::getInstance().loadCatalog());
	ConfigManager::setBoolean(ConfigManager::AUTOLOOT_ENABLED, true);
	ConfigManager::setBoolean(ConfigManager::AUTOLOOT_GOLD_POUCH, false);
	ConfigManager::setBoolean(ConfigManager::QUICK_LOOT_ENABLED, true);
	ConfigManager::setInteger(ConfigManager::AUTOLOOT_MAXITEMS_FREE, 5);

	sql("DROP TRIGGER IF EXISTS test_auto_sell_storage_failure");
	sql("DELETE FROM shop_history WHERE account=920001");
	sql("DELETE FROM player_autolootconfig WHERE player_id=920001");
	sql("DELETE FROM player_storage WHERE player_id=920001");
	sql("DELETE FROM players WHERE id=920001");
	sql("DELETE FROM accounts WHERE id=920001");
	sql("INSERT INTO accounts (id,name,password,tibia_coins) VALUES (920001,'autosell-test','',500)");
	sql("INSERT INTO players (id,name,account_id,conditions) VALUES (920001,'Auto Sell Canary',920001,'')");
	const uint16_t itemId = Item::items.getItemIdByName("throwing knife");
	CHECK(itemId != 0);
	auto& type = Item::items.getItemType(itemId);
	CHECK(type.stackable);
	type.sellPrice = 20;
	// The normal login path loads an enabled Auto Loot list into the player.
	PropWriteStream config;
	config.write<uint16_t>(1);
	config.write<uint16_t>(itemId);
	config.write<uint16_t>(0);
	config.write<uint8_t>(1);
	config.writeString(type.name);
	config.write<uint8_t>(0);
	config.write<uint8_t>(0);
	config.write<uint8_t>(1);
	const auto blob = config.getStream();
	sql("INSERT INTO player_autolootconfig VALUES (920001," +
	    Database::getInstance().escapeBlob(blob.data(), blob.size()) + ")");
	Runtime runtime;
	auto player = std::make_shared<Player>(nullptr);
	CHECK(IOLoginData::loadPlayerById(player.get(), 920001, true));
	player->setID();

	runOnDispatcher([&] {
		auto& store = StoreService::getInstance();
		auto buy = [&](uint32_t id, bool autoLootOnly = false) {
			store.clearRateLimit(player->getID());
			return store.purchase(*player, id, {}, autoLootOnly).success;
		};
		const auto stored = [](uint32_t key) {
			return number(fmt::format("SELECT COALESCE(MAX(value),0) AS value FROM player_storage "
			                          "WHERE player_id=920001 AND `key`={}", key));
		};
		CHECK(!buy(1001, true));
		ConfigManager::setBoolean(ConfigManager::AUTOLOOT_ENABLED, false);
		CHECK(!buy(8004));
		ConfigManager::setBoolean(ConfigManager::AUTOLOOT_ENABLED, true);
		checkPurchaseState(500, 0);

		sql("CREATE TRIGGER test_auto_sell_storage_failure BEFORE INSERT ON player_storage FOR EACH ROW "
		    "SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Auto Sell test: reject character save'");
		CHECK(!buy(8004));
		checkPurchaseState(500, 0);
		CHECK(stored(AutoSell::ExpiryStorage) == 0);
		CHECK(!player->getStorageValue(AutoSell::ExpiryStorage));
		sql("DROP TRIGGER test_auto_sell_storage_failure");

		CHECK(buy(8004, true));
		const auto firstExpiry = stored(AutoSell::ExpiryStorage);
		CHECK(firstExpiry >= static_cast<uint64_t>(time(nullptr)) + AutoSell::TimedDuration - 2);
		CHECK(buy(8004));
		CHECK(stored(AutoSell::ExpiryStorage) == firstExpiry + AutoSell::TimedDuration);
		CHECK(buy(8005) && buy(8005, true));
		CHECK(player->getAutoLootItemLimit() == 35);
		CHECK(stored(AutoSell::ExtraSlotsStorage) == 2);
		CHECK(!buy(8005));
		CHECK(buy(8003));
		CHECK(stored(AutoSell::PermanentStorage) == 1);
		CHECK(!buy(8003) && !buy(8004));
		checkPurchaseState(40, 5);

		auto tile = std::make_shared<DynamicTile>(100, 100, 7);
		auto corpse = std::make_shared<Container>(ITEM_BAG, 20);
		tile->internalAddThing(corpse.get());
		auto regular = Item::CreateItem(itemId, 3);
		auto special = Item::CreateItem(itemId, 2);
		special->setCustomAttribute("autosell-test-protected", true);
		corpse->internalAddThing(regular.get());
		corpse->internalAddThing(special.get());
		player->setBankBalance(0);
		corpse->setCorpseOwner(player->getID() + 1);
		player->lootCorpse(corpse.get());
		CHECK(player->getBankBalance() == 0 && regular->getParent() == corpse.get());
		corpse->setCorpseOwner(player->getID());
		player->lootCorpse(corpse.get());
		CHECK(player->getBankBalance() == 60 && regular->isRemoved());
		const auto remainingLoot = [&] {
			return corpse->getItemTypeCount(itemId) + player->getItemTypeCount(itemId) +
			       player->getStoreInbox()->getItemTypeCount(itemId);
		};
		CHECK(remainingLoot() == 2);
		player->lootCorpse(corpse.get());
		CHECK(player->getBankBalance() == 60);

		player->setStorageValueWithoutNotification(AutoSell::PausedStorage, 1);
		auto pausedLoot = Item::CreateItem(itemId, 2);
		corpse->internalAddThing(pausedLoot.get());
		player->lootCorpse(corpse.get());
		CHECK(player->getBankBalance() == 60 && remainingLoot() == 4);

		player->setStorageValueWithoutNotification(AutoSell::PausedStorage, std::nullopt);
		player->setBankBalance(std::numeric_limits<uint64_t>::max() - 10);
		auto overflowLoot = Item::CreateItem(itemId, 2);
		corpse->internalAddThing(overflowLoot.get());
		player->lootCorpse(corpse.get());
		CHECK(player->getBankBalance() == std::numeric_limits<uint64_t>::max() - 10);
		CHECK(remainingLoot() == 6);

		// Production uses Quick Loot. Verify that it honors its own loot filter
		// before offering an eligible item to the same Auto Sell routine.
		const Position position(101, 100, 7);
		auto playerTile = std::make_unique<DynamicTile>(position.x, position.y, position.z);
		for (uint32_t id = 100; id < Item::items.size(); ++id) {
			const auto& ground = Item::items[static_cast<uint16_t>(id)];
			if (ground.isGroundTile() && !ground.blockSolid) {
				playerTile->internalAddThing(Item::CreateItem(static_cast<uint16_t>(id)).get());
				break;
			}
		}
		g_game.map.setTile(position, std::move(playerTile));
		CHECK(g_game.internalPlaceCreature(player.get(), position, false, true));
		struct PlacedPlayer {
			Player& player;
			~PlacedPlayer() { g_game.removeCreature(&player); }
		} placed{*player};
		auto quickCorpse = std::make_shared<Container>(ITEM_BAG, 20);
		tile->internalAddThing(quickCorpse.get());
		quickCorpse->setCorpseOwner(player->getID());
		auto quickLoot = Item::CreateItem(itemId, 2);
		quickCorpse->internalAddThing(quickLoot.get());
		player->setBankBalance(0);
		player->setQuickLootBlackWhitelist(QUICKLOOTFILTER_SKIPPEDLOOT, {itemId});
		g_game.playerQuickLootCorpse(player->getID(), quickCorpse.get());
		CHECK(player->getBankBalance() == 0 && quickLoot->getParent() == quickCorpse.get());
		player->setQuickLootBlackWhitelist(QUICKLOOTFILTER_SKIPPEDLOOT, {});
		g_game.playerQuickLootCorpse(player->getID(), quickCorpse.get());
		CHECK(player->getBankBalance() == 40 && quickLoot->isRemoved());
		g_game.playerQuickLootCorpse(player->getID(), quickCorpse.get());
		CHECK(player->getBankBalance() == 40);
	});
}

int main()
{
	if (!std::getenv("TFS_TEST_DB_NAME")) return 77;
	return tfs::tests::run();
}
