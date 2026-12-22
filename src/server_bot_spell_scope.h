#ifndef FS_SERVER_BOT_SPELL_SCOPE_H
#define FS_SERVER_BOT_SPELL_SCOPE_H

#include <cstdint>
#include <utility>

class Spell;

// Only the exact offensive spell selected by the native AI gets this cast.
// Consume the grant before Lua runs, so nested casts have no inherited rights.
class ServerBotSpellScope final
{
public:
	ServerBotSpellScope(uint32_t actor, const Spell& spell) :
	    previous(std::exchange(current, Grant{actor, &spell})) {}
	~ServerBotSpellScope() { current = previous; }
	ServerBotSpellScope(const ServerBotSpellScope&) = delete;
	ServerBotSpellScope& operator=(const ServerBotSpellScope&) = delete;

	static bool consume(uint32_t actor, const Spell& spell)
	{
		if (!actor || actor != current.actor || &spell != current.spell) {
			return false;
		}
		current = {};
		return true;
	}

private:
	struct Grant {
		uint32_t actor;
		const Spell* spell;
	};
	Grant previous;
	inline static thread_local Grant current{};
};
#endif
