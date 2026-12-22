// SPDX-License-Identifier: GPL-2.0-only
#include "otpch.h"

#include "rotten_blood.h"

#include "combat.h"
#include "condition.h"
#include "game.h"
#include "luascript.h"
#include "monster.h"
#include "kv/kv.h"
#include "party.h"
#include "player.h"
#include "scheduler.h"
#include "teleport.h"

extern LuaEnvironment g_luaEnvironment;

namespace RottenBlood {
namespace {
using namespace std::chrono;
using Clock = steady_clock;

constexpr uint32_t putrefactoryStorage = 930010;
constexpr std::array<std::string_view, 5> counters{"", "upperLeftCount", "darklightCount", "gloomCount", ""};
constexpr std::array<std::string_view, 5> lastUpdates{"", "lastUpperLeftUpdate", "lastDarklightUpdate", "lastGloomUpdate", ""};

struct Progress {
	std::shared_ptr<KV> kv;
	Area area = Area::None;
	int32_t day = 0;
	std::array<int32_t, 5> charges{};
	int32_t redCross = 0;
	Clock::time_point nextCharge, nextRedCross;
};

std::unordered_map<uint32_t, std::shared_ptr<Progress>> active;
uint32_t timer = 0;
Clock::time_point timerDue = Clock::time_point::max();

bool within(const Position& pos, uint16_t x1, uint16_t y1, uint16_t x2, uint16_t y2)
{
	return pos.x >= x1 && pos.x <= x2 && pos.y >= y1 && pos.y <= y2;
}

int32_t calendarDay()
{
	return dailyDate(std::time(nullptr));
}

int32_t read(KV& kv, std::string_view key)
{
	if (const auto value = kv.get(std::string(key))) {
		return value->get<IntType>();
	}
	return 0;
}

std::shared_ptr<KV> scope(const Player& player, const std::string& name)
{
	return KVStore::getInstance().scoped("player")->scoped(std::to_string(player.getGUID()))->scoped(name);
}

void loadProgress(Player& player, Progress& progress, int32_t day)
{
	progress.day = day;
	auto& kv = *progress.kv;
	if (read(kv, "counterDate") != day) {
		kv.set("counterDate", day);
		for (size_t i = 1; i < 4; ++i) {
			kv.set(std::string(counters[i]), 0);
			kv.remove(std::string(lastUpdates[i]));
		}
		kv.set("lowerLeftCount", 0);
		kv.remove("lastLowerLeftUpdate");
	}
	for (size_t i = 1; i < 4; ++i) {
		progress.charges[i] = std::clamp(read(kv, counters[i]), 0, 100);
	}
	progress.redCross = std::clamp(read(kv, "lowerLeftCount"), 0, 110);
	if (progress.area == Area::Putrefactory || progress.area == Area::IchgahalLever) {
		if (read(kv, "putrefactoryDate") != day) {
			kv.set("putrefactoryDate", day);
			player.setStorageValue(putrefactoryStorage, 0);
		}
		progress.charges[4] = static_cast<int32_t>(std::clamp<int64_t>(
		    player.getStorageValue(putrefactoryStorage).value_or(0), 0, 100));
	}
}

bool arrowArea(Area area)
{
	return area == Area::Jaded || area == Area::Darklight || area == Area::Gloom;
}

void syncIcons(Player& player, const Progress& progress)
{
	const auto area = progress.area;
	if (arrowArea(area)) {
		const auto count = progress.charges[static_cast<size_t>(area)];
		if (count > 0 || area != Area::Jaded) {
			player.setIcon("rotten-area", CreatureIcon(CreatureIconQuests_ArrowUp, count));
		} else {
			player.removeIcon("rotten-area");
		}
	} else {
		player.removeIcon("rotten-area");
	}
	if (area == Area::Gloom) {
		player.setIcon("white-cross", CreatureIcon(CreatureIconQuests_RedCross, progress.redCross));
	} else {
		player.removeIcon("white-cross");
	}
	if ((area == Area::Putrefactory || area == Area::IchgahalLever) && progress.charges[4] > 0) {
		player.setIcon("putrefactory-task-x", CreatureIcon(CreatureIconQuests_WhiteCross, progress.charges[4]));
	} else {
		player.removeIcon("putrefactory-task-x");
	}
}

int32_t individualTaint(const Player& player)
{
	return static_cast<int32_t>(player.getBakragoreIcon());
}

void tick();
void cancelCombat(uint32_t id);
uint64_t timerGeneration = 0;

void schedule()
{
	auto due = Clock::time_point::max();
	for (const auto& [id, state] : active) {
		(void)id;
		due = std::min({due, state->nextCharge, state->nextRedCross});
	}
	if (timer && due == timerDue) {
		return;
	}
	if (timer) {
		g_scheduler.stopEvent(timer);
		timer = 0;
	}
	timerDue = due;
	const auto generation = ++timerGeneration;
	if (due != Clock::time_point::max()) {
		const auto delay = std::max<int64_t>(MIN_TASK_INTERVAL, ceil<milliseconds>(due - Clock::now()).count());
		timer = g_scheduler.addEvent(static_cast<uint32_t>(delay), [generation] {
			if (generation == timerGeneration) tick();
		});
	}
}

void grant(Player& player, Progress& progress, uint16_t amount)
{
	const auto index = static_cast<size_t>(progress.area);
	auto& count = progress.charges[index];
	const auto next = std::min<int32_t>(100, count + amount);
	if (next == count) {
		return;
	}
	count = next;
	if (progress.area == Area::Putrefactory) {
		player.setStorageValue(putrefactoryStorage, count);
	} else {
		progress.kv->set(std::string(counters[index]), count);
	}
}

void tick()
{
	timer = 0;
	timerDue = Clock::time_point::max();
	const auto now = Clock::now();
	const auto today = calendarDay();
	std::vector<uint32_t> penalties;
	std::vector<uint32_t> due;
	for (const auto& [id, state] : active) {
		if (std::min(state->nextCharge, state->nextRedCross) <= now) due.push_back(id);
	}
	for (const auto id : due) {
		const auto it = active.find(id);
		if (it == active.end()) continue;
		const auto progress = it->second;
		const auto player = g_game.getPlayerByID(id);
		if (!player || player->isRemoved()) {
			active.erase(id);
			continue;
		}
		auto& state = *progress;
		if (state.day != today) {
			loadProgress(*player, state, today);
		}
		if (state.nextCharge <= now) {
			const auto index = static_cast<size_t>(state.area);
			if (state.area != Area::Putrefactory) {
				state.kv->set(std::string(lastUpdates[index]), static_cast<int32_t>(std::time(nullptr)));
			}
			state.nextCharge = now + seconds(state.area == Area::Putrefactory ? 20 : 30);
			grant(*player, state, 1);
		}
		if (state.nextRedCross <= now) {
			state.nextRedCross = now + seconds(1);
			if (++state.redCross == 111) {
				state.redCross = 0;
				penalties.push_back(player->getID());
			}
			state.kv->set("lowerLeftCount", state.redCross);
			state.kv->set("lastLowerLeftUpdate", static_cast<int32_t>(std::time(nullptr)));
		}
		if (const auto owner = active.find(id); owner != active.end() && owner->second == progress) {
			syncIcons(*player, state);
		}
	}
	// Combat can remove or move a participant through a callback.
	for (const auto id : penalties) {
		if (const auto player = g_game.getPlayerByID(id); player && player->getHealth() > 0 && areaAt(player->getPosition()) == Area::Gloom) {
			CombatParams params;
			params.combatType = COMBAT_ENERGYDAMAGE;
			params.impactEffect = CONST_ME_ENERGYHIT;
			CombatDamage damage;
			damage.origin = ORIGIN_SPELL;
			damage.primary.type = COMBAT_ENERGYDAMAGE;
			damage.primary.value = -uniform_random(1300, 1500);
			Combat::doTargetCombat(nullptr, player.get(), damage, params);
		}
	}
	schedule();
}
}

Area areaAt(const Position& pos)
{
	if (pos.z < 13 || pos.z > 15) {
		return Area::None;
	}
	if (within(pos, 33800, pos.z == 13 ? 31651 : 31653, 33941, 31771)) return Area::Jaded;
	if (within(pos, 33990, 31809, 34135, 31931)) return Area::Darklight;
	if (within(pos, 33800, 31809, 33937, 31931)) return Area::Gloom;
	if (within(pos, 34002, 31658, 34115, 31770)) return Area::Putrefactory;
	if (pos.z == 15 && within(pos, 32969, 32328, 32983, 32338)) return Area::IchgahalLever;
	return Area::None;
}

namespace {
void applyHazard(Player& player, int32_t taint)
{
	if (!active.contains(player.getID()) || areaAt(player.getPosition()) == Area::IchgahalLever) {
		player.removeIcon("rotten-hazard");
		return;
	}
	const auto count = taint >= 6 ? taint - 5 : taint;
	if (taint != 5 && count >= 1 && count <= 4) {
		player.setIcon("rotten-hazard", CreatureIcon(CreatureIconQuests_Hazard, count));
	} else {
		player.removeIcon("rotten-hazard");
	}
}

int32_t partyMinimum(const Party& party)
{
	const auto leader = party.getLeader();
	auto minimum = leader ? individualTaint(*leader) : 0;
	for (const auto& entry : party.getMembers()) {
		if (minimum == 0) break;
		if (const auto member = entry.lock()) minimum = std::min(minimum, individualTaint(*member));
	}
	return minimum;
}

void refreshParty(const Party& party)
{
	const auto minimum = partyMinimum(party);
	if (const auto leader = party.getLeader(); leader && active.contains(leader->getID())) {
		applyHazard(*leader, minimum);
	}
	for (const auto& entry : party.getMembers()) {
		if (const auto member = entry.lock(); member && active.contains(member->getID())) {
			applyHazard(*member, minimum);
		}
	}
}
}

void refreshHazard(Player& player)
{
	const auto* party = player.getParty();
	applyHazard(player, party ? partyMinimum(*party) : individualTaint(player));
}

void taintChanged(Player& player)
{
	if (active.empty()) return;
	if (const auto* party = player.getParty()) {
		refreshParty(*party);
	} else if (active.contains(player.getID())) {
		refreshHazard(player);
	}
}

void partyChanged(Player& player, std::weak_ptr<Party> previous)
{
	if (active.empty() || !player.getID()) return;
	const auto weak = std::weak_ptr<Player>(g_game.getPlayerByID(player.getID()));
	g_dispatcher.addTask([weak, previous] {
		if (const auto old = previous.lock()) refreshParty(*old);
		if (const auto changed = weak.lock(); changed && !changed->isRemoved()) taintChanged(*changed);
	});
}

void positionChanged(Player& player)
{
	if (player.isRemoved() || player.isServerControlled()) {
		return;
	}
	const auto area = areaAt(player.getPosition());
	const auto id = player.getID();
	auto it = active.find(id);
	if (it == active.end() && area == Area::None) {
		return;
	}
	if (it != active.end() && it->second->area == area) {
		return;
	}
	if (area == Area::None) {
		active.erase(id);
		schedule();
		player.removeIcon("rotten-area");
		player.removeIcon("white-cross");
		player.removeIcon("putrefactory-task-x");
		player.removeIcon("rotten-hazard");
		return;
	}
	const auto progress = std::make_shared<Progress>();
	auto& state = *progress;
	state.kv = it != active.end() ? it->second->kv : scope(player, "rotten-blood-area-icons");
	active.insert_or_assign(id, progress);
	state.area = area;
	state.nextCharge = state.nextRedCross = Clock::time_point::max();
	loadProgress(player, state, calendarDay());
	const auto now = Clock::now();
	const auto wall = std::time(nullptr);
	const auto waitFor = [&](std::string_view key, int32_t period) {
		return seconds(std::clamp<int64_t>(read(*state.kv, key) + int64_t{period} - wall, 0, period));
	};
	state.nextCharge = Clock::time_point::max();
	if (arrowArea(area)) {
		state.nextCharge = now + waitFor(lastUpdates[static_cast<size_t>(area)], 30);
	} else if (area == Area::Putrefactory) {
		state.nextCharge = now + seconds(20);
	}
	state.nextRedCross = area == Area::Gloom ? now + waitFor("lastLowerLeftUpdate", 1) : Clock::time_point::max();
	if (const auto owner = active.find(id); owner != active.end() && owner->second == progress) {
		refreshHazard(player);
		syncIcons(player, state);
	}
	schedule();
}

void removed(uint32_t playerId)
{
	cancelCombat(playerId);
	if (active.erase(playerId)) {
		schedule();
	}
}

bool addCharges(Player& player, Area area, uint16_t amount)
{
	if (area != areaAt(player.getPosition()) || (!arrowArea(area) && area != Area::Putrefactory) || !amount) {
		return false;
	}
	positionChanged(player);
	const auto it = active.find(player.getID());
	if (it == active.end()) {
		return false;
	}
	const auto progress = it->second;
	auto& state = *progress;
	const auto today = calendarDay();
	if (state.day != today) loadProgress(player, state, today);
	const auto index = static_cast<size_t>(area);
	const auto previous = state.charges[index];
	grant(player, state, amount);
	if (const auto owner = active.find(player.getID()); owner != active.end() && owner->second == progress) {
		syncIcons(player, state);
	}
	return state.charges[index] != previous;
}
}

