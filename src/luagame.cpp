// Copyright 2023 The Forgotten Server Authors. All rights reserved.
// Use of this source code is governed by the GPL-2.0 License that can be found in the LICENSE file.

#include "otpch.h"

#include "soul_pit.h"

#include "rotten_blood.h"

#include "bestiary_charm.h"
#include "configmanager.h"
#include "echo_raid.h"
#include "events.h"
#include "game.h"
#include "iologindata.h"
#include "instance_utils.h"
#include "luascript.h"
#include "monster.h"
#include "monsters.h"
#include "npc.h"
#include "protocolstatus.h"
#include "script.h"
#include "scriptmanager.h"
#include "server_bot_manager.h"
#include "save_manager.h"
#include "spells.h"
#include "spy.h"
#include "talkaction.h"
#include "tools.h"
#include "logger.h"
#include "market.h"
#include "stash.h"
#include "zones.h"
#include <fmt/format.h>
#include <cmath>
#include <limits>

extern Vocations g_vocations;
extern Game g_game;
extern Monsters g_monsters;

extern LuaEnvironment g_luaEnvironment;

namespace {
using namespace Lua;

template <typename T>
T getEchoIntegerValue(lua_State* L, int index, T defaultValue, bool& valid)
{
	if (lua_isnil(L, index)) {
		return defaultValue;
	}
	if (lua_type(L, index) != LUA_TNUMBER) {
		valid = false;
		return defaultValue;
	}

	const long double value = static_cast<long double>(lua_tonumber(L, index));
	if (!std::isfinite(value) || std::trunc(value) != value ||
	    value < static_cast<long double>(std::numeric_limits<T>::lowest()) ||
	    value > static_cast<long double>(std::numeric_limits<T>::max())) {
		valid = false;
		return defaultValue;
	}
	return static_cast<T>(value);
}

template <typename T>
T getEchoIntegerField(lua_State* L, int tableIndex, const char* field, T defaultValue, bool& valid)
{
	lua_getfield(L, tableIndex, field);
	const T value = getEchoIntegerValue<T>(L, -1, defaultValue, valid);
	lua_pop(L, 1);
	return value;
}

double getEchoNumberField(lua_State* L, int tableIndex, const char* field, double defaultValue)
{
	lua_getfield(L, tableIndex, field);
	const double value = lua_isnumber(L, -1) ? getNumber<double>(L, -1) : defaultValue;
	lua_pop(L, 1);
	return value;
}

bool getEchoBooleanField(lua_State* L, int tableIndex, const char* field, bool defaultValue)
{
	lua_getfield(L, tableIndex, field);
	const bool value = lua_isboolean(L, -1) ? getBoolean(L, -1) : defaultValue;
	lua_pop(L, 1);
	return value;
}

template <typename Callback>
void withEchoTableField(lua_State* L, int tableIndex, const char* field, Callback&& callback)
{
	lua_getfield(L, tableIndex, field);
	if (lua_istable(L, -1)) {
		callback(lua_gettop(L));
	}
	lua_pop(L, 1);
}

// Game
int luaGameGetSpectators(lua_State* L)
{
	// Game.getSpectators(position[, multifloor = false[, onlyPlayer = false[, minRangeX = 0[, maxRangeX = 0[,
	// minRangeY = 0[, maxRangeY = 0]]]]]])
	const Position& position = getPosition(L, 1);
	bool multifloor = getBoolean(L, 2, false);
	bool onlyPlayers = getBoolean(L, 3, false);
	int32_t minRangeX = getInteger<int32_t>(L, 4, 0);
	int32_t maxRangeX = getInteger<int32_t>(L, 5, 0);
	int32_t minRangeY = getInteger<int32_t>(L, 6, 0);
	int32_t maxRangeY = getInteger<int32_t>(L, 7, 0);

	SpectatorVec spectators;
	g_game.map.getSpectators(spectators, position, multifloor, onlyPlayers, minRangeX, maxRangeX, minRangeY, maxRangeY);

	lua_createtable(L, spectators.size(), 0);

	int index = 0;
	for (const auto& creature : spectators) {
		// Avoid crashes by ignoring invalid creatures
		if (!creature || creature->isRemoved()) {
			continue;
		}
		pushUserdata<Creature>(L, creature.get());
		setCreatureMetatable(L, -1, creature.get());
		lua_rawseti(L, -2, ++index);
	}
	return 1;
}

int luaGameGetPlayers(lua_State* L)
{
	// Game.getPlayers([includeServerControlled = false])
	const bool includeServerControlled = getBoolean(L, 1, false);
	setLuaCrashDetails("Game.getPlayers / building Player userdata snapshot");
	setLuaCrashPhase("Game.getPlayers / create result table");
	lua_createtable(L, g_game.getPlayersOnline(), 0);

	int index = 0;
	for (const auto& player : g_game.getPlayers()) {
		if (!includeServerControlled && player->isServerControlled()) {
			continue;
		}
		setLuaCrashPhase("Game.getPlayers / allocate Player userdata");
		pushUserdata<Player>(L, player.get());
		setLuaCrashPhase("Game.getPlayers / assign Player metatable");
		setMetatable(L, -1, "Player");
		setLuaCrashPhase("Game.getPlayers / append Player userdata to result");
		lua_rawseti(L, -2, ++index);
	}
	setLuaCrashPhase("Lua callback execution / Game.getPlayers complete");
	return 1;
}

int luaGameGetSpawnRate(lua_State* L)
{
	// Game.getSpawnRate()
	lua_pushnumber(L, g_game.getSpawnRate());
	return 1;
}

int luaGameGetNpcs(lua_State* L)
{
	// Game.getNpcs()
	lua_createtable(L, g_game.getNpcsOnline(), 0);

	int index = 0;
	for (const auto& npcEntry : g_game.getNpcs()) {
		auto npc = npcEntry.second.lock();
		if (!npc) {
			continue;
		}

		pushUserdata<Npc>(L, npc.get());
		setCreatureMetatable(L, -1, npc.get());
		lua_rawseti(L, -2, ++index);
	}
	return 1;
}

int luaGameGetMonsters(lua_State* L)
{
	// Game.getMonsters()
	lua_createtable(L, g_game.getMonstersOnline(), 0);

	int index = 0;
	for (const auto& monsterEntry : g_game.getMonsters()) {
		auto monster = monsterEntry.second.lock();
		if (!monster) {
			continue;
		}

		pushUserdata<Monster>(L, monster.get());
		setCreatureMetatable(L, -1, monster.get());
		lua_rawseti(L, -2, ++index);
	}
	return 1;
}

namespace {
void pushIdList(lua_State* L, const std::vector<uint32_t>& ids)
{
	lua_createtable(L, static_cast<int>(ids.size()), 0);
	int index = 0;
	for (uint32_t id : ids) {
		lua_pushinteger(L, id);
		lua_rawseti(L, -2, ++index);
	}
}
} // namespace

int luaGameGetForgeMonsterScan(lua_State* L)
{
	// Game.getForgeMonsterScan([sampleSize = 64][, cursor]) -> three ID lists
	// or a numeric continuation for the periodic spawn event. Omitting the
	// cursor preserves the synchronous API for other callers.
	// One pass over the monster registry instead of one per list (the world holds
	// ~144k monsters, ~30 ms per pass). The lists hold creature ids, so a monster
	// removed by the caller afterwards resolves to nil through Monster(id) instead
	// of leaving a dangling userdata. influencedIds and fiendishIds match
	// Game.getInfluencedCreatures/getFiendishCreatures. sampleIds is a uniform random
	// sample without replacement, in random order (a prefix of a random permutation
	// of every live monster).
	const auto wanted = static_cast<size_t>(std::clamp<int64_t>(getInteger<int64_t>(L, 1, 64), 1, 1024));
	struct Scan {
		size_t buckets = 0, next = 0, seen = 0, wanted = 0;
		std::vector<uint32_t> influenced, fiendish, sample;
	};
	const auto& registry = g_game.getMonsters();
	const bool sliced = lua_isinteger(L, 2);
	// The single periodic event runs on the game thread. Never retain an
	// iterator, pointer or strong monster reference across dispatcher turns.
	static thread_local Scan periodic;
	Scan immediate;
	auto& scan = sliced ? periodic : immediate;
	if (!sliced || !scan.next || scan.next != getInteger<size_t>(L, 2, 0) ||
	    scan.buckets != registry.bucket_count() || scan.wanted != wanted) {
		scan = {};
		scan.buckets = registry.bucket_count();
		scan.wanted = wanted;
		scan.sample.reserve(wanted);
	}
	auto& generator = getRandomGenerator();
	const auto visit = [&](const auto& monsterEntry) {
		auto monster = monsterEntry.second.lock();
		if (!monster) {
			return;
		}
		const uint32_t id = monster->getID();
		if (monster->isInfluenced()) {
			scan.influenced.push_back(id);
		}
		if (monster->isFiendish()) {
			scan.fiendish.push_back(id);
		}
		if (monster->isRemoved()) {
			return;
		}
		++scan.seen;
		if (scan.sample.size() < wanted) {
			scan.sample.push_back(id);
		} else if (const auto slot = std::uniform_int_distribution<size_t>(0, scan.seen - 1)(generator); slot < wanted) {
			scan.sample[slot] = id;
		}
	};
	if (sliced) {
		const auto deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(2);
		while (scan.next < scan.buckets) {
			const auto bucket = scan.next++;
			for (auto it = registry.begin(bucket); it != registry.end(bucket); ++it) {
				visit(*it);
			}
			if ((scan.next % 256) == 0 && scan.next < scan.buckets && std::chrono::steady_clock::now() >= deadline) {
				lua_pushinteger(L, static_cast<lua_Integer>(scan.next));
				return 1;
			}
		}
	} else {
		for (const auto& entry : registry) visit(entry);
	}
	std::shuffle(scan.sample.begin(), scan.sample.end(), generator);

	pushIdList(L, scan.influenced);
	pushIdList(L, scan.fiendish);
	pushIdList(L, scan.sample);
	scan = {};
	return 3;
}

int luaGameGetEchoPortalCount(lua_State* L)
{
	// Game.getEchoPortalCount()
	// An Echo portal item exists in the world only while the raid manager tracks it,
	// so scripts can skip searching tiles for portals when this is zero.
	lua_pushinteger(L, static_cast<lua_Integer>(g_echoRaidManager.getStatus().portals));
	return 1;
}

enum class ZoneCreatureFilter
{
	All,
	Players,
	Npcs,
	Monsters
};

bool acceptsZoneCreature(const Creature* creature, ZoneCreatureFilter filter)
{
	switch (filter) {
		case ZoneCreatureFilter::Players:
			return creature->getPlayer() != nullptr;
		case ZoneCreatureFilter::Npcs:
			return creature->getNpc() != nullptr;
		case ZoneCreatureFilter::Monsters:
			return creature->getMonster() != nullptr;
		case ZoneCreatureFilter::All:
			return true;
	}
	return false;
}

std::vector<Creature*> getCreaturesInZone(ZoneId zoneId, ZoneCreatureFilter filter)
{
	std::vector<Creature*> creatures;
	const auto zone = Zones::getZone(zoneId);
	if (!zone) {
		return creatures;
	}

	for (const Position& position : zone->getPositions()) {
		Tile* tile = g_game.map.getTile(position);
		if (!tile) {
			continue;
		}

		const CreatureVector* tileCreatures = tile->getCreatures();
		if (!tileCreatures) {
			continue;
		}

		for (const auto& creatureRef : *tileCreatures) {
			Creature* creature = creatureRef.get();
			if (!creature || creature->isRemoved() || !acceptsZoneCreature(creature, filter)) {
				continue;
			}

			creatures.emplace_back(creature);
		}
	}

	return creatures;
}

int pushZoneCreatures(lua_State* L, ZoneCreatureFilter filter)
{
	const auto zoneId = getInteger<ZoneId>(L, 1);
	const auto creatures = getCreaturesInZone(zoneId, filter);

	lua_createtable(L, static_cast<int>(creatures.size()), 0);

	int index = 0;
	for (Creature* creature : creatures) {
		pushUserdata<Creature>(L, creature);
		setCreatureMetatable(L, -1, creature);
		lua_rawseti(L, -2, ++index);
	}
	return 1;
}

int luaGameGetCreaturesInZone(lua_State* L)
{
	// Game.getCreaturesInZone(zoneId)
	return pushZoneCreatures(L, ZoneCreatureFilter::All);
}

int luaGameGetPlayersInZone(lua_State* L)
{
	// Game.getPlayersInZone(zoneId)
	return pushZoneCreatures(L, ZoneCreatureFilter::Players);
}

int luaGameGetNpcsInZone(lua_State* L)
{
	// Game.getNpcsInZone(zoneId)
	return pushZoneCreatures(L, ZoneCreatureFilter::Npcs);
}

int luaGameGetMonstersInZone(lua_State* L)
{
	// Game.getMonstersInZone(zoneId)
	return pushZoneCreatures(L, ZoneCreatureFilter::Monsters);
}

int luaGameGetPositionsInZone(lua_State* L)
{
	// Game.getPositionsInZone(zoneId)
	const auto zoneId = getInteger<ZoneId>(L, 1);
	const auto zone = Zones::getZone(zoneId);
	if (!zone) {
		lua_createtable(L, 0, 0);
		return 1;
	}

	const auto& positions = zone->getPositions();
	lua_createtable(L, static_cast<int>(positions.size()), 0);

	int index = 0;
	for (const Position& position : positions) {
		pushPosition(L, position);
		lua_rawseti(L, -2, ++index);
	}
	return 1;
}

int luaGameGetTilesInZone(lua_State* L)
{
	// Game.getTilesInZone(zoneId)
	const auto zoneId = getInteger<ZoneId>(L, 1);
	const auto zone = Zones::getZone(zoneId);
	if (!zone) {
		lua_createtable(L, 0, 0);
		return 1;
	}

	const auto& positions = zone->getPositions();
	lua_createtable(L, static_cast<int>(positions.size()), 0);

	int index = 0;
	for (const Position& position : positions) {
		Tile* tile = g_game.map.getTile(position);
		if (!tile) {
			continue;
		}

		pushUserdata<Tile>(L, tile);
		setMetatable(L, -1, "Tile");
		lua_rawseti(L, -2, ++index);
	}
	return 1;
}

int luaGameLoadMap(lua_State* L)
{
	// Game.loadMap(path)
	const std::string& path = getString(L, 1);
	g_dispatcher.addTask([path]() {
		try {
			g_game.loadMap(path);
		} catch (const std::exception& e) {
			LOG_ERROR(fmt::format("[Error - luaGameLoadMap] Failed to load map '{}': {}", path, e.what()));
			LOG_ERROR("Please verify if the file exists and is in the correct location.");
		}
	});
	return 0;
}

int luaGameGetExperienceStage(lua_State* L)
{
	// Game.getExperienceStage(level)
	uint32_t level = getInteger<uint32_t>(L, 1);
	lua_pushnumber(L, ConfigManager::getExperienceStage(level));
	return 1;
}

int luaGameGetSkillStage(lua_State* L)
{
	// Game.getSkillStage(level)
	uint32_t level = getInteger<uint32_t>(L, 1);
	lua_pushnumber(L, ConfigManager::getSkillStage(level));
	return 1;
}

int luaGameGetMagicLevelStage(lua_State* L)
{
	// Game.getMagicLevelStage(level)
	uint32_t level = getInteger<uint32_t>(L, 1);
	lua_pushnumber(L, ConfigManager::getMagicLevelStage(level));
	return 1;
}

int luaGameGetExperienceForLevel(lua_State* L)
{
	// Game.getExperienceForLevel(level)
	const uint32_t level = getInteger<uint32_t>(L, 1);
	if (level == 0) {
		lua_pushinteger(L, 0);
	} else {
		lua_pushinteger(L, Player::getExpForLevel(level));
	}
	return 1;
}

int luaGameGetMonsterCount(lua_State* L)
{
	// Game.getMonsterCount()
	lua_pushinteger(L, g_game.getMonstersOnline());
	return 1;
}

int luaGameGetPlayerCount(lua_State* L)
{
	// Game.getPlayerCount()
	lua_pushinteger(L, g_game.getPlayersOnline());
	return 1;
}

int luaGameGetNpcCount(lua_State* L)
{
	// Game.getNpcCount()
	lua_pushinteger(L, g_game.getNpcsOnline());
	return 1;
}

int luaGameGetMonsterTypes(lua_State* L)
{
	// Game.getMonsterTypes()
	auto& type = g_monsters.monsters;
	lua_createtable(L, type.size(), 0);

	for (auto& mType : type) {
		pushUserdata<MonsterType>(L, mType.second.get());
		setMetatable(L, -1, "MonsterType");
		lua_setfield(L, -2, mType.first.c_str());
	}
	return 1;
}

int luaGameGetCurrencyItems(lua_State* L)
{
	// Game.getCurrencyItems()
	const auto& currencyItems = Item::items.currencyItems;
	size_t size = currencyItems.size();
	lua_createtable(L, size, 0);

	for (const auto& it : currencyItems) {
		const ItemType& itemType = Item::items[it.second];
		pushUserdata<const ItemType>(L, &itemType);
		setMetatable(L, -1, "ItemType");
		lua_rawseti(L, -2, size--);
	}
	return 1;
}

int luaGameGetItemPrices(lua_State* L)
{
	// Game.getItemPrices()
	lua_createtable(L, 0, 0);

	for (size_t id = 0, size = Item::items.size(); id < size; ++id) {
		const ItemType& itemType = Item::items.getItemType(id);
		if (itemType.id == 0) {
			continue;
		}

		uint64_t value = itemType.sellPrice > 0 ? itemType.sellPrice : itemType.buyPrice;
		if (value == 0 && itemType.worth > 0) {
			value = itemType.worth;
		}
		if (value == 0) {
			continue;
		}

		lua_pushinteger(L, value);
		lua_rawseti(L, -2, itemType.id);
	}
	return 1;
}

int luaGameGetItemTypeByClientId(lua_State* L)
{
	// Game.getItemTypeByClientId(clientId)
	uint16_t spriteId = getInteger<uint16_t>(L, 1);
	const ItemType& itemType = Item::items[spriteId];
	if (itemType.id != 0) {
		pushUserdata<const ItemType>(L, &itemType);
		setMetatable(L, -1, "ItemType");
	} else {
		lua_pushnil(L);
	}

	return 1;
}

int luaGameGetTalkActions(lua_State* L)
{
	// Game.getTalkActions()
	const auto& talkactions = g_talkActions->getTalkactions();
	lua_createtable(L, talkactions.size(), 0);

	int index = 0;
	for (const auto& talkEntry : talkactions) {
		pushUserdata<const TalkAction>(L, &talkEntry.second);
		setMetatable(L, -1, "TalkAction");
		lua_rawseti(L, -2, ++index);
	}

	return 1;
}

int luaGameGetTowns(lua_State* L)
{
	// Game.getTowns()
	const auto& towns = g_game.map.towns.getTowns();
	lua_createtable(L, towns.size(), 0);

	int index = 0;
	for (auto& townEntry : towns) {
		pushUserdata<Town>(L, townEntry.second.get());
		setMetatable(L, -1, "Town");
		lua_rawseti(L, -2, ++index);
	}
	return 1;
}

int luaGameGetHouses(lua_State* L)
{
	// Game.getHouses()
	const auto& houses = g_game.map.houses.getHouses();
	lua_createtable(L, houses.size(), 0);

	int index = 0;
	for (auto& houseEntry : houses) {
		pushSharedPtr(L, houseEntry.second);
		setMetatable(L, -1, "House");
		lua_rawseti(L, -2, ++index);
	}
	return 1;
}

int luaGameGetOutfits(lua_State* L)
{
	// Game.getOutfits(playerSex)
	if (!isInteger(L, 1)) {
		lua_pushnil(L);
		return 1;
	}

	PlayerSex_t playerSex = getInteger<PlayerSex_t>(L, 1);
	if (playerSex > PLAYERSEX_LAST) {
		lua_pushnil(L);
		return 1;
	}

	const auto& outfits = Outfits::getInstance().getOutfits(playerSex);
	lua_createtable(L, outfits.size(), 0);

	int index = 0;
	for (auto outfit : outfits) {
		pushOutfit(L, outfit);
		lua_rawseti(L, -2, ++index);
	}

	return 1;
}

int luaGameGetMounts(lua_State* L)
{
	// Game.getMounts()
	const auto& mounts = g_game.mounts.getMounts();
	lua_createtable(L, mounts.size(), 0);

	int index = 0;
	for (const auto& [id, mount] : mounts) {
		pushMount(L, &mount);
		lua_rawseti(L, -2, ++index);
	}

	return 1;
}

int luaGameGetVocations(lua_State* L)
{
	// Game.getVocations()
	const auto& vocations = g_vocations.getVocations();
	lua_createtable(L, vocations.size(), 0);

	int index = 0;
	for (const auto& [id, vocation] : vocations) {
		pushUserdata<const Vocation>(L, vocation.get());
		setMetatable(L, -1, "Vocation");
		lua_rawseti(L, -2, ++index);
	}

	return 1;
}

int luaGameGetRuneSpells(lua_State* L)
{
	// Game.getRuneSpells()
	const auto& runeSpells = g_spells->getRuneSpells();

	lua_createtable(L, runeSpells.size(), 0);

	int index = 0;
	for (const auto& spell : runeSpells | std::views::values) {
		pushUserdata<const Spell>(L, &spell);
		setMetatable(L, -1, "Spell");
		lua_rawseti(L, -2, ++index);
	}

	return 1;
}

int luaGameGetInstantSpells(lua_State* L)
{
	// Game.getInstantSpells()
	const auto& instantSpells = g_spells->getInstantSpells();

	lua_createtable(L, instantSpells.size(), 0);

	int index = 0;
	for (const auto& spell : instantSpells | std::views::values) {
		pushUserdata<const Spell>(L, &spell);
		setMetatable(L, -1, "Spell");
		lua_rawseti(L, -2, ++index);
	}

	return 1;
}

int luaGameGetGameState(lua_State* L)
{
	// Game.getGameState()
	lua_pushinteger(L, g_game.getGameState());
	return 1;
}

int luaGameSetGameState(lua_State* L)
{
	// Game.setGameState(state)
	GameState_t state = getInteger<GameState_t>(L, 1);
	g_game.setGameState(state);
	pushBoolean(L, true);
	return 1;
}

int luaGameGetWorldType(lua_State* L)
{
	// Game.getWorldType()
	lua_pushinteger(L, g_game.getWorldType());
	return 1;
}

int luaGameSetWorldType(lua_State* L)
{
	// Game.setWorldType(type)
	WorldType_t type = getInteger<WorldType_t>(L, 1);
	g_game.setWorldType(type);
	pushBoolean(L, true);
	return 1;
}

int luaGameGetReturnMessage(lua_State* L)
{
	// Game.getReturnMessage(value)
	ReturnValue value = getInteger<ReturnValue>(L, 1);
	pushString(L, getReturnMessage(value));
	return 1;
}

int luaGameGetItemAttributeByName(lua_State* L)
{
	// Game.getItemAttributeByName(name)
	lua_pushinteger(L, stringToItemAttribute(getStringView(L, 1)));
	return 1;
}

int luaGameCreateItem(lua_State* L)
{
	// Game.createItem(itemId[, count[, position[, instanceId]]])
	uint16_t count = getInteger<uint16_t>(L, 2, 1);
	uint16_t id;
	if (isInteger(L, 1)) {
		id = getInteger<uint16_t>(L, 1);
	} else {
		id = Item::items.getItemIdByName(getString(L, 1));
		if (id == 0) {
			lua_pushnil(L);
			return 1;
		}
	}

	const ItemType& it = Item::items[id];
	if (it.stackable) {
		count = std::min<uint16_t>(count, it.stackSize);
	}

	auto itemPtr = Item::CreateItem(id, count);
	if (!itemPtr) {
		lua_pushnil(L);
		return 1;
	}

	uint32_t instanceId = getInteger<uint32_t>(L, 4, 0);
	if (instanceId != 0) {
		itemPtr->setInstanceID(instanceId);
	}

	Item* item = itemPtr.get();
	if (lua_gettop(L) >= 3) {
		const Position& position = getPosition(L, 3);
		Tile* tile = g_game.map.getTile(position);
		if (!tile) {
			lua_pushnil(L);
			return 1;
		}

		Item* mergedItem = nullptr;
		if (item->isStackable()) {
			int32_t destinationIndex = INDEX_WHEREEVER;
			uint32_t addFlags = FLAG_NOLIMIT;
			tile->queryDestination(destinationIndex, *item, &mergedItem, addFlags, item->getInstanceID());
			if (!(mergedItem && mergedItem->equals(item) && mergedItem->getItemCount() < mergedItem->getStackSize())) {
				mergedItem = nullptr;
			}
		}

		ReturnValue ret = g_game.internalAddItem(tile, itemPtr.get(), INDEX_WHEREEVER, FLAG_NOLIMIT);
		if (ret != RETURNVALUE_NOERROR) {
			lua_pushnil(L);
			return 1;
		}

		if (item->getParent() == nullptr) {
			if (!mergedItem || mergedItem->isRemoved()) {
				lua_pushnil(L);
				return 1;
			}
			item = mergedItem;
		}
	} else {
		LuaScriptInterface::getScriptEnv()->addTempItem(itemPtr);
		item->setParent(VirtualCylinder::virtualCylinder);
	}

	pushItem(L, item);
	return 1;
}

int luaGameCreateContainer(lua_State* L)
{
	// Game.createContainer(itemId, size[, position[, instanceId]])
	uint16_t size = getInteger<uint16_t>(L, 2);
	uint16_t id;
	if (isInteger(L, 1)) {
		id = getInteger<uint16_t>(L, 1);
	} else {
		id = Item::items.getItemIdByName(getString(L, 1));
		if (id == 0) {
			lua_pushnil(L);
			return 1;
		}
	}

	auto containerPtr = Item::CreateItemAsContainer(id, size);
	if (!containerPtr) {
		lua_pushnil(L);
		return 1;
	}

	uint32_t instanceId = getInteger<uint32_t>(L, 4, 0);
	if (instanceId != 0) {
		containerPtr->setInstanceID(instanceId);
	}

	Container* container = containerPtr.get();
	if (lua_gettop(L) >= 3) {
		const Position& position = getPosition(L, 3);
		Tile* tile = g_game.map.getTile(position);
		if (!tile) {
			lua_pushnil(L);
			return 1;
		}

		ReturnValue ret = g_game.internalAddItem(tile, containerPtr.get(), INDEX_WHEREEVER, FLAG_NOLIMIT);
		if (ret != RETURNVALUE_NOERROR) {
			lua_pushnil(L);
			return 1;
		}

		if (container->getParent() == nullptr) {
			lua_pushnil(L);
			return 1;
		}
	} else {
		LuaScriptInterface::getScriptEnv()->addTempItem(containerPtr);
		container->setParent(VirtualCylinder::virtualCylinder);
	}

	pushItem(L, container);
	return 1;
}

int luaGameCreateMonster(lua_State* L)
{
	// Game.createMonster(monsterName, position[, extended = false[, force = false[, magicEffect =
	// CONST_ME_TELEPORT[, instanceId = 0]]]])
	auto monsterUnique = Monster::createMonster(getString(L, 1));
	if (!monsterUnique) {
		lua_pushnil(L);
		return 1;
	}
	std::shared_ptr<Monster> monster(std::move(monsterUnique));

	const Position& position = getPosition(L, 2);
	bool extended = getBoolean(L, 3, false);
	bool force = getBoolean(L, 4, false);
	MagicEffectClasses magicEffect = getInteger<MagicEffectClasses>(L, 5, CONST_ME_TELEPORT);
	uint32_t instanceId = getInteger<uint32_t>(L, 6, 0);
	if (instanceId != 0) {
		monster->setInstanceID(instanceId);
	}
	if (g_events->eventMonsterOnSpawn(monster.get(), position, false, true) || force) {
		if (g_game.placeCreature(monster.get(), position, extended, force, magicEffect)) {
			pushUserdata<Monster>(L, monster.get());
			setCreatureMetatable(L, -1, monster.get());
		} else {
			lua_pushnil(L);
		}
	} else {
		lua_pushnil(L);
	}
	return 1;
}

template <typename T>
T botActionField(lua_State* L, const char* key, T defaultValue)
{
	lua_getfield(L, -1, key);
	const T result = getInteger<T>(L, -1, defaultValue);
	lua_pop(L, 1);
	return result;
}

std::string botActionString(lua_State* L, const char* key)
{
	lua_getfield(L, -1, key);
	std::string result;
	if (lua_type(L, -1) == LUA_TSTRING) {
		result = getString(L, -1);
	}
	lua_pop(L, 1);
	return result;
}

template <typename Callback>
void forEachBotAction(lua_State* L, const char* key, Callback callback)
{
	lua_getfield(L, -1, key);
	if (lua_istable(L, -1)) {
		const auto count = std::min<size_t>(lua_objlen(L, -1), 32);
		for (size_t index = 1; index <= count; ++index) {
			lua_rawgeti(L, -1, index);
			if (lua_istable(L, -1)) {
				callback();
			}
			lua_pop(L, 1);
		}
	}
	lua_pop(L, 1);
}

ServerBotManager::CombatProfiles getServerBotProfiles(lua_State* L, int table)
{
	ServerBotManager::CombatProfiles result;
	if (!lua_istable(L, table)) {
		return result;
	}
	lua_pushnil(L);
	while (lua_next(L, table) != 0) {
		if (lua_isinteger(L, -2) && lua_istable(L, -1)) {
			const auto vocation = getInteger<uint16_t>(L, -2);
			auto& profile = result[vocation];
			lua_getfield(L, -1, "maintainManaShield");
			profile.manaShield = getBoolean(L, -1, false);
			lua_pop(L, 1);
			lua_getfield(L, -1, "mageManaRetreat");
			profile.mageManaRetreat = getBoolean(L, -1, false);
			lua_pop(L, 1);
			forEachBotAction(L, "attacks", [&] {
				ServerBotManager::Attack action{
				    botActionString(L, "words"),
				    botActionField<uint16_t>(L, "id", 0),
				    botActionField<uint32_t>(L, "minLevel", 1),
				    botActionField<uint32_t>(L, "cooldown", 1200),
				    botActionField<uint8_t>(L, "radius", 0),
				};
				if (action.itemId != 0 || !action.words.empty()) {
					profile.attacks.push_back(std::move(action));
				}
			});
			forEachBotAction(L, "recovery", [&] {
				ServerBotManager::RecoveryAction action{
				    botActionString(L, "words"),
				    botActionField<uint16_t>(L, "id", 0),
				    botActionField<uint32_t>(L, "minLevel", 1),
				    botActionField<uint8_t>(L, "belowPercent", 0),
				    botActionString(L, "resource") == "health",
				};
				if (action.itemId != 0 || !action.words.empty()) {
					profile.recovery.push_back(std::move(action));
				}
			});
		}
		lua_pop(L, 1);
	}
	return result;
}

namespace {
// Missing or malformed numbers become -1, which validation then refuses.
int64_t ascensionNumber(lua_State* L, int table, const char* key)
{
	lua_getfield(L, table, key);
	const auto value = lua_isnumber(L, -1) ? static_cast<int64_t>(lua_tonumber(L, -1)) : -1;
	lua_pop(L, 1);
	return value;
}

std::vector<double> ascensionList(lua_State* L, int table, const char* key)
{
	std::vector<double> values;
	lua_getfield(L, table, key);
	if (lua_istable(L, -1)) {
		const auto count = lua_rawlen(L, -1);
		for (size_t index = 1; index <= count && index <= 32; ++index) {
			lua_rawgeti(L, -1, index);
			values.push_back(lua_isnumber(L, -1) ? lua_tonumber(L, -1) : -1);
			lua_pop(L, 1);
		}
	}
	lua_pop(L, 1);
	return values;
}

std::string readAscension(lua_State* L, Ascension::Config& config)
{
	using namespace Ascension;
	const auto costs = [&](const char* key, std::array<Amount, PerkCount>& target) {
		lua_getfield(L, 1, key);
		const int table = lua_gettop(L);
		bool valid = lua_istable(L, table);
		if (valid) {
			const auto gold = ascensionList(L, table, "gold");
			const auto items = ascensionList(L, table, "items");
			valid = gold.size() == PerkCount && items.size() == PerkCount;
			for (size_t perk = 0; valid && perk < PerkCount; ++perk) {
				valid = gold[perk] >= 0 && gold[perk] <= 1e15 && items[perk] >= 0 && items[perk] <= 1e15;
				if (valid) {
					target[perk] = {static_cast<uint64_t>(gold[perk]), static_cast<uint64_t>(items[perk])};
				}
			}
		}
		lua_pop(L, 1);
		return valid;
	};
	if (!costs("soloCosts", config.soloCosts) || !costs("guildCosts", config.guildCosts)) {
		return "soloCosts and guildCosts need five gold and five items values";
	}
	constexpr std::array<const char*, ValueTables> Tables{"experience", "loot", "stamina", "exercise",
	    "lifeLeech", "manaLeech", "critical", "skill", "raceDamage", "elementDamage", "elementProtection"};
	lua_getfield(L, 1, "percent");
	const int percent = lua_gettop(L);
	for (size_t table = 0; table < ValueTables; ++table) {
		const auto values = lua_istable(L, percent) ? ascensionList(L, percent, Tables[table]) : std::vector<double>{};
		if (values.empty() && table < GeneralCount) {
			config.generalMask &= ~(1u << table); // an absent general bonus is never drawn
			continue;
		}
		for (size_t perk = 0; perk < PerkCount; ++perk) {
			if (values.size() != PerkCount || !(values[perk] >= 0 && values[perk] <= 100)) {
				return fmt::format("percent.{} needs five values between 0 and 100", Tables[table]);
			}
			config.values[table][perk] = static_cast<uint32_t>(std::lround(values[perk] * 100));
		}
	}
	const auto items = ascensionList(L, 1, "items");
	if (items.size() != SlotCount) {
		return "items needs six item ids";
	}
	for (size_t slot = 0; slot < SlotCount; ++slot) {
		config.items[slot] = items[slot] > 0 && items[slot] <= 65535 ? static_cast<uint16_t>(items[slot]) : 0;
	}
	const auto level = ascensionNumber(L, 1, "minLevel");
	const auto members = ascensionNumber(L, 1, "guildMinMembers");
	const auto switchGold = ascensionNumber(L, 1, "switchGold");
	const auto soloLimit = ascensionNumber(L, 1, "soloRerollLimit");
	const auto guildLimit = ascensionNumber(L, 1, "guildRerollLimit");
	const auto soloGold = ascensionNumber(L, 1, "soloRerollGold");
	const auto guildGold = ascensionNumber(L, 1, "guildRerollGold");
	if (level < 1 || level > 1000000 || members < 1 || members > 100000 || switchGold < 0 || soloGold < 0 ||
	    guildGold < 0 || soloLimit < 0 || soloLimit > 1000000 || guildLimit < 0 || guildLimit > 1000000) {
		return "a level, member, gold or limit value is missing or out of range";
	}
	config.minLevel = static_cast<uint32_t>(level);
	config.guildMinMembers = static_cast<uint32_t>(members);
	config.switchGold = static_cast<uint64_t>(switchGold);
	config.switchCooldown = ascensionNumber(L, 1, "switchCooldown");
	config.guildJoinDelay = ascensionNumber(L, 1, "guildJoinDelay");
	config.solo = {static_cast<uint64_t>(soloGold), ascensionNumber(L, 1, "soloRerollCooldown"), static_cast<uint32_t>(soloLimit)};
	config.guild = {static_cast<uint64_t>(guildGold), ascensionNumber(L, 1, "guildRerollCooldown"), static_cast<uint32_t>(guildLimit)};
	lua_getfield(L, 1, "switchErasesSolo");
	config.switchErasesSolo = getBoolean(L, -1, false);
	lua_pop(L, 2);
	return {};
}
} // namespace

int luaGameConfigureAscension(lua_State* L)
{
	// Game.configureAscension(table) -> true, or false and the reason
	Ascension::Config config;
	const int top = lua_gettop(L);
	auto error = lua_istable(L, 1) ? readAscension(L, config) : std::string{"a table is required"};
	lua_settop(L, top);
	if (error.empty()) {
		error = g_ascension.configure(config);
	}
	pushBoolean(L, error.empty());
	if (error.empty()) {
		return 1;
	}
	pushString(L, error);
	return 2;
}

int luaGameOpenAscensionSeason(lua_State* L)
{
	// Game.openAscensionSeason(name, startTime, endTime)
	pushBoolean(L, g_ascension.openSeason(getString(L, 1), getNumber<int64_t>(L, 2), getNumber<int64_t>(L, 3)));
	return 1;
}

int luaGameCloseAscensionSeason(lua_State* L)
{
	// Game.closeAscensionSeason()
	pushBoolean(L, g_ascension.closeSeason());
	return 1;
}

int luaGameGetAscensionSeason(lua_State* L)
{
	// Game.getAscensionSeason() -> id, startTime, endTime, or nil
	const auto& season = g_ascension.season();
	if (!season.id) {
		lua_pushnil(L);
		return 1;
	}
	lua_pushinteger(L, season.id);
	lua_pushinteger(L, season.start);
	lua_pushinteger(L, season.end);
	return 3;
}

int luaGameConfigureServerBotRuntime(lua_State* L)
{
	auto& interface = g_scripts->getScriptInterface();
	if (LuaScriptInterface::getScriptEnv()->getScriptInterface() != &interface || !lua_isfunction(L, 1)) {
		pushBoolean(L, false);
		return 1;
	}
	lua_pushvalue(L, 1);
	const int32_t scriptId = interface.getEvent();
	lua_pop(L, 1);
	if (scriptId >= 0) {
		g_serverBotManager.setPolicy(scriptId, getServerBotProfiles(L, 2), getInteger<uint8_t>(L, 3, 35),
		                             getInteger<uint8_t>(L, 4, 10));
	}
	pushBoolean(L, scriptId >= 0);
	return 1;
}

int luaGameSetServerBotCombatState(lua_State* L)
{
	const auto routeName = getString(L, 2);
	auto route = ServerBotManager::Route::None;
	if (routeName == "pvp") {
		route = ServerBotManager::Route::Pvp;
	} else if (routeName == "hunt") {
		route = ServerBotManager::Route::Hunt;
	}
	g_serverBotManager.setCombatState(getInteger<uint32_t>(L, 1), route, getBoolean(L, 3, false),
	                                 getBoolean(L, 4, false), getInteger<uint32_t>(L, 5, 0), getBoolean(L, 6, false));
	return 0;
}

int luaGameResetServerBotCombatCooldowns(lua_State* L)
{
	g_serverBotManager.resetCombatCooldowns(getInteger<uint32_t>(L, 1));
	return 0;
}

int luaGameMaintainServerBotManaShield(lua_State* L)
{
	Player* bot = getUserdata<Player>(L, 1);
	pushBoolean(L, bot && g_serverBotManager.maintainManaShield(*bot));
	return 1;
}

int luaGameClearServerBotWalkIntent(lua_State* L)
{
	g_serverBotManager.clearWalkIntent(getInteger<uint32_t>(L, 1));
	return 0;
}

int luaGameTrackServerBot(lua_State* L)
{
	const uint32_t playerId = getInteger<uint32_t>(L, 1);
	const uint32_t index = getInteger<uint32_t>(L, 2);
	pushBoolean(L, index != 0 && g_serverBotManager.track(playerId, index));
	return 1;
}

int luaGameGetServerBotCount(lua_State* L)
{
	lua_pushinteger(L, g_serverBotManager.activeCount());
	return 1;
}

int luaGameGetServerBotPvpChoices(lua_State* L)
{
	const Player* bot = getUserdata<Player>(L, 1);
	const auto choices = bot && bot->isServerControlled() ? g_serverBotManager.choosePvpTargets(*bot, getBoolean(L, 2, true))
	                                                   : ServerBotManager::PvpChoices{};
	for (const auto& player : {choices.focus, choices.opponent}) {
		if (player) {
			pushUserdata<Player>(L, player.get());
			setMetatable(L, -1, "Player");
		} else {
			lua_pushnil(L);
		}
	}
	return 2;
}

int luaGameGetServerBotCombatCounts(lua_State* L)
{
 const Player* bot = getUserdata<Player>(L, 1);
 const auto counts = bot && bot->isServerControlled() ? g_serverBotManager.nearbyCombatState(*bot) : std::pair<uint32_t,uint32_t>{};
 lua_pushinteger(L, counts.first); lua_pushinteger(L, counts.second); return 2;
}
int luaGameCountServerBotPlayerThreats(lua_State* L)
{
 const Player* bot = getUserdata<Player>(L, 1);
 const auto position = getPosition(L, 2);
 lua_pushinteger(L, bot && bot->isServerControlled() ? g_serverBotManager.countPlayerThreats(*bot, position, 5) : 0);
 return 1;
}

int luaGameGetServerBotMonsterTarget(lua_State* L)
{
	const Player* bot = getUserdata<Player>(L, 1);
	const auto target = bot && bot->isServerControlled() ? g_serverBotManager.chooseMonsterTarget(*bot) : nullptr;
	if (target) {
		pushUserdata<Creature>(L, target.get());
		setCreatureMetatable(L, -1, target.get());
	} else {
		lua_pushnil(L);
	}
	return 1;
}

int luaGameIsServerBotPlayerTarget(lua_State* L)
{
	const Player* bot = getUserdata<Player>(L, 1);
	pushBoolean(L, bot && bot->isServerControlled() &&
	              ServerBotManager::validPlayerTarget(*bot, getCreature(L, 2)));
	return 1;
}

int luaGameIsServerBotMonsterTarget(lua_State* L)
{
	const Player* bot = getUserdata<Player>(L, 1);
	pushBoolean(L, bot && bot->isServerControlled() &&
	              ServerBotManager::validMonsterTarget(*bot, getCreature(L, 2)));
	return 1;
}

int luaGameIsServerBotTargetOnCooldown(lua_State* L)
{
	pushBoolean(L, g_serverBotManager.targetOnCooldown(getInteger<uint32_t>(L, 1), getInteger<uint32_t>(L, 2)));
	return 1;
}

int luaGameSetServerBotTargetCooldown(lua_State* L)
{
	g_serverBotManager.setTargetCooldown(getInteger<uint32_t>(L, 1), getInteger<uint32_t>(L, 2),
	                                     getInteger<uint32_t>(L, 3));
	return 0;
}

int luaGameClearServerBotTargetCooldowns(lua_State* L)
{
	g_serverBotManager.clearTargetCooldowns(getInteger<uint32_t>(L, 1));
	return 0;
}

int luaGameCreateServerPlayer(lua_State* L)
{
	// Game.createServerPlayer(name, position[, extended = false[, force = false[, instanceId = 0]]])
	if (!ConfigManager::getBoolean(ConfigManager::SERVER_PLAYER_BOTS_ENABLED)) {
		lua_pushnil(L);
		lua_pushstring(L, "server-controlled players are disabled");
		return 2;
	}

	const std::string name = getString(L, 1);
	if (name.empty() || g_game.getPlayerByName(name)) {
		lua_pushnil(L);
		lua_pushstring(L, "character is invalid or already online");
		return 2;
	}

	const Position position = getPosition(L, 2);
	const Tile* spawnTile = g_game.map.getTile(position);
	if (!spawnTile) {
		lua_pushnil(L);
		lua_pushstring(L, "spawn position is invalid");
		return 2;
	}

	auto player = std::make_shared<Player>(nullptr);
	if (!IOLoginData::loadPlayerByName(player.get(), name)) {
		lua_pushnil(L);
		lua_pushstring(L, "character could not be loaded");
		return 2;
	}

	// A bot must respect the same recovery barrier as a network login.
	// Never put a stale snapshot into combat while its WAL is unresolved.
	if (g_saveManager.hasFailedRecovery(player->getGUID()) ||
	    g_saveManager.hasPendingPlayerSave(player->getGUID())) {
		lua_pushnil(L);
		lua_pushstring(L, "character has an unresolved save");
		return 2;
	}

	player->setServerControlled(true);
	player->setLossSkill(false);
	player->setFightMode(FIGHTMODE_ATTACK, true, false);
	player->setInstanceID(getInteger<uint32_t>(L, 5, 0));

	player->setServerBotSpawnPosition(position);
	const bool extended = getBoolean(L, 3, false);
	const bool force = getBoolean(L, 4, false);
	if (!g_game.placeCreature(player.get(), position, extended, force)) {
		lua_pushnil(L);
		lua_pushstring(L, "character could not be placed at the requested position");
		return 2;
	}

	pushUserdata<Player>(L, player.get());
	setMetatable(L, -1, "Player");
	return 1;
}


std::vector<uint16_t> soulPitCoreIds(lua_State* L, int table)
{
	if (!lua_istable(L, table)) return {};
	const auto size = lua_objlen(L, table);
	std::vector<uint16_t> result;
	result.reserve(std::min<size_t>(size, 8192));
	for (size_t i = 1; i <= std::min<size_t>(size, 8192); ++i) {
		lua_rawgeti(L, table, i);
		const auto id = getInteger<int64_t>(L, -1);
		if (id > 0 && id <= UINT16_MAX) result.push_back(static_cast<uint16_t>(id));
		lua_pop(L, 1);
	}
	return result;
}

int luaGameConfigureSoulPit(lua_State* L)
{
	if (!lua_istable(L, 1)) {
		pushBoolean(L, false);
		return 1;
	}

	SoulPit::ArenaConfig config;
	bool valid = true;
	const auto position = [&](int index, const char* key) {
		lua_getfield(L, index, key);
		Position result;
		if (lua_istable(L, -1)) result = getPosition(L, lua_gettop(L));
		else valid = false;
		lua_pop(L, 1);
		return result;
	};
	const auto number = [&](int table, const char* key, uint32_t fallback) {
		return getEchoIntegerField<uint32_t>(L, table, key, fallback, valid);
	};
	withEchoTableField(L, 1, "zoneArea", [&](int zone) {
		config.from = position(zone, "fromPos");
		config.to = position(zone, "toPos");
	});
	config.obelisk = position(1, "obeliskPos");
	config.boss = position(1, "bossPosition");
	config.arrival = position(1, "playerExitDestination");
	config.exit = position(1, "arenaExit");
	config.emergencyExit = position(1, "emergencyExit");
	config.lobbyReturn = position(1, "lobbyReturn");
	config.requiredLevel = number(1, "requiredLevel", config.requiredLevel);
	config.maximumPlayers = number(1, "maximumPlayers", config.maximumPlayers);
	config.timeout = number(1, "timeToKick", config.timeout);
	config.warnDelay = number(1, "timeToSpawnMonsters", config.warnDelay);
	config.checkDelay = number(1, "checkMonstersDelay", config.checkDelay);
	config.retries = number(1, "spawnRetries", config.retries);
	config.victoryDelay = number(1, "victoryExitDelay", config.victoryDelay);
	config.conditionSubId = number(1, "conditionSubId", config.conditionSubId);
	config.damageReduction = number(1, "initialDamageReduction", config.damageReduction);
	withEchoTableField(L, 1, "itemIds", [&](int table) {
		config.inactiveObelisk = getEchoIntegerField<uint16_t>(L, table, "largeObeliskInactive", config.inactiveObelisk, valid);
		config.activeObelisk = getEchoIntegerField<uint16_t>(L, table, "largeObeliskActive", config.activeObelisk, valid);
	});
	withEchoTableField(L, 1, "playerPositions", [&](int table) {
		const size_t count = lua_objlen(L, table);
		if (count > 20) { valid = false; return; }
		for (size_t i = 1; i <= count; ++i) {
			lua_rawgeti(L, table, i);
			if (lua_istable(L, -1)) config.entrance.push_back(getPosition(L, lua_gettop(L)));
			else valid = false;
			lua_pop(L, 1);
		}
	});
	withEchoTableField(L, 1, "waves", [&](int table) {
		const size_t count = lua_objlen(L, table);
		if (count > 20) { valid = false; return; }
		for (size_t i = 1; i <= count; ++i) {
			lua_rawgeti(L, table, i);
			SoulPit::Wave wave;
			if (lua_istable(L, -1)) {
				const int row = lua_gettop(L);
				wave.resilienceMs = number(row, "resilienceMs", 0);
				withEchoTableField(L, row, "stacks", [&](int stacks) {
					lua_pushnil(L);
					while (lua_next(L, stacks)) {
						const auto stack = getEchoIntegerValue<uint8_t>(L, -2, 0, valid);
						const auto amount = getEchoIntegerValue<uint8_t>(L, -1, 0, valid);
						if (stack == 0 || stack > 40 || amount == 0 || wave.stacks.size() + amount > 100) {
							valid = false;
						} else {
							wave.stacks.insert(wave.stacks.end(), amount, stack);
						}
						lua_pop(L, 1);
					}
					std::sort(wave.stacks.begin(), wave.stacks.end());
				});
			} else {
				valid = false;
			}
			lua_pop(L, 1);
			config.waves.push_back(std::move(wave));
		}
	});
	withEchoTableField(L, 1, "effects", [&](int table) {
		lua_pushnil(L);
		while (lua_next(L, table)) {
			const auto stack = getEchoIntegerValue<size_t>(L, -2, 0, valid);
			const auto effect = getEchoIntegerValue<uint16_t>(L, -1, 0, valid);
			if (stack == 0 || stack >= config.effects.size()) valid = false;
			else config.effects[stack] = effect;
			lua_pop(L, 1);
		}
	});
	withEchoTableField(L, 1, "bossAbilities", [&](int table) {
		withEchoTableField(L, table, "opressor", [&](int settings) {
			config.oppressorInterval = number(settings, "interval", config.oppressorInterval);
			config.rootFear = number(settings, "rootFear", config.rootFear);
			config.powerless = number(settings, "powerless", config.powerless);
			config.intenseHex = number(settings, "intenseHex", config.intenseHex);
			config.conditionDuration = number(settings, "duration", config.conditionDuration);
		});
		withEchoTableField(L, table, "overpower", [&](int settings) {
			config.overpowerChance = number(settings, "chance", config.overpowerChance);
			config.overpowerPercent = number(settings, "damagePercent", config.overpowerPercent);
		});
		withEchoTableField(L, table, "enrage", [&](int rows) {
			const auto count = lua_objlen(L, rows);
			if (count > 20) { valid = false; return; }
			for (size_t i = 1; i <= count; ++i) {
				lua_rawgeti(L, rows, i);
				if (lua_istable(L, -1)) {
					lua_rawgeti(L, -1, 1);
					const auto threshold = getNumber<double>(L, -1);
					lua_pop(L, 1);
					lua_rawgeti(L, -1, 2);
					const auto factor = getNumber<double>(L, -1);
					lua_pop(L, 1);
					if (!(threshold >= 0 && threshold <= 1 && factor >= 0 && factor <= 1)) valid = false;
					config.enrage.emplace_back(threshold, factor);
				} else {
					valid = false;
				}
				lua_pop(L, 1);
			}
		});
	});
	pushBoolean(L, valid && SoulPit::configure(std::move(config)));
	return 1;
}

int luaGameCreateSoulPitMonster(lua_State* L)
{
	// Game.createSoulPitMonster(monsterName, position[, stack = 1[, extended = false[, force = false[,
	// magicEffect = CONST_ME_TELEPORT[, instanceId = 0]]]]])
	auto monsterUnique = Monster::createMonster(getString(L, 1));
	if (!monsterUnique) {
		lua_pushnil(L);
		return 1;
	}
	std::shared_ptr<Monster> monster(std::move(monsterUnique));

	const Position& position = getPosition(L, 2);
	const auto stack = getInteger<int32_t>(L, 3, 1);
	if (stack < 1 || stack > 40) {
		lua_pushnil(L);
		return 1;
	}
	bool extended = getBoolean(L, 4, false);
	bool force = getBoolean(L, 5, false);
	MagicEffectClasses magicEffect = getInteger<MagicEffectClasses>(L, 6, CONST_ME_TELEPORT);
	uint32_t instanceId = getInteger<uint32_t>(L, 7, 0);
	if (instanceId != 0) {
		monster->setInstanceID(instanceId);
	}
	// Prepare the creature before onSpawn and before any spectator can receive it.
	monster->setSoulPitStack(static_cast<uint8_t>(stack));
	if (g_events->eventMonsterOnSpawn(monster.get(), position, false, true) || force) {
		if (g_game.placeCreature(monster.get(), position, extended, force, magicEffect)) {
			pushUserdata<Monster>(L, monster.get());
			setCreatureMetatable(L, -1, monster.get());
		} else {
			lua_pushnil(L);
		}
	} else {
		lua_pushnil(L);
	}
	return 1;
}

int luaGameCreateNpc(lua_State* L)
{
	// Game.createNpc(npcName, position[, extended = false[, force = false[, magicEffect = CONST_ME_TELEPORT[, instanceId = 0]]]])
	auto npc = Npc::createNpc(getString(L, 1));
	if (!npc) {
		lua_pushnil(L);
		return 1;
	}

	const Position& position = getPosition(L, 2);
	bool extended = getBoolean(L, 3, false);
	bool force = getBoolean(L, 4, false);
	MagicEffectClasses magicEffect = getInteger<MagicEffectClasses>(L, 5, CONST_ME_TELEPORT);
	uint32_t instanceId = getInteger<uint32_t>(L, 6, 0);
	if (instanceId != 0) {
		npc->setInstanceID(instanceId);
	}
	if (g_game.placeCreature(npc.get(), position, extended, force, magicEffect)) {
		pushUserdata<Npc>(L, npc.get());
		setCreatureMetatable(L, -1, npc.get());
	} else {
		lua_pushnil(L);
	}
	return 1;
}

int luaGameCreateTile(lua_State* L)
{
	// Game.createTile(x, y, z[, isDynamic = false])
	// Game.createTile(position[, isDynamic = false])
	Position position;
	bool isDynamic;
	if (isTable(L, 1)) {
		position = getPosition(L, 1);
		isDynamic = getBoolean(L, 2, false);
	} else {
		position.x = getInteger<uint16_t>(L, 1);
		position.y = getInteger<uint16_t>(L, 2);
		position.z = getInteger<uint16_t>(L, 3);
		isDynamic = getBoolean(L, 4, false);
	}

	Tile* tile = g_game.map.getTile(position);
	if (!tile) {
		std::unique_ptr<Tile> newTile;
		if (isDynamic) {
			newTile = std::make_unique<DynamicTile>(position.x, position.y, position.z);
		} else {
			newTile = std::make_unique<StaticTile>(position.x, position.y, position.z);
		}
		tile = newTile.get();
		g_game.map.setTile(position, std::move(newTile));
	}

	pushUserdata(L, tile);
	setMetatable(L, -1, "Tile");
	return 1;
}

int luaGameCreateMonsterType(lua_State* L)
{
	// Game.createMonsterType(name)
	if (LuaScriptInterface::getScriptEnv()->getScriptInterface() != &g_scripts->getScriptInterface()) {
		reportErrorFunc(L, "MonsterTypes can only be registered in the Scripts interface.");
		lua_pushnil(L);
		return 1;
	}

	const std::string& name = getString(L, 1);
	if (name.length() == 0) {
		lua_pushnil(L);
		return 1;
	}

	MonsterType* monsterType = g_monsters.getMonsterType(name);
	if (!monsterType) {
		auto& ptr = g_monsters.monsters[asLowerCaseString(name)];
		if (!ptr) {
			ptr = std::make_shared<MonsterType>();
		}
		monsterType = ptr.get();
		monsterType->name = name;
		monsterType->nameDescription = "a " + name;
	} else {
		monsterType->raceId = 0;
		monsterType->info.lootItems.clear();
		monsterType->info.attackSpells.clear();
		monsterType->info.defenseSpells.clear();
		monsterType->info.summons.clear();
		monsterType->info.voiceVector.clear();
		monsterType->info.soundVector.clear();
		monsterType->info.deathSound = 2632;
		monsterType->info.soundChance = 0;
		monsterType->info.soundSpeedTicks = 0;
		monsterType->info.elementMap.clear();
		monsterType->info.scripts.clear();
		monsterType->info.enemyFactions.clear();
		monsterType->info.damageImmunities = 0;
		monsterType->info.conditionImmunities = 0;
		monsterType->info.thinkEvent = -1;
		monsterType->info.creatureAppearEvent = -1;
		monsterType->info.creatureDisappearEvent = -1;
		monsterType->info.creatureMoveEvent = -1;
		monsterType->info.creatureSayEvent = -1;
		monsterType->info.playerAttackEvent = -1;
	}

	pushUserdata<MonsterType>(L, monsterType);
	setMetatable(L, -1, "MonsterType");
	return 1;
}

int luaGameCreateNpcType(lua_State* L)
{
	// Game.createNpcType(name)
	LuaScriptInterface* currentInterface = LuaScriptInterface::getScriptEnv()->getScriptInterface();
	if (currentInterface != &g_scripts->getScriptInterface() && currentInterface != Npcs::getScriptInterface()) {
		reportErrorFunc(L, "NpcTypes can only be registered in the Scripts or Npc interface.");
		lua_pushnil(L);
		return 1;
	}

	const std::string& name = getString(L, 1);
	if (name.empty()) {
		lua_pushnil(L);
		return 1;
	}

	auto npcType = Npcs::getNpcType(name);
	if (!npcType) {
		npcType = std::make_shared<NpcType>();
		npcType->name = name;
		npcType->fromLua = true;
		Npcs::addNpcType(name, npcType);
	}

	pushUserdata<NpcType>(L, npcType.get());
	setMetatable(L, -1, "NpcType");
	return 1;
}

int luaGameStartRaid(lua_State* L)
{
	// Game.startRaid(raidName)
	const std::string& raidName = getString(L, 1);

	Raid* raid = g_game.raids.getRaidByName(raidName);
	if (!raid || !raid->isLoaded()) {
		lua_pushinteger(L, RETURNVALUE_NOSUCHRAIDEXISTS);
		return 1;
	}

	if (g_game.raids.getRunning()) {
		lua_pushinteger(L, RETURNVALUE_ANOTHERRAIDISALREADYEXECUTING);
		return 1;
	}

	g_game.raids.setRunning(raid);
	raid->startRaid();
	lua_pushinteger(L, RETURNVALUE_NOERROR);
	return 1;
}

int luaGameSendAnimatedText(lua_State* L)
{
	// Game.sendAnimatedText(message, position, color[, players])
	int parameters = lua_gettop(L);
	if (parameters < 3) {
		pushBoolean(L, false);
		return 1;
	}

	TextColor_t color = getInteger<TextColor_t>(L, 3);
	const Position& position = getPosition(L, 2);
	const std::string& message = getString(L, 1);

	if (!position.x || !position.y) {
		pushBoolean(L, false);
		return 1;
	}

	SpectatorVec spectators;
	const auto* source = SpellEffectSourceScope::getActor();
	if (parameters >= 4 && !lua_isnil(L, 4)) {
		getSpectators<Player>(L, 4, spectators);
		if (source) {
			InstanceUtils::filterByInstanceInPlace(spectators, source->getInstanceID());
		}
		Game::addAnimatedText(spectators, message, position, color);
	} else {
		lua_getfield(L, 2, "instanceId");
		const uint32_t instanceId = source ? source->getInstanceID() : getInteger<uint32_t>(L, -1, 0);
		lua_pop(L, 1);
		g_game.addAnimatedText(message, position, color, instanceId);
	}

	pushBoolean(L, true);
	return 1;
}

int luaGameFormatValueK(lua_State* L)
{
	// Game.formatValueK(value)
	lua_pushstring(L, formatValueK(getInteger<int64_t>(L, 1)).c_str());
	return 1;
}

int luaGameGetClientVersion(lua_State* L)
{
	// Game.getClientVersion()
	lua_createtable(L, 0, 3);
	setField(L, "min", CLIENT_VERSION_MIN);
	setField(L, "max", CLIENT_VERSION_MAX);
	setField(L, "string", CLIENT_VERSION_STR);
	return 1;
}

int luaGameReload(lua_State* L)
{
	pushBoolean(L, g_game.reload(getInteger<ReloadTypes_t>(L, 1)));
	return 1;
}

int luaGameGetAccountStorageValue(lua_State* L)
{
	// Game.getAccountStorageValue(accountId, key)
	uint32_t accountId = getInteger<uint32_t>(L, 1);
	uint32_t key = getInteger<uint32_t>(L, 2);

	lua_pushinteger(L, g_game.getAccountStorageValue(accountId, key));

	return 1;
}

int luaGameSetAccountStorageValue(lua_State* L)
{
	// Game.setAccountStorageValue(accountId, key, value)
	uint32_t accountId = getInteger<uint32_t>(L, 1);
	uint32_t key = getInteger<uint32_t>(L, 2);
	int32_t value = getInteger<int32_t>(L, 3);

	g_game.setAccountStorageValue(accountId, key, value);
	pushBoolean(L, true);

	return 1;
}

int luaGameSaveAccountStorageValues(lua_State* L)
{
	// Game.saveAccountStorageValues()
	pushBoolean(L, g_game.saveAccountStorageValues());

	return 1;
}

int luaGameGetWaypoints(lua_State* L)
{
	// Game.getWaypoints()
	lua_createtable(L, g_game.map.waypoints.size(), 0);

	for (const auto& [name, position] : g_game.map.waypoints) {
		pushPosition(L, position);
		setMetatable(L, -1, "Position");
		lua_setfield(L, -2, name.c_str());
	}
	return 1;
}

int luaGameGetThingFromClientPos(lua_State* L)
{
	// Game.getThingFromClientPos(player, position, stackPos)
	const auto player = getPlayer(L, 1);
	const Position& position = getPosition(L, 2);
	const auto stackPos = getInteger<uint8_t>(L, 3);
	auto thing = g_game.internalGetThing(player, position, stackPos, 0, STACKPOS_LOOK);
	pushThing(L, thing);
	return 1;
}

int luaGameGetGameStorageValue(lua_State* L)
{
	// Game.getStorageValue(key)
	uint32_t key = getInteger<uint32_t>(L, 1);

	const auto& value = g_game.getStorageValue(key);
	if (value) {
		lua_pushinteger(L, value.value());
	} else if (isInteger(L, 3)) {
		lua_pushinteger(L, getInteger<int64_t>(L, 3));
	} else {
		lua_pushinteger(L, -1);
	}
	return 1;
}

int luaGameSetGameStorageValue(lua_State* L)
{
	// Game.setGameStorageValue(key, value)
	if (!isInteger(L, 1)) {
		reportErrorFunc(L, "Invalid storage key.");
		lua_pushnil(L);
		return 1;
	}

	uint32_t key = getInteger<uint32_t>(L, 1);
	if (isInteger(L, 2)) {
		int64_t value = getInteger<int64_t>(L, 2);
		g_game.setStorageValue(key, value);
	} else {
		g_game.setStorageValue(key, std::nullopt);
	}

	pushBoolean(L, true);
	return 1;
}

int luaGameSaveGameStorageValues(lua_State* L)
{
	// Game.saveStorageValues()
	pushBoolean(L, g_game.saveGameStorageValues());

	return 1;
}

int luaGameRegisterInstanceArea(lua_State* L)
{
	// Game.registerInstanceArea(instanceId, fromPos, toPos)
	uint32_t instanceId = getInteger<uint32_t>(L, 1);
	const Position& fromPos = getPosition(L, 2);
	const Position& toPos = getPosition(L, 3);
	g_game.registerInstanceArea(instanceId, fromPos, toPos);
	pushBoolean(L, true);
	return 1;
}

int luaGameUnregisterInstanceArea(lua_State* L)
{
	// Game.unregisterInstanceArea(instanceId)
	uint32_t instanceId = getInteger<uint32_t>(L, 1);
	g_game.unregisterInstanceArea(instanceId);
	pushBoolean(L, true);
	return 1;
}

int luaGameGetInstanceArea(lua_State* L)
{
	// Game.getInstanceArea(instanceId) -> {fromPos, toPos} or nil
	uint32_t instanceId = getInteger<uint32_t>(L, 1);
	const Game::InstanceArea* area = g_game.getInstanceArea(instanceId);
	if (!area) {
		lua_pushnil(L);
		return 1;
	}
	lua_createtable(L, 0, 2);
	pushPosition(L, area->fromPos);
	lua_setfield(L, -2, "fromPos");
	pushPosition(L, area->toPos);
	lua_setfield(L, -2, "toPos");
	return 1;
}

int luaGameGetBoostedCreature(lua_State* L)
{
	// Game.getBoostedCreature()
	pushString(L, g_game.getBoostedCreature());
	return 1;
}

int luaGameGetBoostedCreatures(lua_State* L)
{
	const auto& names = g_game.getBoostedCreatures();
	lua_createtable(L, static_cast<int>(names.size()), 0);
	for (size_t i = 0; i < names.size(); ++i) {
		pushString(L, names[i]);
		lua_rawseti(L, -2, static_cast<int>(i + 1));
	}
	return 1;
}

int luaGamePublishBoostedBoss(lua_State* L)
{
	if (lua_gettop(L) == 0) {
		ProtocolStatus::setBoostedBoss({}, {});
	} else if (lua_isstring(L, 1) && lua_istable(L, 2)) {
		ProtocolStatus::setBoostedBoss(std::string{getString(L, 1)}, getOutfit(L, 2));
	}
	return 0;
}

int luaGameSetBoostedCreatures(lua_State* L)
{
	if (!lua_istable(L, 1)) {
		pushBoolean(L, false);
		return 1;
	}
	std::vector<std::string> names;
	const size_t count = std::min<size_t>(4, lua_objlen(L, 1));
	for (size_t i = 1; i <= count; ++i) {
		lua_rawgeti(L, 1, static_cast<int>(i));
		if (lua_isstring(L, -1)) {
			names.emplace_back(getString(L, -1));
		}
		lua_pop(L, 1);
	}
	g_game.setBoostedCreatures(std::move(names));
	pushBoolean(L, true);
	return 1;
}

int luaGameIsBoostedCreature(lua_State* L)
{
	pushBoolean(L, g_game.isBoostedCreature(getString(L, 1)));
	return 1;
}

int luaGameSetBoostedCreature(lua_State* L)
{
	// Game.setBoostedCreature(name)
	g_game.setBoostedCreature(getString(L, 1));
	pushBoolean(L, true);
	return 1;
}

int luaGameGetInfluencedCreatures(lua_State* L)
{
	// Game.getInfluencedCreatures()
	lua_createtable(L, 0, 0);
	int index = 0;
	for (const auto& [id, monster] : g_game.getMonsters()) {
		if (auto monsterRef = monster.lock(); monsterRef && monsterRef->isInfluenced()) {
			pushUserdata<Monster>(L, monsterRef.get());
			setCreatureMetatable(L, -1, monsterRef.get());
			lua_rawseti(L, -2, ++index);
		}
	}
	return 1;
}

int luaGameGetFiendishCreatures(lua_State* L)
{
	// Game.getFiendishCreatures()
	lua_createtable(L, 0, 0);
	int index = 0;
	for (const auto& [id, monster] : g_game.getMonsters()) {
		if (auto monsterRef = monster.lock(); monsterRef && monsterRef->isFiendish()) {
			pushUserdata<Monster>(L, monsterRef.get());
			setCreatureMetatable(L, -1, monsterRef.get());
			lua_rawseti(L, -2, ++index);
		}
	}
	return 1;
}

// ─── Spy System Lua Bindings ────────────────────────────────────────────

int luaGameStartSpy(lua_State* L)
{
	// Game.startSpy(godPlayerId, targetName)
	uint32_t godPlayerId = getInteger<uint32_t>(L, 1);
	const std::string& targetName = getString(L, 2);
	pushBoolean(L, g_game.playerStartSpy(godPlayerId, targetName));
	return 1;
}

int luaGameStopSpy(lua_State* L)
{
	// Game.stopSpy(godPlayerId)
	uint32_t godPlayerId = getInteger<uint32_t>(L, 1);
	pushBoolean(L, g_game.playerStopSpy(godPlayerId));
	return 1;
}

int luaGameSpyInventory(lua_State* L)
{
	// Game.spyInventory(godPlayerId, targetName)
	uint32_t godPlayerId = getInteger<uint32_t>(L, 1);
	const std::string& targetName = getString(L, 2);
	pushBoolean(L, g_game.playerSpyInventory(godPlayerId, targetName));
	return 1;
}

int luaGameStopSpyInventory(lua_State* L)
{
	// Game.stopSpyInventory(godPlayerId)
	uint32_t godPlayerId = getInteger<uint32_t>(L, 1);
	pushBoolean(L, g_game.playerStopSpyInventory(godPlayerId));
	return 1;
}

int luaGameGetLightState(lua_State* L)
{
	// Game.getLightState()
	lua_pushinteger(L, g_game.getLightState());
	return 1;
}

int luaGameSetWorldTime(lua_State* L)
{
	// Game.setWorldTime(time)
	g_game.setWorldTime(getInteger<int16_t>(L, 1));
	pushBoolean(L, true);
	return 1;
}

void pushMarketOffer(lua_State* L, const MarketOfferRecord& offer)
{
	lua_createtable(L, 0, 12);
	setField(L, "id", offer.id);
	setField(L, "playerId", offer.playerId);
	setField(L, "sale", offer.sale);
	setField(L, "itemId", offer.itemId);
	setField(L, "amount", offer.amount);
	setField(L, "created", offer.created);
	pushBoolean(L, offer.anonymous);
	lua_setfield(L, -2, "anonymous");
	setField(L, "price", offer.price);
	setField(L, "tier", offer.tier);
	if (!offer.attributes.empty()) {
		setField(L, "attributes", offer.attributes);
	}
	setField(L, "playerName", offer.playerName);
	setField(L, "state", offer.state);
}

void pushMarketOffers(lua_State* L, const std::vector<MarketOfferRecord>& offers)
{
	lua_createtable(L, static_cast<int>(offers.size()), 0);
	int index = 0;
	for (const MarketOfferRecord& offer : offers) {
		pushMarketOffer(L, offer);
		lua_rawseti(L, -2, ++index);
	}
}

int luaGameGetMarketOfferCount(lua_State* L)
{
	// Game.getMarketOfferCount(playerId)
	lua_pushinteger(L, Market::getOfferCount(getInteger<uint32_t>(L, 1)));
	return 1;
}

int luaGameGetMarketOffer(lua_State* L)
{
	// Game.getMarketOffer(offerId)
	const auto offer = Market::getOffer(getInteger<uint32_t>(L, 1));
	if (!offer) {
		lua_pushnil(L);
		return 1;
	}

	pushMarketOffer(L, *offer);
	return 1;
}

int luaGameGetOwnMarketOffers(lua_State* L)
{
	// Game.getOwnMarketOffers(playerId[, limit = 250])
	pushMarketOffers(L, Market::getOwnOffers(
		getInteger<uint32_t>(L, 1), getInteger<uint32_t>(L, 2, Market::MAX_PACKET_OFFERS)));
	return 1;
}

int luaGameGetItemMarketOffers(lua_State* L)
{
	// Game.getItemMarketOffers(itemId, sale[, limit = 250])
	pushMarketOffers(L, Market::getItemOffers(
		getInteger<uint16_t>(L, 1), getInteger<uint8_t>(L, 2),
		getInteger<uint32_t>(L, 3, Market::MAX_PACKET_OFFERS)));
	return 1;
}

int luaGameGetExpiredMarketOffers(lua_State* L)
{
	// Game.getExpiredMarketOffers(createdBefore[, limit = 100])
	pushMarketOffers(L, Market::getExpiredOffers(
		getInteger<uint32_t>(L, 1), getInteger<uint32_t>(L, 2, Market::MAX_EXPIRED_OFFERS)));
	return 1;
}

int luaGameGetMarketHistory(lua_State* L)
{
	// Game.getMarketHistory(playerId[, limit = 250])
	pushMarketOffers(L, Market::getHistory(
		getInteger<uint32_t>(L, 1), getInteger<uint32_t>(L, 2, Market::MAX_PACKET_OFFERS)));
	return 1;
}

int luaGameGetMarketStatistics(lua_State* L)
{
	// Game.getMarketStatistics(itemId, sale, firstDay[, limit = 30])
	const auto statistics = Market::getStatistics(
		getInteger<uint16_t>(L, 1), getInteger<uint8_t>(L, 2), getInteger<uint32_t>(L, 3),
		getInteger<uint32_t>(L, 4, Market::MAX_STATISTIC_DAYS));
	lua_createtable(L, static_cast<int>(statistics.size()), 0);
	int index = 0;
	for (const MarketStatisticRecord& statistic : statistics) {
		lua_createtable(L, 0, 5);
		setField(L, "day", statistic.day);
		setField(L, "transactions", statistic.transactions);
		setField(L, "totalPrice", statistic.totalPrice);
		setField(L, "highestPrice", statistic.highestPrice);
		setField(L, "lowestPrice", statistic.lowestPrice);
		lua_rawseti(L, -2, ++index);
	}
	return 1;
}

void pushMarketResult(lua_State* L, const std::optional<bool>& result)
{
	if (result) {
		pushBoolean(L, *result);
	} else {
		lua_pushnil(L); // uncertain commit; player was disconnected, never compensate RAM
	}
}

int luaGameOpenLegacyMarketInbox(lua_State* L)
{
	auto player = g_game.getPlayerByGUID(getInteger<uint32_t>(L, 1));
	pushBoolean(L, Market::openLegacyInbox(player.get()));
	return 1;
}

int luaGameReserveMarketMoney(lua_State* L)
{
	auto player = g_game.getPlayerByGUID(getInteger<uint32_t>(L, 1));
	pushBoolean(L, Market::reserveMoney(player.get(), getInteger<uint64_t>(L, 2)));
	return 1;
}

int luaGameFinishMarketMoney(lua_State* L)
{
	auto player = g_game.getPlayerByGUID(getInteger<uint32_t>(L, 1));
	pushBoolean(L, Market::finishMoney(player.get(), getBoolean(L, 2)));
	return 1;
}

int luaGameIsMarketPlayerReady(lua_State* L)
{
	auto player = g_game.getPlayerByGUID(getInteger<uint32_t>(L, 1));
	pushBoolean(L, Market::isPlayerReady(player.get()));
	return 1;
}

int luaGameSettleMarketOffer(lua_State* L)
{
	// Game.settleMarketOffer(actorGuid, offerId, expectedAmount, amount, state, duration, tier[, attributes])
	auto actor = g_game.getPlayerByGUID(getInteger<uint32_t>(L, 1));
	std::string attributes;
	if (lua_isstring(L, 8)) {
		attributes = getString(L, 8);
	}
	pushMarketResult(L, Market::settleOffer(actor.get(), getInteger<uint32_t>(L, 2),
	    getInteger<uint32_t>(L, 3), getInteger<uint32_t>(L, 4), getInteger<uint8_t>(L, 5),
	    getInteger<uint32_t>(L, 6), getInteger<uint8_t>(L, 7, 0), attributes));
	return 1;
}

int luaGameProcessMarketDeliveries(lua_State* L)
{
	if (lua_gettop(L) == 0) {
		Market::processOnlineDeliveries();
		pushBoolean(L, true);
		return 1;
	}
	auto player = g_game.getPlayerByGUID(getInteger<uint32_t>(L, 1));
	pushBoolean(L, Market::processDeliveries(player.get()));
	return 1;
}

int luaGameGetMarketDeliveryStatus(lua_State* L)
{
	// Game.getMarketDeliveryStatus(playerGuid, offerId): persisted destination and state.
	const auto status = Market::getDeliveryStatus(getInteger<uint32_t>(L, 1), getInteger<uint32_t>(L, 2));
	if (!status) {
		lua_pushnil(L);
		return 1;
	}
	lua_createtable(L, 0, 6);
	setField(L, "depotId", status->depotId);
	setField(L, "itemId", status->itemId);
	setField(L, "amount", status->amount);
	setField(L, "bankCredit", status->bankCredit);
	pushBoolean(L, status->applied);
	lua_setfield(L, -2, "applied");
	return 1;
}

int luaGameCreateMarketOffer(lua_State* L)
{
	// Game.createMarketOffer(playerId, sale, itemId, amount, created, anonymous, price, tier[, attributes])
	MarketOfferRecord offer;
	offer.playerId = getInteger<uint32_t>(L, 1);
	offer.sale = getInteger<uint8_t>(L, 2);
	offer.itemId = getInteger<uint16_t>(L, 3);
	offer.amount = getInteger<uint32_t>(L, 4);
	offer.created = getInteger<uint32_t>(L, 5);
	offer.anonymous = getBoolean(L, 6);
	offer.price = getInteger<uint32_t>(L, 7);
	offer.tier = Market::normalizeTier(getInteger<uint32_t>(L, 8));
	if (lua_isstring(L, 9)) {
		offer.attributes = getString(L, 9);
	}
	auto player = g_game.getPlayerByGUID(offer.playerId);
	pushMarketResult(L, Market::createOfferAndSave(player.get(), offer));
	return 1;
}

int luaGameRefreshMarketStatistics(lua_State* L)
{
	// Game.refreshMarketStatistics(firstDay, acceptedState)
	pushBoolean(L, Market::refreshStatistics(
		getInteger<uint32_t>(L, 1), getInteger<uint8_t>(L, 2)));
	return 1;
}

int luaGameGetSupplyStashRows(lua_State* L)
{
	// Game.getSupplyStashRows(playerId)
	const auto rows = Stash::getRows(getInteger<uint32_t>(L, 1));
	lua_createtable(L, static_cast<int>(rows.size()), 0);
	int index = 0;
	for (const StashRecord& row : rows) {
		lua_createtable(L, 0, 3);
		setField(L, "itemId", row.itemId);
		setField(L, "tier", row.tier);
		setField(L, "amount", row.amount);
		lua_rawseti(L, -2, ++index);
	}
	return 1;
}

int luaGameAddSupplyStashAmount(lua_State* L)
{
	// Game.addSupplyStashAmount(playerId, itemId, amount[, tier = 0])
	pushBoolean(L, Stash::addAmount(
		getInteger<uint32_t>(L, 1), getInteger<uint16_t>(L, 2), getInteger<uint32_t>(L, 3),
		Stash::normalizeTier(getInteger<uint32_t>(L, 4, 0))));
	return 1;
}

int luaGameRemoveSupplyStashAmount(lua_State* L)
{
	// Game.removeSupplyStashAmount(playerId, itemId, amount[, tier = 0])
	pushBoolean(L, Stash::removeAmount(
		getInteger<uint32_t>(L, 1), getInteger<uint16_t>(L, 2), getInteger<uint32_t>(L, 3),
		Stash::normalizeTier(getInteger<uint32_t>(L, 4, 0))));
	return 1;
}

int luaGameCleanupSupplyStash(lua_State* L)
{
	// Game.cleanupSupplyStash(playerId)
	pushBoolean(L, Stash::cleanup(getInteger<uint32_t>(L, 1)));
	return 1;
}

int luaGameRegisterBestiaryMonsterData(lua_State* L)
{
	// Game.registerBestiaryMonsterData(raceId, name, toKill, firstUnlock, secondUnlock, charmPoints,
	// lookType, lookHead, lookBody, lookLegs, lookFeet, lookAddons[, stars[, occurrence]])
	SoulPit::registerRace(getString(L, 2), getInteger<uint16_t>(L, 1));
	if (!BestiaryCharmSystem::isEnabled()) {
		pushBoolean(L, false);
		return 1;
	}

	BestiaryCreatureInfo info;
	info.raceId = getInteger<uint16_t>(L, 1);
	info.name = getString(L, 2);
	info.toKill = getInteger<uint32_t>(L, 3);
	if (lua_gettop(L) >= 12) {
		info.firstUnlock = getInteger<uint32_t>(L, 4);
		info.secondUnlock = getInteger<uint32_t>(L, 5);
		info.charmPoints = getInteger<uint16_t>(L, 6);
		info.lookType = getInteger<uint16_t>(L, 7, 0);
		info.lookHead = getInteger<uint8_t>(L, 8, 0);
		info.lookBody = getInteger<uint8_t>(L, 9, 0);
		info.lookLegs = getInteger<uint8_t>(L, 10, 0);
		info.lookFeet = getInteger<uint8_t>(L, 11, 0);
		info.lookAddons = getInteger<uint8_t>(L, 12, 0);
		info.stars = getInteger<uint8_t>(L, 13, 0);
		info.occurrence = getInteger<uint8_t>(L, 14, 0);
	} else {
		info.firstUnlock = 1;
		info.secondUnlock = info.toKill;
		info.charmPoints = getInteger<uint16_t>(L, 4);
		info.lookType = getInteger<uint16_t>(L, 5, 0);
		info.lookHead = getInteger<uint8_t>(L, 6, 0);
		info.lookBody = getInteger<uint8_t>(L, 7, 0);
		info.lookLegs = getInteger<uint8_t>(L, 8, 0);
		info.lookFeet = getInteger<uint8_t>(L, 9, 0);
		info.lookAddons = getInteger<uint8_t>(L, 10, 0);
	}

	g_bestiaryCharmSystem.registerMonster(info);
	pushBoolean(L, true);
	return 1;
}

int luaGameConfigureEchoRaid(lua_State* L)
{
	// Game.configureEchoRaid(config)
	if (!lua_istable(L, 1)) {
		pushBoolean(L, false);
		return 1;
	}

	EchoRaidConfig config;
	bool integerFieldsValid = true;
	const int64_t configuredNumerator =
	    ConfigManager::getInteger(ConfigManager::ECHO_RAID_PORTAL_SPAWN_NUMERATOR);
	const int64_t configuredDenominator =
	    ConfigManager::getInteger(ConfigManager::ECHO_RAID_PORTAL_SPAWN_DENOMINATOR);
	config.spawnChanceNumerator = configuredNumerator >= 0 &&
	                                      configuredNumerator <= std::numeric_limits<uint32_t>::max()
	                                  ? static_cast<uint32_t>(configuredNumerator)
	                                  : std::numeric_limits<uint32_t>::max();
	config.spawnChanceDenominator = configuredDenominator > 0 &&
	                                        configuredDenominator <= std::numeric_limits<uint32_t>::max()
	                                    ? static_cast<uint32_t>(configuredDenominator)
	                                    : 0;
	config.enabled = getEchoBooleanField(L, 1, "enabled", config.enabled);
	config.lifetimeMs =
	    getEchoIntegerField<uint32_t>(L, 1, "lifetimeMs", config.lifetimeMs, integerFieldsValid);

	withEchoTableField(L, 1, "portal", [&](int table) {
		config.portalItemId = getEchoIntegerField<uint16_t>(L, table, "itemId", config.portalItemId,
		                                                    integerFieldsValid);
		config.portalDelayMs = getEchoIntegerField<uint32_t>(L, table, "delayMs", config.portalDelayMs,
		                                                      integerFieldsValid);
		config.portalTtlMs = getEchoIntegerField<uint32_t>(L, table, "ttlMs", config.portalTtlMs,
		                                                    integerFieldsValid);
	});
	withEchoTableField(L, 1, "eligibility", [&](int table) {
		withEchoTableField(L, table, "occurrences", [&](int occurrences) {
			config.eligibleOccurrences.fill(false);
			const size_t count = lua_objlen(L, occurrences);
			for (size_t index = 1; index <= count; ++index) {
				lua_rawgeti(L, occurrences, static_cast<int>(index));
				const uint8_t value = getEchoIntegerValue<uint8_t>(L, -1, 0, integerFieldsValid);
				lua_pop(L, 1);
				if (value < config.eligibleOccurrences.size()) {
					config.eligibleOccurrences[value] = true;
				} else {
					integerFieldsValid = false;
				}
			}
		});
	});
	withEchoTableField(L, 1, "spawn", [&](int table) {
		config.spawnIntervalMs =
		    getEchoIntegerField<uint32_t>(L, table, "intervalMs", config.spawnIntervalMs, integerFieldsValid);
	});
	withEchoTableField(L, 1, "outcomes", [&](int table) {
		config.normalWeight = getEchoIntegerField<uint32_t>(L, table, "normalWeight", config.normalWeight,
		                                                    integerFieldsValid);
		config.influencedWeight =
		    getEchoIntegerField<uint32_t>(L, table, "influencedWeight", config.influencedWeight,
		                                  integerFieldsValid);
		config.wardenWeight = getEchoIntegerField<uint32_t>(L, table, "wardenWeight", config.wardenWeight,
		                                                    integerFieldsValid);
		config.completedBestiaryWardenMultiplier = getEchoNumberField(
		    L, table, "completedBestiaryWardenMultiplier", config.completedBestiaryWardenMultiplier);
	});
	withEchoTableField(L, 1, "normal", [&](int table) {
		config.normalCountMin =
		    getEchoIntegerField<uint8_t>(L, table, "countMin", config.normalCountMin, integerFieldsValid);
		config.normalCountMax =
		    getEchoIntegerField<uint8_t>(L, table, "countMax", config.normalCountMax, integerFieldsValid);
	});
	withEchoTableField(L, 1, "influenced", [&](int table) {
		config.influencedCount =
		    getEchoIntegerField<uint8_t>(L, table, "count", config.influencedCount, integerFieldsValid);
		config.influencedLevelMin =
		    getEchoIntegerField<uint8_t>(L, table, "levelMin", config.influencedLevelMin, integerFieldsValid);
		config.influencedLevelMax =
		    getEchoIntegerField<uint8_t>(L, table, "levelMax", config.influencedLevelMax, integerFieldsValid);
	});
	withEchoTableField(L, 1, "warden", [&](int table) {
		config.wardenHealthMultiplier =
		    getEchoNumberField(L, table, "healthMultiplier", config.wardenHealthMultiplier);
		config.wardenSelfAttackMultiplier =
		    getEchoNumberField(L, table, "selfAttackMultiplier", config.wardenSelfAttackMultiplier);
		config.empoweredDamageMultiplier =
		    getEchoNumberField(L, table, "empoweredDamageMultiplier", config.empoweredDamageMultiplier);
		config.wardenNormalCompanionCount = getEchoIntegerField<uint8_t>(
		    L, table, "normalCompanionCount", config.wardenNormalCompanionCount, integerFieldsValid);
		config.wardenInfluencedCompanionCount = getEchoIntegerField<uint8_t>(
		    L, table, "influencedCompanionCount", config.wardenInfluencedCompanionCount, integerFieldsValid);
		config.auraRange =
		    getEchoIntegerField<uint8_t>(L, table, "auraRange", config.auraRange, integerFieldsValid);
		config.auraIntervalMs =
		    getEchoIntegerField<uint32_t>(L, table, "auraIntervalMs", config.auraIntervalMs,
		                                  integerFieldsValid);
		config.auraDodgeChancePercent =
		    getEchoNumberField(L, table, "auraDodgeChancePercent", config.auraDodgeChancePercent);
	});
	withEchoTableField(L, 1, "rewards", [&](int table) {
		config.wardenDust =
		    getEchoIntegerField<uint32_t>(L, table, "wardenDust", config.wardenDust, integerFieldsValid);
		withEchoTableField(L, table, "charmPointsByStars", [&](int points) {
			for (size_t stars = 0; stars < config.charmPointsByStars.size(); ++stars) {
				lua_rawgeti(L, points, static_cast<int>(stars));
				config.charmPointsByStars[stars] = getEchoIntegerValue<uint32_t>(
				    L, -1, config.charmPointsByStars[stars], integerFieldsValid);
				lua_pop(L, 1);
			}
		});
		withEchoTableField(L, table, "basicScrollItemIds", [&](int items) {
			config.basicScrollItemIds.clear();
			const size_t count = lua_objlen(L, items);
			config.basicScrollItemIds.reserve(count);
			for (size_t index = 1; index <= count; ++index) {
				lua_rawgeti(L, items, static_cast<int>(index));
				config.basicScrollItemIds.push_back(
				    getEchoIntegerValue<uint16_t>(L, -1, 0, integerFieldsValid));
				lua_pop(L, 1);
			}
		});
		withEchoTableField(L, table, "catalysts", [&](int catalysts) {
			config.catalystItems.clear();
			const size_t count = lua_objlen(L, catalysts);
			config.catalystItems.reserve(count);
			for (size_t index = 1; index <= count; ++index) {
				lua_rawgeti(L, catalysts, static_cast<int>(index));
				if (lua_istable(L, -1)) {
					const int entry = lua_gettop(L);
					config.catalystItems.push_back({
					    getEchoIntegerField<uint16_t>(L, entry, "itemId", 0, integerFieldsValid),
					    getEchoIntegerField<uint32_t>(L, entry, "weight", 0, integerFieldsValid),
					});
				} else {
					integerFieldsValid = false;
				}
				lua_pop(L, 1);
			}
		});
	});

	if (!integerFieldsValid) {
		LOG_ERROR("[EchoRaid] One or more integer fields are non-integral or out of range");
		config.spawnChanceDenominator = 0;
	}
	pushBoolean(L, g_echoRaidManager.configure(std::move(config)));
	return 1;
}

int luaGameActivateEchoRaid(lua_State* L)
{
	// Game.activateEchoRaid(player, item) -> success, message
	Player* player = getUserdata<Player>(L, 1);
	Item* item = getUserdata<Item>(L, 2);
	std::string message;
	const bool success = player && item && g_echoRaidManager.activateEcho(*player, *item, message);
	pushBoolean(L, success);
	pushString(L, message.empty() ? "The Echo could not be activated." : message);
	return 2;
}

int luaGameEchoRaidCommand(lua_State* L)
{
	// Game.echoRaidCommand(player, command) -> success, message
	Player* player = getUserdata<Player>(L, 1);
	std::string message;
	const bool success = player && g_echoRaidManager.executeDebugCommand(*player, getString(L, 2), message);
	pushBoolean(L, success);
	pushString(L, message);
	return 2;
}

int luaGameHandleBestiaryCharmAction(lua_State* L)
{
	// Game.handleBestiaryCharmAction(player, charmId, action, raceId)
	if (!BestiaryCharmSystem::isEnabled()) {
		pushBoolean(L, false);
		pushString(L, "Bestiary system is disabled.");
		return 2;
	}

	Player* player = getPlayer(L, 1);
	if (!player) {
		pushBoolean(L, false);
		pushString(L, "Player not found.");
		return 2;
	}

	const uint8_t charmId = getInteger<uint8_t>(L, 2);
	const uint8_t action = getInteger<uint8_t>(L, 3);
	const uint16_t raceId = getInteger<uint16_t>(L, 4, 0);
	const BestiaryCharmActionResult result = g_bestiaryCharmSystem.handleCharmAction(*player, charmId, action, raceId);

	pushBoolean(L, result.success);
	pushString(L, result.message);
	return 2;
}

int luaGameGetBestiaryKills(lua_State* L)
{
	// Game.getBestiaryKills(playerGuid)
	if (!BestiaryCharmSystem::isEnabled()) {
		lua_createtable(L, 0, 0);
		return 1;
	}

	const auto player = getPlayer(L, 1);
	if (!player) {
		lua_createtable(L, 0, 0);
		return 1;
	}

	const auto& kills = player->getBestiaryKillMap();
	lua_createtable(L, 0, kills.size());
	for (const auto& [raceId, count] : kills) {
		lua_pushinteger(L, count);
		lua_rawseti(L, -2, raceId);
	}
	return 1;
}

int luaGameGetBestiaryKillCount(lua_State* L)
{
	// Game.getBestiaryKillCount(playerGuid, raceId)
	if (!BestiaryCharmSystem::isEnabled()) {
		lua_pushinteger(L, 0);
		return 1;
	}

	const auto player = getPlayer(L, 1);
	const uint16_t raceId = getInteger<uint16_t>(L, 2);
	lua_pushinteger(L, player ? player->getBestiaryKillCount(raceId) : 0);
	return 1;
}

int luaGameAddBestiaryKill(lua_State* L)
{
	// Game.addBestiaryKill(player, raceId[, amount = 1]) -> oldCount, newCount
	if (!BestiaryCharmSystem::isEnabled()) {
		lua_pushinteger(L, 0);
		lua_pushinteger(L, 0);
		return 2;
	}

	Player* player = getPlayer(L, 1);
	if (!player) {
		lua_pushinteger(L, 0);
		lua_pushinteger(L, 0);
		return 2;
	}

	const uint16_t raceId = getInteger<uint16_t>(L, 2);
	const uint32_t amount = getInteger<uint32_t>(L, 3, 1);
	const auto [oldCount, newCount] = player->addBestiaryKillCount(raceId, amount);
	lua_pushinteger(L, oldCount);
	lua_pushinteger(L, newCount);
	return 2;
}

int luaGameTakeBestiaryKill(lua_State* L)
{
	// Game.takeBestiaryKill(player, raceId, victimId) -> handled, oldCount, newCount, charmPointsAwarded
	if (!BestiaryCharmSystem::isEnabled()) {
		pushBoolean(L, false);
		return 1;
	}

	Player* player = getPlayer(L, 1);
	const uint16_t raceId = getInteger<uint16_t>(L, 2);
	const uint32_t victimId = getInteger<uint32_t>(L, 3);
	if (!player) {
		pushBoolean(L, false);
		return 1;
	}

	const auto result = player->takePendingBestiaryKill(victimId, raceId);
	if (!result) {
		pushBoolean(L, false);
		return 1;
	}

	pushBoolean(L, true);
	lua_pushinteger(L, result->oldCount);
	lua_pushinteger(L, result->newCount);
	pushBoolean(L, result->charmPointsAwarded);
	return 4;
}

int luaGameSetBestiaryKillCount(lua_State* L)
{
	// Game.setBestiaryKillCount(player, raceId, count)
	if (!BestiaryCharmSystem::isEnabled()) {
		pushBoolean(L, false);
		return 1;
	}

	Player* player = getPlayer(L, 1);
	if (!player) {
		pushBoolean(L, false);
		return 1;
	}

	player->setBestiaryKillCount(getInteger<uint16_t>(L, 2), getInteger<uint32_t>(L, 3));
	pushBoolean(L, true);
	return 1;
}

int luaGameGetBestiaryCharmPoints(lua_State* L)
{
	// Game.getBestiaryCharmPoints(playerGuid)
	if (!BestiaryCharmSystem::isEnabled()) {
		lua_pushinteger(L, 0);
		return 1;
	}

	const auto player = getPlayer(L, 1);
	lua_pushinteger(L, player ? player->getBestiaryCharmPoints() : 0);
	return 1;
}

int luaGameAddBestiaryCharmPoints(lua_State* L)
{
	// Game.addBestiaryCharmPoints(playerGuid, amount) -> oldPoints, newPoints
	if (!BestiaryCharmSystem::isEnabled()) {
		lua_pushinteger(L, 0);
		lua_pushinteger(L, 0);
		return 2;
	}

	const auto player = getPlayer(L, 1);
	if (!player) {
		lua_pushinteger(L, 0);
		lua_pushinteger(L, 0);
		return 2;
	}

	const auto [oldPoints, newPoints] = player->addBestiaryCharmPoints(getInteger<uint32_t>(L, 2));
	lua_pushinteger(L, oldPoints);
	lua_pushinteger(L, newPoints);
	return 2;
}

int luaGameSetBestiaryCharmPoints(lua_State* L)
{
	// Game.setBestiaryCharmPoints(playerGuid, points)
	if (!BestiaryCharmSystem::isEnabled()) {
		pushBoolean(L, false);
		return 1;
	}

	const auto player = getPlayer(L, 1);
	if (!player) {
		pushBoolean(L, false);
		return 1;
	}

	player->setBestiaryCharmPoints(getInteger<uint32_t>(L, 2));
	pushBoolean(L, true);
	return 1;
}

int luaGameGetBosstiaryPoints(lua_State* L)
{
	// Game.getBosstiaryPoints(playerGuid)
	if (!BestiaryCharmSystem::isEnabled()) {
		lua_pushinteger(L, 0);
		return 1;
	}

	const auto player = getPlayer(L, 1);
	lua_pushinteger(L, player ? player->getBosstiaryPoints() : 0);
	return 1;
}


int pushCharmSoundConfig(lua_State* L, uint8_t id)
{
	auto* charm = g_bestiaryCharmSystem.getCharmSounds(id);
	if (!charm) { lua_pushnil(L); return 1; }
	pushUserdata<CharmSoundConfig>(L, charm);
	setMetatable(L, -1, "Charm");
	return 1;
}
int luaGameCreateBestiaryCharm(lua_State* L) { return pushCharmSoundConfig(L, getInteger<uint8_t>(L, 1)); }
int luaCharmCreate(lua_State* L) { return pushCharmSoundConfig(L, getInteger<uint8_t>(L, 2)); }
int luaCharmCastSound(lua_State* L)
{
	auto* charm = getUserdata<CharmSoundConfig>(L, 1);
	if (!charm) { lua_pushnil(L); return 1; }
	if (lua_gettop(L) == 1) lua_pushinteger(L, charm->castSound);
	else { charm->castSound = getInteger<uint16_t>(L, 2); pushBoolean(L, true); }
	return 1;
}
int luaCharmImpactSound(lua_State* L)
{
	auto* charm = getUserdata<CharmSoundConfig>(L, 1);
	if (!charm) { lua_pushnil(L); return 1; }
	if (lua_gettop(L) == 1) lua_pushinteger(L, charm->impactSound);
	else { charm->impactSound = getInteger<uint16_t>(L, 2); pushBoolean(L, true); }
	return 1;
}

int luaGameAddBosstiaryPoints(lua_State* L)
{
	// Game.addBosstiaryPoints(playerGuid, amount) -> oldPoints, newPoints
	if (!BestiaryCharmSystem::isEnabled()) {
		lua_pushinteger(L, 0);
		lua_pushinteger(L, 0);
		return 2;
	}

	const auto player = getPlayer(L, 1);
	if (!player) {
		lua_pushinteger(L, 0);
		lua_pushinteger(L, 0);
		return 2;
	}

	const auto [oldPoints, newPoints] = player->addBosstiaryPoints(getInteger<uint32_t>(L, 2));
	lua_pushinteger(L, oldPoints);
	lua_pushinteger(L, newPoints);
	return 2;
}

} // namespace

