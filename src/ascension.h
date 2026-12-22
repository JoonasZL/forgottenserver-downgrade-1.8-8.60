#pragma once

#include "ascension_rules.h"
#include "enums.h"

#include <atomic>
#include <functional>
#include <map>
#include <optional>
#include <string>
#include <string_view>
#include <vector>

class Creature;
class HouseItemMoves;
class Player;

namespace Ascension {
enum class Result : uint8_t {
	Success,
	NoSeason,
	InvalidRequest,
	LevelTooLow,
	NoMode,
	NoGuild,
	GuildTooSmall,
	NotLeader,
	Cooldown,
	LimitReached,
	AlreadyComplete,
	NotEnough,
	NoRoom,
	TradeInProgress,
	QuoteChanged,
	PersistenceUnavailable,
	Busy,
};

// What combat reads: plain numbers in hundredths of a percent, all zero while
// the system is off. No lookup, lock, query or script is involved.
struct Bonuses {
	std::array<uint16_t, GeneralCount> general{};
	uint16_t raceDamage = 0;
	uint16_t elementDamage = 0;
	uint16_t elementProtection = 0;
	uint8_t race = 0;
	CombatType_t damageType = COMBAT_NONE;
	CombatType_t protectionType = COMBAT_NONE;

	uint16_t get(General kind) const { return general[static_cast<std::size_t>(kind) - 1]; }
};

struct SlotRow {
	Slot slot;
	uint32_t rerolls = 0;
	int64_t rerolledAt = 0;
	uint32_t revision = 0; // 0 = not stored yet
};
using SlotRows = std::array<SlotRow, SlotCount>;

struct Profile {
	uint32_t season = 0;
	Mode mode = Mode::None;
	uint32_t guildId = 0;
	int64_t guildSince = 0;
	int64_t changedAt = 0;
	uint32_t revision = 0; // 0 = not stored yet
};

struct PlayerState {
	bool loaded = false;
	Profile profile;
	SlotRows solo;
	std::map<uint16_t, uint64_t> stash;
	Bonuses bonuses;
};

struct RerollRules {
	uint64_t gold = 0;
	int64_t cooldown = 0; // seconds
	uint32_t limit = 0;   // 0 = unlimited
};

// Value tables: the 8 general bonuses, race damage, elemental damage, elemental protection.
inline constexpr std::size_t ValueTables = GeneralCount + 3;
inline constexpr uint32_t MaxValue = 5000; // 50%, a safety net against a typing mistake

struct Config {
	std::array<Amount, PerkCount> soloCosts{};
	std::array<Amount, PerkCount> guildCosts{}; // per member
	std::array<std::array<uint32_t, PerkCount>, ValueTables> values{};
	std::array<uint16_t, SlotCount> items{};
	uint32_t generalMask = (1u << GeneralCount) - 1;
	uint32_t minLevel = 1;
	uint32_t guildMinMembers = 1;
	uint64_t switchGold = 0;
	int64_t switchCooldown = 0;
	int64_t guildJoinDelay = 0;
	bool switchErasesSolo = false;
	RerollRules solo;
	RerollRules guild;
};

// Empty when the configuration is usable.
std::string validate(const Config& config);

struct SlotView {
	SlotRow row;
	uint8_t current = 0;
	uint16_t itemId = 0;
	uint64_t carried = 0;
	uint64_t stashed = 0;
	uint32_t total = 0;
	int64_t rerollWait = 0;
	std::array<Amount, PerkCount> required{};
	std::array<uint32_t, PerkCount> values{};
};

struct SelectionView {
	Result solo = Result::InvalidRequest;
	Result guild = Result::InvalidRequest;
	uint64_t switchGold = 0;
	int64_t switchCooldown = 0;
	RerollRules soloReroll;
	RerollRules guildReroll;
};

struct View {
	uint32_t season = 0;
	int64_t secondsLeft = 0;
	Profile profile;
	uint32_t minLevel = 0;
	uint32_t guildMinMembers = 0;
	uint32_t members = 0;
	uint64_t switchGold = 0;
	int64_t switchWait = 0;
	int64_t guildWait = 0;
	bool switchErasesSolo = false;
	bool canReroll = false;
	RerollRules reroll;
	std::vector<SlotView> slots; // empty until a mode is chosen
};

struct HistoryEntry {
	int64_t when = 0;
	uint8_t action = 0;
	uint8_t slot = 0;
	uint8_t perk = 0;
	uint8_t bonus = 0;
	Amount amount;
	std::string player;
};

struct Contributor {
	std::string player;
	Amount amount;
};

// Everything here runs on the dispatcher, except load(), which runs on the login
// worker and only touches the player being loaded.
class Manager
{
public:
	static constexpr std::size_t PageSize = 20;
	static constexpr uint16_t MaxPage = 50;

