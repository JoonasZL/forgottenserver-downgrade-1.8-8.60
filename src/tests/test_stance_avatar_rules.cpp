// Regression tests for the Baiak Black stance, spell and Avatar hotfix.
// Run from a directory that contains data/XML/vocations.xml (the runtime root).

#include "../otpch.h"

#include "../condition.h"
#include "../game.h"
#include "../player.h"
#include "../spells.h"
#include "../vocation.h"
#include "../party.h"
#include "../tile.h"
#include "protocolgame_audit_support.h"
#include "test_support.h"

extern Vocations g_vocations;

namespace {

constexpr uint16_t VOC_PALADIN = 3;
constexpr uint16_t VOC_ROYAL_PALADIN = 7;
constexpr uint16_t VOC_ELITE_KNIGHT = 8;
constexpr uint16_t VOC_ELDER_DRUID = 6;

struct TestSpell final : Spell
{
	bool isInstant() const override { return false; }
	bool castSpell(Creature*) override { return false; }
	bool castSpell(Creature*, Creature*) override { return false; }
	bool check(Player* player) const { return playerSpellCheck(player); }
};

std::shared_ptr<Player> player(uint16_t vocationId)
{
	auto result = std::make_shared<Player>(nullptr);
	result->setGroup(std::make_shared<Group>());
	result->setMaxHealth(1000);
	result->setHealth(1000);
	result->setMaxMana(5000);
	result->setMana(5000);
	CHECK(result->setVocation(vocationId));
	return result;
}

std::unique_ptr<TestSpell> supportSpell(uint16_t id, std::string_view name,
                                        std::initializer_list<std::string_view> vocations)
{
	auto spell = std::make_unique<TestSpell>();
	spell->setId(id);
	spell->setName(name);
	spell->setGroup(SPELLGROUP_SUPPORT);
	spell->setAggressive(false);
	spell->setLevel(0);
	spell->setMana(0);
	for (const auto vocation : vocations) {
		spell->addVocationSpellMap(vocation, true);
	}
	return spell;
}

Condition_ptr stanceCondition(uint32_t subId)
{
	auto condition = Condition::createCondition(CONDITIONID_COMBAT, CONDITION_ATTRIBUTES, -1, 0, true, subId);
	condition->setConstant(true);
	return condition;
}

} // namespace

TEST_CASE(avatar_timer_uses_the_persisted_wall_clock_domain)
{
	auto p = player(VOC_ROYAL_PALADIN);
	CHECK(!p->isAvatarActive());

	// Lua spells store os.time() * 1000 + duration.
	p->loadStorageValue(AVATAR_TIMER_STORAGE, static_cast<int64_t>(std::time(nullptr)) * 1000 + 15000);
	CHECK(p->isAvatarActive());

	p->loadStorageValue(AVATAR_TIMER_STORAGE, Player::avatarTimerNow() + 15000);
	CHECK(p->isAvatarActive());

	p->loadStorageValue(AVATAR_TIMER_STORAGE, Player::avatarTimerNow() - 1);
	CHECK(!p->isAvatarActive());

	// Values written by the old steady-clock path must not keep the Avatar alive.
	p->loadStorageValue(AVATAR_TIMER_STORAGE, OTSYS_TIME() + 60000);
	CHECK(!p->isAvatarActive());

	// Expired epoch value captured from production before the fix.
	p->loadStorageValue(AVATAR_TIMER_STORAGE, int64_t{1796936258000});
	CHECK(!p->isAvatarActive());
}

TEST_CASE(death_keeps_spell_cooldowns_and_stances_but_ends_timed_buffs)
{
	const auto avatarCooldown =
	    Condition::createCondition(CONDITIONID_DEFAULT, CONDITION_SPELLCOOLDOWN, 7200000, 0, false, 265);
	const auto groupCooldown =
	    Condition::createCondition(CONDITIONID_DEFAULT, CONDITION_SPELLGROUPCOOLDOWN, 2000, 0, false, SPELLGROUP_SUPPORT);
	const auto inFight = Condition::createCondition(CONDITIONID_DEFAULT, CONDITION_INFIGHT, 60000, 0);
	const auto avatarOutfit = Condition::createCondition(CONDITIONID_COMBAT, CONDITION_OUTFIT, 15000, 0);
	const auto avatarBonus = Condition::createCondition(CONDITIONID_COMBAT, CONDITION_ATTRIBUTES, 15000, 0, false, 265);
	const auto stance = stanceCondition(AttrSubId_Sharpshooter);

	CHECK(!Player::isConditionRemovedOnDeath(*avatarCooldown));
	CHECK(!Player::isConditionRemovedOnDeath(*groupCooldown));
	CHECK(!Player::isConditionRemovedOnDeath(*stance));
	CHECK(Player::isConditionRemovedOnDeath(*inFight));
	CHECK(Player::isConditionRemovedOnDeath(*avatarOutfit));
	CHECK(Player::isConditionRemovedOnDeath(*avatarBonus));
}

