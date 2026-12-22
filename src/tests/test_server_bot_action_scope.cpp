#include "server_bot_action_scope.h"
#include <cassert>
#include <stdexcept>
#include <iostream>
int main()
{
	assert(!ServerBotDisplacementScope::appliesTo(42));
	{
		ServerBotDisplacementScope outer(42);
		assert(ServerBotDisplacementScope::appliesTo(42));
		assert(!ServerBotDisplacementScope::appliesTo(43));
		try {
			ServerBotDisplacementScope inner(43);
			assert(ServerBotDisplacementScope::appliesTo(43));
			assert(!ServerBotDisplacementScope::appliesTo(42));
			throw std::runtime_error("callback failure");
		} catch (const std::runtime_error&) {}
		assert(ServerBotDisplacementScope::appliesTo(42));
	}
	assert(!ServerBotDisplacementScope::appliesTo(42));
	assert(!ServerBotDisplacementScope::appliesTo(43));
	assert(!ServerBotDisplacementScope::appliesTo(0));
	std::cout << "BOT_ACTION_SCOPE_OK nested callbacks and exception restore, no other actor affected\n";
}
