#include "../otpch.h"

#include "../ascension.h"
#include "../container.h"
#include "../game.h"
#include "../guild.h"
#include "../monster.h"
#include "../player.h"
#include "../save_manager.h"
#include "../scriptmanager.h"
#include "../thread_pool.h"
#include "../vocation.h"
#include "disposable_database.h"
#include "protocolgame_audit_support.h"
#include "test_support.h"

#include <filesystem>
#include <fstream>

extern Game g_game;
extern Vocations g_vocations;
extern Monsters g_monsters;

using namespace Ascension;

namespace Ascension {
struct ManagerTestAccess
{
	// What a process restart does to memory; the configuration file is read again.
	static void restart(const Config& config)
	{
		auto& m = g_ascension;
		m.started = false;
		m.configured = false;
		m.seasonId = 0;
		m.current = {};
		m.guilds.clear();
		m.wakeAt = 0;
		CHECK(m.configure(config).empty());
		CHECK(m.start());
	}
	static void advance(int64_t seconds) { g_ascension.clockOffset += seconds; }
	static int64_t now() { return g_ascension.now(); }
	static void wake() { g_ascension.wake(); }
	static SlotRow& guildSlot(uint32_t guild, uint8_t slot) { return g_ascension.guilds.at(guild).rows[slot]; }
	static uint32_t members(uint32_t guild) { return g_ascension.guilds.at(guild).members; }
	static void refresh(Player& player) { g_ascension.refresh(player); }
};
} // namespace Ascension
using Access = ManagerTestAccess;

// The name Game already befriends for tests that need a resolvable player.
struct PartyLifetimeTestAccess
{
	static void online(const std::shared_ptr<Player>& player)
	{
		std::scoped_lock lock(g_game.creatureRefsMutex, g_game.playersMutex);
		g_game.creatureSharedRefs[player->getID()] = player;
		g_game.players[player->getID()] = player;
	}
	static void offline(const Player& player)
	{
		std::scoped_lock lock(g_game.creatureRefsMutex, g_game.playersMutex);
		g_game.creatureSharedRefs.erase(player.getID());
		g_game.players.erase(player.getID());
	}
};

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

