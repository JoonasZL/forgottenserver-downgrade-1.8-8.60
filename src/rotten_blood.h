// SPDX-License-Identifier: GPL-2.0-only
#ifndef FS_ROTTEN_BLOOD_H
#define FS_ROTTEN_BLOOD_H

#include <cstdint>
#include <memory>
#include <string_view>

class Player;
class Creature;
class Item;
class Monster;
class Party;
struct CombatDamage;
struct Position;

namespace RottenBlood {
enum class Area : uint8_t { None, Jaded, Darklight, Gloom, Putrefactory, IchgahalLever };

Area areaAt(const Position& pos);
void positionChanged(Player& player);
void removed(uint32_t playerId);
bool addCharges(Player& player, Area area, uint16_t amount);
void refreshHazard(Player& player);
void taintChanged(Player& player);
void partyChanged(Player& player, std::weak_ptr<Party> previous);
void onLogin(Player& player);
void onDeath(Creature& victim, const std::shared_ptr<Creature>& lastHit, const std::shared_ptr<Creature>& mostDamage);
void modifyDamage(Creature* attacker, Creature& target, CombatDamage& damage);
void onBossTeleport(Player& player, Item& item, const Position& position);
void bossRemoved(uint32_t id);
void monsterPlaced(Monster& monster);
void summonPositionChange(Player& player);
void summonRemoved(uint32_t id);
int32_t taintLevel(const Player& player);
int32_t dailyDate();
int32_t dailyDate(int64_t timestamp);
bool entryOpen();
bool ownsPortal();
void startDailyPortal();
bool manualPortal(uint16_t durationMinutes);
uint8_t dailyStage(const Player& player);
bool defeatedToday(const Player& player, std::string_view name);
uint8_t advanceDailyStage(Player& player, std::string_view boss);
}

#endif