namespace RottenBlood {
namespace {
struct CombatState {
	Clock::time_point summonReady{}, swapReady{}, rootReady{};
	uint32_t swapEvent{}, rootEvent{};
};
std::unordered_map<uint32_t, CombatState> combatStates;

bool combatArea(const Position& pos)
{
	return (pos.z == 14 || pos.z == 15) && within(pos, 33800, 31653, 34137, 31932);
}

uint16_t hazard(const Player& player)
{
	const auto icon = player.getIcon("rotten-hazard");
	return icon.category == CreatureIconCategory_Quests && icon.serialize() == CreatureIconQuests_Hazard ? icon.count : 0;
}

void damageNotice(Player& player, int32_t lost, int32_t current)
{
	auto* state = g_luaEnvironment.getLuaState();
	if (!state) return;
	const auto top = lua_gettop(state);
	lua_getglobal(state, "RottenBloodLocale");
	if (lua_istable(state, -1)) {
		lua_getfield(state, -1, "text");
		if (lua_isfunction(state, -1)) {
			Lua::pushUserdata<Player>(state, &player);
			Lua::setMetatable(state, -1, "Player");
			lua_pushliteral(state, "bakragoreDeath");
			lua_pushinteger(state, lost);
			lua_pushinteger(state, current);
			if (lua_pcall(state, 4, 1, 0) == LUA_OK) {
				player.sendTextMessage(MESSAGE_EVENT_ADVANCE, Lua::getString(state, -1));
			}
		}
	}
	lua_settop(state, top);
}

bool monsterCountsFor(const std::string& name, Area area)
{
	using namespace std::literals;
	switch (area) {
		case Area::Jaded: {
			constexpr std::array names{"sopping corpus"sv, "oozing corpus"sv, "mycobiontic beetle"sv, "bloated man-maggot"sv};
			return std::ranges::find(names, name) != names.end();
		}
		case Area::Darklight: {
			constexpr std::array names{"walking pillar"sv, "wandering pillar"sv, "darklight matter"sv, "darklight source"sv,
			                           "darklight striker"sv, "darklight emitter"sv, "darklight construct"sv};
			return std::ranges::find(names, name) != names.end();
		}
		case Area::Gloom:
			return name == "converter" || name == "walking pillar" || name == "wandering pillar";
		case Area::Putrefactory: {
			constexpr std::array names{"oozing carcass"sv, "sopping carcass"sv, "rotten man-maggot"sv, "meandering mushroom"sv};
			return std::ranges::find(names, name) != names.end();
		}
		default:
			return false;
	}
}

Player* resolvePlayer(const std::shared_ptr<Creature>& attacker, std::shared_ptr<Creature>& master)
{
	if (!attacker) return nullptr;
	if (auto* player = attacker->getPlayer()) return player;
	master = attacker->getMasterShared();
	return master ? master->getPlayer() : nullptr;
}

void cancelCombat(uint32_t id)
{
	if (const auto state = combatStates.find(id); state != combatStates.end()) {
		if (state->second.swapEvent) g_scheduler.stopEvent(state->second.swapEvent);
		if (state->second.rootEvent) g_scheduler.stopEvent(state->second.rootEvent);
		combatStates.erase(state);
	}
}
}

int32_t taintLevel(const Player& player)
{
	return individualTaint(player);
}

void onLogin(Player& player)
{
	const auto persisted = read(*scope(player, "rotten-blood-quest"), "taints");
	player.setBakragoreIcon(static_cast<IconBakragore_t>(std::clamp(persisted, 0, 9)));
}

void onDeath(Creature& victim, const std::shared_ptr<Creature>& lastHit, const std::shared_ptr<Creature>& mostDamage)
{
	if (auto* player = victim.getPlayer()) {
		const auto& pos = player->getPosition();
		if (pos.z == 15 && within(pos, 33034, 32389, 33053, 32410)) {
			const auto taint = taintLevel(*player);
			const auto loss = std::min(taint, 2);
			if (loss > 0) {
				const auto remaining = taint - loss;
				scope(*player, "rotten-blood-quest")->set("taints", remaining);
				player->setBakragoreIcon(static_cast<IconBakragore_t>(remaining));
				damageNotice(*player, loss, remaining);
			}
		}
		cancelCombat(player->getID());
		return;
	}
	const auto* monster = victim.getMonster();
	const auto area = areaAt(victim.getPosition());
	if (!monster || monster->isSummon() || monster->getSoulPit() || !monsterCountsFor(asLowerCaseString(monster->getName()), area)) {
		return;
	}
	std::shared_ptr<Creature> master;
	auto* player = resolvePlayer(lastHit, master);
	if (!player) player = resolvePlayer(mostDamage, master);
	if (!player || player->getInstanceID() != monster->getInstanceID()) return;
	const auto hazardLevel = hazard(*player);
	if (hazardLevel >= 2 && combatArea(player->getPosition()) && uniform_random(1, 100) <= (hazardLevel >= 6 ? 9 : 6)) {
		auto& state = combatStates[player->getID()];
		const auto now = Clock::now();
		if (state.summonReady <= now) {
			state.summonReady = now + seconds(30);
			std::shared_ptr<Monster> summoned(Monster::createMonster("elderbloodjaw"));
			if (summoned) {
				summoned->setInstanceID(monster->getInstanceID());
				g_game.placeCreature(summoned.get(), monster->getPosition(), true, true);
			}
		}
	}
	addCharges(*player, area, 1);
}

void modifyDamage(Creature* attacker, Creature& target, CombatDamage& damage)
{
	auto* player = target.getPlayer();
	if (!attacker || !attacker->getMonster() || !player || !combatArea(player->getPosition())) return;
	const auto level = hazard(*player);
	if (level == 0 || player->getInstanceID() != attacker->getInstanceID()) return;

	const auto now = Clock::now();
	const uint32_t id = player->getID(), guid = player->getGUID();
	if (uniform_random(1, 100) <= (level >= 5 ? 5 : 2)) {
		auto& state = combatStates[id];
		if (state.swapReady <= now) {
			state.swapReady = now + seconds(60);
			g_game.addMagicEffect(player->getPosition(), CONST_ME_MORTAREA, player->getInstanceID());
			state.swapEvent = g_scheduler.addEvent(2000, [id, guid, monsterId = attacker->getID()] {
				const auto player = g_game.getPlayerByID(id);
				const auto monster = g_game.getMonsterByIDShared(monsterId);
				const auto it = combatStates.find(id);
				if (it == combatStates.end()) return;
				it->second.swapEvent = 0;
				if (!player || !monster || player->getGUID() != guid || player->getHealth() <= 0 ||
				    player->getInstanceID() != monster->getInstanceID() || !combatArea(player->getPosition())) return;
				const auto from = player->getPosition(), to = monster->getPosition();
				if (!from.isInRange(to, 2, 2, 0)) return;
				if (g_game.internalTeleport(monster.get(), from, true) == RETURNVALUE_NOERROR) {
					g_game.internalTeleport(player.get(), to, true);
					g_game.addMagicEffect(from, CONST_ME_TELEPORT, player->getInstanceID());
					g_game.addMagicEffect(to, CONST_ME_TELEPORT, player->getInstanceID());
				}
			});
		}
	}
	if (level >= 3 && uniform_random(1, 100) <= 3) {
		auto& state = combatStates[id];
		if (state.rootReady <= now) {
			state.rootReady = now + seconds(5);
			g_game.addMagicEffect(player->getPosition(), CONST_ME_ROOTS, player->getInstanceID());
			state.rootEvent = g_scheduler.addEvent(500, [id, guid] {
				const auto player = g_game.getPlayerByID(id);
				const auto it = combatStates.find(id);
				if (it == combatStates.end()) return;
				it->second.rootEvent = 0;
				if (!player || player->getGUID() != guid || player->getHealth() <= 0 || !combatArea(player->getPosition())) return;
				player->addCondition(Condition::createCondition(CONDITIONID_COMBAT, CONDITION_ROOTED, 3000));
				g_game.addMagicEffect(player->getPosition(), CONST_ME_ROOTS, player->getInstanceID());
			});
		}
	}
	const int32_t increase = (level >= 4 ? 15 : 0) + (level >= 7 ? 30 : 0) + (level >= 8 ? 45 : 0);
	const auto scale = [increase](int32_t value) {
		return static_cast<int32_t>(std::min<int64_t>(INT32_MAX, value + (int64_t(value) * increase + 99) / 100));
	};
	damage.primary.value = scale(damage.primary.value);
	damage.secondary.value = scale(damage.secondary.value);
}
}


