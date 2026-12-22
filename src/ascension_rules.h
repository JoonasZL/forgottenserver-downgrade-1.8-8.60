#pragma once

#include <algorithm>
#include <array>
#include <cstdint>
#include <limits>

// Pure rules of the Ascension: no engine, database or clock access.
namespace Ascension {
enum class Mode : uint8_t { None, Solo, Guild };
enum class Category : uint8_t { General, Race, ElementDamage, ElementProtection };
enum class General : uint8_t { Experience = 1, Loot, Stamina, Exercise, LifeLeech, ManaLeech, Critical, Skill };

inline constexpr uint8_t PerkCount = 5;
inline constexpr uint8_t SlotCount = 6;
inline constexpr uint8_t GeneralSlots = 3;
inline constexpr uint8_t GeneralCount = 8;
inline constexpr uint8_t RaceCount = 21; // BESTY_RACE_* in data/lib/core/constants.lua
inline constexpr uint8_t ElementCount = 7; // fire, ice, energy, earth, holy, death, physical

struct Amount {
	uint64_t gold = 0;
	uint64_t items = 0;
	bool operator==(const Amount&) const = default;
};

struct Perk {
	Amount cost;
	uint32_t value = 0; // hundredths of a percent, added by this perk alone
};
using Perks = std::array<Perk, PerkCount>;

struct Slot {
	uint8_t bonus = 0; // 1-based inside its category
	uint8_t unlocked = 0;
	std::array<Amount, PerkCount> given{};
	bool operator==(const Slot&) const = default;
};
using Slots = std::array<Slot, SlotCount>;

constexpr Category category(uint8_t slot)
{
	return slot < GeneralSlots ? Category::General : static_cast<Category>(slot - GeneralSlots + 1);
}

constexpr uint8_t bonusCount(Category value)
{
	switch (value) {
		case Category::General: return GeneralCount;
		case Category::Race: return RaceCount;
		default: return ElementCount;
	}
}

constexpr uint64_t multiply(uint64_t value, uint32_t times)
{
	return times && value > std::numeric_limits<uint64_t>::max() / times ? std::numeric_limits<uint64_t>::max() :
	                                                                        value * times;
}

// Solo uses one member. An empty guild never makes a perk free.
constexpr Amount required(const Perk& perk, uint32_t members)
{
	const auto times = std::max<uint32_t>(1, members);
	return {multiply(perk.cost.gold, times), multiply(perk.cost.items, times)};
}

constexpr Amount remaining(const Slot& slot, uint8_t index, const Perks& perks, uint32_t members)
{
	const auto need = required(perks[index], members);
	const auto& given = slot.given[index];
	return {need.gold > given.gold ? need.gold - given.gold : 0, need.items > given.items ? need.items - given.items : 0};
}

// The first perk that still lacks something. When a guild grows, earlier perks
// reopen here; they stay active, but nothing further is unlocked until paid.
constexpr uint8_t currentPerk(const Slot& slot, const Perks& perks, uint32_t members)
{
	for (uint8_t index = 0; index < PerkCount; ++index) {
		if (remaining(slot, index, perks, members) != Amount{}) {
			return index;
		}
	}
	return PerkCount;
}

// Never more than requested, owned or missing.
constexpr Amount accepted(const Amount& requested, const Amount& owned, const Amount& missing)
{
	return {std::min({requested.gold, owned.gold, missing.gold}), std::min({requested.items, owned.items, missing.items})};
}

struct Contribution {
	Slot slot;
	Amount taken;
	uint8_t newlyUnlocked = 0;
};

// Works on a copy: the caller installs the result only after the commit.
constexpr Contribution contribute(Slot slot, uint8_t perk, const Amount& requested, const Amount& owned, const Perks& perks,
                                  uint32_t members)
{
	Contribution result{slot, {}, 0};
	if (!slot.bonus || perk >= PerkCount || perk != currentPerk(slot, perks, members)) {
		return result;
	}
	result.taken = accepted(requested, owned, remaining(slot, perk, perks, members));
	result.slot.given[perk].gold += result.taken.gold;
	result.slot.given[perk].items += result.taken.items;
	const auto reached = currentPerk(result.slot, perks, members);
	if (reached > slot.unlocked) {
		result.newlyUnlocked = reached - slot.unlocked;
		result.slot.unlocked = reached;
	}
	return result;
}

constexpr uint32_t total(const Slot& slot, const Perks& perks)
{
	uint32_t value = 0;
	for (uint8_t index = 0; index < std::min(slot.unlocked, PerkCount); ++index) {
		value += perks[index].value;
	}
	return value;
}

// Adds `bonus` hundredths of a percent. `roll` (0..9999) settles the fraction,
// so small gains such as one skill try still receive the exact average.
constexpr uint64_t scaled(uint64_t base, uint32_t bonus, uint32_t roll = 0)
{
	const uint64_t extra = multiply(base / 10000, bonus) + (base % 10000 * bonus + (bonus ? roll : 0)) / 10000;
	return base > std::numeric_limits<uint64_t>::max() - extra ? std::numeric_limits<uint64_t>::max() : base + extra;
}

struct Candidates {
	std::array<uint8_t, RaceCount> bonus{};
	uint8_t count = 0;
};

// Every bonus this slot may receive: same category, not the current one, not
// active in another general slot and enabled by the server (bit 0 = bonus 1).
constexpr Candidates candidates(const Slots& slots, uint8_t slot, uint32_t enabled)
{
	Candidates result;
	if (slot >= SlotCount) {
		return result;
	}
	const auto kind = category(slot);
	for (uint8_t bonus = 1; bonus <= bonusCount(kind); ++bonus) {
		if (!(enabled & (1u << (bonus - 1))) || slots[slot].bonus == bonus) {
			continue;
		}
		bool used = false;
		for (uint8_t other = 0; kind == Category::General && other < GeneralSlots; ++other) {
			used = used || (other != slot && slots[other].bonus == bonus);
		}
		if (!used) {
			result.bonus[result.count++] = bonus;
		}
	}
	return result;
}

// The progress of the slot is lost, including unlocked perks.
constexpr Slot rerolled(uint8_t bonus)
{
	Slot slot;
	slot.bonus = bonus;
	return slot;
}

struct Season {
	uint32_t id = 0;
	int64_t start = 0;
	int64_t end = 0;
	constexpr bool active(int64_t now) const { return id && start <= now && now < end; }
	constexpr int64_t secondsLeft(int64_t now) const { return active(now) ? end - now : 0; }
};
} // namespace Ascension
