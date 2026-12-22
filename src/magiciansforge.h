#pragma once

#include "magiciansforge_rules.h"

#include <chrono>
#include <memory>
#include <string>

class HouseItemMoves;
class Item;
class Player;
class Creature;
struct CombatDamage;

namespace MagiciansForge {
inline constexpr std::array<uint16_t, 3> ReagentIds{22516, 22721, 11454};

bool removeReagent(Player& player, HouseItemMoves& moves, uint16_t itemId, uint32_t count);
Kind classify(const Item& item);
std::optional<Enchantment> read(const Item& item);
bool ownsEligibleItem(const Player& player, const Item& item);
bool equipped(const Player& player, const Item& item);
bool activeCombat(const Player& player);
std::string describe(const Item& item);
const char* name(Element element);
const char* name(Tier tier);
uint8_t protection(const Player& player, uint16_t combatType);

struct WeaponHit {
	std::optional<Enchantment> enchantment;
	bool wand = false;
};

WeaponHit attack(const Player& player, const Item* used);
uint16_t elementType(Element element);
void addWeaponDamage(const WeaponHit& hit, CombatDamage& damage);

class WeaponScope
{
public:
	WeaponScope(const Creature* owner, WeaponHit hit);
	~WeaponScope();
	WeaponScope(const WeaponScope&) = delete;
	WeaponScope& operator=(const WeaponScope&) = delete;

	static WeaponHit current(const Creature* owner, const void* combat);

private:
	static thread_local WeaponScope* currentScope;
	WeaponScope* previous;
	const Creature* owner;
	WeaponHit hit;
	const void* boundCombat = nullptr;
};

enum class Result : uint8_t {
	Success,
	InvalidItem,
	TradeInProgress,
	QuoteChanged,
	AlreadyFull,
	InsufficientFunds,
	InsufficientReagents,
	PersistenceUnavailable,
};

Result apply(Player& player, Item& item, Element element, Tier tier, Mode confirmed);

class CombatClock
{
public:
	void update(Player& player, bool stop = false);

private:
	using Clock = std::chrono::steady_clock;
	Clock::time_point sampled{};
	std::array<std::weak_ptr<Item>, 7> ticking{};
	std::size_t count = 0;
};
} // namespace MagiciansForge