namespace RottenBlood {
namespace {
constexpr Position dailyPortal{167, 50, 7};
constexpr Position formerDailyPortal{155, 49, 7};
constexpr auto morningOpen = hours(10);
constexpr auto morningClose = hours(11);
constexpr auto eveningOpen = hours(19);
constexpr auto eveningClose = hours(20);
constexpr Position dailyEntrance{34070, 31975, 14};
constexpr uint16_t portalType = 25053, legacyPortalType = 1387;
constexpr uint32_t rewardDateStorage = 90751, stageDateStorage = 90753, stageStorage = 90754;
constexpr std::array<uint32_t, 5> defeatedStorages{90755, 90756, 90757, 90758, rewardDateStorage};
constexpr std::array<std::string_view, 5> bossNames{"murcion", "vemiath", "chagorz", "ichgahal", "bakragore"};
const std::string portalMarker = "rotten_blood_daily_portal";
Clock::time_point manualUntil{};
uint32_t dailyEvent = 0;
uint64_t dailyGeneration = 0;

bool ours(const Item* item)
{
	const auto* attribute = item ? item->getCustomAttribute(portalMarker) : nullptr;
	const auto* value = attribute ? std::get_if<int64_t>(&attribute->value) : nullptr;
	return value && *value == 1;
}

seconds localTimeOfDay()
{
	const auto utc = floor<seconds>(system_clock::now()) - hours(3);
	return utc - floor<days>(utc);
}

size_t bossIndex(std::string_view name)
{
	const auto normalized = asLowerCaseString(std::string(name));
	return static_cast<size_t>(std::ranges::find(bossNames, normalized) - bossNames.begin());
}

bool refreshDailyPortal()
{
	if (auto* previous = g_game.map.getTile(formerDailyPortal)) {
		for (const auto id : {portalType, legacyPortalType}) {
			if (auto* item = g_game.findItemOfType(previous, id, false); ours(item)) g_game.internalRemoveItem(item);
		}
	}
	auto* tile = g_game.map.getTile(dailyPortal);
	if (!tile) return false;
	if (auto* legacy = g_game.findItemOfType(tile, legacyPortalType, false); ours(legacy)) {
		g_game.internalRemoveItem(legacy);
	}
	auto* portal = g_game.findItemOfType(tile, portalType, false);
	if (entryOpen()) {
		if (portal) {
			if (!ours(portal)) return false;
			if (auto* teleport = portal->getTeleport()) teleport->setDestPos(dailyEntrance);
			return true;
		}
		const auto item = Item::CreateItem(portalType, 1);
		if (!item) return false;
		item->setCustomAttribute(portalMarker, int64_t{1});
		if (auto* teleport = item->getTeleport()) teleport->setDestPos(dailyEntrance);
		if (g_game.internalAddItem(tile, item.get(), INDEX_WHEREEVER, FLAG_NOLIMIT) != RETURNVALUE_NOERROR) return false;
		g_game.addMagicEffect(dailyPortal, CONST_ME_TELEPORT);
		return true;
	}
	if (ours(portal) && g_game.internalRemoveItem(portal) == RETURNVALUE_NOERROR) {
		g_game.addMagicEffect(dailyPortal, CONST_ME_POFF);
	}
	return true;
}
}

bool entryOpen()
{
	const auto local = localTimeOfDay();
	return Clock::now() < manualUntil || (local >= morningOpen && local < morningClose) ||
	       (local >= eveningOpen && local < eveningClose);
}

bool ownsPortal()
{
	auto* tile = g_game.map.getTile(dailyPortal);
	return tile && ours(g_game.findItemOfType(tile, portalType, false));
}

void armDailyPortal()
{
	const auto generation = ++dailyGeneration;
	if (dailyEvent) g_scheduler.stopEvent(std::exchange(dailyEvent, 0));
	const auto local = localTimeOfDay();
	auto boundary = hours(24) + morningOpen;
	for (const auto time : {morningOpen, morningClose, eveningOpen, eveningClose}) {
		if (local < time) {
			boundary = time;
			break;
		}
	}
	auto delay = duration_cast<milliseconds>(boundary - local);
	if (const auto remaining = manualUntil - Clock::now(); remaining > Clock::duration::zero()) {
		delay = std::min(delay, ceil<milliseconds>(remaining));
	}
	dailyEvent = g_scheduler.addEvent(static_cast<uint32_t>(std::max<int64_t>(MIN_TASK_INTERVAL, delay.count())), [generation] {
		if (generation == dailyGeneration) {
			dailyEvent = 0;
			startDailyPortal();
		}
	});
}

void startDailyPortal()
{
	refreshDailyPortal();
	armDailyPortal();
}

bool manualPortal(uint16_t durationMinutes)
{
	if (durationMinutes > 240) return false;
	const auto previous = manualUntil;
	manualUntil = durationMinutes ? Clock::now() + minutes(durationMinutes) : Clock::time_point{};
	if (!refreshDailyPortal()) {
		manualUntil = previous;
		return false;
	}
	armDailyPortal();
	return true;
}

int32_t dailyDate(int64_t timestamp)
{
	// Before the morning opening, the previous evening is still the current round.
	const sys_seconds local{seconds(timestamp) - hours(3)};
	const auto midnight = floor<days>(local);
	const auto elapsed = local - midnight;
	const auto start = elapsed < morningOpen ? midnight - days(1) : midnight;
	const year_month_day date{start};
	const auto round = elapsed >= morningOpen && elapsed < eveningOpen ? 1 : 2;
	return (int(date.year()) * 10000 + unsigned(date.month()) * 100 + unsigned(date.day())) * 10 + round;
}

int32_t dailyDate()
{
	return dailyDate(std::time(nullptr));
}

uint8_t dailyStage(const Player& player)
{
	if (player.getStorageValue(stageDateStorage) != dailyDate()) return 1;
	const auto saved = player.getStorageValue(stageStorage).value_or(1);
	return saved >= 1 && saved <= 5 ? static_cast<uint8_t>(saved) : 1;
}

bool defeatedToday(const Player& player, std::string_view name)
{
	const auto index = bossIndex(name);
	return index < bossNames.size() && player.getStorageValue(defeatedStorages[index]) == dailyDate();
}

uint8_t advanceDailyStage(Player& player, std::string_view boss)
{
	const auto index = bossIndex(boss);
	if (index >= bossNames.size() - 1 || dailyStage(player) != index + 1 || defeatedToday(player, boss)) return 0;
	const auto today = dailyDate();
	const auto next = static_cast<uint8_t>(index + 2);
	player.setStorageValue(defeatedStorages[index], today);
	player.setStorageValue(stageDateStorage, today);
	player.setStorageValue(stageStorage, next);
	return next;
}
}


