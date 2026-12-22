// SPDX-License-Identifier: GPL-2.0-only
#include "otpch.h"

#include "soul_pit.h"

#include "condition.h"
#include "storeinbox.h"
#include "configmanager.h"
#include "events.h"
#include "game.h"
#include "logger.h"
#include "luascript.h"
#include "scheduler.h"
#include "scriptmanager.h"
#include "tile.h"
#include "monster.h"
#include "monsters.h"
#include "player.h"
#include "tools.h"

extern Monsters g_monsters;
extern Game g_game;
extern LuaEnvironment g_luaEnvironment;

namespace SoulPit {
namespace {
std::unordered_map<std::string, uint16_t> raceAliases;
}

void registerRace(std::string_view name, uint16_t race)
{
	if (race != 0 && !name.empty()) {
		raceAliases.insert_or_assign(asLowerCaseString(std::string(name)), race);
	}
}

uint16_t raceId(const MonsterType* type)
{
	if (!type || type->raceId > UINT16_MAX) {
		return 0;
	}
	if (type->raceId) {
		return static_cast<uint16_t>(type->raceId);
	}
	if (const auto it = raceAliases.find(asLowerCaseString(type->name)); it != raceAliases.end()) {
		return it->second;
	}
	return 0;
}

bool hasMastery(const Player& player, uint16_t race)
{
	return race != 0 && player.getStorageValue(masteryStorageBase + race).value_or(0) > 0;
}

uint16_t masteryCount(Player& player)
{
	if (const auto count = player.getStorageValue(masteryStorageBase); count && *count >= 0) {
		return static_cast<uint16_t>(std::min<int64_t>(*count, UINT16_MAX));
	}
	uint16_t count = 0;
	for (const auto& [key, value] : player.getStorageMap()) {
		if (key > masteryStorageBase && key <= masteryStorageBase + UINT16_MAX && value > 0) {
			++count;
		}
	}
	player.setStorageValue(masteryStorageBase, count);
	return count;
}

uint16_t masteryRate(Player& player)
{
	const auto count = masteryCount(player);
	if (!count) {
		return 0;
	}
	using namespace ConfigManager;
	const auto maximum = std::clamp<int64_t>(getInteger(ANIMUS_MASTERY_MAXIMUM_BPS), 0, 10000);
	const auto initial = std::clamp<int64_t>(getInteger(ANIMUS_MASTERY_INITIAL_BPS), 0, maximum);
	const auto increase = std::clamp<int64_t>(getInteger(ANIMUS_MASTERY_INCREMENT_BPS), 0, maximum);
	const auto limit = std::clamp<int64_t>(getInteger(ANIMUS_MASTERY_CREATURE_LIMIT), 0, UINT16_MAX);
	return static_cast<uint16_t>(std::min(maximum, initial + std::min<int64_t>(limit, count) * increase));
}

uint16_t experienceBonus(Player& player, const Monster* monster)
{
	return monster && getBoolean(ConfigManager::SOULPIT_SYSTEM_ENABLED) && !monster->getSoulPit() &&
	               hasMastery(player, raceId(monster->getMonsterType()))
	           ? masteryRate(player)
	           : 0;
}

bool grantMastery(Player& player, std::string_view name)
{
	const auto race = raceId(g_monsters.getMonsterType(std::string(name)));
	if (!race || hasMastery(player, race)) {
		return false;
	}
	const auto count = masteryCount(player);
	player.setStorageValue(masteryStorageBase + race, 1);
	player.setStorageValue(masteryStorageBase, std::min<uint32_t>(uint32_t(count) + 1, UINT16_MAX));
	return true;
}
}