TEST_CASE(sharpshooter_and_divine_defiance_do_not_block_avatar_or_support_spells)
{
	const auto avatar = supportSpell(265, "Avatar of Light", {"paladin", "royal paladin"});
	const auto haste = supportSpell(6, "Haste", {"sorcerer", "druid", "paladin", "knight", "master sorcerer",
	                                             "elder druid", "royal paladin", "elite knight"});
	for (const Stance_t stance : {STANCE_SHARPSHOOTER, STANCE_DIVINE_DEFIANCE}) {
		auto p = player(VOC_ROYAL_PALADIN);
		CHECK(p->setStance(stance));
		CHECK(p->getStance() == stance);
		CHECK(avatar->check(p.get()));
		CHECK(haste->check(p.get()));
		CHECK(p->getStance() == stance);
	}
}

TEST_CASE(legitimate_spell_rules_still_apply_during_a_stance)
{
	auto p = player(VOC_ROYAL_PALADIN);
	CHECK(p->setStance(STANCE_SHARPSHOOTER));

	const auto knightOnly = supportSpell(264, "Avatar of Steel", {"knight", "elite knight"});
	CHECK(!knightOnly->check(p.get()));

	auto avatar = supportSpell(265, "Avatar of Light", {"paladin", "royal paladin"});
	avatar->setLevel(300);
	CHECK(!avatar->check(p.get()));
	avatar->setLevel(0);
	avatar->setMana(999999);
	CHECK(!avatar->check(p.get()));
	avatar->setMana(0);
	avatar->setPremium(true);
	CHECK(!avatar->check(p.get()));
	avatar->setPremium(false);
	CHECK(avatar->check(p.get()));

	CHECK(p->addCondition(
	    Condition::createCondition(CONDITIONID_DEFAULT, CONDITION_SPELLCOOLDOWN, 7200000, 0, false, 265)));
	CHECK(!avatar->check(p.get()));

	auto other = player(VOC_ROYAL_PALADIN);
	CHECK(other->addCondition(
	    Condition::createCondition(CONDITIONID_DEFAULT, CONDITION_SPELLGROUPCOOLDOWN, 2000, 0, false, SPELLGROUP_SUPPORT)));
	CHECK(!avatar->check(other.get()));
}

TEST_CASE(paladin_stance_spells_rely_on_the_registered_vocation_map)
{
	const auto sharpshooter = supportSpell(313, "Sharpshooter", {"paladin", "royal paladin"});
	const auto defiance = supportSpell(314, "Divine Defiance", {"paladin", "royal paladin"});
	for (const uint16_t vocation : {VOC_PALADIN, VOC_ROYAL_PALADIN}) {
		auto p = player(vocation);
		CHECK(sharpshooter->check(p.get()));
		CHECK(defiance->check(p.get()));
	}
	auto knight = player(VOC_ELITE_KNIGHT);
	CHECK(!sharpshooter->check(knight.get()));
	CHECK(!defiance->check(knight.get()));
}

TEST_CASE(stance_state_and_conditions_are_reconciled_for_every_vocation)
{
	// A stance without its condition is dropped (Knight, not only Paladin).
	auto knight = player(VOC_ELITE_KNIGHT);
	CHECK(knight->setStance(STANCE_BLOOD_RAGE));
	knight->persistStances();
	knight->restoreStances();
	CHECK(knight->getStance() == STANCE_NONE);

	// A stance with its condition survives relog-style restoration exactly once.
	auto paladin = player(VOC_ROYAL_PALADIN);
	CHECK(paladin->setStance(STANCE_SHARPSHOOTER));
	CHECK(paladin->addCondition(stanceCondition(AttrSubId_Sharpshooter)));
	CHECK(paladin->addCondition(stanceCondition(AttrSubId_Sharpshooter)));
	paladin->persistStances();
	paladin->restoreStances();
	CHECK(paladin->getStance() == STANCE_SHARPSHOOTER);
	CHECK(paladin->hasStanceEffect(STANCE_SHARPSHOOTER));
	// Re-applying the stance merges into one condition: removing it once leaves none.
	auto applied = paladin->getCondition(CONDITION_ATTRIBUTES, CONDITIONID_COMBAT, AttrSubId_Sharpshooter);
	CHECK(applied != nullptr);
	paladin->removeCondition(applied, true);
	CHECK(!paladin->getCondition(CONDITION_ATTRIBUTES, CONDITIONID_COMBAT, AttrSubId_Sharpshooter));
	CHECK(paladin->addCondition(stanceCondition(AttrSubId_Sharpshooter)));

	// An Avatar bonus does not count as, or remove, the stance.
	CHECK(paladin->addCondition(
	    Condition::createCondition(CONDITIONID_COMBAT, CONDITION_ATTRIBUTES, 15000, 0, false, 265)));
	paladin->restoreStances();
	CHECK(paladin->getStance() == STANCE_SHARPSHOOTER);
	CHECK(paladin->getActiveCipStanceSpells()[0] == 313);

	// Promotion keeps the stance; a vocation change drops it with its bonus.
	auto promoted = player(VOC_PALADIN);
	CHECK(promoted->setStance(STANCE_DIVINE_DEFIANCE));
	CHECK(promoted->addCondition(stanceCondition(AttrSubId_DivineDefiance)));
	CHECK(promoted->setVocation(VOC_ROYAL_PALADIN));
	CHECK(promoted->getStance() == STANCE_DIVINE_DEFIANCE);
	CHECK(promoted->hasStanceEffect(STANCE_DIVINE_DEFIANCE));
	CHECK(promoted->setVocation(VOC_ELDER_DRUID));
	CHECK(promoted->getStance() == STANCE_NONE);
	CHECK(!promoted->getCondition(CONDITION_ATTRIBUTES, CONDITIONID_COMBAT, AttrSubId_DivineDefiance));
}