namespace RottenBlood {
namespace {
struct BossRoom {
	std::string_view name;
	Position center;
	uint32_t pauseStorage;
	bool energy;
};
constexpr std::array rooms{
	BossRoom{"Vemiath", {33043, 32335, 15}, 930108, true},
	BossRoom{"Chagorz", {33043, 32366, 15}, 930102, true},
	BossRoom{"Bakragore", {33043, 32397, 15}, 930100, false},
};
struct BossSequence {
	size_t room{};
	uint32_t instance{}, first{}, second{};
};
std::unordered_map<uint32_t, BossSequence> bossSequences;

void pauseRoom(const BossRoom& room, bool pause)
{
	const auto state = pause ? std::optional<int64_t>{1} : std::nullopt;
	g_game.setStorageValue(room.pauseStorage, state);
	g_game.setStorageValue(room.pauseStorage + 1, state);
}

std::string bossText(Player& player, std::string_view key, int32_t damage = 0, std::string_view element = {})
{
	auto* state = g_luaEnvironment.getLuaState();
	if (!state) return {};
	const int base = lua_gettop(state);
	std::string result;
	lua_getglobal(state, "RottenBloodLocale");
	if (lua_istable(state, -1)) {
		lua_getfield(state, -1, "text");
		if (lua_isfunction(state, -1)) {
			Lua::pushUserdata<Player>(state, &player);
			Lua::setMetatable(state, -1, "Player");
			Lua::pushString(state, key);
			if (damage) {
				lua_pushinteger(state, damage);
				Lua::pushString(state, element);
			}
			if (lua_pcall(state, damage ? 4 : 2, 1, 0) == LUA_OK) {
				result = Lua::getString(state, -1);
			}
		}
	}
	lua_settop(state, base);
	return result;
}

void strike(const BossRoom& room, Monster& boss, int32_t percent)
{
	const auto target = boss.getAttackedCreatureShared();
	auto* player = target ? target->getPlayer() : nullptr;
	if (!player || player->getInstanceID() != boss.getInstanceID()) return;
	const auto amount = static_cast<int32_t>((int64_t(player->getMaxHealth()) * percent + 99) / 100);
	CombatParams params;
	params.combatType = room.energy ? COMBAT_ENERGYDAMAGE : COMBAT_AGONYDAMAGE;
	params.impactEffect = room.energy ? CONST_ME_ENERGYAREA : CONST_ME_AGONY;
	CombatDamage damage;
	damage.origin = ORIGIN_SPELL;
	damage.primary.type = params.combatType;
	damage.primary.value = -amount;
	Combat::doTargetCombat(&boss, player, damage, params);
	const auto type = bossText(*player, room.energy ? "damageEnergy" : "damageAgony");
	const auto message = bossText(*player, percent == 15 ? "massiveAttackFirst" : "massiveAttackSecond", amount, type);
	if (!message.empty()) player->sendTextMessage(MESSAGE_EVENT_ADVANCE, message);
}

void resumeBoss(uint32_t bossId)
{
	const auto it = bossSequences.find(bossId);
	if (it == bossSequences.end()) return;
	const auto sequence = it->second;
	bossSequences.erase(it);
	const auto& room = rooms[sequence.room];
	const auto boss = g_game.getMonsterByIDShared(bossId);
	if (boss && boss->getInstanceID() == sequence.instance && boss->getHealth() > 0) {
		strike(room, *boss, 25);
		SpectatorVec spectators;
		g_game.map.getSpectators(spectators, room.center, false, true, 15, 15, 15, 15);
		int32_t taint = 0;
		for (const auto& spectator : spectators.players()) {
			if (spectator->getInstanceID() == sequence.instance) {
				taint = std::max(taint, taintLevel(*spectator->getPlayer()));
			}
		}
		const auto count = 2 + (taint >= 5) + (taint >= 8) + (taint >= 9);
		for (int i = 0; i < count; ++i) {
			Position position(room.center.x + uniform_random(-1, 1), room.center.y + uniform_random(-1, 1), room.center.z);
			const auto* tile = g_game.map.getTile(position);
			if (!tile || tile->hasProperty(CONST_PROP_BLOCKSOLID)) position = room.center;
			std::shared_ptr<Monster> bloodjaw(Monster::createMonster("Elder Bloodjaw"));
			if (bloodjaw) {
				bloodjaw->setInstanceID(sequence.instance);
				g_game.placeCreature(bloodjaw.get(), position);
			}
		}
	}
	pauseRoom(room, false);
}
}

void bossRemoved(uint32_t id)
{
	const auto it = bossSequences.find(id);
	if (it == bossSequences.end()) return;
	const auto sequence = it->second;
	bossSequences.erase(it);
	if (sequence.first) g_scheduler.stopEvent(sequence.first);
	if (sequence.second) g_scheduler.stopEvent(sequence.second);
	pauseRoom(rooms[sequence.room], false);
}

void onBossTeleport(Player& player, Item& item, const Position& position)
{
	const auto it = std::ranges::find(rooms, position, &BossRoom::center);
	if (it == rooms.end() || item.getActionId() != 50001) return;
	const auto instance = player.getInstanceID();
	SpectatorVec spectators;
	g_game.map.getSpectators(spectators, position, false, false, 15, 15, 15, 15);
	Monster* boss = nullptr;
	std::vector<std::shared_ptr<Creature>> bloodjaws;
	bool nearBloodjaw = false;
	for (const auto& ref : spectators.monsters()) {
		auto* monster = ref->getMonster();
		if (!monster || monster->getInstanceID() != instance || monster->getHealth() <= 0) continue;
		if (monster->getName() == it->name) boss = monster;
		else if (asLowerCaseString(monster->getName()) == "elder bloodjaw") {
			nearBloodjaw |= monster->getPosition().isInRange(position, 2, 2, 0);
			bloodjaws.push_back(ref);
		}
	}
	const auto target = boss ? boss->getAttackedCreatureShared() : nullptr;
	if (!nearBloodjaw || !target || !target->getPlayer() || bossSequences.contains(boss->getID())) return;

	const auto id = boss->getID();
	const auto room = static_cast<size_t>(it - rooms.begin());
	bossSequences.emplace(id, BossSequence{room, instance, 0, 0});
	pauseRoom(*it, true);
	g_game.internalRemoveItem(&item);
	for (const auto& summon : bloodjaws) {
		g_game.removeCreature(summon.get(), false);
	}
	if (auto action = bossSequences.find(id); action != bossSequences.end()) {
		action->second.first = g_scheduler.addEvent(5000, [id] {
			const auto sequence = bossSequences.find(id);
			if (sequence == bossSequences.end()) return;
			sequence->second.first = 0;
			const auto boss = g_game.getMonsterByIDShared(id);
			if (boss && boss->getHealth() > 0) strike(rooms[sequence->second.room], *boss, 15);
		});
		action->second.second = g_scheduler.addEvent(15000, [id] { resumeBoss(id); });
	}
	for (const auto& spectator : spectators.players()) {
		auto* viewer = spectator->getPlayer();
		if (!viewer || viewer->getInstanceID() != instance) continue;
		const auto message = bossText(*viewer, "energyDischarge");
		if (!message.empty()) viewer->sendCreatureSay(viewer, TALKTYPE_MONSTER_SAY, message, &position);
	}
}
}