namespace SoulPit {
namespace {
using namespace std::chrono;
using Time = steady_clock::time_point;
enum class Phase { MovingTeam, Warning, Fighting, Won, Cleaning };
enum class Trait { Overpower, Enrage, Oppressor };
constexpr std::array traitNames{"overpower", "enrage", "opressor"};

struct Participant {
	uint32_t id{}, guid{};
	Position original, destination;
};

struct Spawn {
	Position position;
	uint8_t stack;
};

struct Encounter {
	uint64_t serial{};
	ArenaConfig settings;
	std::string monster;
	std::vector<Participant> participants;
	std::vector<Spawn> plan;
	std::unordered_set<uint32_t> monsters;
	Phase phase = Phase::MovingTeam;
	Trait trait = Trait::Overpower;
	Time started, deadline, due, waveStarted, nextCast;
	size_t wave = 0;
	uint32_t retries = 0, boss = 0;
	bool bossDefeated = false;
	uint32_t ownerId = 0, ownerGuid = 0, sealCost = 0;
	uint16_t coreId = 0;
};

std::optional<ArenaConfig> arenaConfig;
std::shared_ptr<Encounter> encounter;
uint64_t nextEncounter = 0;
uint64_t timerGeneration = 0;
uint32_t timerId = 0;

bool inside(const ArenaConfig& config, const Position& position)
{
	return position.z == config.from.z && position.x >= config.from.x && position.x <= config.to.x &&
	       position.y >= config.from.y && position.y <= config.to.y;
}

std::vector<std::shared_ptr<Player>> team(const Encounter& e)
{
	std::vector<std::shared_ptr<Player>> result;
	for (const auto& participant : e.participants) {
		if (auto player = g_game.getPlayerByID(participant.id);
		    player && player->getGUID() == participant.guid && player->getHealth() > 0 &&
		    player->getInstanceID() == 0 && inside(e.settings, player->getPosition())) {
			result.push_back(std::move(player));
		}
	}
	return result;
}

void tell(const Encounter& e, std::string_view message)
{
	for (const auto& player : team(e)) {
		player->sendTextMessage(MESSAGE_INFO_DESCR, message);
	}
}

void clearConditions(Player& player, const ArenaConfig& config)
{
	for (const auto type : {CONDITION_ROOTED, CONDITION_FEARED, CONDITION_POWERLESS, CONDITION_INTENSEHEX}) {
		if (const auto condition = player.getCondition(type, CONDITIONID_COMBAT, config.conditionSubId)) {
			player.removeCondition(condition, true);
		}
	}
}

bool teleport(Player& player, const Position& position)
{
	return g_game.internalTeleport(&player, position, false) == RETURNVALUE_NOERROR;
}

void obelisk(const ArenaConfig& config, bool occupied)
{
	if (auto* tile = g_game.map.getTile(config.obelisk)) {
		const auto current = occupied ? config.inactiveObelisk : config.activeObelisk;
		if (auto* item = g_game.findItemOfType(tile, current, false)) {
			g_game.transformItem(item, occupied ? config.activeObelisk : config.inactiveObelisk);
		}
	}
}

void run(uint64_t serial);
void publish(std::string_view table, std::string_view function, Player& player);

void disarm()
{
	++timerGeneration;
	if (timerId) {
		g_scheduler.stopEvent(std::exchange(timerId, 0));
	}
}

void arm(const Encounter& e)
{
	disarm();
	const auto now = steady_clock::now();
	const auto due = e.phase == Phase::Won || e.phase == Phase::Cleaning ? e.due : std::min(e.due, e.deadline);
	const auto delay = std::max<int64_t>(MIN_TASK_INTERVAL, ceil<milliseconds>(due - now).count());
	timerId = g_scheduler.addEvent(static_cast<uint32_t>(delay), [serial = e.serial, generation = timerGeneration] {
		if (generation == timerGeneration) {
			timerId = 0;
			run(serial);
		}
	});
}

void end(Encounter& e, std::string_view message = {})
{
	e.phase = Phase::Cleaning;
	disarm();
	bool retry = false;
	for (const auto& player : team(e)) {
		if (teleport(*player, e.settings.emergencyExit) || teleport(*player, e.settings.lobbyReturn)) {
			clearConditions(*player, e.settings);
			g_game.addMagicEffect(player->getPosition(), CONST_ME_TELEPORT);
			if (!message.empty()) {
				player->sendTextMessage(MESSAGE_INFO_DESCR, message);
			}
		} else {
			retry = true;
		}
	}
	// Detach tracked IDs first. Removal can dispatch additional lifecycle callbacks.
	for (const auto id : std::exchange(e.monsters, {})) {
		if (auto creature = g_game.getCreatureByIDShared(id)) {
			g_game.removeCreature(creature.get(), false);
		}
	}
	if (retry) {
		e.due = steady_clock::now() + seconds(1);
		arm(e);
		return;
	}
	obelisk(e.settings, false);
	encounter.reset();
}

bool available(const ArenaConfig& config, const Position& position)
{
	const auto* tile = g_game.map.getTile(position);
	if (!tile || tile->getTopCreature() || position == config.exit ||
	    tile->hasFlag(TILESTATE_PROTECTIONZONE | TILESTATE_TELEPORT | TILESTATE_FLOORCHANGE | TILESTATE_MAGICFIELD)) {
		return false;
	}
	const auto* ground = tile->getGround();
	if (!ground || ground->hasProperty(CONST_PROP_BLOCKSOLID)) {
		return false;
	}
	if (const auto* items = tile->getItemList()) {
		return std::none_of(items->begin(), items->end(), [](const auto& item) {
			return !item->getMagicField() && !item->isMoveable() && item->hasProperty(CONST_PROP_BLOCKSOLID);
		});
	}
	return true;
}

bool prepare(Encounter& e)
{
	e.plan.clear();
	std::vector<Position> candidates;
	for (uint32_t x = e.settings.from.x; x <= e.settings.to.x; ++x) {
		for (uint32_t y = e.settings.from.y; y <= e.settings.to.y; ++y) {
			const Position pos(static_cast<uint16_t>(x), static_cast<uint16_t>(y), e.settings.from.z);
			if (available(e.settings, pos)) {
				candidates.push_back(pos);
			}
		}
	}
	const auto& stacks = e.settings.waves[e.wave].stacks;
	if (candidates.size() < stacks.size()) {
		return false;
	}
	if (std::ranges::find(stacks, 40) != stacks.end()) {
		const auto distance = [&](const Position& pos) {
			const auto x = int64_t(pos.x) - e.settings.boss.x;
			const auto y = int64_t(pos.y) - e.settings.boss.y;
			return x * x + y * y;
		};
		const auto nearest = std::ranges::min_element(candidates, {}, distance);
		e.plan.push_back({*nearest, 40});
		candidates.erase(nearest);
	}
	for (const auto stack : stacks) {
		if (stack != 40) {
			const auto index = uniform_random(0, static_cast<int32_t>(candidates.size() - 1));
			e.plan.push_back({candidates[index], stack});
			candidates[index] = candidates.back();
			candidates.pop_back();
		}
	}
	for (const auto& entry : e.plan) {
		const auto effect = e.settings.effects[entry.stack];
		g_game.addMagicEffect(entry.position, effect ? effect : uint16_t{CONST_ME_TELEPORT});
	}
	e.phase = Phase::Warning;
	e.due = steady_clock::now() + milliseconds(e.settings.warnDelay);
	arm(e);
	return true;
}

void spawn(Encounter& e)
{
	for (const auto& entry : e.plan) {
		if (!available(e.settings, entry.position)) {
			if (e.retries++ >= e.settings.retries || !prepare(e)) {
				end(e, "The spawn area remained blocked. The encounter has ended.");
			}
			return;
		}
	}
	e.phase = Phase::Fighting;
	e.waveStarted = steady_clock::now();
	for (const auto& entry : e.plan) {
		std::shared_ptr<Monster> monster(Monster::createMonster(e.monster));
		if (!monster) {
			end(e, "The wave could not be spawned. The encounter has ended.");
			return;
		}
		monster->setSoulPitStack(entry.stack);
		if (!g_events->eventMonsterOnSpawn(monster.get(), entry.position, false, true) ||
		    !g_game.placeCreature(monster.get(), entry.position, false, false, CONST_ME_NONE)) {
			end(e, "The wave could not be spawned. The encounter has ended.");
			return;
		}
		e.monsters.insert(monster->getID());
		if (entry.stack == 40) {
			e.boss = monster->getID();
			e.nextCast = Time{};
		}
	}
	if (e.coreId || e.sealCost) {
		const auto owner = g_game.getPlayerByID(e.ownerId);
		if (!owner || owner->getGUID() != e.ownerGuid || !inside(e.settings, owner->getPosition()) ||
		    (e.coreId && !owner->removeItemOfType(e.coreId, 1, -1)) ||
		    (e.sealCost && !owner->removeSoulsealsPoints(e.sealCost))) {
			end(e, "The entry requirement could not be consumed. The encounter has ended.");
			return;
		}
		const bool spentSeals = e.sealCost != 0;
		e.coreId = 0;
		e.sealCost = 0;
		if (spentSeals) publish("_TASK_BOARD_SOULSEAL_MODULE", "publishSpentBalance", *owner);
	}
	tell(e, fmt::format("Soulpit: wave {} of {}. Creature: {}.", e.wave + 1, e.settings.waves.size(), e.monster));
	e.due = e.deadline;
	arm(e);
}

void run(uint64_t serial)
{
	const auto current = encounter;
	if (!current || current->serial != serial) return;
	auto& e = *current;
	const auto now = steady_clock::now();
	if (e.phase == Phase::Won || e.phase == Phase::Cleaning || team(e).empty()) {
		end(e);
		return;
	}
	if (now >= e.deadline) {
		end(e, "The Soulpit time limit expired.");
		return;
	}
	if (e.phase == Phase::Warning) {
		spawn(e);
	} else if (e.phase == Phase::Fighting && e.monsters.empty()) {
		if (e.wave + 1 >= e.settings.waves.size()) {
			end(e, "The final creature was not defeated.");
		} else {
			++e.wave;
			e.retries = 0;
			if (!prepare(e)) {
				end(e, "The next wave could not be scheduled.");
			}
		}
	}
}

// The Cyclopedia owns the negotiated CYC1 session and formats its existing response.
void publish(std::string_view table, std::string_view function, Player& player)
{
	auto* state = g_luaEnvironment.getLuaState();
	if (!state) return;
	const auto top = lua_gettop(state);
	lua_getglobal(state, table.data());
	if (lua_istable(state, -1)) {
		lua_getfield(state, -1, function.data());
		if (lua_isfunction(state, -1)) {
			Lua::pushUserdata<Player>(state, &player);
			Lua::setMetatable(state, -1, "Player");
			if (lua_pcall(state, 1, 0, 0) != LUA_OK) {
				LOG_ERROR("[Soul Pit] Failed to deliver {}: {}", function, Lua::getString(state, -1));
			}
		}
	}
	lua_settop(state, top);
}

void finishWave(Encounter& e)
{
	if (!e.monsters.empty() || e.phase != Phase::Fighting) return;
	if (e.wave + 1 == e.settings.waves.size() && e.bossDefeated) {
		e.phase = Phase::Won;
		for (const auto& player : team(e)) {
			clearConditions(*player, e.settings);
			if (grantMastery(*player, e.monster)) {
				player->sendTextMessage(MESSAGE_EVENT_ADVANCE,
				    fmt::format("Animus Mastery unlocked for {}. Experience bonus: {:.2f}%.",
				                e.monster, masteryRate(*player) / 100.0));
				publish("CustomBestiary", "sendAnimusMastery", *player);
			}
		}
		e.due = steady_clock::now() + milliseconds(e.settings.victoryDelay);
	} else {
		const auto now = steady_clock::now();
		const auto cadence = milliseconds(e.settings.checkDelay);
		const auto elapsed = duration_cast<milliseconds>(now - e.started);
		e.due = now + cadence - elapsed % cadence;
	}
	arm(e);
}

void departure(Encounter& e)
{
	if ((e.phase == Phase::Warning || e.phase == Phase::Fighting) && team(e).empty()) {
		e.due = steady_clock::now();
		arm(e);
	}
}
}

bool configure(ArenaConfig config)
{
	if (config.from.z != config.to.z || config.from.x > config.to.x || config.from.y > config.to.y ||
	    uint64_t(config.to.x - config.from.x + 1) * (config.to.y - config.from.y + 1) > 4096 ||
	    config.entrance.empty() || config.entrance.size() > 20 || !config.maximumPlayers ||
	    config.maximumPlayers > config.entrance.size() || config.waves.empty() || config.waves.size() > 20 ||
	    !config.timeout || !config.warnDelay || !config.checkDelay || !config.oppressorInterval ||
	    config.retries > 10 || config.damageReduction > 100 || config.overpowerChance > 100 ||
	    config.overpowerPercent > 1000 || config.rootFear > 100 || config.powerless > 100 || config.intenseHex > 100 ||
	    !inside(config, config.arrival) || !inside(config, config.boss)) {
		return false;
	}
	for (size_t i = 0; i < config.waves.size(); ++i) {
		const auto& stacks = config.waves[i].stacks;
		const auto bosses = std::ranges::count(stacks, 40);
		if (stacks.empty() || stacks.size() > 100 || bosses != (i + 1 == config.waves.size() ? 1 : 0) ||
		    std::ranges::any_of(stacks, [](uint8_t stack) { return !stack || stack > 40; })) {
			return false;
		}
	}
	arenaConfig = std::move(config);
	return true;
}

std::string start(Player& player, std::string name, bool solo, uint16_t coreId, uint32_t sealCost)
{
	if (!arenaConfig || !getBoolean(ConfigManager::SOULPIT_SYSTEM_ENABLED)) return "O Soul Pit ainda não está disponível.";
	if (encounter) return "Já há uma equipe no Soul Pit. Aguarde a liberação da arena.";
	if (player.getInstanceID()) return "Leave your current instance before entering the Soulpit.";
	if (!raceId(g_monsters.getMonsterType(name))) return "Esta criatura não tem um identificador válido para receber a recompensa do Soul Pit.";
	const auto& config = *arenaConfig;
	for (uint32_t x = config.from.x; x <= config.to.x; ++x) {
		for (uint32_t y = config.from.y; y <= config.to.y; ++y) {
			auto* tile = g_game.map.getTile(static_cast<uint16_t>(x), static_cast<uint16_t>(y), config.from.z);
			if (tile && tile->getTopCreature()) return "A arena esta ocupada.";
		}
	}

	std::vector<std::shared_ptr<Player>> entrants;
	if (solo) {
		if (auto owner = g_game.getPlayerByID(player.getID())) entrants.push_back(std::move(owner));
	} else {
		for (const auto& position : config.entrance) {
			const auto* tile = g_game.map.getTile(position);
			auto* creature = tile ? tile->getTopCreature() : nullptr;
			if (creature && creature->getPlayer() && !creature->getInstanceID()) {
				if (auto entrant = g_game.getPlayerByID(creature->getID())) {
					entrants.push_back(std::move(entrant));
				}
			}
		}
	}
	if (std::ranges::none_of(entrants, [&](const auto& entrant) { return entrant.get() == &player; })) {
		return "Fique com seu time nos cinco pisos de entrada, em frente ao obelisco.";
	}
	if (entrants.size() > config.maximumPlayers) return "Too many participants.";

	auto candidate = std::make_shared<Encounter>();
	auto& e = *candidate;
	e.serial = ++nextEncounter;
	e.settings = config;
	e.monster = std::move(name);
	e.trait = static_cast<Trait>(uniform_random(0, 2));
	e.ownerId = player.getID();
	e.ownerGuid = player.getGUID();
	e.coreId = coreId;
	e.sealCost = sealCost;
	for (const auto& entrant : entrants) {
		if (entrant->getLevel() < config.requiredLevel && entrant->getAccountType() < ACCOUNT_TYPE_GAMEMASTER) {
			return fmt::format("Participants must be level {} or higher.", config.requiredLevel);
		}
		auto destination = config.arrival;
		destination.x += e.participants.size();
		const auto* tile = g_game.map.getTile(destination);
		if (!tile || !tile->getGround() || tile->getTopCreature() ||
		    tile->queryAdd(0, *entrant, 1, 0) != RETURNVALUE_NOERROR) {
			return "Um destino de entrada esta bloqueado. Nenhum recurso foi consumido.";
		}
		e.participants.push_back({entrant->getID(), entrant->getGUID(), entrant->getPosition(), destination});
	}
	encounter = candidate;
	for (size_t i = 0; i < entrants.size(); ++i) {
		if (!teleport(*entrants[i], e.participants[i].destination)) {
			for (size_t j = 0; j < i; ++j) {
				teleport(*entrants[j], e.participants[j].original);
			}
			end(e);
			return "Não foi possível teletransportar toda a equipe.";
		}
		g_game.addMagicEffect(e.participants[i].destination, CONST_ME_TELEPORT);
	}
	e.started = steady_clock::now();
	e.deadline = e.started + milliseconds(config.timeout);
	if (!prepare(e)) {
		end(e);
		return "No room to spawn the first wave.";
	}
	obelisk(config, true);
	tell(e, fmt::format("Defeat the final creature within {} seconds. Boss ability: {}.",
	                   config.timeout / 1000, traitNames[static_cast<size_t>(e.trait)]));
	return {};
}

bool isBoss(uint32_t id)
{
	return encounter && encounter->phase == Phase::Fighting && encounter->boss != 0 && encounter->boss == id;
}

void onDeath(Creature& creature)
{
	if (const auto current = encounter; current && current->phase == Phase::Fighting) {
		if (current->monsters.erase(creature.getID())) {
			if (creature.getID() == current->boss) current->bossDefeated = true;
			finishWave(*current);
		} else if (creature.getPlayer()) {
			departure(*current);
		}
	}
}

void onRemoved(uint32_t id)
{
	if (const auto current = encounter; current && current->phase != Phase::Cleaning) {
		if (current->monsters.erase(id)) {
			finishWave(*current);
		} else if (std::ranges::any_of(current->participants, [id](const auto& p) { return p.id == id; })) {
			departure(*current);
		}
	}
}

void onLogin(Player& player)
{
	if (arenaConfig && inside(*arenaConfig, player.getPosition())) {
		teleport(player, arenaConfig->emergencyExit);
		clearConditions(player, *arenaConfig);
	}
}

void onPositionChange(Player& player)
{
	if (const auto current = encounter; current && !inside(current->settings, player.getPosition()) &&
	    std::ranges::any_of(current->participants, [&](const auto& entry) { return entry.id == player.getID(); })) {
		clearConditions(player, current->settings);
		departure(*current);
	}
}

namespace {
double enrageFactor(const Encounter& e, const Creature& monster)
{
	if (e.boss != monster.getID() || e.trait != Trait::Enrage) return 1.0;
	const double health = double(monster.getHealth()) / std::max(1, monster.getMaxHealth());
	for (const auto& [threshold, factor] : e.settings.enrage) {
		if (health <= threshold) return factor;
	}
	return 1.0;
}

constexpr std::array<std::string_view, 15> roots{
    "000000010000000", "000001111100000", "000011111110000", "000111111111000",
    "001111111111100", "011111000111110", "011110000011110", "111110000011111",
    "011110000011110", "011111000111110", "001111111011100", "000111011111000",
    "000011011110000", "000001111100000", "000000010000000"};
constexpr std::array<std::string_view, 5> fear{"01110", "11111", "11011", "11111", "01110"};

template <size_t Size>
bool inMask(const std::array<std::string_view, Size>& mask, const Position& center, const Position& pos)
{
	const auto offset = static_cast<int>(Size / 2);
	const auto x = int(pos.x) - center.x + offset;
	const auto y = int(pos.y) - center.y + offset;
	return center.z == pos.z && x >= 0 && y >= 0 && x < int(Size) && y < int(Size) && mask[y][x] == '1';
}

void inflict(const ArenaConfig& config, Player& player, ConditionType_t type, uint16_t effect)
{
	if (auto condition = Condition::createCondition(CONDITIONID_COMBAT, type, config.conditionDuration, 0, false,
	                                               config.conditionSubId)) {
		if (type == CONDITION_INTENSEHEX) {
			condition->setParam(CONDITION_PARAM_BUFF_DAMAGEDEALT, 50);
			condition->setParam(CONDITION_PARAM_BUFF_HEALINGRECEIVED, 50);
		}
		player.addCondition(std::move(condition));
		g_game.addMagicEffect(player.getPosition(), effect);
	}
}
}

void onMonsterThink(Monster& monster)
{
	const auto current = encounter;
	if (!current || !isBoss(monster.getID()) || current->trait != Trait::Oppressor) return;
	const auto now = steady_clock::now();
	if (now < current->nextCast) return;
	const auto& config = current->settings;
	current->nextCast = now + milliseconds(config.oppressorInterval);
	if (uniform_random(1, 100) <= static_cast<int32_t>(config.rootFear)) {
		for (const auto& player : team(*current)) {
			if (inMask(roots, monster.getPosition(), player->getPosition())) inflict(config, *player, CONDITION_ROOTED, CONST_ME_ROOTS);
			if (inMask(fear, monster.getPosition(), player->getPosition())) inflict(config, *player, CONDITION_FEARED, CONST_ME_BLUE_GHOST);
		}
	}
	const auto target = monster.getAttackedCreatureShared();
	if (auto* player = target ? target->getPlayer() : nullptr; player && inside(config, player->getPosition())) {
		if (uniform_random(1, 100) <= static_cast<int32_t>(config.powerless)) inflict(config, *player, CONDITION_POWERLESS, CONST_ME_EXPLOSIONHIT);
		if (uniform_random(1, 100) <= static_cast<int32_t>(config.intenseHex)) inflict(config, *player, CONDITION_INTENSEHEX, CONST_ME_STUN);
	}
}

void modifyDamage(Creature* attacker, Creature& target, CombatDamage& damage)
{
	const auto current = encounter;
	if (!current || current->phase != Phase::Fighting || damage.primary.type == COMBAT_HEALING) return;
	const auto& e = *current;
	double multiplier = 1;
	if (target.getMonster() && e.monsters.contains(target.getID())) {
		multiplier = enrageFactor(e, target);
		const auto duration = e.settings.waves[e.wave].resilienceMs;
		const auto elapsed = duration_cast<milliseconds>(steady_clock::now() - e.waveStarted).count();
		if (elapsed < duration) multiplier *= 1 - e.settings.damageReduction / 100.0 * (1 - double(elapsed) / duration);
	} else if (target.getPlayer() && attacker && attacker->getID() == e.boss) {
		multiplier = 2 - enrageFactor(e, *attacker);
		if (e.trait == Trait::Overpower && uniform_random(1, 100) <= static_cast<int32_t>(e.settings.overpowerChance)) {
			multiplier *= e.settings.overpowerPercent / 100.0;
			g_game.addMagicEffect(target.getPosition(), CONST_ME_EXPLOSIONHIT);
		}
	}
	const auto scale = [&](int32_t value) {
		return static_cast<int32_t>(std::clamp(std::floor(value * multiplier), double(INT32_MIN), double(INT32_MAX)));
	};
	if (multiplier != 1) {
		damage.primary.value = scale(damage.primary.value);
		if (damage.secondary.type != COMBAT_HEALING) damage.secondary.value = scale(damage.secondary.value);
	}
}
}


