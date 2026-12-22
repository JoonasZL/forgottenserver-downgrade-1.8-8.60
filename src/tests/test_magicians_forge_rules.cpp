#include "../magiciansforge_rules.h"

#include <iostream>
#include <limits>

using namespace MagiciansForge;

constexpr bool roundTripEachTier()
{
	for (int element = 1; element <= 6; ++element) {
		for (int tier = 1; tier <= 3; ++tier) {
			const Enchantment state{static_cast<Element>(element), static_cast<Tier>(tier), Hours24};
			if (decode(encode(state)) != state || quoteMode(state, state.element, state.tier) != Mode::Extend ||
			    newDuration(Mode::Extend, state) != 2u * Hours24 ||
			    newDuration(Mode::Replace, state) != Hours24) {
				return false;
			}
		}
	}
	return true;
}

static_assert(roundTripEachTier());
static_assert(!decode(-1) && !decode(0) && !decode(1ll << 40));
static_assert(!decode(encode({Element::Fire, Tier::Lesser, 0})));
static_assert(!decode(encode({Element::Fire, Tier::Mythic, MaxDuration + 1})));
static_assert(newDuration(Mode::Extend, Enchantment{Element::Death, Tier::Mythic, MaxDuration}) == MaxDuration);
static_assert(quoteMode(Enchantment{Element::Ice, Tier::Mythic, Hours24}, Element::Fire, Tier::Mythic) == Mode::Replace);
static_assert(quoteMode(std::nullopt, Element::Ice, Tier::Lesser) == Mode::Enchant);
static_assert(cost(Tier::Lesser).gold == 500000 && cost(Tier::Strong).gold == 1500000);
static_assert(cost(Tier::Mythic).gold == 3000000 && cost(Tier::Mythic).orbital == 1);
static_assert(extraDamage(-600, -400, cost(Tier::Lesser)) == -50);
static_assert(extraDamage(-600, -400, cost(Tier::Strong)) == -100);
static_assert(extraDamage(-600, -400, cost(Tier::Mythic)) == -150);
static_assert(extraDamage(800, 0, cost(Tier::Mythic)) == 0);
static_assert(addDamage(-std::numeric_limits<int32_t>::max(), -100) == -std::numeric_limits<int32_t>::max());

int main()
{
	std::cout << "Magician's Forge rules: six elements, three tiers, duration bounds, costs and damage passed.\n";
}