TEST_CASE(elemental_synthesis_uses_effective_magic_level_only_for_ice_and_earth)
{
	auto druid = player(VOC_ELDER_DRUID);
	druid->setGUID(8216);
	druid->setSpecialMagicLevelSkill(COMBAT_ICEDAMAGE, 7);
	druid->setSpecialMagicLevelSkill(COMBAT_EARTHDAMAGE, 3);
	CHECK(druid->setStance(STANCE_ELEMENTAL_SYNTHESIS));
	CHECK(druid->addCondition(stanceCondition(AttrSubId_DruidElementalSynthesis)));
	CHECK(druid->getActiveCipStanceSpells()[0] == 319);

	int32_t previous = 0;
	for (const int32_t level : {100, 109, 200, 207, 300, 500, 1000}) {
		druid->setVarStats(STAT_MAGICPOINTS, level - previous);
		previous = level;
		CHECK(druid->getMagicLevel() == static_cast<uint32_t>(level));
		CHECK(druid->getSpecialMagicLevel(COMBAT_ICEDAMAGE) == 7 + level / 10);
		CHECK(druid->getSpecialMagicLevel(COMBAT_EARTHDAMAGE) == 3 + level / 10);
		CHECK(druid->getCombatMagicLevel(COMBAT_ICEDAMAGE) == level + 7 + level / 10);
		CHECK(druid->getCombatMagicLevel(COMBAT_EARTHDAMAGE) == level + 3 + level / 10);
		CHECK(druid->getCombatMagicLevel(COMBAT_FIREDAMAGE) == level);
		CHECK(druid->getCombatMagicLevel(COMBAT_HEALING) == level);
	}
	druid->persistStances();
	druid->restoreStances();
	CHECK(druid->getSpecialMagicLevel(COMBAT_ICEDAMAGE) == 107);
	CHECK(druid->setStance(STANCE_SHARED_CONSERVATION));
	CHECK(druid->addCondition(stanceCondition(AttrSubId_DruidSharedConservation)));
	CHECK(!druid->hasStanceEffect(STANCE_ELEMENTAL_SYNTHESIS));
	CHECK(druid->getActiveCipStanceSpells()[0] == 309);
	CHECK(druid->getSpecialMagicLevel(COMBAT_ICEDAMAGE) == 7);
	CHECK(druid->setStance(STANCE_NONE));
	CHECK(druid->getActiveCipStanceSpells()[0] == 0);
	CHECK(!druid->hasStanceEffect(STANCE_SHARED_CONSERVATION));
}

namespace {
void heal(Player& caster, Player& target, int32_t amount, std::string_view spellName, bool critical = false)
{
	CombatDamage damage;
	damage.origin = ORIGIN_SPELL;
	damage.instantSpellName = spellName;
	damage.primary.type = COMBAT_HEALING;
	damage.primary.value = amount;
	damage.critical = critical;
	CHECK(g_game.combatChangeHealth(&caster, &target, damage));
}

struct PartyMember
{
	std::shared_ptr<StaticTile> tile;
	std::shared_ptr<Player> character;
	Connection_ptr connection;
	ProtocolGame_ptr protocol;

	PartyMember(asio::io_context& io, const Position& position) :
	    tile(std::make_shared<StaticTile>(position.x, position.y, position.z)),
	    character(player(VOC_ELDER_DRUID)), connection(std::make_shared<Connection>(io, nullptr)),
	    protocol(std::make_shared<ProtocolGame>(connection))
	{
		character->setID();
		character->setMaxHealth(30000);
		character->setHealth(1000);
		character->setParent(tile.get());
		character->client = std::make_shared<ProtocolSpectator>(protocol);
		ProtocolGameAuditTestAccess::bind(*protocol, character);
	}
	~PartyMember()
	{
		OutputMessagePool::getInstance().removeProtocolFromAutosend(protocol);
		character->client.reset();
		ProtocolGameAuditTestAccess::bind(*protocol, nullptr);
		character->setParent(nullptr);
	}
};
}