namespace RottenBlood {
namespace {
enum class SummonMechanic { Bloodjaw, Mushroom, Pillar };
struct TimedSummon {
	SummonMechanic kind;
	uint32_t boss{}, event{};
	bool warned = false;
};
std::unordered_set<uint32_t> roomBosses;
std::unordered_map<uint32_t, TimedSummon> roomSummons;

bool supportsSummon(std::string_view boss, SummonMechanic kind)
{
	if (boss == "Bakragore") return true;
	if (kind == SummonMechanic::Mushroom) return boss == "Murcion" || boss == "Ichgahal";
	if (kind == SummonMechanic::Pillar) return boss == "Vemiath" || boss == "Chagorz";
	return boss == "Murcion" || boss == "Ichgahal" || boss == "Vemiath" || boss == "Chagorz";
}

void detonate(uint32_t id)
{
	if (roomSummons.erase(id) == 0) return;
	const auto mushroom = g_game.getMonsterByIDShared(id);
	if (!mushroom || mushroom->isRemoved()) return;
	const auto center = mushroom->getPosition();
	const auto instance = mushroom->getInstanceID();
	for (int dy = -2; dy <= 2; ++dy) {
		for (int dx = -2; dx <= 2; ++dx) {
			if (std::abs(dx) + std::abs(dy) <= 3) {
				g_game.addMagicEffect({uint16_t(center.x + dx), uint16_t(center.y + dy), center.z},
				                      CONST_ME_GREEN_RINGS, instance);
			}
		}
	}

	SpectatorVec spectators;
	g_game.map.getSpectators(spectators, center, false, false, 3, 3, 3, 3);
	CombatParams params;
	params.combatType = COMBAT_LIFEDRAIN;
	params.impactEffect = CONST_ME_GREEN_RINGS;
	for (const auto& target : spectators) {
		if (!target || target->getInstanceID() != instance || (!target->getPlayer() && !target->getMonster())) continue;
		CombatDamage damage;
		damage.origin = ORIGIN_SPELL;
		damage.primary.type = COMBAT_LIFEDRAIN;
		damage.primary.value = normal_random(-3000, -2500);
		Combat::doTargetCombat(mushroom.get(), target.get(), damage, params);
	}
	g_game.removeCreature(mushroom.get(), false);
}

void warn(TimedSummon& summon, const Monster& mushroom)
{
	if (summon.warned) return;
	summon.warned = true;
	g_game.addMagicEffect(mushroom.getPosition(), CONST_ME_MAGIC_GREEN, mushroom.getInstanceID());
	if (summon.event) g_scheduler.stopEvent(summon.event);
	summon.event = g_scheduler.addEvent(1000, [id = mushroom.getID()] { detonate(id); });
}
}

void monsterPlaced(Monster& monster)
{
	const auto& name = monster.getName();
	if (monster.getSoulPit()) return;
	if (name == "Murcion" || name == "Ichgahal" || name == "Vemiath" || name == "Chagorz" || name == "Bakragore") {
		roomBosses.insert(monster.getID());
		return;
	}
	const auto kind = name == "Mushroom" ? SummonMechanic::Mushroom :
	                  name == "Pillar of Dark Energy" ? SummonMechanic::Pillar : SummonMechanic::Bloodjaw;
	if (kind == SummonMechanic::Bloodjaw && name != "Elder Bloodjaw") return;
	const auto id = monster.getID();
	TimedSummon state{kind};
	for (const auto bossId : roomBosses) {
		const auto boss = g_game.getMonsterByIDShared(bossId);
		if (boss && supportsSummon(boss->getName(), kind) && boss->getInstanceID() == monster.getInstanceID() &&
		    boss->getPosition().isInRange(monster.getPosition(), 15, 15, 0)) {
			state.boss = bossId;
			break;
		}
	}
	if (!state.boss || kind == SummonMechanic::Pillar) {
		state.event = g_scheduler.addEvent(state.boss ? 10000 : 1000, [id] {
			if (const auto current = g_game.getMonsterByIDShared(id); current && roomSummons.contains(id)) {
				g_game.removeCreature(current.get(), false);
			}
		});
	} else if (kind == SummonMechanic::Mushroom) {
		state.event = g_scheduler.addEvent(18000, [id] { detonate(id); });
		SpectatorVec near;
		g_game.map.getSpectators(near, monster.getPosition(), false, true, 1, 1, 1, 1);
		if (std::ranges::any_of(near.players(), [&](const auto& player) {
			return player->getInstanceID() == monster.getInstanceID();
		})) {
			warn(state, monster);
		}
	}
	roomSummons.insert_or_assign(id, state);
}

void summonPositionChange(Player& player)
{
	const auto& position = player.getPosition();
	if (position.z != 15 || !within(position, 32980, 32315, 33068, 32420)) return;
	for (auto& [id, summon] : roomSummons) {
		if (summon.kind != SummonMechanic::Mushroom || summon.warned || !summon.boss) continue;
		const auto mushroom = g_game.getMonsterByIDShared(id);
		if (mushroom && player.getInstanceID() == mushroom->getInstanceID() &&
		    position.isInRange(mushroom->getPosition(), 1, 1, 0)) {
			warn(summon, *mushroom);
		}
	}
}

void summonRemoved(uint32_t id)
{
	if (const auto it = roomSummons.find(id); it != roomSummons.end()) {
		const auto event = it->second.event;
		roomSummons.erase(it);
		if (event) g_scheduler.stopEvent(event);
	}
	if (!roomBosses.erase(id)) return;
	std::vector<uint32_t> summons;
	for (const auto& [summonId, state] : roomSummons) {
		if (state.boss == id) summons.push_back(summonId);
	}
	for (const auto summonId : summons) {
		if (const auto creature = g_game.getMonsterByIDShared(summonId)) g_game.removeCreature(creature.get(), false);
	}
}
}

