// Use of this source code is governed by the GPL-2.0 License in LICENSE.
#ifndef FS_ITEM_COMBAT_RULES_H
#define FS_ITEM_COMBAT_RULES_H

#include <algorithm>
#include <cstdint>
#include <limits>

namespace ItemCombatRules {

constexpr int64_t limitFlatReflection(int64_t flat, int64_t attackerMaxHealth)
{
	return std::clamp<int64_t>(flat, 0, (std::clamp<int64_t>(
	    attackerMaxHealth, 0, std::numeric_limits<int32_t>::max()) + 99) / 100);
}

constexpr int32_t magicShieldCapacity(uint32_t level, uint32_t magicLevel, int64_t maxMana,
                                     int64_t flat, int64_t percent)
{
	const int64_t base = 300 + (76LL * level) / 10 + 7LL * magicLevel;
	const int64_t capacity = (base * (100 + std::clamp<int64_t>(percent, -100, 1000))) / 100 + flat;
	return static_cast<int32_t>(std::clamp<int64_t>(capacity, 0,
	    std::clamp<int64_t>(maxMana, 0, std::numeric_limits<int32_t>::max())));
}

} // namespace ItemCombatRules

#endif
