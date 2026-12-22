#pragma once

#include <algorithm>
#include <array>
#include <cstdint>
#include <limits>
#include <optional>

namespace MagiciansForge {
enum class Element : uint8_t { Fire = 1, Ice, Energy, Earth, Holy, Death };
enum class Kind : uint8_t { Ineligible, Weapon, Armor };
enum class Tier : uint8_t { Lesser = 1, Strong, Mythic };
enum class Mode : uint8_t { Enchant = 1, Extend, Replace, Remove };

struct Cost {
	uint32_t silver;
	uint32_t goldTokens;
	uint32_t orbital;
	uint64_t gold;
	uint8_t damage;
	uint8_t protection;
};

inline constexpr std::array Costs{
	Cost{10, 5, 0, 500000, 5, 3},
	Cost{25, 15, 0, 1500000, 10, 6},
	Cost{50, 30, 1, 3000000, 15, 10},
};
inline constexpr uint32_t Hours24 = 24u * 60 * 60 * 1000;
inline constexpr uint32_t MaxDuration = 3 * Hours24;
inline constexpr uint8_t MaxProtection = 20;

struct Enchantment {
	Element element;
	Tier tier;
	uint32_t milliseconds;
	bool operator==(const Enchantment&) const = default;
};

constexpr bool valid(Element element)
{
	return element >= Element::Fire && element <= Element::Death;
}

constexpr bool valid(Tier tier)
{
	return tier >= Tier::Lesser && tier <= Tier::Mythic;
}

constexpr const Cost& cost(Tier tier)
{
	return Costs[static_cast<unsigned>(tier) - 1];
}

constexpr bool valid(const Enchantment& value)
{
	return valid(value.element) && valid(value.tier) && value.milliseconds > 0 && value.milliseconds <= MaxDuration;
}

constexpr int64_t encode(const Enchantment& value)
{
	constexpr uint64_t Version = 1;
	return static_cast<int64_t>((Version << 40) | (static_cast<uint64_t>(value.element) << 32) |
	                            (static_cast<uint64_t>(value.tier) << 36) | value.milliseconds);
}

constexpr std::optional<Enchantment> decode(int64_t input)
{
	const auto data = static_cast<uint64_t>(input);
	const Enchantment value{static_cast<Element>((data >> 32) & 15),
	                        static_cast<Tier>((data >> 36) & 15), static_cast<uint32_t>(data)};
	return data >> 40 == 1 && valid(value) ? std::optional{value} : std::nullopt;
}

constexpr Mode quoteMode(const std::optional<Enchantment>& active, Element element, Tier tier)
{
	if (!active) {
		return Mode::Enchant;
	}
	return active->element == element && active->tier == tier ? Mode::Extend : Mode::Replace;
}

constexpr uint32_t newDuration(Mode mode, const std::optional<Enchantment>& existing)
{
	if (mode == Mode::Extend && existing) {
		return std::min(MaxDuration, existing->milliseconds + Hours24);
	}
	return Hours24;
}

constexpr int32_t extraDamage(int32_t primary, int32_t secondary, const Cost& tier)
{
	const auto total = std::max<int64_t>(0, -static_cast<int64_t>(primary)) +
	                   std::max<int64_t>(0, -static_cast<int64_t>(secondary));
	return -static_cast<int32_t>(total * tier.damage / 100);
}

constexpr int32_t addDamage(int32_t current, int32_t bonus)
{
	// The engine uses abs(int32_t) for damage components.
	return static_cast<int32_t>(std::max<int64_t>(-std::numeric_limits<int32_t>::max(),
	                                             static_cast<int64_t>(current) + bonus));
}
} // namespace MagiciansForge