void LuaScriptInterface::registerGame()
{
	registerClass("Charm", "", luaCharmCreate);
	registerMethod("Charm", "castSound", luaCharmCastSound);
	registerMethod("Charm", "impactSound", luaCharmImpactSound);
	// Game
	registerTable("Game");
	registerMethod("Game", "getLightState", luaGameGetLightState);
	registerMethod("Game", "setWorldTime", luaGameSetWorldTime);
	registerMethod("Game", "getMarketOfferCount", luaGameGetMarketOfferCount);
	registerMethod("Game", "getMarketOffer", luaGameGetMarketOffer);
	registerMethod("Game", "getOwnMarketOffers", luaGameGetOwnMarketOffers);
	registerMethod("Game", "getItemMarketOffers", luaGameGetItemMarketOffers);
	registerMethod("Game", "getExpiredMarketOffers", luaGameGetExpiredMarketOffers);
	registerMethod("Game", "getMarketHistory", luaGameGetMarketHistory);
	registerMethod("Game", "getMarketStatistics", luaGameGetMarketStatistics);
	registerMethod("Game", "createMarketOffer", luaGameCreateMarketOffer);
	registerMethod("Game", "isMarketPlayerReady", luaGameIsMarketPlayerReady);
	registerMethod("Game", "reserveMarketMoney", luaGameReserveMarketMoney);
	registerMethod("Game", "openLegacyMarketInbox", luaGameOpenLegacyMarketInbox);
	registerMethod("Game", "finishMarketMoney", luaGameFinishMarketMoney);
	registerMethod("Game", "settleMarketOffer", luaGameSettleMarketOffer);
	registerMethod("Game", "processMarketDeliveries", luaGameProcessMarketDeliveries);
	registerMethod("Game", "getMarketDeliveryStatus", luaGameGetMarketDeliveryStatus);
	registerMethod("Game", "refreshMarketStatistics", luaGameRefreshMarketStatistics);
	registerMethod("Game", "getSupplyStashRows", luaGameGetSupplyStashRows);
	registerMethod("Game", "addSupplyStashAmount", luaGameAddSupplyStashAmount);
	registerMethod("Game", "removeSupplyStashAmount", luaGameRemoveSupplyStashAmount);
	registerMethod("Game", "cleanupSupplyStash", luaGameCleanupSupplyStash);
	registerMethod("Game", "registerBestiaryMonsterData", luaGameRegisterBestiaryMonsterData);
	registerMethod("Game", "configureEchoRaid", luaGameConfigureEchoRaid);
	registerMethod("Game", "activateEchoRaid", luaGameActivateEchoRaid);
	registerMethod("Game", "echoRaidCommand", luaGameEchoRaidCommand);
	registerMethod("Game", "handleBestiaryCharmAction", luaGameHandleBestiaryCharmAction);
	registerMethod("Game", "getBestiaryKills", luaGameGetBestiaryKills);
	registerMethod("Game", "getBestiaryKillCount", luaGameGetBestiaryKillCount);
	registerMethod("Game", "addBestiaryKill", luaGameAddBestiaryKill);
	registerMethod("Game", "takeBestiaryKill", luaGameTakeBestiaryKill);
	registerMethod("Game", "setBestiaryKillCount", luaGameSetBestiaryKillCount);
	registerMethod("Game", "getBestiaryCharmPoints", luaGameGetBestiaryCharmPoints);
	registerMethod("Game", "addBestiaryCharmPoints", luaGameAddBestiaryCharmPoints);
	registerMethod("Game", "setBestiaryCharmPoints", luaGameSetBestiaryCharmPoints);
	registerMethod("Game", "getBosstiaryPoints", luaGameGetBosstiaryPoints);
	registerMethod("Game", "addBosstiaryPoints", luaGameAddBosstiaryPoints);

	registerMethod("Game", "getSpectators", luaGameGetSpectators);
	registerMethod("Game", "getPlayers", luaGameGetPlayers);
	registerMethod("Game", "getSpawnRate", luaGameGetSpawnRate);
	registerMethod("Game", "getNpcs", luaGameGetNpcs);
	registerMethod("Game", "getMonsters", luaGameGetMonsters);
	registerMethod("Game", "getForgeMonsterScan", luaGameGetForgeMonsterScan);
	registerMethod("Game", "getEchoPortalCount", luaGameGetEchoPortalCount);
	registerMethod("Game", "getCreaturesInZone", luaGameGetCreaturesInZone);
	registerMethod("Game", "getPlayersInZone", luaGameGetPlayersInZone);
	registerMethod("Game", "getNpcsInZone", luaGameGetNpcsInZone);
	registerMethod("Game", "getMonstersInZone", luaGameGetMonstersInZone);
	registerMethod("Game", "getPositionsInZone", luaGameGetPositionsInZone);
	registerMethod("Game", "getTilesInZone", luaGameGetTilesInZone);
	registerMethod("Game", "loadMap", luaGameLoadMap);

	registerMethod("Game", "getExperienceStage", luaGameGetExperienceStage);
	registerMethod("Game", "getSkillStage", luaGameGetSkillStage);
	registerMethod("Game", "getMagicLevelStage", luaGameGetMagicLevelStage);
	registerMethod("Game", "getExperienceForLevel", luaGameGetExperienceForLevel);
	registerMethod("Game", "getMonsterCount", luaGameGetMonsterCount);
	registerMethod("Game", "getPlayerCount", luaGameGetPlayerCount);
	registerMethod("Game", "getNpcCount", luaGameGetNpcCount);
	registerMethod("Game", "getMonsterTypes", luaGameGetMonsterTypes);
	registerMethod("Game", "getCurrencyItems", luaGameGetCurrencyItems);
	registerMethod("Game", "getItemPrices", luaGameGetItemPrices);
	registerMethod("Game", "getItemTypeByClientId", luaGameGetItemTypeByClientId);
	registerMethod("Game", "getTalkActions", luaGameGetTalkActions);

	registerMethod("Game", "getTowns", luaGameGetTowns);
	registerMethod("Game", "getHouses", luaGameGetHouses);
	registerMethod("Game", "getOutfits", luaGameGetOutfits);
	registerMethod("Game", "getMounts", luaGameGetMounts);
	registerMethod("Game", "getVocations", luaGameGetVocations);
	registerMethod("Game", "getRuneSpells", luaGameGetRuneSpells);
	registerMethod("Game", "getInstantSpells", luaGameGetInstantSpells);

	registerMethod("Game", "getGameState", luaGameGetGameState);
	registerMethod("Game", "setGameState", luaGameSetGameState);

	registerMethod("Game", "getWorldType", luaGameGetWorldType);
	registerMethod("Game", "setWorldType", luaGameSetWorldType);

	registerMethod("Game", "getItemAttributeByName", luaGameGetItemAttributeByName);
	registerMethod("Game", "getReturnMessage", luaGameGetReturnMessage);

	registerMethod("Game", "createItem", luaGameCreateItem);
	registerMethod("Game", "createContainer", luaGameCreateContainer);
	registerMethod("Game", "createMonster", luaGameCreateMonster);
	registerMethod("Game", "configureAscension", luaGameConfigureAscension);
	registerMethod("Game", "openAscensionSeason", luaGameOpenAscensionSeason);
	registerMethod("Game", "closeAscensionSeason", luaGameCloseAscensionSeason);
	registerMethod("Game", "getAscensionSeason", luaGameGetAscensionSeason);
	registerMethod("Game", "configureServerBotRuntime", luaGameConfigureServerBotRuntime);
	registerMethod("Game", "setServerBotCombatState", luaGameSetServerBotCombatState);
	registerMethod("Game", "resetServerBotCombatCooldowns", luaGameResetServerBotCombatCooldowns);
	registerMethod("Game", "maintainServerBotManaShield", luaGameMaintainServerBotManaShield);
	registerMethod("Game", "clearServerBotWalkIntent", luaGameClearServerBotWalkIntent);
	registerMethod("Game", "trackServerBot", luaGameTrackServerBot);
	registerMethod("Game", "getServerBotCount", luaGameGetServerBotCount);
	registerMethod("Game", "getServerBotPvpChoices", luaGameGetServerBotPvpChoices);
	registerMethod("Game", "getServerBotCombatCounts", luaGameGetServerBotCombatCounts);
	registerMethod("Game", "countServerBotPlayerThreats", luaGameCountServerBotPlayerThreats);
	registerMethod("Game", "getServerBotMonsterTarget", luaGameGetServerBotMonsterTarget);
	registerMethod("Game", "isServerBotPlayerTarget", luaGameIsServerBotPlayerTarget);
	registerMethod("Game", "isServerBotMonsterTarget", luaGameIsServerBotMonsterTarget);
	registerMethod("Game", "isServerBotTargetOnCooldown", luaGameIsServerBotTargetOnCooldown);
	registerMethod("Game", "setServerBotTargetCooldown", luaGameSetServerBotTargetCooldown);
	registerMethod("Game", "clearServerBotTargetCooldowns", luaGameClearServerBotTargetCooldowns);
	registerMethod("Game", "createServerPlayer", luaGameCreateServerPlayer);
	registerMethod("Game", "createSoulPitMonster", luaGameCreateSoulPitMonster);
	registerMethod("Game", "configureSoulPit", luaGameConfigureSoulPit);
	registerMethod("Game", "exchangeSoulPitCore", [](lua_State* L) {
		auto* player = getPlayer(L, 1);
		auto* input = getItemUserdata<Item>(L, 2);
		auto* target = getItemUserdata<Item>(L, 3);
		pushBoolean(L, player && input && target &&
		    SoulPit::exchangeCore(*player, *input, *target, soulPitCoreIds(L, 4),
		                          getInteger<uint16_t>(L, 5, 0), getInteger<uint8_t>(L, 6, 0)));
		return 1;
	});
	registerMethod("Game", "dropSoulPitLoot", [](lua_State* L) {
		const auto* creature = getCreature(L, 1);
		const auto* monster = creature ? creature->getMonster() : nullptr;
		auto* item = getItemUserdata<Item>(L, 2);
		auto* corpse = item ? item->getContainer() : nullptr;
		if (monster && corpse) {
			SoulPit::dropLoot(*monster, *corpse, getInteger<uint16_t>(L, 3, 0), soulPitCoreIds(L, 4),
			                  getInteger<uint8_t>(L, 5), getInteger<uint8_t>(L, 6),
			                  getInteger<uint16_t>(L, 7), getInteger<uint8_t>(L, 8));
		}
		return 0;
	});
	registerMethod("Game", "startSoulPitEncounter", [](lua_State* L) {
		auto* player = getPlayer(L, 1);
		if (!player) {
			pushBoolean(L, false);
			return 1;
		}
		const auto name = getString(L, 2);
		const bool solo = getBoolean(L, 3);
		const auto core = getInteger<uint16_t>(L, 4, 0);
		const auto seals = getInteger<uint32_t>(L, 5, 0);
		const auto error = SoulPit::start(*player, name, solo, core, seals);
		pushBoolean(L, error.empty());
		pushString(L, error);
		return 2;
	});
	registerMethod("Game", "isSoulPitBoss", [](lua_State* L) {
		pushBoolean(L, SoulPit::isBoss(getInteger<uint32_t>(L, 1)));
		return 1;
	});
	registerMethod("Game", "getSoulPitRaceId", [](lua_State* L) {
		lua_pushinteger(L, SoulPit::raceId(g_monsters.getMonsterType(getString(L, 1))));
		return 1;
	});
	registerMethod("Game", "startDailyRottenBloodPortal", [](lua_State*) {
		RottenBlood::startDailyPortal();
		return 0;
	});
	registerMethod("Game", "isDailyRottenBloodOpen", [](lua_State* L) {
		pushBoolean(L, RottenBlood::entryOpen());
		return 1;
	});
	registerMethod("Game", "ownsDailyRottenBloodPortal", [](lua_State* L) {
		pushBoolean(L, RottenBlood::ownsPortal());
		return 1;
	});
	registerMethod("Game", "setDailyRottenBloodOpening", [](lua_State* L) {
		const auto duration = getInteger<int64_t>(L, 1);
		pushBoolean(L, duration >= 0 && duration <= 240 && RottenBlood::manualPortal(duration));
		return 1;
	});
	registerMethod("Game", "getRottenBloodDate", [](lua_State* L) {
		lua_pushinteger(L, lua_isnoneornil(L, 1) ? RottenBlood::dailyDate() : RottenBlood::dailyDate(getInteger<int64_t>(L, 1)));
		return 1;
	});
	registerMethod("Game", "handleRottenBloodBossTeleport", [](lua_State* L) {
		auto* player = getPlayer(L, 1);
		auto* item = getItemUserdata<Item>(L, 2);
		if (player && item) RottenBlood::onBossTeleport(*player, *item, getPosition(L, 3));
		return 0;
	});
	registerMethod("Game", "getRottenBloodArea", [](lua_State* L) {
		lua_pushinteger(L, static_cast<lua_Integer>(RottenBlood::areaAt(getPosition(L, 1))));
		return 1;
	});
	registerMethod("Game", "createNpc", luaGameCreateNpc);
	registerMethod("Game", "createTile", luaGameCreateTile);
	registerMethod("Game", "createMonsterType", luaGameCreateMonsterType);
	registerMethod("Game", "createNpcType", luaGameCreateNpcType);
	registerMethod("Game", "createBestiaryCharm", luaGameCreateBestiaryCharm);

	registerMethod("Game", "startRaid", luaGameStartRaid);

	registerMethod("Game", "sendAnimatedText", luaGameSendAnimatedText);
	registerMethod("Game", "formatValueK", luaGameFormatValueK);

	registerMethod("Game", "getClientVersion", luaGameGetClientVersion);

	registerMethod("Game", "reload", luaGameReload);

	registerMethod("Game", "getAccountStorageValue", luaGameGetAccountStorageValue);
	registerMethod("Game", "setAccountStorageValue", luaGameSetAccountStorageValue);
	registerMethod("Game", "saveAccountStorageValues", luaGameSaveAccountStorageValues);

	registerMethod("Game", "getWaypoints", luaGameGetWaypoints);
	registerMethod("Game", "getThingFromClientPos", luaGameGetThingFromClientPos);

	registerMethod("Game", "getStorageValue", luaGameGetGameStorageValue);
	registerMethod("Game", "setStorageValue", luaGameSetGameStorageValue);
	registerMethod("Game", "saveStorageValues", luaGameSaveGameStorageValues);

	registerMethod("Game", "registerInstanceArea", luaGameRegisterInstanceArea);
	registerMethod("Game", "unregisterInstanceArea", luaGameUnregisterInstanceArea);
	registerMethod("Game", "getInstanceArea", luaGameGetInstanceArea);

	registerMethod("Game", "getInfluencedCreatures", luaGameGetInfluencedCreatures);
	registerMethod("Game", "getFiendishCreatures", luaGameGetFiendishCreatures);
	registerMethod("Game", "getBoostedCreature", luaGameGetBoostedCreature);
	registerMethod("Game", "setBoostedCreature", luaGameSetBoostedCreature);
	registerMethod("Game", "getBoostedCreatures", luaGameGetBoostedCreatures);
	registerMethod("Game", "setBoostedCreatures", luaGameSetBoostedCreatures);
	registerMethod("Game", "publishBoostedBoss", luaGamePublishBoostedBoss);
	registerMethod("Game", "isBoostedCreature", luaGameIsBoostedCreature);

	// Spy system
	registerMethod("Game", "startSpy", luaGameStartSpy);
	registerMethod("Game", "stopSpy", luaGameStopSpy);
	registerMethod("Game", "spyInventory", luaGameSpyInventory);
	registerMethod("Game", "stopSpyInventory", luaGameStopSpyInventory);
}
