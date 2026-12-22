// Copyright 2023 The Forgotten Server Authors. All rights reserved.
// Use of this source code is governed by the GPL-2.0 License that can be found in the LICENSE file.

#ifndef FS_MOUNT_IDENTIFIER_H
#define FS_MOUNT_IDENTIFIER_H

#include <charconv>
#include <cstdint>
#include <limits>
#include <optional>
#include <string_view>
#include <system_error>

// Mount IDs and ClientIDs are 1..65535. The text is parsed in a wider type
// and checked before narrowing, so "65536" is rejected instead of becoming 0
// and "65792" is rejected instead of becoming 256. Signs, fractions, hex and
// trailing text are rejected; surrounding blanks are ignored.
inline std::optional<uint16_t> parseMountIdentifier(std::string_view text)
{
	while (!text.empty() && (text.front() == ' ' || text.front() == '\t')) {
		text.remove_prefix(1);
	}
	while (!text.empty() && (text.back() == ' ' || text.back() == '\t')) {
		text.remove_suffix(1);
	}
	uint64_t value = 0;
	const auto [end, error] = std::from_chars(text.data(), text.data() + text.size(), value);
	if (text.empty() || error != std::errc{} || end != text.data() + text.size() || value == 0 ||
	    value > std::numeric_limits<uint16_t>::max()) {
		return std::nullopt;
	}
	return static_cast<uint16_t>(value);
}

#endif
