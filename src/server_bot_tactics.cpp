// Bounded, dispatcher-owned combat tactics. Survival remains the first priority.
#include "otpch.h"
#include "server_bot_manager.h"
#include "server_bot_action_scope.h"
#include "game.h"
#include "configmanager.h"
#include "instance_utils.h"
#include "tools.h"

extern Game g_game;

namespace {
using ServerBotTactics::Point;
using ServerBotTactics::Grid;
Point point(const Position& p) { return {p.x,p.y,p.z}; }
Position position(Point p) { return Position(p.x,p.y,p.z); }
constexpr std::array<Point,8> steps{{{0,-1,0},{1,0,0},{0,1,0},{-1,0,0},{1,-1,0},{1,1,0},{-1,1,0},{-1,-1,0}}};
int health(const Creature& c) { return static_cast<int>(100LL*c.getHealth()/std::max(1,c.getMaxHealth())); }

bool safeTerrain(const Player& bot, Point p, bool empty)
{
	if (p.x < 1 || p.x > 65534 || p.y < 1 || p.y > 65534 || p.z != bot.getPosition().z) return false;
	const Tile* tile = g_game.map.getTile(position(p));
	if (!tile || !tile->getGround() || tile->getTeleportItem() || tile->getFieldItem(bot.getInstanceID()) ||
	    tile->hasFlag(TILESTATE_PROTECTIONZONE | TILESTATE_NOPVPZONE | TILESTATE_FLOORCHANGE) ||
	    tile->hasPropertyInInstance(CONST_PROP_BLOCKSOLID,bot.getInstanceID()) ||
	    tile->hasPropertyInInstance(CONST_PROP_BLOCKPATH,bot.getInstanceID())) return false;
	return !empty || tile->getCreatureCount() == 0;
}

Grid terrain(const Player& bot, Point center)
{
	Grid grid; grid.center = center;
	for (int y=-Grid::radius;y<=Grid::radius;++y)
		for (int x=-Grid::radius;x<=Grid::radius;++x)
			grid.open[(y+Grid::radius)*Grid::side+x+Grid::radius] = safeTerrain(bot,{center.x+x,center.y+y,center.z},false);
	return grid;
}
} // namespace

void ServerBotManager::releaseTacticalTarget(Player& bot, uint32_t targetId, bool unreachable)
{
	setTargetCooldown(bot.getID(),targetId,unreachable ? 8000 : 30000);
	bot.setAttackedCreature(nullptr);
	bot.setFollowCreature(nullptr);
	bot.stopWalk();
	clearWalkIntent(bot.getID());
	if (unreachable) ++metrics.unreachableReleases; else ++metrics.stalemateReleases;
}

