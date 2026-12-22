#include "otpch.h"

#include "ascension.h"

#include "configmanager.h"
#include "database.h"
#include "game.h"
#include "guild.h"
#include "house.h"
#include "magiciansforge.h"
#include "monster.h"
#include "player.h"
#include "save_manager.h"
#include "scheduler.h"
#include "tools.h"

extern Game g_game;
extern SaveManager g_saveManager;

Ascension::Manager g_ascension;

namespace Ascension {
namespace {
constexpr auto Elements = std::to_array<CombatType_t>({
	COMBAT_FIREDAMAGE, COMBAT_ICEDAMAGE, COMBAT_ENERGYDAMAGE, COMBAT_EARTHDAMAGE,
	COMBAT_HOLYDAMAGE, COMBAT_DEATHDAMAGE, COMBAT_PHYSICALDAMAGE,
});
static_assert(Elements.size() == ElementCount);

constexpr uint64_t MaxGold = 1'000'000'000'000; // per perk and member
constexpr uint64_t MaxItems = 1'000'000;
constexpr uint32_t MaxWithdraw = 1000;
constexpr int64_t MembersMaxAge = 60;

enum class Action : uint8_t { Contribute = 1, Reroll, Switch };

constexpr std::size_t valueTable(uint8_t slot, uint8_t bonus)
{
	const auto kind = category(slot);
	return kind == Category::General ? bonus - 1u : GeneralCount + static_cast<std::size_t>(kind) - 1;
}

uint64_t plus(uint64_t left, uint64_t right)
{
	return left > std::numeric_limits<uint64_t>::max() - right ? std::numeric_limits<uint64_t>::max() : left + right;
}

bool changeOne(const std::string& query)
{
	auto& db = Database::getInstance();
	return db.executeQuery(query) && db.getAffectedRows() == 1;
}

constexpr const char* SlotColumns =
    "`slot`, `bonus`, `unlocked`, `rerolls`, `rerolled_at`, `revision`, `gold1`, `gold2`, `gold3`, `gold4`, `gold5`, "
    "`items1`, `items2`, `items3`, `items4`, `items5`";

void readSlot(const DBResult& result, SlotRows& rows)
{
	const auto index = result.getNumber<uint16_t>("slot");
	if (index >= SlotCount) {
		return;
	}
	auto& row = rows[index];
	const auto bonus = result.getNumber<uint16_t>("bonus");
	row.slot.bonus = static_cast<uint8_t>(bonus <= bonusCount(category(static_cast<uint8_t>(index))) ? bonus : 0);
	row.slot.unlocked = static_cast<uint8_t>(std::min<uint16_t>(result.getNumber<uint16_t>("unlocked"), PerkCount));
	row.rerolls = result.getNumber<uint32_t>("rerolls");
	row.rerolledAt = result.getNumber<int64_t>("rerolled_at");
	row.revision = result.getNumber<uint32_t>("revision");
	for (uint8_t perk = 0; perk < PerkCount; ++perk) {
		row.slot.given[perk] = {result.getNumber<uint64_t>(fmt::format("gold{}", perk + 1)),
		                        result.getNumber<uint64_t>(fmt::format("items{}", perk + 1))};
	}
}

// The revision makes each write conditional on what this server last read, so
// a stale or doubled write changes nothing and cancels the whole transaction.
bool saveSlot(uint32_t season, Mode mode, uint32_t owner, uint8_t slot, uint32_t oldRevision, const SlotRow& row)
{
	const auto& given = row.slot.given;
	if (!oldRevision) {
		return changeOne(fmt::format(
		    "INSERT INTO `ascension_slots` (`season_id`, `owner_type`, `owner_id`, {}) VALUES "
		    "({}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {})",
		    SlotColumns, season, static_cast<unsigned>(mode), owner, slot, row.slot.bonus, row.slot.unlocked, row.rerolls,
		    row.rerolledAt, row.revision, given[0].gold, given[1].gold, given[2].gold, given[3].gold, given[4].gold,
		    given[0].items, given[1].items, given[2].items, given[3].items, given[4].items));
	}
	return changeOne(fmt::format(
	    "UPDATE `ascension_slots` SET `bonus` = {}, `unlocked` = {}, `rerolls` = {}, `rerolled_at` = {}, `revision` = {}, "
	    "`gold1` = {}, `gold2` = {}, `gold3` = {}, `gold4` = {}, `gold5` = {}, "
	    "`items1` = {}, `items2` = {}, `items3` = {}, `items4` = {}, `items5` = {} "
	    "WHERE `season_id` = {} AND `owner_type` = {} AND `owner_id` = {} AND `slot` = {} AND `revision` = {}",
	    row.slot.bonus, row.slot.unlocked, row.rerolls, row.rerolledAt, row.revision, given[0].gold, given[1].gold,
	    given[2].gold, given[3].gold, given[4].gold, given[0].items, given[1].items, given[2].items, given[3].items,
	    given[4].items, season, static_cast<unsigned>(mode), owner, slot, oldRevision));
}

bool saveProfile(uint32_t player, uint32_t oldRevision, const Profile& profile)
{
	if (!oldRevision) {
		return changeOne(fmt::format(
		    "INSERT INTO `ascension_profiles` (`season_id`, `player_id`, `mode`, `guild_id`, `guild_since`, `changed_at`, "
		    "`revision`) VALUES ({}, {}, {}, {}, {}, {}, {})",
		    profile.season, player, static_cast<unsigned>(profile.mode), profile.guildId, profile.guildSince,
		    profile.changedAt, profile.revision));
	}
	return changeOne(fmt::format(
	    "UPDATE `ascension_profiles` SET `mode` = {}, `guild_id` = {}, `guild_since` = {}, `changed_at` = {}, "
	    "`revision` = {} WHERE `season_id` = {} AND `player_id` = {} AND `revision` = {}",
	    static_cast<unsigned>(profile.mode), profile.guildId, profile.guildSince, profile.changedAt, profile.revision,
	    profile.season, player, oldRevision));
}

bool addHistory(uint32_t season, Mode mode, uint32_t owner, uint32_t player, Action action, uint8_t slot, uint8_t perk,
                uint8_t bonus, const Amount& amount, int64_t when)
{
	return changeOne(fmt::format(
	    "INSERT INTO `ascension_history` (`season_id`, `owner_type`, `owner_id`, `player_id`, `action`, `slot`, `perk`, "
	    "`bonus`, `gold`, `items`, `created_at`) VALUES ({}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {})",
	    season, static_cast<unsigned>(mode), owner, player, static_cast<unsigned>(action), slot, perk, bonus, amount.gold,
	    amount.items, when));
}

bool takeStash(uint32_t player, uint16_t itemId, uint64_t amount)
{
	return changeOne(fmt::format("UPDATE `ascension_stash` SET `amount` = `amount` - {} WHERE `player_id` = {} AND "
	                             "`item_id` = {} AND `amount` >= {}",
	                             amount, player, itemId, amount));
}

uint64_t stashed(const PlayerState& state, uint16_t itemId)
{
	const auto it = state.stash.find(itemId);
	return it == state.stash.end() ? 0 : it->second;
}

int32_t grow(int32_t value, uint32_t bonus)
{
	const int64_t result = value + static_cast<int64_t>(value) * bonus / 10000;
	return static_cast<int32_t>(std::max<int64_t>(result, std::numeric_limits<int32_t>::min()));
}
} // namespace

std::string validate(const Config& config)
{
	for (const auto* costs : {&config.soloCosts, &config.guildCosts}) {
		for (const auto& cost : *costs) {
			if (cost == Amount{} || cost.gold > MaxGold || cost.items > MaxItems) {
				return "every perk needs a cost, up to 1,000,000,000,000 gold and 1,000,000 items";
			}
		}
	}
	for (const auto& table : config.values) {
		uint64_t sum = 0;
		for (const auto value : table) {
			sum += value;
		}
		if (sum > MaxValue) {
			return "the five perks of a bonus cannot add up to more than 50%";
		}
	}
	for (const auto itemId : config.items) {
		const auto& type = Item::items[itemId];
		if (!itemId || type.id != itemId || !type.stackable || !type.pickupable) {
			return fmt::format("item {} does not exist or is not a stackable, pickupable item", itemId);
		}
	}
	if (static_cast<uint32_t>(std::popcount(config.generalMask & ((1u << GeneralCount) - 1))) <= GeneralSlots) {
		return "at least four general bonuses must stay enabled, so that a reroll always has an option";
	}
	for (const auto seconds : {config.switchCooldown, config.guildJoinDelay, config.solo.cooldown, config.guild.cooldown}) {
		if (seconds < 0 || seconds > 366 * 86400) {
			return "waiting times must be between zero and one year";
		}
	}
	if (config.switchGold > MaxGold || config.solo.gold > MaxGold || config.guild.gold > MaxGold) {
		return "a gold cost is above 1,000,000,000,000";
	}
	return {};
}

std::string Manager::configure(const Config& value)
{
	if (running()) {
		return "the system is already running; restart the server to apply changes";
	}
	if (auto error = validate(value); !error.empty()) {
		return error;
	}
	config = value;
	configured = true;
	return {};
}

int64_t Manager::now() const
{
	return static_cast<int64_t>(std::time(nullptr)) + clockOffset;
}

bool Manager::start()
{
	if (running() || !ConfigManager::getBoolean(ConfigManager::ASCENSION_SYSTEM_ENABLED)) {
		return true;
	}
	if (!configured) {
		LOG_ERROR("[Ascension] Enabled, but data/scripts/systems/ascension.lua did not provide a valid configuration.");
		return false;
	}
	if (!loadSeason()) {
		LOG_ERROR("[Ascension] Could not read the season. The system stays off until the next restart.");
		return false;
	}
	started.store(true, std::memory_order_release);
	return true;
}

bool Manager::loadSeason()
{
	auto& db = Database::getInstance();
	const auto time = now();
	Season next;
	auto result = db.storeQuery(fmt::format("SELECT `id`, `starts_at`, `ends_at` FROM `ascension_seasons` WHERE "
	                                        "`closed_at` = 0 AND `ends_at` > {} ORDER BY `starts_at` LIMIT 1",
	                                        time));
	if (result) {
		next = {result->getNumber<uint32_t>("id"), result->getNumber<int64_t>("starts_at"),
		        result->getNumber<int64_t>("ends_at")};
	} else if (db.getLastErrno()) {
		return false;
	}

	std::map<uint32_t, GuildState> loaded;
	if (next.id) {
		result = db.storeQuery(fmt::format("SELECT `owner_id`, {} FROM `ascension_slots` WHERE `season_id` = {} AND "
		                                   "`owner_type` = {}",
		                                   SlotColumns, next.id, static_cast<unsigned>(Mode::Guild)));
		if (!result && db.getLastErrno()) {
			return false;
		}
		if (result) {
			do {
				readSlot(*result, loaded[result->getNumber<uint32_t>("owner_id")].rows);
			} while (result->next());
		}
		result = db.storeQuery(
		    fmt::format("SELECT `guild_id`, `members` FROM `ascension_guilds` WHERE `season_id` = {}", next.id));
		if (!result && db.getLastErrno()) {
			return false;
		}
		if (result) {
			do {
				loaded[result->getNumber<uint32_t>("guild_id")].members = result->getNumber<uint32_t>("members");
			} while (result->next());
		}
	}
	guilds = std::move(loaded);
	current = next;
	seasonId.store(next.id, std::memory_order_release);
	if (next.id) {
		schedule(time < next.start ? next.start : next.end);
	}
	return true;
}

// One timer for the whole server: the next season boundary or the next guild
// waiting period to finish, whichever comes first.
void Manager::schedule(int64_t at)
{
	if (wakeAt && wakeAt <= at) {
		return;
	}
	if (wakeEvent) {
		g_scheduler.stopEvent(wakeEvent);
	}
	wakeAt = at;
	const auto seconds = std::clamp<int64_t>(at - now(), 1, 86400);
	wakeEvent = g_scheduler.addEvent(static_cast<uint32_t>(seconds * 1000), [this] { wake(); });
}

void Manager::wake()
{
	wakeAt = 0;
	wakeEvent = 0;
	const auto time = now();
	if (!current.id || time >= current.end) {
		if (!loadSeason()) {
			current = {};
			seasonId.store(0, std::memory_order_release);
			schedule(time + 60);
		}
	} else {
		schedule(time < current.start ? current.start : current.end);
	}
	for (const auto& player : g_game.getPlayers()) {
		refresh(*player);
	}
}

bool Manager::openSeason(std::string_view name, int64_t start, int64_t end)
{
	const auto time = now();
	if (!running() || name.empty() || name.size() > 64 || end <= time || end <= start || end - start > 366 * 86400) {
		return false;
	}
	auto& db = Database::getInstance();
	// Seasons never overlap. The condition and the insert are a single statement.
	if (!changeOne(fmt::format(
	        "INSERT INTO `ascension_seasons` (`name`, `starts_at`, `ends_at`) SELECT {}, {}, {} FROM DUAL WHERE NOT EXISTS "
	        "(SELECT 1 FROM `ascension_seasons` WHERE `closed_at` = 0 AND `starts_at` < {} AND `ends_at` > {})",
	        db.escapeString(name), start, end, end, start))) {
		return false;
	}
	if (!current.id || start < current.start) {
		current = {};
		wake();
	}
	return true;
}

bool Manager::closeSeason()
{
	if (!running() || !current.active(now()) ||
	    !changeOne(fmt::format("UPDATE `ascension_seasons` SET `closed_at` = {} WHERE `id` = {} AND `closed_at` = 0", now(),
	                           current.id))) {
		return false;
	}
	current = {};
	wake();
	return true;
}

void Manager::load(Player& player) const
{
	auto& state = player.ascension;
	state = {};
	if (!running() || player.isServerControlled()) {
		return;
	}
	auto& db = Database::getInstance();
	const auto guid = player.getGUID();
	const auto season = seasonId.load(std::memory_order_acquire);
	state.profile.season = season;
	if (auto result = db.storeQuery(fmt::format(
	        "SELECT `mode`, `guild_id`, `guild_since`, `changed_at`, `revision` FROM `ascension_profiles` WHERE "
	        "`season_id` = {} AND `player_id` = {}",
	        season, guid))) {
		const auto mode = result->getNumber<uint16_t>("mode");
		state.profile.mode = mode <= static_cast<uint16_t>(Mode::Guild) ? static_cast<Mode>(mode) : Mode::None;
		state.profile.guildId = result->getNumber<uint32_t>("guild_id");
		state.profile.guildSince = result->getNumber<int64_t>("guild_since");
		state.profile.changedAt = result->getNumber<int64_t>("changed_at");
		state.profile.revision = result->getNumber<uint32_t>("revision");
	} else if (db.getLastErrno()) {
		return;
	}
	if (auto result = db.storeQuery(fmt::format(
	        "SELECT {} FROM `ascension_slots` WHERE `season_id` = {} AND `owner_type` = {} AND `owner_id` = {}",
	        SlotColumns, season, static_cast<unsigned>(Mode::Solo), guid))) {
		do {
			readSlot(*result, state.solo);
		} while (result->next());
	} else if (db.getLastErrno()) {
		return;
	}
	if (auto result = db.storeQuery(
	        fmt::format("SELECT `item_id`, `amount` FROM `ascension_stash` WHERE `player_id` = {} AND `amount` > 0", guid))) {
		do {
			state.stash[result->getNumber<uint16_t>("item_id")] = result->getNumber<uint64_t>("amount");
		} while (result->next());
	} else if (db.getLastErrno()) {
		return;
	}
	state.loaded = true;
}

void Manager::onLogin(Player& player)
{
	if (running()) {
		onGuildChange(player);
	}
}

// Joining a guild, including the same one again, restarts the waiting time.
void Manager::onGuildChange(Player& player)
{
	auto& state = player.ascension;
	if (!running() || !state.loaded) {
		return;
	}
	sync(player);
	const auto guild = player.getGuild();
	const auto guildId = guild ? guild->getId() : 0;
	if (state.profile.mode == Mode::Guild && state.profile.guildId != guildId) {
		auto profile = state.profile;
		profile.guildId = guildId;
		profile.guildSince = now();
		++profile.revision;
		if (saveProfile(player.getGUID(), state.profile.revision, profile)) {
			state.profile = profile;
		} else {
			state.loaded = false;
			LOG_ERROR(fmt::format("[Ascension] Could not store the guild change of {}; their bonuses stay off until the "
			                      "next login.",
			                      player.getName()));
		}
	}
	refresh(player);
}

// A new season starts empty for everyone; the old rows stay in the database.
void Manager::sync(Player& player)
{
	auto& state = player.ascension;
	if (state.profile.season != current.id) {
		state.profile = {};
		state.profile.season = current.id;
		state.solo = {};
	}
}

Perks Manager::perks(Mode mode, uint8_t slot, uint8_t bonus) const
{
	Perks result;
	const auto& costs = mode == Mode::Guild ? config.guildCosts : config.soloCosts;
	for (uint8_t index = 0; index < PerkCount; ++index) {
		result[index].cost = costs[index];
		result[index].value = bonus ? config.values[valueTable(slot, bonus)][index] : 0;
	}
	return result;
}

uint32_t Manager::enabled(uint8_t slot) const
{
	return category(slot) == Category::General ? config.generalMask : (1u << bonusCount(category(slot))) - 1;
}

bool Manager::draw(SlotRows& rows) const
{
	Slots slots{};
	for (uint8_t index = 0; index < SlotCount; ++index) {
		const auto options = candidates(slots, index, enabled(index));
		if (!options.count) {
			return false;
		}
		slots[index] = rerolled(options.bonus[static_cast<std::size_t>(uniform_random(0, options.count - 1))]);
		rows[index] = {slots[index], 0, 0, 1};
	}
	return true;
}

std::optional<uint32_t> Manager::eligibleMembers(uint32_t guildId)
{
	auto result = Database::getInstance().storeQuery(fmt::format(
	    "SELECT COUNT(*) AS `members` FROM `guild_membership` AS `m` JOIN `players` AS `p` ON `p`.`id` = `m`.`player_id` "
	    "WHERE `m`.`guild_id` = {} AND `p`.`level` >= {} AND `p`.`deletion` = 0",
	    guildId, config.minLevel));
	if (!result) {
		return std::nullopt;
	}
	return result->getNumber<uint32_t>("members");
}

bool Manager::countMembers(uint32_t guildId, GuildState& state, int64_t maxAge)
{
	if (state.members && now() - state.checkedAt < maxAge) {
		return true;
	}
	const auto queried = eligibleMembers(guildId);
	if (!queried) {
		return false;
	}
	const auto members = *queried;
	state.checkedAt = now();
	if (members > state.members) {
		if (!Database::getInstance().executeQuery(fmt::format(
		        "INSERT INTO `ascension_guilds` (`season_id`, `guild_id`, `members`) VALUES ({}, {}, {}) ON DUPLICATE KEY "
		        "UPDATE `members` = GREATEST(`members`, VALUES(`members`))",
		        current.id, guildId, members))) {
			return false;
		}
		state.members = members;
	}
	return true;
}

Manager::Owner Manager::owner(Player& player)
{
	auto& state = player.ascension;
	if (state.profile.mode == Mode::Solo) {
		return {Mode::Solo, player.getGUID(), &state.solo, 1};
	}
	const auto guild = player.getGuild();
	if (state.profile.mode == Mode::Guild && guild && guild->getId() == state.profile.guildId) {
		if (const auto it = guilds.find(guild->getId()); it != guilds.end() && it->second.rows[0].revision) {
			return {Mode::Guild, guild->getId(), &it->second.rows, std::max(it->second.members, config.guildMinMembers)};
		}
	}
	return {};
}

Result Manager::ready(Player& player)
{
	if (!running() || !current.active(now())) {
		return Result::NoSeason;
	}
	if (player.isServerControlled() || player.isRemoved() || player.getHealth() <= 0) {
		return Result::InvalidRequest;
	}
	if (!player.ascension.loaded) {
		return Result::PersistenceUnavailable;
	}
	if (player.getTradeState() != TRADE_NONE) {
		return Result::TradeInProgress;
	}
	sync(player);
	return player.getLevel() < config.minLevel ? Result::LevelTooLow : Result::Success;
}

void Manager::collect(Bonuses& bonuses, const SlotRows& rows) const
{
	for (uint8_t index = 0; index < SlotCount; ++index) {
		const auto& slot = rows[index].slot;
		if (!slot.bonus || !slot.unlocked) {
			continue;
		}
		const auto value = static_cast<uint16_t>(total(slot, perks(Mode::Solo, index, slot.bonus)));
		switch (category(index)) {
			case Category::General:
				bonuses.general[slot.bonus - 1] = value;
				break;
			case Category::Race:
				bonuses.race = slot.bonus;
				bonuses.raceDamage = value;
				break;
			case Category::ElementDamage:
				bonuses.damageType = Elements[slot.bonus - 1];
				bonuses.elementDamage = value;
				break;
			case Category::ElementProtection:
				bonuses.protectionType = Elements[slot.bonus - 1];
				bonuses.elementProtection = value;
				break;
		}
	}
}

void Manager::refresh(Player& player)
{
	auto& state = player.ascension;
	state.bonuses = {};
	const auto time = now();
	if (!state.loaded || !current.active(time)) {
		return;
	}
	sync(player);
	const auto source = owner(player);
	if (!source.rows) {
		return;
	}
	if (source.mode == Mode::Guild && time < state.profile.guildSince + config.guildJoinDelay) {
		schedule(state.profile.guildSince + config.guildJoinDelay);
		return;
	}
	collect(state.bonuses, *source.rows);
}

void Manager::refreshOwner(Player& player, const Owner& source)
{
	refresh(player);
	const auto guild = player.getGuild();
	if (source.mode != Mode::Guild || !guild) {
		return;
	}
	for (const auto& member : guild->getMembersOnlineRefs()) {
		if (member.get() != &player && member->ascension.profile.mode == Mode::Guild) {
			refresh(*member);
			member->sendAscensionChanged();
		}
	}
}

// Gold, items, player and progress reach the database in one transaction.
Result Manager::settle(Player& player, uint64_t gold, HouseItemMoves& moves, const std::function<bool()>& queries)
{
	const auto oldBalance = player.getBankBalance();
	if (gold) {
		uint64_t balance = 0;
		if (!g_game.stageTotalMoney(player, gold, moves, balance)) {
			return Result::NotEnough;
		}
		player.setBankBalance(balance);
	}
	const auto saved = g_saveManager.savePlayersAtomic({&player}, queries, "Unable to settle the Ascension request.");
	if (saved == SaveManager::AtomicSaveResult::Failed) {
		player.setBankBalance(oldBalance);
		return Result::PersistenceUnavailable;
	}
	moves.commit();
	if (saved == SaveManager::AtomicSaveResult::Indeterminate) {
		// The player is quarantined. Memory no longer knows the stored progress.
		player.ascension.loaded = false;
		player.ascension.bonuses = {};
		return Result::PersistenceUnavailable;
	}
	return Result::Success;
}

Result Manager::contribute(Player& player, uint8_t slot, uint8_t perk, uint8_t bonus, const Amount& requested)
{
	if (const auto result = ready(player); result != Result::Success) {
		return result;
	}
	if (slot >= SlotCount || perk >= PerkCount || requested == Amount{}) {
		return Result::InvalidRequest;
	}
	if (player.ascension.profile.mode == Mode::Guild) {
		const auto it = guilds.find(player.ascension.profile.guildId);
		if (it != guilds.end() && !countMembers(it->first, it->second, 0)) {
			return Result::PersistenceUnavailable;
		}
	}
	const auto source = owner(player);
	if (!source.rows) {
		return player.ascension.profile.mode == Mode::Guild ? Result::NoGuild : Result::NoMode;
	}
	auto& row = (*source.rows)[slot];
	const auto table = perks(source.mode, slot, row.slot.bonus);
	const auto open = currentPerk(row.slot, table, source.members);
	if (open == PerkCount) {
		return Result::AlreadyComplete;
	}
	if (row.slot.bonus != bonus || open != perk) {
		return Result::QuoteChanged;
	}

	const auto itemId = config.items[slot];
	const auto inStash = stashed(player.ascension, itemId);
	const Amount owned{plus(player.getMoney(), player.getBankBalance()), plus(inStash, player.getItemTypeCount(itemId))};
	const auto change = Ascension::contribute(row.slot, perk, requested, owned, table, source.members);
	if (change.taken == Amount{}) {
		return Result::NotEnough;
	}
	const auto fromStash = std::min(change.taken.items, inStash);
	HouseItemMoves moves;
	if (!MagiciansForge::removeReagent(player, moves, itemId, static_cast<uint32_t>(change.taken.items - fromStash))) {
		return Result::NotEnough;
	}
	auto updated = row;
	updated.slot = change.slot;
	++updated.revision;
	const auto guid = player.getGUID();
	const auto time = now();
	const auto result = settle(player, change.taken.gold, moves, [&] {
		return (!fromStash || takeStash(guid, itemId, fromStash)) &&
		       saveSlot(current.id, source.mode, source.id, slot, row.revision, updated) &&
		       addHistory(current.id, source.mode, source.id, guid, Action::Contribute, slot, perk, bonus, change.taken,
		                  time) &&
		       Database::getInstance().executeQuery(fmt::format(
		           "INSERT INTO `ascension_contributors` (`season_id`, `owner_type`, `owner_id`, `player_id`, `gold`, "
		           "`items`) VALUES ({}, {}, {}, {}, {}, {}) ON DUPLICATE KEY UPDATE `gold` = `gold` + VALUES(`gold`), "
		           "`items` = `items` + VALUES(`items`)",
		           current.id, static_cast<unsigned>(source.mode), source.id, guid, change.taken.gold, change.taken.items));
	});
	if (result != Result::Success) {
		return result;
	}
	row = updated;
	if (fromStash) {
		player.ascension.stash[itemId] = inStash - fromStash;
	}
	refreshOwner(player, source);
	return Result::Success;
}

Result Manager::reroll(Player& player, uint8_t slot, uint32_t revision)
{
	if (const auto result = ready(player); result != Result::Success) {
		return result;
	}
	if (slot >= SlotCount) {
		return Result::InvalidRequest;
	}
	const auto source = owner(player);
	if (!source.rows) {
		return player.ascension.profile.mode == Mode::Guild ? Result::NoGuild : Result::NoMode;
	}
	const auto rank = player.getGuildRank();
	if (source.mode == Mode::Guild && (!rank || rank->level != GUILDLEVEL_LEADER)) {
		return Result::NotLeader;
	}
	auto& row = (*source.rows)[slot];
	if (row.revision != revision) {
		return Result::QuoteChanged;
	}
	const auto& rules = source.mode == Mode::Guild ? config.guild : config.solo;
	const auto time = now();
	if (rules.limit && row.rerolls >= rules.limit) {
		return Result::LimitReached;
	}
	if (row.rerolledAt && time < row.rerolledAt + rules.cooldown) {
		return Result::Cooldown;
	}
	Slots slots{};
	for (uint8_t index = 0; index < SlotCount; ++index) {
		slots[index] = (*source.rows)[index].slot;
	}
	const auto options = candidates(slots, slot, enabled(slot));
	if (!options.count) {
		return Result::InvalidRequest;
	}
	SlotRow updated{rerolled(options.bonus[static_cast<std::size_t>(uniform_random(0, options.count - 1))]),
	                row.rerolls + 1, time, row.revision + 1};
	HouseItemMoves moves;
	const auto result = settle(player, rules.gold, moves, [&] {
		return saveSlot(current.id, source.mode, source.id, slot, row.revision, updated) &&
		       addHistory(current.id, source.mode, source.id, player.getGUID(), Action::Reroll, slot, row.slot.unlocked,
		                  updated.slot.bonus, {rules.gold, 0}, time);
	});
	if (result != Result::Success) {
		return result;
	}
	row = updated;
	refreshOwner(player, source);
	return Result::Success;
}

Result Manager::switchMode(Player& player, Mode mode, uint32_t revision)
{
	if (const auto result = ready(player); result != Result::Success) {
		return result;
	}
	auto& state = player.ascension;
	if ((mode != Mode::Solo && mode != Mode::Guild) || mode == state.profile.mode) {
		return Result::InvalidRequest;
	}
	if (revision != state.profile.revision) {
		return Result::QuoteChanged;
	}
	const auto time = now();
	const bool first = state.profile.mode == Mode::None;
	if (!first && time < state.profile.changedAt + config.switchCooldown) {
		return Result::Cooldown;
	}

	auto profile = state.profile;
	profile.mode = mode;
	profile.changedAt = time;
	++profile.revision;
	uint32_t ownerId = player.getGUID();
	SlotRows* rows = &state.solo;
	if (mode == Mode::Guild) {
		const auto guild = player.getGuild();
		if (!guild) {
			return Result::NoGuild;
		}
		ownerId = guild->getId();
		auto& group = guilds[ownerId];
		if (!countMembers(ownerId, group, 0)) {
			return Result::PersistenceUnavailable;
		}
		if (group.members < config.guildMinMembers) {
			return Result::GuildTooSmall;
		}
		rows = &group.rows;
		profile.guildId = ownerId;
		profile.guildSince = first ? 0 : time;
	}
	const bool create = !(*rows)[0].revision;
	const bool erase = config.switchErasesSolo && state.profile.mode == Mode::Solo;
	SlotRows drawn;
	if (create && !draw(drawn)) {
		return Result::InvalidRequest;
	}
	const auto gold = first ? 0 : config.switchGold;
	const auto guid = player.getGUID();
	HouseItemMoves moves;
	const auto result = settle(player, gold, moves, [&] {
		if (!saveProfile(guid, state.profile.revision, profile) ||
		    !addHistory(current.id, mode, ownerId, guid, Action::Switch, 0, 0, 0, {gold, 0}, time)) {
			return false;
		}
		for (uint8_t slot = 0; create && slot < SlotCount; ++slot) {
			if (!saveSlot(current.id, mode, ownerId, slot, 0, drawn[slot])) {
				return false;
			}
		}
		return !erase || Database::getInstance().executeQuery(fmt::format(
		                     "DELETE FROM `ascension_slots` WHERE `season_id` = {} AND `owner_type` = {} AND `owner_id` = {}",
		                     current.id, static_cast<unsigned>(Mode::Solo), guid));
	});
	if (result != Result::Success) {
		return result;
	}
	if (erase) {
		state.solo = {};
	}
	if (create) {
		*rows = drawn;
	}
	state.profile = profile;
	refresh(player);
	return Result::Success;
}

Result Manager::moveStash(Player& player, uint16_t itemId, uint32_t amount, bool deposit)
{
	const auto checked = ready(player);
	// The owner can always take items back, with or without a running season.
	const bool idle = checked == Result::NoSeason || checked == Result::LevelTooLow;
	if (checked != Result::Success && (deposit || !idle || !running())) {
		return checked;
	}
	if (!player.ascension.loaded || player.isRemoved() || player.getHealth() <= 0 ||
	    player.getTradeState() != TRADE_NONE) {
		return Result::InvalidRequest;
	}
	const auto inStash = stashed(player.ascension, itemId);
	const auto guid = player.getGUID();
	HouseItemMoves moves;
	if (deposit) {
		if (!amount || std::find(config.items.begin(), config.items.end(), itemId) == config.items.end()) {
			return Result::InvalidRequest;
		}
		amount = std::min(amount, player.getItemTypeCount(itemId));
		if (!amount || !MagiciansForge::removeReagent(player, moves, itemId, amount)) {
			return Result::NotEnough;
		}
	} else {
		amount = static_cast<uint32_t>(std::min<uint64_t>({amount, MaxWithdraw, inStash}));
		if (!amount) {
			return Result::NotEnough;
		}
		for (uint32_t left = amount; left;) {
			const auto count = static_cast<uint16_t>(std::min<uint32_t>(left, 100));
			const auto item = Item::CreateItem(itemId, count);
			if (!item || !moves.add(item, &player)) {
				return Result::NoRoom;
			}
			left -= count;
		}
	}
	const auto result = settle(player, 0, moves, [&] {
		return deposit ? Database::getInstance().executeQuery(fmt::format(
		                     "INSERT INTO `ascension_stash` (`player_id`, `item_id`, `amount`) VALUES ({}, {}, {}) ON "
		                     "DUPLICATE KEY UPDATE `amount` = `amount` + VALUES(`amount`)",
		                     guid, itemId, amount))
		               : takeStash(guid, itemId, amount);
	});
	if (result == Result::Success) {
		player.ascension.stash[itemId] = deposit ? inStash + amount : inStash - amount;
	}
	return result;
}

SelectionView Manager::selectionView(Player& player)
{
	SelectionView result;
	result.switchGold = config.switchGold;
	result.switchCooldown = config.switchCooldown;
	result.soloReroll = config.solo;
	result.guildReroll = config.guild;
	result.solo = result.guild = ready(player);
	if (result.solo != Result::Success) {
		return result;
	}
	const auto guild = player.getGuild();
	if (!guild) {
		result.guild = Result::NoGuild;
		return result;
	}
	const auto existing = guilds.find(guild->getId());
	if (existing != guilds.end() && existing->second.members >= config.guildMinMembers) {
		return result;
	}
	// A preview does not change a guild's recorded peak or its contribution costs.
	const auto members = eligibleMembers(guild->getId());
	if (!members) {
		result.guild = Result::PersistenceUnavailable;
	} else if (*members < config.guildMinMembers) {
		result.guild = Result::GuildTooSmall;
	}
	return result;
}

View Manager::view(Player& player)
{
	View result;
	auto& state = player.ascension;
	const auto time = now();
	if (!running() || !state.loaded || !current.active(time)) {
		return result;
	}
	sync(player);
	result.season = current.id;
	result.secondsLeft = current.secondsLeft(time);
	result.profile = state.profile;
	result.minLevel = config.minLevel;
	result.guildMinMembers = config.guildMinMembers;
	result.switchErasesSolo = config.switchErasesSolo;
	if (state.profile.mode != Mode::None) {
		result.switchGold = config.switchGold;
		result.switchWait = std::max<int64_t>(0, state.profile.changedAt + config.switchCooldown - time);
	}
	if (const auto guild = player.getGuild()) {
		if (const auto it = guilds.find(guild->getId()); it != guilds.end()) {
			countMembers(it->first, it->second, MembersMaxAge);
		}
	}
	const auto source = owner(player);
	if (!source.rows) {
		return result;
	}
	const auto rank = player.getGuildRank();
	const bool guild = source.mode == Mode::Guild;
	result.members = source.members;
	result.canReroll = !guild || (rank && rank->level == GUILDLEVEL_LEADER);
	result.reroll = guild ? config.guild : config.solo;
	if (guild) {
		result.guildWait = std::max<int64_t>(0, state.profile.guildSince + config.guildJoinDelay - time);
	}
	for (uint8_t index = 0; index < SlotCount; ++index) {
		SlotView slot;
		slot.row = (*source.rows)[index];
		const auto table = perks(source.mode, index, slot.row.slot.bonus);
		slot.current = currentPerk(slot.row.slot, table, source.members);
		slot.itemId = config.items[index];
		slot.carried = player.getItemTypeCount(slot.itemId);
		slot.stashed = stashed(state, slot.itemId);
		slot.total = total(slot.row.slot, table);
		if (slot.row.rerolledAt) {
			slot.rerollWait = std::max<int64_t>(0, slot.row.rerolledAt + result.reroll.cooldown - time);
		}
		for (uint8_t perk = 0; perk < PerkCount; ++perk) {
			slot.required[perk] = required(table[perk], source.members);
			slot.values[perk] = table[perk].value;
		}
		result.slots.push_back(slot);
	}
	return result;
}

std::vector<HistoryEntry> Manager::history(Player& player, uint16_t page)
{
	std::vector<HistoryEntry> entries;
	const auto source = running() && current.active(now()) && page < MaxPage ? owner(player) : Owner{};
	if (!source.rows) {
		return entries;
	}
	auto result = Database::getInstance().storeQuery(fmt::format(
	    "SELECT `h`.`action`, `h`.`slot`, `h`.`perk`, `h`.`bonus`, `h`.`gold`, `h`.`items`, `h`.`created_at`, "
	    "COALESCE(`p`.`name`, '') AS `name` FROM `ascension_history` AS `h` LEFT JOIN `players` AS `p` ON `p`.`id` = "
	    "`h`.`player_id` WHERE `h`.`season_id` = {} AND `h`.`owner_type` = {} AND `h`.`owner_id` = {} ORDER BY `h`.`id` DESC "
	    "LIMIT {} OFFSET {}",
	    current.id, static_cast<unsigned>(source.mode), source.id, PageSize, page * PageSize));
	if (result) {
		do {
			entries.push_back({result->getNumber<int64_t>("created_at"),
			                   static_cast<uint8_t>(result->getNumber<uint16_t>("action")),
			                   static_cast<uint8_t>(result->getNumber<uint16_t>("slot")),
			                   static_cast<uint8_t>(result->getNumber<uint16_t>("perk")),
			                   static_cast<uint8_t>(result->getNumber<uint16_t>("bonus")),
			                   {result->getNumber<uint64_t>("gold"), result->getNumber<uint64_t>("items")},
			                   std::string{result->getString("name")}});
		} while (result->next());
	}
	return entries;
}

std::vector<Contributor> Manager::contributors(Player& player, uint16_t page)
{
	std::vector<Contributor> entries;
	const auto source = running() && current.active(now()) && page < MaxPage ? owner(player) : Owner{};
	if (!source.rows) {
		return entries;
	}
	auto result = Database::getInstance().storeQuery(fmt::format(
	    "SELECT `c`.`gold`, `c`.`items`, COALESCE(`p`.`name`, '') AS `name` FROM `ascension_contributors` AS `c` LEFT JOIN "
	    "`players` AS `p` ON `p`.`id` = `c`.`player_id` WHERE `c`.`season_id` = {} AND `c`.`owner_type` = {} AND "
	    "`c`.`owner_id` = {} ORDER BY `c`.`gold` DESC, `c`.`items` DESC, `c`.`player_id` LIMIT {} OFFSET {}",
	    current.id, static_cast<unsigned>(source.mode), source.id, PageSize, page * PageSize));
	if (result) {
		do {
			entries.push_back({std::string{result->getString("name")},
			                   {result->getNumber<uint64_t>("gold"), result->getNumber<uint64_t>("items")}});
		} while (result->next());
	}
	return entries;
}

bool isWildMonster(const Creature* creature)
{
	if (!creature || !creature->getMonster()) {
		return false;
	}
	const auto master = creature->getMaster();
	return !master || !master->getPlayer();
}

// Race and element add up to one multiplier, applied once to the final hit.
void addDamage(const Player& player, const Creature& target, CombatDamage& damage)
{
	const auto& bonuses = player.ascension.bonuses;
	if ((!bonuses.raceDamage && !bonuses.elementDamage) || damage.primary.type == COMBAT_HEALING ||
	    damage.primary.type == COMBAT_MANADRAIN || damage.origin == ORIGIN_CONDITION || !isWildMonster(&target)) {
		return;
	}
	const auto race = target.getMonster()->getMonsterType()->bestiaryClass;
	const uint32_t shared = race && race == bonuses.race ? bonuses.raceDamage : 0;
	for (auto* part : {&damage.primary, &damage.secondary}) {
		const auto bonus = shared + (part->type == bonuses.damageType ? bonuses.elementDamage : 0);
		if (bonus && part->value < 0) {
			part->value = grow(part->value, bonus);
		}
	}
}

int32_t protect(const Player& player, const Creature* attacker, CombatType_t type, int32_t damage)
{
	const auto& bonuses = player.ascension.bonuses;
	if (!bonuses.elementProtection || type != bonuses.protectionType || !isWildMonster(attacker)) {
		return damage;
	}
	return damage - static_cast<int32_t>(static_cast<int64_t>(damage) * bonuses.elementProtection / 10000);
}

int32_t combatBonus(const Player& player, const Creature* target, General kind)
{
	const auto value = player.ascension.bonuses.get(kind);
	return value && isWildMonster(target) ? value : 0;
}

uint64_t train(const Player& player, uint64_t tries)
{
	const auto bonus = player.ascension.bonuses.get(General::Skill);
	return bonus ? scaled(tries, bonus, static_cast<uint32_t>(uniform_random(0, 9999))) : tries;
}
} // namespace Ascension