TEST_CASE(shared_conservation_scales_only_eligible_self_heals)
{
	auto druid = player(VOC_ELDER_DRUID);
	druid->setMaxHealth(30000);
	druid->setHealth(1000);
	heal(*druid, *druid, 1000, "Intense Healing");
	CHECK(druid->getHealth() == 2000);
	CHECK(druid->setStance(STANCE_SHARED_CONSERVATION));
	auto legacy = stanceCondition(AttrSubId_DruidSharedConservation);
	legacy->setParam(CONDITION_PARAM_BUFF_HEALINGRECEIVED, 110);
	CHECK(druid->addCondition(std::move(legacy)));
	CHECK(druid->getConditionParamPercent(CONDITION_PARAM_BUFF_HEALINGRECEIVED) == 100);
	for (const int32_t amount : {1000, 2000, 3000, 5000, 10000, 1003}) {
		druid->setHealth(1000);
		heal(*druid, *druid, amount, "Intense Healing");
		CHECK(druid->getHealth() == 1000 + amount + amount / 10);
	}
	druid->setHealth(1000);
	heal(*druid, *druid, 1000, "");
	CHECK(druid->getHealth() == 2000);
	auto other = player(VOC_ELDER_DRUID);
	druid->setHealth(1000);
	heal(*other, *druid, 1000, "Intense Healing");
	CHECK(druid->getHealth() == 2000);
	druid->setHealth(29900);
	heal(*druid, *druid, 1000, "Intense Healing");
	CHECK(druid->getHealth() == 30000);
}

TEST_CASE(shared_conservation_uses_one_party_heal_from_actual_hp_restored)
{
	asio::io_context io;
	PartyMember druid(io, {1400, 1400, 7});
	PartyMember primary(io, {1400, 1401, 7});
	PartyMember low(io, {1401, 1401, 7});
	PartyMember far(io, {1500, 1500, 7});
	PartyMember floor(io, {1401, 1400, 6});
	PartyMember offline(io, {1401, 1400, 7});
	PartyMember instance(io, {1401, 1400, 7});
	auto party = std::make_shared<Party>(druid.character.get());
	druid.character->setParty(party.get());
	for (auto* member : {&primary, &low, &far, &floor, &offline, &instance}) {
		party->getMembers().push_back(member->character);
		member->character->setParty(party.get());
	}
	offline.connection.reset();
	instance.character->setInstanceID(99);
	for (auto* member : {&far, &floor, &offline, &instance}) {
		member->character->setHealth(10);
	}
	party->getMembers().push_back(druid.character);
	CHECK(druid.character->getParty() == party.get());
	CHECK(druid.character->getPosition() == Position(1400, 1400, 7));
	CHECK(low.character->getPosition() == Position(1401, 1401, 7));
	CHECK(druid.character->canSee(low.character->getPosition()));
	CHECK(druid.character->canSeeCreature(low.character.get()));
	CHECK(low.character->client->protocol()->getConnection() == low.connection);
	druid.character->setHealth(1200);
	CHECK(druid.character->setStance(STANCE_SHARED_CONSERVATION));
	CHECK(druid.character->addCondition(stanceCondition(AttrSubId_DruidSharedConservation)));
	heal(*druid.character, *primary.character, 5000, "Heal Friend", true);
	CHECK(primary.character->getHealth() == 6000);
	CHECK(low.character->getHealth() == 2500);
	CHECK(druid.character->getHealth() == 1200);

	primary.character->setHealth(29000);
	heal(*druid.character, *primary.character, 5000, "Nature's Embrace");
	CHECK(primary.character->getHealth() == 30000);
	CHECK(druid.character->getHealth() == 1500);
	heal(*druid.character, *primary.character, 5000, "Nature's Embrace");
	CHECK(druid.character->getHealth() == 1500);
	for (auto* member : {&far, &floor, &offline, &instance}) {
		CHECK(member->character->getHealth() == 10);
	}

	low.character->setHealth(0);
	druid.character->setHealth(30000);
	primary.character->setHealth(1000);
	heal(*druid.character, *primary.character, 5000, "Heal Friend");
	CHECK(primary.character->getHealth() == 6000);
	CHECK(low.character->getHealth() == 0);
	CHECK(druid.character->getHealth() == 30000);
}

int main()
{
	if (!g_vocations.loadFromXml()) {
		return 77;
	}
	return tfs::tests::run();
}