void ServerBotManager::runTactics(Player& bot, Session& session, int64_t now)
{
	auto& tactic = session.tactics;
	if (now < tactic.nextThinkAt) return;
	tactic.nextThinkAt = now+500;
	const auto target = bot.getAttackedCreatureShared();
 if (needsRetreatPolicy(bot,session)) {
  tactic.motion = {}; tactic.duel = {}; tactic.noSightSince = 0;
  if (session.combat.navigationPaused || bot.hasAutoWalk()) return;
  const auto threat = target ? target : bot.getRecentServerBotPlayerAttacker(10000);
  if (!threat || threat->getPosition().z != bot.getPosition().z) return;
  const auto ownPoint = point(bot.getPosition()), threatPoint = point(threat->getPosition());
  std::optional<Position> blocked;
  int bestDistance = ServerBotTactics::distance(ownPoint,threatPoint);
  for (const auto& step : steps) {
   Point candidate{ownPoint.x+step.x,ownPoint.y+step.y,ownPoint.z};
   if (candidate.x < 1 || candidate.y < 1 || candidate.x > 65534 || candidate.y > 65534) continue;
   const Tile* t = g_game.map.getTile(position(candidate));
   if (!t || !t->getGround() || t->getTeleportItem() || t->hasFlag(TILESTATE_FLOORCHANGE | TILESTATE_PROTECTIONZONE | TILESTATE_NOPVPZONE) ||
       t->hasPropertyInInstance(CONST_PROP_IMMOVABLEBLOCKSOLID,bot.getInstanceID()) || !t->getBottomVisibleCreature(&bot)) continue;
   const int away = ServerBotTactics::distance(candidate,threatPoint);
   if (away > bestDistance) { blocked = position(candidate); bestDistance = away; }
  }
  if (blocked) pushRetreatBlocker(bot,*blocked,*blocked,now);
  return;
 }

	if (!target || !target->getPlayer() || !validPlayerTarget(bot,target.get()) ||
	    session.combat.route != Route::Pvp || session.combat.navigationPaused) {
		tactic.motion = {}; tactic.duel = {}; tactic.noSightSince = 0; return;
	}
	const Point own = point(bot.getPosition()), enemy = point(target->getPosition());
	if (own.z != enemy.z || !bot.getPosition().isInRange(target->getPosition(),8,6,0)) return;
	if (tactic.motion.targetId != target->getID()) tactic.noSightSince = 0;
	tactic.motion.observe(target->getID(),enemy,own,now);
	if (tactic.duel.observe(target->getID(),health(*target),health(bot),now)) {
		releaseTacticalTarget(bot,target->getID(),false); return;
	}
	const bool sight = own.z == enemy.z && g_game.map.isSightClear(bot.getPosition(),target->getPosition(),true,bot.getInstanceID());
	if (!sight) {
		if (tactic.noSightSince == 0 || tactic.noSightOrigin != own) {
			tactic.noSightSince = now; tactic.noSightOrigin = own;
		}
		if (now >= tactic.nextReachCheckAt) {
			tactic.nextReachCheckAt = now+2000;
			if (!canReachTarget(bot,target.get()) || now-tactic.noSightSince >= 8000) {
				releaseTacticalTarget(bot,target->getID(),true); return;
			}
		}
		return;
	}
	tactic.noSightSince = 0;
 if (!bot.hasAutoWalk() && now-session.lastMovementAt >= 1500 && ServerBotTactics::distance(own,enemy)>1) {
  std::optional<Position> obstruction;
  int nearest = ServerBotTactics::distance(own,enemy);
  for (const auto& step : steps) {
   const Point candidate{own.x+step.x,own.y+step.y,own.z};
   const Tile* tile = g_game.map.getTile(position(candidate));
   const int distance = ServerBotTactics::distance(candidate,enemy);
   if (tile && tile->getBottomVisibleCreature(&bot) && distance<nearest) { obstruction=position(candidate); nearest=distance; }
  }
  if (obstruction) pushRetreatBlocker(bot,*obstruction,target->getPosition(),now);
 }
	if (bot.getLevel() < 32 || bot.getMagicLevel() < 9 ||
	    now < tactic.nextWallAt || ServerBotTactics::distance(own,enemy) > 6 || own.z != enemy.z) return;
	const auto cooldown = wallTargetCooldowns.find(target->getID());
	if (cooldown != wallTargetCooldowns.end() && cooldown->second > now) return;
 const bool fleeing = tactic.motion.fleeing(now);
 int terrainExits = 4;
 if (!fleeing) {
  terrainExits = 0;
  for (const auto& step : steps) if (std::abs(step.x)+std::abs(step.y)==1)
   terrainExits += safeTerrain(bot,{enemy.x+step.x,enemy.y+step.y,enemy.z},false);
 }
 if (fleeing || (terrainExits <= 2 && ServerBotTactics::distance(own,enemy)>1)) {
		// A bounded occasional attempt, never a perfect wall on every step.
		tactic.nextWallAt = now+1500;
		if (uniform_random(1,100) > 40) return;
		const auto grid = terrain(bot,enemy);
		const Point heading = fleeing ? tactic.motion.heading : Point{ServerBotTactics::sign(enemy.x-own.x),ServerBotTactics::sign(enemy.y-own.y),0};
		std::optional<Point> best;
		int bestScore = -10000;
		auto local = nearbyCreatures(bot);
		for (int ahead=1;ahead<=2;++ahead) for (int lateral=-1;lateral<=1;++lateral) {
			Point candidate{enemy.x+heading.x*ahead-heading.y*lateral,enemy.y+heading.y*ahead+heading.x*lateral,enemy.z};
			if (!grid.passable(candidate) || !safeTerrain(bot,candidate,true) ||
			    ServerBotTactics::distance(candidate,own) <= 1 ||
			    (candidate.x-enemy.x)*(enemy.x-own.x)+(candidate.y-enemy.y)*(enemy.y-own.y) <= 0 ||
			    !g_game.map.isSightClear(bot.getPosition(),position(candidate),true,bot.getInstanceID())) continue;
			bool allyNear = false;
			const auto guild = bot.getGuild();
			if (guild) for (const auto& c : local.players()) {
				const auto* ally = c->getPlayer();
				if (ally != &bot && ally->getGuild() == guild && InstanceUtils::canInteract(&bot,ally) &&
				    ServerBotTactics::distance(point(ally->getPosition()),candidate) <= 1) { allyNear = true; break; }
			}
			if (allyNear) continue;
			// A choke beside solid terrain is more useful than an isolated wall.
			const int score = 100-ahead*6-std::abs(lateral)*18+(4-grid.cardinalExits(candidate))*15;
			if (score > bestScore) { best = candidate; bestScore = score; }
		}
		if (!best) return;
		// Reserve before invoking Lua: it may remove the bot or reload its policy.
		tactic.nextWallAt = now+uniform_random(8000,14000);
		std::erase_if(wallTargetCooldowns,[now](const auto& e){return e.second<=now;});
		if (wallTargetCooldowns.size() >= 128 && !wallTargetCooldowns.contains(target->getID())) {
			auto oldest = std::min_element(wallTargetCooldowns.begin(),wallTargetCooldowns.end(),[](const auto& a,const auto& b){return a.second<b.second;});
			wallTargetCooldowns.erase(oldest);
		}
		wallTargetCooldowns[target->getID()] = now+5000;
		++metrics.wallAttempts;
		if (g_game.playerUseServerControlledItemOnPosition(&bot,3180,position(*best))) ++metrics.wallCasts;
		return;
	}
	// Bait only an opponent already pursuing this bot, by one ordinary safe step.
	if (session.pendingDisplacement || health(bot)<85 || bot.getMana()*100ULL/std::max<uint32_t>(1,bot.getMaxMana())<50 ||
	    now < tactic.nextLureAt || target->getAttackedCreatureShared().get() != &bot ||
	    ServerBotTactics::distance(own,enemy) < 2 || ServerBotTactics::distance(own,enemy) > 3) return;
	tactic.nextLureAt = now+15000;
	if (uniform_random(1,100) > 20) return;
	const auto grid = terrain(bot,enemy);
	std::optional<Point> lure;
	for (const auto& step : steps) {
		const Point candidate{own.x+step.x,own.y+step.y,own.z};
		if (std::abs(step.x)+std::abs(step.y) != 1 || !grid.contains(candidate) ||
		    !safeTerrain(bot,candidate,true) || grid.cardinalExits(candidate) < 2 || grid.cardinalExits(candidate) > 3 ||
		    ServerBotTactics::distance(candidate,enemy) != ServerBotTactics::distance(own,enemy)+1 ||
		    !g_game.map.isSightClear(position(candidate),target->getPosition(),true,bot.getInstanceID())) continue;
		lure = candidate; break;
	}
	if (lure) {
		bot.setFollowCreature(nullptr); bot.stopWalk();
		bot.startAutoWalk(getDirectionTo(bot.getPosition(),position(*lure),false));
		++metrics.lureMoves;
	}
}

