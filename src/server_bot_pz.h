// Copyright 2026 The Forgotten Server Authors. All rights reserved.
// Use of this source code is governed by the GPL-2.0 License in LICENSE.
#ifndef FS_SERVER_BOT_PZ_H
#define FS_SERVER_BOT_PZ_H

#include "player.h"
#include "tile.h"

class Map;

namespace ServerBotPz {
// Check the actual skull, never the viewer-relative party or retaliation icon.
// Forced movement may ignore obstacles, but must not grant a PK bot sanctuary.
inline bool blocks(const Creature& creature, const Tile& destination)
{
	if (!destination.hasFlag(TILESTATE_PROTECTIONZONE)) {
		return false;
	}

	const Player* player = creature.getPlayer();
	if (!player || !player->isServerControlled()) {
		return false;
	}

	const auto skull = player->getSkull();
	return player->isPzLocked() || skull == SKULL_WHITE || skull == SKULL_RED || skull == SKULL_BLACK;
}

// Only for initial placement and death. Never redirect a blocked walk or teleport.
Tile* outsideSpawn(const Map& map, const Creature& bot, const Position& center);
} // namespace ServerBotPz

#endif