namespace SoulPit {
bool exchangeCore(Player& player, Item& input, Item& target, std::span<const uint16_t> candidates,
                  uint16_t special, uint8_t specialChance)
{
	if (&input == &target || input.getTopParent() != &player || target.getTopParent() != &player) return false;
	const auto inputRef = g_game.getItemSharedRef(&input);
	const auto targetRef = g_game.getItemSharedRef(&target);
	if (!inputRef || !targetRef) return false;
	const bool bonus = special && uniform_random(1, 100) <= specialChance;
	if (!bonus && candidates.empty()) {
		player.sendCancelMessage("No Soul Core is available at that difficulty.");
		return true;
	}
	const uint16_t result = bonus ? special : candidates[uniform_random(0, static_cast<int32_t>(candidates.size() - 1))];
	const auto inputId = input.getID();
	const bool replaceTarget = !bonus && target.getID() != result;
	const bool deliverResult = bonus || replaceTarget;
	if (deliverResult) {
		const auto reward = Item::CreateItem(result, 1);
		if (!reward || g_game.internalPlayerAddItem(&player, reward.get(), false) != RETURNVALUE_NOERROR) {
			player.sendCancelMessage("Make room in your inventory for the new Soul Core.");
			return true;
		}
	}
	if (g_game.internalRemoveItem(&input, 1) != RETURNVALUE_NOERROR) {
		if (deliverResult) player.removeItemOfType(result, 1, -1);
		return true;
	}
	if (replaceTarget && g_game.internalRemoveItem(&target, 1) != RETURNVALUE_NOERROR) {
		player.removeItemOfType(result, 1, -1);
		if (const auto refund = Item::CreateItem(inputId, 1)) {
			if (g_game.internalPlayerAddItem(&player, refund.get(), false) != RETURNVALUE_NOERROR) {
				if (auto* inbox = player.getStoreInbox()) g_game.internalAddItem(inbox, refund.get(), INDEX_WHEREEVER, FLAG_NOLIMIT);
			}
		}
		return true;
	}
	g_game.addMagicEffect(player.getPosition(), CONST_ME_MAGIC_BLUE, player.getInstanceID());
	player.sendTextMessage(MESSAGE_EVENT_ADVANCE, fmt::format("You received a {}.", Item::items[result].name));
	return true;
}

void dropLoot(const Monster& monster, Container& corpse, uint16_t own, std::span<const uint16_t> candidates,
              uint8_t coreChance, uint8_t ownChance, uint16_t prism, uint8_t prismChance)
{
	if (!monster.isFiendish() || monster.getSoulPit() || getInteger(ConfigManager::RATE_LOOT) == 0) return;
	const auto player = g_game.getPlayerByID(corpse.getCorpseOwner());
	if (!player || (getBoolean(ConfigManager::STAMINA_SYSTEM) && player->getStaminaMinutes() <= 840)) return;
	const auto add = [&](uint16_t id) {
		if (id) {
			if (const auto item = Item::CreateItem(id, 1)) g_game.internalAddItem(&corpse, item.get());
		}
	};
	if (uniform_random(1, 100) <= coreChance) {
		if (uniform_random(1, 100) <= ownChance) {
			add(own);
		} else if (!candidates.empty()) {
			add(candidates[uniform_random(0, static_cast<int32_t>(candidates.size() - 1))]);
		}
	}
	if (uniform_random(1, 100) <= prismChance) add(prism);
}
}