void ServerBotManager::processPendingDisplacement(Player& bot, int64_t now)
{
 auto active = sessions.find(bot.getID());
 if (active==sessions.end() || !active->second.pendingDisplacement) return;
 auto& pending = active->second.pendingDisplacement;
 if (active->second.combat.navigationPaused || bot.isDead() || bot.isRemoved()) { pending.reset(); return; }
 if (now<pending->executeAt) return;
 if (pending->itemId && bot.hasCondition(CONDITION_EXHAUST_WEAPON,EXHAUST_MOVEITEM)) { pending->executeAt=now+250; return; }
 const auto request = *pending; pending.reset();
 const auto blocker = g_game.getCreatureByIDShared(request.blockerId);
 if (!blocker || !blocker->getPlayer() || blocker->isRemoved() || blocker->isDead() ||
     blocker->getPosition()!=request.from || !request.from.isInRange(bot.getPosition(),1,1,0) ||
     !InstanceUtils::canInteract(&bot,blocker.get()) || !safeTerrain(bot,point(request.to),true)) return;
 Tile* from = g_game.map.getTile(request.from);
 if (!from) return;
 ServerBotDisplacementScope independent(bot.getID());
 if (request.itemId) {
  Item* item = from->getTopDownItem(bot.getInstanceID());
  if (!item || item->getID()!=request.itemId || from->getThingIndex(item)!=request.stack ||
      !item->isMoveable() || item->isHangable() || item->getActionId()!=0 || item->getUniqueId()!=0) return;
  ++metrics.trashMoves;
  g_game.playerMoveItem(&bot,request.from,item->getClientID(),request.stack,request.to,
                       static_cast<uint8_t>(std::min<uint16_t>(255,item->getItemCount())),item,nullptr);
 } else {
  g_game.playerMoveCreature(&bot,blocker.get(),request.from,g_game.map.getTile(request.to));
 }
}

