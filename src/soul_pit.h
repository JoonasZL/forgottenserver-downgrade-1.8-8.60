// SPDX-License-Identifier: GPL-2.0-only
#ifndef FS_SOUL_PIT_H
#define FS_SOUL_PIT_H

#include "position.h"

#include <array>
#include <cstdint>
#include <span>
#include <string>
#include <string_view>
#include <vector>

class Monster;
class MonsterType;
class Player;
class Creature;
class Item;
class Container;
struct CombatDamage;

namespace SoulPit {
constexpr uint32_t masteryStorageBase = 18000000;

struct Wave {
	std::vector<uint8_t> stacks;
	uint32_t resilienceMs = 0;
};

struct ArenaConfig {
	Position from, to, obelisk, boss, arrival, exit, emergencyExit, lobbyReturn;
	std::vector<Position> entrance;
	std::vector<Wave> waves;
	std::array<uint16_t, 41> effects{};
	std::vector<std::pair<double, double>> enrage;
	uint32_t requiredLevel = 8, maximumPlayers = 5;
	uint32_t timeout = 600000, warnDelay = 4000, checkDelay = 4500, victoryDelay = 10000;
	uint32_t retries = 3, conditionSubId = 938, damageReduction = 50;
	uint32_t overpowerChance = 50, overpowerPercent = 125;
	uint32_t oppressorInterval = 2000, rootFear = 25, powerless = 30, intenseHex = 15, conditionDuration = 3000;
	uint16_t inactiveObelisk = 47367, activeObelisk = 47379;
};

bool configure(ArenaConfig config);
std::string start(Player& player, std::string name, bool solo, uint16_t coreId, uint32_t sealCost);
void onDeath(Creature& creature);
void onRemoved(uint32_t id);
void onLogin(Player& player);
void onPositionChange(Player& player);
void onMonsterThink(Monster& monster);
void modifyDamage(Creature* attacker, Creature& target, CombatDamage& damage);
bool isBoss(uint32_t id);
bool exchangeCore(Player& player, Item& input, Item& target, std::span<const uint16_t> candidates,
                  uint16_t special, uint8_t specialChance);
void dropLoot(const Monster& monster, Container& corpse, uint16_t own, std::span<const uint16_t> candidates,
              uint8_t coreChance, uint8_t ownChance, uint16_t prism, uint8_t prismChance);

void registerRace(std::string_view name, uint16_t raceId);
uint16_t raceId(const MonsterType* type);
bool hasMastery(const Player& player, uint16_t race);
uint16_t masteryCount(Player& player);
uint16_t masteryRate(Player& player);
uint16_t experienceBonus(Player& player, const Monster* monster);
bool grantMastery(Player& player, std::string_view name);
}

#endif
