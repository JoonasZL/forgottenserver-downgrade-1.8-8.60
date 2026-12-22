#include "../ascension_rules.h"

#include <iostream>

using namespace Ascension;

namespace {
constexpr uint64_t Max64 = std::numeric_limits<uint64_t>::max();
constexpr Perks perks()
{
	Perks result;
	for (uint32_t i = 0; i < PerkCount; ++i) {
		result[i] = {{1000u * (i + 1), 10u * (i + 1)}, 100u * (i + 1)};
	}
	return result;
}
constexpr Perks P = perks();
constexpr Slot fresh = rerolled(1);

constexpr bool neverTakesMoreThanMissing()
{
	Slot slot = fresh;
	slot.given[0].items = 7;
	const auto result = contribute(slot, 0, {Max64, Max64}, {500, 500}, P, 1);
	return result.taken == Amount{500, 3} && result.slot.unlocked == 0;
}

constexpr bool allFivePerksInOrder()
{
	Slot slot = fresh;
	for (uint8_t i = 0; i < PerkCount; ++i) {
		if (i + 1 < PerkCount && contribute(slot, i + 1, {Max64, Max64}, {Max64, Max64}, P, 1).taken != Amount{}) {
			return false; // skipping ahead
		}
		const auto result = contribute(slot, i, {Max64, Max64}, {Max64, Max64}, P, 1);
		if (result.newlyUnlocked != 1 || result.taken != P[i].cost) {
			return false;
		}
		slot = result.slot;
		if (contribute(slot, i, {Max64, Max64}, {Max64, Max64}, P, 1).taken != Amount{}) {
			return false; // paying twice
		}
	}
	return slot.unlocked == PerkCount && total(slot, P) == 1500 && currentPerk(slot, P, 1) == PerkCount;
}

constexpr bool growingGuildPaysTheDifferenceFirst()
{
	Slot slot = contribute(fresh, 0, {Max64, Max64}, {Max64, Max64}, P, 2).slot;
	if (slot.unlocked != 1 || currentPerk(slot, P, 2) != 1 || currentPerk(slot, P, 3) != 0 ||
	    contribute(slot, 1, {1, 1}, {1, 1}, P, 3).taken != Amount{}) {
		return false;
	}
	const auto paid = contribute(slot, 0, {Max64, Max64}, {Max64, Max64}, P, 3);
	// Active the whole time, unlocked only once, and nothing is lost if it shrinks.
	return paid.taken == Amount{1000, 10} && paid.newlyUnlocked == 0 && paid.slot.unlocked == 1 &&
	       currentPerk(paid.slot, P, 1) == 1 && total(slot, P) == 100;
}

constexpr bool candidatesRespectTheRules()
{
	Slots slots;
	slots[0].bonus = 1;
	slots[1].bonus = 2;
	slots[2].bonus = 3;
	slots[4].bonus = 5;
	const auto general = candidates(slots, 0, 0xFF);
	if (general.count != 5) {
		return false;
	}
	for (uint8_t i = 0; i < general.count; ++i) {
		if (general.bonus[i] <= 3 || general.bonus[i] > GeneralCount) {
			return false;
		}
	}
	// Damage and protection are independent; a disabled bonus is never offered.
	return candidates(slots, 5, 0x7F).count == 7 && candidates(slots, 4, 0x7F).count == 6 &&
	       candidates(slots, 3, 0x1FFFFF).count == RaceCount && candidates(slots, 0, 0x7).count == 0 &&
	       candidates(slots, SlotCount, ~0u).count == 0;
}
} // namespace

static_assert(category(0) == Category::General && category(2) == Category::General && category(3) == Category::Race &&
              category(4) == Category::ElementDamage && category(5) == Category::ElementProtection);
static_assert(neverTakesMoreThanMissing());
static_assert(allFivePerksInOrder());
static_assert(growingGuildPaysTheDifferenceFirst());
static_assert(candidatesRespectTheRules());
static_assert(required({{Max64 / 2, 1}, 0}, 3).gold == Max64 && required(P[0], 0) == P[0].cost);
static_assert(contribute(Slot{}, 0, {1, 1}, {1, 1}, P, 1).taken == Amount{});
static_assert(contribute(fresh, PerkCount, {1, 1}, {1, 1}, P, 1).taken == Amount{});
static_assert(Season{1, 100, 200}.active(100) && !Season{1, 100, 200}.active(200) && !Season{0, 100, 200}.active(150));
static_assert(Season{1, 100, 200}.secondsLeft(150) == 50 && Season{1, 100, 200}.secondsLeft(250) == 0);

int main() { std::cout << "Ascension rules: order, caps, guild scaling, reroll candidates and season bounds passed.\n"; }