namespace {
constexpr uint32_t Alice = 937001, Bob = 937002, GuildId = 9201;
constexpr int64_t Day = 86400;

void sql(std::string_view query) { CHECK(Database::getInstance().executeQuery(query)); }

uint64_t number(std::string_view query)
{
	const auto row = Database::getInstance().storeQuery(query);
	CHECK(row != nullptr);
	return row->getNumber<uint64_t>("value");
}

uint64_t balance(uint32_t guid) { return number(fmt::format("SELECT `balance` AS value FROM `players` WHERE `id`={}", guid)); }

void dispatch(const std::function<void()>& callback)
{
	std::exception_ptr failure;
	bool ran = false;
	CHECK(g_dispatcher.addTask([&] {
		ran = true;
		try { callback(); } catch (...) { failure = std::current_exception(); }
	}));
	TaskReactorTestAccess::runOnceAsOwner(g_reactor);
	CHECK(ran);
	if (failure) std::rethrow_exception(failure);
}

Config makeConfig()
{
	Config c;
	for (uint8_t perk = 0; perk < PerkCount; ++perk) {
		c.soloCosts[perk] = {100u * (perk + 1u), 10u * (perk + 1u)};
		c.guildCosts[perk] = {50u * (perk + 1u), 5u * (perk + 1u)};
	}
	for (auto& table : c.values) table = {100, 100, 100, 100, 100};
	c.items = {6499, 5944, 9058, 3041, 16120, 16121};
	c.guildMinMembers = 2;
	c.switchGold = 1000;
	c.switchCooldown = 4 * Day;
	c.guildJoinDelay = Day;
	c.solo = {500, 3600, 2};
	c.guild = {700, 3600, 0};
	return c;
}

std::shared_ptr<Player> makePlayer(uint32_t guid, const char* name)
{
	auto player = std::make_shared<Player>(nullptr);
	player->setGUID(guid);
	player->setName(name);
	player->setGroup(g_game.groups.getSharedGroup(1));
	player->setTown(g_game.map.towns.getSharedTown(1));
	CHECK(player->setVocation(0));
	player->setMaxHealth(1000);
	player->setHealth(1000);
	player->setBankBalance(1'000'000);
	player->setLastDepotId(1);
	player->setID();
	const auto backpack = Item::CreateItem(2854);
	CHECK(backpack && backpack->getContainer());
	static_cast<Cylinder&>(*player).internalAddThing(CONST_SLOT_BACKPACK, backpack.get());
	g_ascension.load(*player);
	return player;
}

void give(Player& player, uint16_t itemId, uint16_t count)
{
	const auto item = Item::CreateItem(itemId, count);
	CHECK(item);
	player.getInventoryItem(CONST_SLOT_BACKPACK)->getContainer()->internalAddThing(item.get());
}

struct World
{
	World()
	{
		connectDisposableDatabase();
		CHECK(initLogger());
		std::filesystem::current_path(std::filesystem::path(__FILE__).parent_path().parent_path().parent_path());
		CHECK(ScriptingManager::getInstance().loadPreItems());
		CHECK(Item::items.loadFromOtb("data/items/items.otb"));
		CHECK(Item::items.loadFromXml());
		CHECK(g_vocations.loadFromXml());
		CHECK(g_game.groups.load());
		auto town = std::make_shared<Town>(1);
		town->setName("AscensionTown");
		town->setTemplePos(Position(100, 100, 7));
		g_game.map.towns.addTown(1, town);
		for (const char* table : {"seasons", "profiles", "slots", "guilds", "contributors", "history", "stash"}) {
			sql(fmt::format("DELETE FROM `ascension_{}`", table));
		}
		sql("INSERT IGNORE INTO `accounts` (`id`,`name`,`password`) VALUES (937001,'asc_a','x'),(937002,'asc_b','x')");
		sql("INSERT IGNORE INTO `players` (`id`,`name`,`account_id`,`town_id`,`conditions`) VALUES "
		    "(937001,'AscAlice',937001,1,''),(937002,'AscBob',937002,1,'')");
		sql("INSERT IGNORE INTO `guilds` (`id`,`name`,`ownerid`,`creationdata`,`motd`) VALUES (9201,'AscGuild',937001,0,'')");
		sql("DELETE FROM `guild_membership` WHERE `guild_id`=9201");
		sql("INSERT INTO `guild_membership` (`player_id`,`guild_id`,`rank_id`) SELECT 937001,9201,`id` FROM `guild_ranks` "
		    "WHERE `guild_id`=9201 AND `level`=3 LIMIT 1");
		sql("INSERT INTO `guild_membership` (`player_id`,`guild_id`,`rank_id`) SELECT 937002,9201,`id` FROM `guild_ranks` "
		    "WHERE `guild_id`=9201 AND `level`=1 LIMIT 1");
		g_dispatcher.start();
		g_threadPool.start(1);
	}
	~World()
	{
		g_threadPool.shutdown();
		g_dispatcher.stop();
		g_reactor.drain();
		g_dispatcher.shutdown();
		shutdownLogger();
	}
};

void configuration()
{
	auto c = makeConfig();
	CHECK(validate(c).empty());
	c.items[0] = 2854; // a backpack is not stackable
	CHECK(!validate(c).empty());
	c = makeConfig();
	c.values[0][4] = MaxValue;
	CHECK(!validate(c).empty());
	c = makeConfig();
	c.generalMask = 0b111; // three options for three slots: a reroll would have none
	CHECK(!validate(c).empty());

	// Off by default: nothing runs and nothing is read.
	CHECK(!ConfigManager::getBoolean(ConfigManager::ASCENSION_SYSTEM_ENABLED));
	CHECK(g_ascension.start());
	CHECK(!g_ascension.running());
	auto player = makePlayer(Alice, "AscAlice");
	CHECK(!player->ascension.loaded);
	CHECK(g_ascension.switchMode(*player, Mode::Solo, 0) == Result::NoSeason);
}

void solo()
{
	ConfigManager::setBoolean(ConfigManager::ASCENSION_SYSTEM_ENABLED, true);
	Access::restart(makeConfig());
	CHECK(!g_ascension.configure(makeConfig()).empty()); // no reload while running
	auto player = makePlayer(Alice, "AscAlice");
	CHECK(player->ascension.loaded);
	CHECK(g_ascension.switchMode(*player, Mode::Solo, 0) == Result::NoSeason);
	CHECK(!g_ascension.openSeason("past", 1, 2));
	CHECK(g_ascension.openSeason("One", Access::now() - 10, Access::now() + 30 * Day));
	CHECK(!g_ascension.openSeason("Overlap", Access::now() + Day, Access::now() + 60 * Day));

	CHECK(g_ascension.contribute(*player, 0, 0, 1, {10, 0}) == Result::NoMode);
	CHECK(g_ascension.switchMode(*player, Mode::Guild, 0) == Result::NoGuild);
	CHECK(g_ascension.switchMode(*player, static_cast<Mode>(9), 0) == Result::InvalidRequest);
	CHECK(g_ascension.switchMode(*player, Mode::Solo, 0) == Result::Success);
	CHECK(player->getBankBalance() == 1'000'000); // the first choice is free
	auto& slots = player->ascension.solo;
	CHECK(slots[0].slot.bonus != slots[1].slot.bonus && slots[1].slot.bonus != slots[2].slot.bonus &&
	      slots[0].slot.bonus != slots[2].slot.bonus);

	// Asking for far more than needed takes exactly what is missing.
	const auto bonus = slots[0].slot.bonus;
	give(*player, 6499, 50);
	constexpr auto Max = std::numeric_limits<uint64_t>::max();
	CHECK(g_ascension.contribute(*player, 0, 1, bonus, {Max, Max}) == Result::QuoteChanged); // perks are in order
	CHECK(g_ascension.contribute(*player, 6, 0, bonus, {1, 1}) == Result::InvalidRequest);
	CHECK(g_ascension.contribute(*player, 0, 0, bonus, {0, 0}) == Result::InvalidRequest);
	CHECK(g_ascension.contribute(*player, 0, 0, bonus, {Max, Max}) == Result::Success);
	CHECK(player->getBankBalance() == 999'900);
	CHECK(player->getItemTypeCount(6499) == 40);
	CHECK(slots[0].slot.unlocked == 1);
	CHECK(player->ascension.bonuses.general[bonus - 1] == 100);
	CHECK(balance(Alice) == 999'900);
	// The same request again belongs to a finished perk.
	CHECK(g_ascension.contribute(*player, 0, 0, bonus, {Max, Max}) == Result::QuoteChanged);
	CHECK(player->getBankBalance() == 999'900);

	// A database failure in the middle gives everything back.
	sql("CREATE TRIGGER asc_fail BEFORE INSERT ON `ascension_contributors` FOR EACH ROW SIGNAL SQLSTATE '45000' SET "
	    "MESSAGE_TEXT='test: forced failure'");
	const auto failed = g_ascension.contribute(*player, 0, 1, bonus, {200, 20});
	sql("DROP TRIGGER asc_fail");
	CHECK(failed == Result::PersistenceUnavailable);
	CHECK(player->getBankBalance() == 999'900 && player->getItemTypeCount(6499) == 40);
	CHECK(slots[0].slot.given[1] == Amount{} && slots[0].slot.unlocked == 1);
	CHECK(number("SELECT SUM(`gold2`) AS value FROM `ascension_slots`") == 0);
	CHECK(balance(Alice) == 999'900);

	// A second session holding old progress can neither overwrite nor pay twice.
	auto stale = makePlayer(Alice, "AscAlice");
	CHECK(g_ascension.contribute(*player, 0, 1, bonus, {150, 0}) == Result::Success);
	stale->setBankBalance(player->getBankBalance());
	CHECK(g_ascension.contribute(*stale, 0, 1, bonus, {150, 0}) == Result::PersistenceUnavailable);
	CHECK(stale->getBankBalance() == player->getBankBalance());
	CHECK(number("SELECT SUM(`gold2`) AS value FROM `ascension_slots`") == 150);

	// Stash first, then the backpack.
	CHECK(g_ascension.moveStash(*player, 6499, 15, true) == Result::Success);
	CHECK(g_ascension.moveStash(*player, 2854, 1, true) == Result::InvalidRequest);
	CHECK(player->getItemTypeCount(6499) == 25);
	CHECK(g_ascension.contribute(*player, 0, 1, bonus, {50, 20}) == Result::Success);
	CHECK(player->ascension.stash.at(6499) == 0 && player->getItemTypeCount(6499) == 20);
	CHECK(slots[0].slot.unlocked == 2);
	CHECK(g_ascension.moveStash(*player, 6499, 20, true) == Result::Success);
	CHECK(g_ascension.moveStash(*player, 6499, 5, false) == Result::Success);
	CHECK(player->getItemTypeCount(6499) == 5 && player->ascension.stash.at(6499) == 15);
	CHECK(number("SELECT `amount` AS value FROM `ascension_stash` WHERE `player_id`=937001") == 15);

	// Reroll: exact cost, a different bonus, progress lost, waiting time and limit.
	CHECK(g_ascension.reroll(*player, 0, slots[0].revision + 1) == Result::QuoteChanged);
	const auto before = player->getBankBalance();
	CHECK(g_ascension.reroll(*player, 0, slots[0].revision) == Result::Success);
	CHECK(player->getBankBalance() == before - 500);
	CHECK(slots[0].slot.bonus != bonus && slots[0].slot.bonus != slots[1].slot.bonus &&
	      slots[0].slot.bonus != slots[2].slot.bonus);
	CHECK(slots[0].slot.unlocked == 0 && player->ascension.bonuses.general[bonus - 1] == 0);
	CHECK(g_ascension.reroll(*player, 0, slots[0].revision) == Result::Cooldown);
	Access::advance(3600);
	CHECK(g_ascension.reroll(*player, 0, slots[0].revision) == Result::Success);
	Access::advance(3600);
	CHECK(g_ascension.reroll(*player, 0, slots[0].revision) == Result::LimitReached);

	// Restart: the same progress comes back from the database.
	const auto saved = slots;
	Access::restart(makeConfig());
	auto again = makePlayer(Alice, "AscAlice");
	CHECK(again->ascension.profile.mode == Mode::Solo);
	for (uint8_t slot = 0; slot < SlotCount; ++slot) {
		CHECK(again->ascension.solo[slot].slot == saved[slot].slot);
		CHECK(again->ascension.solo[slot].revision == saved[slot].revision);
		CHECK(again->ascension.solo[slot].rerolls == saved[slot].rerolls);
	}
	CHECK(again->ascension.stash.at(6499) == 15);
	CHECK(g_ascension.history(*again, 0).size() == 6); // switch, three contributions, two rerolls
	CHECK(g_ascension.contributors(*again, 0).front().amount == (Amount{300, 30}));
	CHECK(g_ascension.history(*again, Manager::MaxPage).empty());
}

void guild()
{
	auto alice = makePlayer(Alice, "AscAlice");
	auto bob = makePlayer(Bob, "AscBob");
	PartyLifetimeTestAccess::online(alice);
	PartyLifetimeTestAccess::online(bob);
	auto group = std::make_shared<Guild>(GuildId, "AscGuild");
	group->addRank(1, "Leader", 3);
	group->addRank(2, "Member", 1);
	alice->setGuild(group);
	alice->setGuildRank(group->getRankByLevel(3));
	bob->setGuild(group);

	// Solo to guild: the waiting time, the price, and never both bonuses together.
	CHECK(g_ascension.switchMode(*alice, Mode::Guild, alice->ascension.profile.revision) == Result::Cooldown);
	Access::advance(4 * Day);
	const auto before = alice->getBankBalance();
	CHECK(g_ascension.switchMode(*alice, Mode::Guild, alice->ascension.profile.revision) == Result::Success);
	CHECK(alice->getBankBalance() == before - 1000);
	CHECK(g_ascension.switchMode(*bob, Mode::Guild, 0) == Result::Success);
	CHECK(Access::members(GuildId) == 2);

	// Both pay into the same perk: 50 gold and 5 items, times two members.
	const auto bonus = Access::guildSlot(GuildId, 1).slot.bonus;
	give(*alice, 5944, 50);
	give(*bob, 5944, 50);
	CHECK(g_ascension.contribute(*alice, 1, 0, bonus, {60, 10}) == Result::Success);
	CHECK(Access::guildSlot(GuildId, 1).slot.unlocked == 0);
	const auto bobGold = bob->getBankBalance();
	CHECK(g_ascension.contribute(*bob, 1, 0, bonus, {60, 10}) == Result::Success);
	CHECK(bob->getBankBalance() == bobGold - 40); // only what was missing
	CHECK(bob->getItemTypeCount(5944) == 50);
	CHECK(Access::guildSlot(GuildId, 1).slot.unlocked == 1);
	CHECK(bob->ascension.bonuses.general[bonus - 1] == 100);
	// Alice paid for the switch, so she still waits for the join delay.
	CHECK(alice->ascension.bonuses.general[bonus - 1] == 0);
	Access::advance(Day);
	Access::refresh(*alice);
	CHECK(alice->ascension.bonuses.general[bonus - 1] == 100);

	// Removing members does not make the next perk cheaper.
	sql("DELETE FROM `guild_membership` WHERE `player_id`=937002");
	CHECK(g_ascension.contribute(*alice, 1, 1, bonus, {1000, 1000}) == Result::Success);
	CHECK(Access::guildSlot(GuildId, 1).slot.given[1] == (Amount{200, 20}));

	// Only the leader rerolls.
	const auto revision = Access::guildSlot(GuildId, 1).revision;
	CHECK(g_ascension.reroll(*bob, 1, revision) == Result::NotLeader);
	CHECK(g_ascension.reroll(*alice, 1, revision) == Result::Success);
	CHECK(bob->ascension.bonuses.general[bonus - 1] == 0);

	// Leaving ends the bonus at once; coming back starts the waiting time again.
	const auto race = Access::guildSlot(GuildId, 3).slot.bonus;
	give(*alice, 3041, 50);
	CHECK(g_ascension.contribute(*alice, 3, 0, race, {1000, 1000}) == Result::Success);
	CHECK(bob->ascension.bonuses.raceDamage == 100);
	bob->setGuild(nullptr);
	CHECK(bob->ascension.bonuses.raceDamage == 0);
	CHECK(g_ascension.contribute(*bob, 3, 1, race, {1, 1}) == Result::NoGuild);
	bob->setGuild(group);
	CHECK(bob->ascension.bonuses.raceDamage == 0);
	Access::advance(Day);
	Access::refresh(*bob);
	CHECK(bob->ascension.bonuses.raceDamage == 100);

	// Restart keeps the guild progress.
	Access::restart(makeConfig());
	CHECK(Access::guildSlot(GuildId, 3).slot.unlocked == 1);
	CHECK(Access::members(GuildId) == 2);

	// The season ends: no bonus, no payment, and the history stays.
	const auto history = number("SELECT COUNT(*) AS value FROM `ascension_history`");
	CHECK(g_ascension.closeSeason());
	Access::refresh(*bob);
	CHECK(bob->ascension.bonuses.raceDamage == 0);
	CHECK(g_ascension.contribute(*alice, 3, 1, race, {1, 1}) == Result::NoSeason);
	CHECK(g_ascension.openSeason("Two", Access::now() + 100, Access::now() + Day));
	CHECK(g_ascension.switchMode(*alice, Mode::Solo, 0) == Result::NoSeason);
	Access::advance(100);
	Access::wake();
	CHECK(g_ascension.switchMode(*alice, Mode::Solo, 0) == Result::Success);
	CHECK(alice->ascension.solo[0].slot.unlocked == 0);
	CHECK(number("SELECT COUNT(*) AS value FROM `ascension_history`") == history + 1);
	alice->setGuild(nullptr);
	bob->setGuild(nullptr);
	PartyLifetimeTestAccess::offline(*alice);
	PartyLifetimeTestAccess::offline(*bob);
}

void combat()
{
	auto player = makePlayer(Alice, "AscAlice");
	auto other = makePlayer(Bob, "AscBob");
	auto type = std::make_shared<MonsterType>();
	type->name = "Ascension Dummy";
	type->bestiaryClass = 4;
	auto monster = std::make_shared<Monster>(type);
	auto& b = player->ascension.bonuses;
	const auto hit = [&](const Creature& target, CombatType_t first, int32_t one, CombatType_t second, int32_t two) {
		CombatDamage damage;
		damage.primary = {first, one};
		damage.secondary = {second, two};
		addDamage(*player, target, damage);
		return std::pair{damage.primary.value, damage.secondary.value};
	};
	b = {};
	CHECK(hit(*monster, COMBAT_FIREDAMAGE, -1000, COMBAT_NONE, 0) == std::pair(-1000, 0));
	b.race = 4;
	b.raceDamage = 500;
	b.damageType = COMBAT_FIREDAMAGE;
	b.elementDamage = 500;
	b.protectionType = COMBAT_ICEDAMAGE;
	b.elementProtection = 500;
	b.general[static_cast<std::size_t>(General::Critical) - 1] = 200;
	CHECK(hit(*monster, COMBAT_FIREDAMAGE, -1000, COMBAT_ICEDAMAGE, -1000) == std::pair(-1100, -1050)); // additive, once
	CHECK(hit(*monster, COMBAT_HEALING, 1000, COMBAT_NONE, 0) == std::pair(1000, 0));
	CHECK(hit(*other, COMBAT_FIREDAMAGE, -1000, COMBAT_NONE, 0) == std::pair(-1000, 0));
	CHECK(hit(*monster, COMBAT_FIREDAMAGE, std::numeric_limits<int32_t>::min(), COMBAT_NONE, 0).first ==
	      std::numeric_limits<int32_t>::min());
	CHECK(protect(*player, monster.get(), COMBAT_ICEDAMAGE, 1000) == 950);
	CHECK(protect(*player, monster.get(), COMBAT_FIREDAMAGE, 1000) == 1000);
	CHECK(protect(*player, other.get(), COMBAT_ICEDAMAGE, 1000) == 1000);
	CHECK(protect(*player, nullptr, COMBAT_ICEDAMAGE, 1000) == 1000);
	CHECK(combatBonus(*player, monster.get(), General::Critical) == 200);
	CHECK(combatBonus(*player, other.get(), General::Critical) == 0);
	monster->setMaster(other.get()); // a player's summon counts as that player
	CHECK(hit(*monster, COMBAT_FIREDAMAGE, -1000, COMBAT_NONE, 0) == std::pair(-1000, 0));
	CHECK(protect(*player, monster.get(), COMBAT_ICEDAMAGE, 1000) == 1000);
	monster->setMaster(nullptr);
}

void protocol()
{
	auto player = makePlayer(Alice, "AscAlice");
	auto protocol = std::make_shared<ProtocolGame>(nullptr);
	ProtocolGameAuditTestAccess::bind(*protocol, player);
	const auto send = [&](const std::vector<uint8_t>& bytes) {
		NetworkMessage msg;
		for (const auto byte : bytes) msg.addByte(byte);
		msg.setBufferPosition(0);
		return ProtocolGameAuditTestAccess::ascension(*protocol, msg);
	};
	CHECK(!send({4, 1, 1, 0, 0, 0, 'A', 'S', 'C', '1'})); // not the DLL
	ProtocolGameAuditTestAccess::dll(*protocol);
	CHECK(!send({2, 1, 1, 0, 0, 0}));                          // another window of the same opcode
	CHECK(send({4}));                                          // truncated
	CHECK(send({4, 1, 1, 0, 0, 0, 'X', 'S', 'C', '1'}));       // wrong marker
	CHECK(send({4, 3, 1, 0, 0, 0, 0, 1, 0, 0, 0}));            // action before the handshake
	CHECK(ProtocolGameAuditTestAccess::ascensionRequest(*protocol) == 0);
	CHECK(send({4, 1, 5, 0, 0, 0, 'A', 'S', 'C', '1'}));
	CHECK(ProtocolGameAuditTestAccess::ascensionRequest(*protocol) == 5);
	const auto gold = player->getBankBalance();
	for (uint8_t action = 0; action < 12; ++action) { // every action with a wrong size, and unknown ones
		std::this_thread::sleep_for(std::chrono::milliseconds(205));
		CHECK(send({4, action, static_cast<uint8_t>(6 + action), 0, 0, 0, 1}));
	}
	CHECK(ProtocolGameAuditTestAccess::ascensionRequest(*protocol) == 17);
	CHECK(send({4, 5, 17, 0, 0, 0, 0x63, 0x19, 1, 0, 0, 0, 1})); // repeated id
	CHECK(player->getBankBalance() == gold);

	// Every reply kind, as the DLL receives it. TFS_ASCENSION_PACKETS keeps the bytes for its offline parser check.
	Access::advance(90 * Day);
	Access::wake();
	CHECK(g_ascension.openSeason("Wire", Access::now() - 10, Access::now() + 30 * Day));
	const auto request = [&](const std::vector<uint8_t>& bytes) {
		std::this_thread::sleep_for(std::chrono::milliseconds(205));
		CHECK(send(bytes));
	};
	std::string stream = Wire::encodeState(*player, 20, 0);
	CHECK(player->ascension.profile.mode == Mode::None);
	request({4, 4, 21, 0, 0, 0, 1, static_cast<uint8_t>(player->ascension.profile.revision), 0, 0, 0});
	CHECK(player->ascension.profile.mode == Mode::Solo);
	give(*player, 6499, 30);
	const auto full = Wire::encodeState(*player, 22, 0);
	CHECK(full.size() > 1000 && full.size() < 8192); // the DLL refuses larger bodies
	const auto bonus = player->ascension.solo[0].slot.bonus;
	request({4, 2, 23, 0, 0, 0, 0, 0, bonus, 60, 0, 0, 0, 0, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0});
	CHECK(player->ascension.solo[0].slot.given[0].gold == 60 && player->ascension.solo[0].slot.given[0].items == 5);
	stream += full + Wire::encodeState(*player, 23, 0) + Wire::encodeHistory(*player, 24, 0) +
	          Wire::encodeContributors(*player, 25, 0) +
	          Wire::encodeState(*player, 26, static_cast<uint8_t>(Result::Busy)) + Wire::encodeChanged();
	if (const auto* path = std::getenv("TFS_ASCENSION_PACKETS")) {
		std::ofstream(path, std::ios::binary).write(stream.data(), static_cast<std::streamsize>(stream.size()));
	}
	OutputMessagePool::getInstance().removeProtocolFromAutosend(protocol);
	ProtocolGameAuditTestAccess::bind(*protocol, nullptr);
}
} // namespace

TEST_CASE(ascension_database_and_engine_rules)
{
	World world;
	for (const auto& [name, step] : std::initializer_list<std::pair<const char*, void (*)()>>{
	         {"configuration", configuration}, {"solo", solo}, {"guild", guild}, {"combat", combat}, {"protocol", protocol}}) {
		std::cout << "- " << name << std::endl;
		dispatch(step);
	}
}

int main()
{
	if (!std::getenv("TFS_TEST_DB_NAME")) {
		std::cout << "[SKIP] TFS_TEST_DB_NAME is required for the Ascension database tests\n";
		return 77;
	}
	return tfs::tests::run();
}
