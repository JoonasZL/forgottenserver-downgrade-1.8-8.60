#ifndef FS_SERVER_BOT_ACTION_SCOPE_H
#define FS_SERVER_BOT_ACTION_SCOPE_H

#include <cstdint>
#include <utility>

// Dispatcher-local, synchronous exception. Never changes a player's global action task.
// Normal client requests have no scope; Game also verifies isServerControlled().
class ServerBotDisplacementScope final
{
public:
	explicit ServerBotDisplacementScope(uint32_t actor) : previous(std::exchange(currentActor,actor)) {}
	~ServerBotDisplacementScope() { currentActor = previous; }
	ServerBotDisplacementScope(const ServerBotDisplacementScope&) = delete;
	ServerBotDisplacementScope& operator=(const ServerBotDisplacementScope&) = delete;
	static bool appliesTo(uint32_t actor) { return actor != 0 && currentActor == actor; }
private:
	uint32_t previous;
	inline static thread_local uint32_t currentActor = 0;
};
#endif