	// Accepted once, before start(). Returns the reason when it is refused.
	std::string configure(const Config& value);
	bool start();
	bool running() const { return started.load(std::memory_order_acquire); }

	bool openSeason(std::string_view name, int64_t start, int64_t end);
	bool closeSeason();
	const Season& season() const { return current; }

	void load(Player& player) const;
	void onLogin(Player& player);
	void onGuildChange(Player& player);

	View view(Player& player);
	SelectionView selectionView(Player& player);
	Result contribute(Player& player, uint8_t slot, uint8_t perk, uint8_t bonus, const Amount& requested);
	Result reroll(Player& player, uint8_t slot, uint32_t revision);
	Result switchMode(Player& player, Mode mode, uint32_t revision);
	Result moveStash(Player& player, uint16_t itemId, uint32_t amount, bool deposit);
	std::vector<HistoryEntry> history(Player& player, uint16_t page);
	std::vector<Contributor> contributors(Player& player, uint16_t page);

private:
	friend struct ManagerTestAccess;

	struct GuildState {
		SlotRows rows;
		uint32_t members = 0; // highest count of the season, so kicking members never lowers a cost
		int64_t checkedAt = 0;
	};
	struct Owner {
		Mode mode = Mode::None;
		uint32_t id = 0;
		SlotRows* rows = nullptr;
		uint32_t members = 1;
	};

	int64_t now() const;
	Result ready(Player& player);
	void sync(Player& player);
	Owner owner(Player& player);
	Perks perks(Mode mode, uint8_t slot, uint8_t bonus) const;
	uint32_t enabled(uint8_t slot) const;
	std::optional<uint32_t> eligibleMembers(uint32_t guildId);
	bool countMembers(uint32_t guildId, GuildState& state, int64_t maxAge);
	bool draw(SlotRows& rows) const;
	void refresh(Player& player);
	void refreshOwner(Player& player, const Owner& owner);
	void collect(Bonuses& bonuses, const SlotRows& rows) const;
	bool loadSeason();
	void wake();
	void schedule(int64_t at);
	Result settle(Player& player, uint64_t gold, HouseItemMoves& moves, const std::function<bool()>& queries);

	Config config;
	bool configured = false;
	std::atomic<bool> started{false};
	std::atomic<uint32_t> seasonId{0};
	Season current;
	std::map<uint32_t, GuildState> guilds;
	int64_t wakeAt = 0;
	uint32_t wakeEvent = 0;
	int64_t clockOffset = 0; // tests only
};

// Engine hooks. Only wild monsters count: never players nor their summons.
bool isWildMonster(const Creature* creature);
void addDamage(const Player& player, const Creature& target, CombatDamage& damage);
int32_t protect(const Player& player, const Creature* attacker, CombatType_t type, int32_t damage);
int32_t combatBonus(const Player& player, const Creature* target, General kind);
uint64_t train(const Player& player, uint64_t tries);
// Complete DLL frames: opcode, length and body.
namespace Wire {
std::string encodeState(Player& player, uint32_t request, uint8_t result, bool includeSelection = false);
std::string encodeHistory(Player& player, uint32_t request, uint16_t page);
std::string encodeContributors(Player& player, uint32_t request, uint16_t page);
std::string encodeChanged();
} // namespace Wire
} // namespace Ascension

extern Ascension::Manager g_ascension;
