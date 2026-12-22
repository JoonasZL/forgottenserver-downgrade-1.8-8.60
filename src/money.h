// Use of this source code is governed by the GPL-2.0 License in the LICENSE file.

#ifndef FS_MONEY_H
#define FS_MONEY_H

#include <charconv>
#include <cstdint>
#include <limits>
#include <optional>
#include <string_view>

namespace Money {
constexpr uint64_t Max = std::numeric_limits<uint64_t>::max();
constexpr uint64_t MaxStacksPerOperation = 256;

[[nodiscard]] inline std::optional<uint64_t> parse(std::string_view text)
{
	if (text.empty() || text.size() > 20) {
		return std::nullopt;
	}
	uint64_t value = 0;
	const auto end = text.data() + text.size();
	const auto result = std::from_chars(text.data(), end, value);
	if (result.ec != std::errc{} || result.ptr != end) {
		return std::nullopt;
	}
	return value;
}

[[nodiscard]] inline constexpr uint64_t ceilDivide(uint64_t value, uint64_t divisor)
{
	return value / divisor + (value % divisor != 0);
}

[[nodiscard]] inline constexpr uint64_t saturatingAdd(uint64_t left, uint64_t right)
{
	return right > Max - left ? Max : left + right;
}
}

#endif