void ServerBotManager::pushRetreatBlocker(Player& bot, const Position& blocked, const Position& destination, int64_t now)
{
 auto active = sessions.find(bot.getID());
 if (active==sessions.end() || active->second.combat.route==Route::None || active->second.combat.navigationPaused ||
     active->second.pendingDisplacement || now<active->second.tactics.nextPushAt ||
     !blocked.isInRange(bot.getPosition(),1,1,0)) return;
 auto& tactic = active->second.tactics;
 tactic.nextPushAt = now+800;
 Tile* tile = g_game.map.getTile(blocked);
 const auto blocker = tile ? tile->getBottomVisibleCreature(&bot) : nullptr;
 if (!blocker || !blocker->getPlayer() || blocker==&bot || blocker->getPlayer()->isAccessPlayer() ||
     !blocker->isPushable() || blocker->isMovementBlocked() || !InstanceUtils::canInteract(&bot,blocker) ||
     tile->hasFlag(TILESTATE_PROTECTIONZONE | TILESTATE_NOPVPZONE) ||
     bot.getTile()->hasFlag(TILESTATE_PROTECTIONZONE | TILESTATE_NOPVPZONE)) return;
 Item* trash = tile->getTopDownItem(bot.getInstanceID());
 if (trash && trash->isMoveable() && !trash->isHangable() && trash->getActionId()==0 && trash->getUniqueId()==0) {
  for (const auto& step : steps) {
   const Point drop{blocked.x+step.x,blocked.y+step.y,blocked.z};
   if (!safeTerrain(bot,drop,true) || position(drop)==destination || position(drop)==bot.getPosition()) continue;
   const auto index=tile->getThingIndex(trash);if(index<0 || index>255) return;
   active->second.pendingDisplacement=PendingDisplacement{blocker->getID(),blocked,position(drop),now+100,trash->getID(),static_cast<uint8_t>(index)};
   tactic.nextPushAt=now+300;
   return;
  }
  return;
 }
 for (const auto& step : steps) {
  const Point push{blocked.x+step.x,blocked.y+step.y,blocked.z};
  if (!safeTerrain(bot,push,true) || position(push)==bot.getPosition() || position(push)==destination) continue;
  const int64_t delay=std::max<int64_t>(1,ConfigManager::getInteger(ConfigManager::RANGE_MOVE_CREATURE_INTERVAL));
  active->second.pendingDisplacement=PendingDisplacement{blocker->getID(),blocked,position(push),now+delay};
  tactic.nextPushAt=now+delay+200;
  ++metrics.pushAttempts;
  return;
 }
}
