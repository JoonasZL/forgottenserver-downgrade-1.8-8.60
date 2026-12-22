// Use of this source code is governed by the GPL-2.0 License in the LICENSE file.

#ifndef FS_LUAMONEY_H
#define FS_LUAMONEY_H

#include "luascript.h"
#include "money.h"

namespace Lua {
inline void pushMoney(lua_State* state, uint64_t amount)
{
	if (amount <= static_cast<uint64_t>(std::numeric_limits<lua_Integer>::max())) {
		lua_pushinteger(state, static_cast<lua_Integer>(amount));
	} else {
		const auto text = std::to_string(amount);
		lua_pushlstring(state, text.data(), text.size());
	}
}

[[nodiscard]] inline std::optional<uint64_t> readMoney(lua_State* state, int index)
{
	switch (lua_type(state, index)) {
		case LUA_TSTRING: {
			size_t length = 0;
			const char* text = lua_tolstring(state, index, &length);
			return Money::parse({text, length});
		}
		case LUA_TNUMBER: {
			if (lua_isinteger(state, index)) {
				const auto value = lua_tointeger(state, index);
				if (value >= 0) {
					return static_cast<uint64_t>(value);
				}
			}
			// Accept exact small integral floats from existing scripts.
			const auto value = lua_tonumber(state, index);
			constexpr lua_Number MaxExactFloat = 9007199254740991.0;
			if (value >= 0 && value <= MaxExactFloat && std::floor(value) == value) {
				return static_cast<uint64_t>(value);
			}
			break;
		}
		default:
			break;
	}
	return std::nullopt;
}
}

#endif
