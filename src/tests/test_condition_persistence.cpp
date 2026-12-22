// Regression tests for the selective upstream fixes to condition persistence and experience rates
// (forgottenserver-downgrade #98, #99, #100), adapted to Baiak Black.

#include "../otpch.h"

#include "../condition.h"
#include "../player.h"

#include "test_support.h"

#include <array>

namespace {

constexpr std::array experienceRateParams = {
    CONDITION_PARAM_EXPERIENCERATE_BASE, CONDITION_PARAM_EXPERIENCERATE_LOW_LEVEL,
    CONDITION_PARAM_EXPERIENCERATE_BONUS, CONDITION_PARAM_EXPERIENCERATE_STAMINA};

constexpr std::array experienceRateTypes = {ExperienceRateType::BASE, ExperienceRateType::LOW_LEVEL,
                                            ExperienceRateType::BONUS, ExperienceRateType::STAMINA};

Condition_ptr attributes(int32_t ticks = 60'000)
{
	return Condition::createCondition(CONDITIONID_DEFAULT, CONDITION_ATTRIBUTES, ticks);
}

Condition_ptr fullAttributes()
{
	auto condition = attributes();
	CHECK(condition->setParam(CONDITION_PARAM_SKILL_SWORD, 7));
	CHECK(condition->setParam(CONDITION_PARAM_SKILL_SHIELD, -3));
	CHECK(condition->setParam(CONDITION_PARAM_SPECIALSKILL_CRITICALHITCHANCE, 11));
	CHECK(condition->setParam(CONDITION_PARAM_SPECIALSKILL_MANALEECHAMOUNT, 13));
	CHECK(condition->setParam(CONDITION_PARAM_STAT_MAXHITPOINTS, 250));
	CHECK(condition->setParam(CONDITION_PARAM_STAT_MAGICPOINTS, 2));
	for (size_t i = 0; i < experienceRateParams.size(); ++i) {
		CHECK(condition->setParam(experienceRateParams[i], 10 * static_cast<int32_t>(i + 1)));
	}
	return condition;
}

void requireFullAttributes(const Condition& condition)
{
	CHECK(condition.getType() == CONDITION_ATTRIBUTES);
	CHECK(condition.getParam(CONDITION_PARAM_SKILL_SWORD) == 7);
	CHECK(condition.getParam(CONDITION_PARAM_SKILL_SHIELD) == -3);
	CHECK(condition.getParam(CONDITION_PARAM_SPECIALSKILL_CRITICALHITCHANCE) == 11);
	CHECK(condition.getParam(CONDITION_PARAM_SPECIALSKILL_MANALEECHAMOUNT) == 13);
	CHECK(condition.getParam(CONDITION_PARAM_STAT_MAXHITPOINTS) == 250);
	CHECK(condition.getParam(CONDITION_PARAM_STAT_MAGICPOINTS) == 2);
	for (size_t i = 0; i < experienceRateParams.size(); ++i) {
		CHECK(condition.getParam(experienceRateParams[i]) == 10 * static_cast<int32_t>(i + 1));
	}
}

Condition_ptr mute(int32_t ticks = 30'000)
{
	return Condition::createCondition(CONDITIONID_DEFAULT, CONDITION_MUTED, ticks);
}

Condition_ptr light(uint8_t level, uint8_t color)
{
	auto condition = Condition::createCondition(CONDITIONID_DEFAULT, CONDITION_LIGHT, 60'000);
	CHECK(condition->setParam(CONDITION_PARAM_LIGHT_LEVEL, level));
	CHECK(condition->setParam(CONDITION_PARAM_LIGHT_COLOR, color));
	return condition;
}

// The same framing IOLoginData::savePlayer uses: each condition followed by CONDITIONATTR_END.
std::string save(std::initializer_list<Condition*> conditions)
{
	PropWriteStream stream;
	for (Condition* condition : conditions) {
		condition->serialize(stream);
		stream.write<uint8_t>(CONDITIONATTR_END);
	}
	return std::string(stream.getStream());
}

// The loop IOLoginData::loadPlayer runs: stops at the first condition it cannot create.
std::vector<Condition_ptr> load(const std::string& saved)
{
	PropStream stream;
	stream.init(saved.data(), saved.size());
	std::vector<Condition_ptr> loaded;
	for (Condition_ptr condition = Condition::createCondition(stream); condition;
	     condition = Condition::createCondition(stream)) {
		if (condition->unserialize(stream)) {
			loaded.push_back(std::move(condition));
		}
	}
	return loaded;
}

// The stream ConditionAttributes::serialize wrote before the experience rates got their own tag:
// the rates followed the special skills under CONDITIONATTR_SPECIALSKILLS.
std::string legacyAttributes(Condition& condition, int32_t extraRates = 0)
{
	PropWriteStream stream;
	condition.Condition::serialize(stream);
	for (int32_t i = SKILL_FIRST; i <= SKILL_LAST; ++i) {
		stream.write<uint8_t>(CONDITIONATTR_SKILLS);
		stream.write<int32_t>(i == SKILL_SWORD ? 7 : i == SKILL_SHIELD ? -3 : 0);
	}
	for (int32_t i = STAT_FIRST; i <= STAT_LAST; ++i) {
		stream.write<uint8_t>(CONDITIONATTR_STATS);
		stream.write<int32_t>(i == STAT_MAXHITPOINTS ? 250 : i == STAT_MAGICPOINTS ? 2 : 0);
	}
	stream.write<uint8_t>(CONDITIONATTR_DISABLEDEFENSE);
	stream.write<bool>(false);
	for (int32_t i = SPECIALSKILL_FIRST; i <= SPECIALSKILL_LAST; ++i) {
		stream.write<uint8_t>(CONDITIONATTR_SPECIALSKILLS);
		stream.write<int32_t>(i == SPECIALSKILL_CRITICALHITCHANCE ? 11 : i == SPECIALSKILL_MANALEECHAMOUNT ? 13 : 0);
	}
	for (int32_t i = 1; i <= 4 + extraRates; ++i) {
		stream.write<uint8_t>(CONDITIONATTR_SPECIALSKILLS);
		stream.write<int32_t>(10 * i);
	}
	stream.write<uint8_t>(CONDITIONATTR_END);
	return std::string(stream.getStream());
}

void requireRates(const Player& player, std::array<int32_t, 4> expected)
{
	for (size_t i = 0; i < experienceRateTypes.size(); ++i) {
		CHECK(player.getExperienceRate(experienceRateTypes[i]) == expected[i]);
	}
}

} // namespace

// #98: every attribute array, experience rates included, comes back where it was saved.
TEST_CASE(attribute_condition_round_trips_skills_special_skills_stats_and_experience_rates)
{
	auto condition = fullAttributes();
	const auto loaded = load(save({condition.get()}));
	CHECK(loaded.size() == 1);
	requireFullAttributes(*loaded.front());
}

// #98: the experience rates saved under the special skills tag are still recovered, in their own slots.
TEST_CASE(attribute_condition_saved_with_the_legacy_rate_tag_still_loads_its_rates)
{
	auto condition = fullAttributes();
	auto saved = legacyAttributes(*condition);
	auto following = mute();
	saved += save({following.get()});

	const auto loaded = load(saved);
	CHECK(loaded.size() == 2);
	requireFullAttributes(*loaded[0]);
	CHECK(loaded[1]->getType() == CONDITION_MUTED);
}

// #98: surplus values are read and dropped, so the condition and the ones saved after it still load.
TEST_CASE(attribute_condition_surplus_values_are_dropped_and_the_stream_stays_aligned)
{
	auto condition = fullAttributes();
	auto saved = legacyAttributes(*condition, 3);
	auto following = mute();
	saved += save({following.get()});

	const auto loaded = load(saved);
	CHECK(loaded.size() == 2);
	requireFullAttributes(*loaded[0]);
	CHECK(loaded[1]->getType() == CONDITION_MUTED);

	// Surplus skills, stats and rates in the current format too.
	PropWriteStream stream;
	condition->serialize(stream);
	for (int32_t i = 0; i < 5; ++i) {
		stream.write<uint8_t>(CONDITIONATTR_SKILLS);
		stream.write<int32_t>(99);
		stream.write<uint8_t>(CONDITIONATTR_STATS);
		stream.write<int32_t>(99);
		stream.write<uint8_t>(CONDITIONATTR_EXPERIENCERATE);
		stream.write<int32_t>(99);
	}
	stream.write<uint8_t>(CONDITIONATTR_END);
	std::string current(stream.getStream());
	current += save({following.get()});

	const auto reloaded = load(current);
	CHECK(reloaded.size() == 2);
	requireFullAttributes(*reloaded[0]);
	CHECK(reloaded[1]->getType() == CONDITION_MUTED);
}

// #98: a stream cut inside a value is an error, not a silently shortened condition.
TEST_CASE(attribute_condition_truncated_stream_is_rejected)
{
	auto condition = fullAttributes();
	const std::string saved = save({condition.get()});
	const std::string truncated = saved.substr(0, saved.size() - 3);

	PropStream stream;
	stream.init(truncated.data(), truncated.size());
	auto loaded = Condition::createCondition(stream);
	CHECK(loaded != nullptr);
	CHECK(!loaded->unserialize(stream));
}

// #100: a light condition keeps its level and colour, and every condition saved after it.
TEST_CASE(light_condition_round_trips_and_keeps_the_following_conditions)
{
	auto lit = light(8, 215);
	auto muted = mute();
	auto attrs = fullAttributes();
	auto cooldown = Condition::createCondition(CONDITIONID_DEFAULT, CONDITION_SPELLCOOLDOWN, 2'000, 0, false, 42);

	const auto loaded = load(save({lit.get(), muted.get(), attrs.get(), cooldown.get()}));
	CHECK(loaded.size() == 4);
	CHECK(loaded[0]->getType() == CONDITION_LIGHT);
	CHECK(loaded[0]->getParam(CONDITION_PARAM_LIGHT_LEVEL) == 8);
	CHECK(loaded[0]->getParam(CONDITION_PARAM_LIGHT_COLOR) == 215);
	CHECK(loaded[1]->getType() == CONDITION_MUTED);
	CHECK(loaded[1]->getTicks() == 30'000);
	requireFullAttributes(*loaded[2]);
	CHECK(loaded[3]->getType() == CONDITION_SPELLCOOLDOWN);
	CHECK(loaded[3]->getSubId() == 42);
}

// #100: the saved format is unchanged: colour and level are still written as uint32_t.
TEST_CASE(light_condition_wire_format_is_unchanged)
{
	auto lit = light(6, 206);
	PropWriteStream stream;
	lit->serialize(stream);
	const std::string_view bytes = stream.getStream();

	PropWriteStream expected;
	lit->Condition::serialize(expected);
	expected.write<uint8_t>(CONDITIONATTR_LIGHTCOLOR);
	expected.write<uint32_t>(206);
	expected.write<uint8_t>(CONDITIONATTR_LIGHTLEVEL);
	expected.write<uint32_t>(6);
	const std::string_view prefix = expected.getStream();
	CHECK(bytes.substr(0, prefix.size()) == prefix);
}

// #99: a condition without rates leaves the player's rates alone.
TEST_CASE(attribute_condition_without_rates_leaves_the_rates_alone)
{
	Player player(nullptr);
	auto potion = attributes();
	CHECK(potion->setParam(CONDITION_PARAM_STAT_MAGICPOINTS, 3));

	CHECK(potion->startCondition(&player));
	requireRates(player, {100, 100, 100, 100});
	potion->endCondition(&player);
	requireRates(player, {100, 100, 100, 100});
}

// #99: rates are added on start and taken off by the same amount on end.
TEST_CASE(attribute_condition_rates_are_added_and_taken_off)
{
	Player player(nullptr);
	auto boost = attributes();
	CHECK(boost->setParam(CONDITION_PARAM_EXPERIENCERATE_BONUS, 50));
	CHECK(boost->setParam(CONDITION_PARAM_EXPERIENCERATE_BASE, -20));

	CHECK(boost->startCondition(&player));
	requireRates(player, {80, 100, 150, 100});
	boost->endCondition(&player);
	requireRates(player, {100, 100, 100, 100});
}

// #99: a refreshed condition keeps its rates once, not zero times nor twice.
TEST_CASE(attribute_condition_refresh_keeps_the_rates_once)
{
	Player player(nullptr);
	auto boost = attributes();
	CHECK(boost->setParam(CONDITION_PARAM_EXPERIENCERATE_BONUS, 50));
	CHECK(boost->startCondition(&player));

	auto refresh = attributes(120'000);
	CHECK(refresh->setParam(CONDITION_PARAM_EXPERIENCERATE_BONUS, 50));
	boost->addCondition(&player, refresh.get());
	requireRates(player, {100, 100, 150, 100});

	auto stronger = attributes(180'000);
	CHECK(stronger->setParam(CONDITION_PARAM_EXPERIENCERATE_BONUS, 75));
	boost->addCondition(&player, stronger.get());
	requireRates(player, {100, 100, 175, 100});

	boost->endCondition(&player);
	requireRates(player, {100, 100, 100, 100});
}

// #99: two conditions stack, and ending one leaves the other's bonus and the other sources in place.
TEST_CASE(attribute_condition_ending_one_keeps_the_other_bonuses)
{
	Player player(nullptr);
	player.addExperienceRate(ExperienceRateType::BONUS, 10); // e.g. an equipped item ability

	auto first = attributes();
	CHECK(first->setParam(CONDITION_PARAM_EXPERIENCERATE_BONUS, 30));
	auto second = Condition::createCondition(CONDITIONID_COMBAT, CONDITION_ATTRIBUTES, 60'000, 0, false, 7);
	CHECK(second->setParam(CONDITION_PARAM_EXPERIENCERATE_BONUS, 20));

	CHECK(first->startCondition(&player));
	CHECK(second->startCondition(&player));
	requireRates(player, {100, 100, 160, 100});

	first->endCondition(&player);
	requireRates(player, {100, 100, 130, 100});
	second->endCondition(&player);
	requireRates(player, {100, 100, 110, 100});
}

// #99 + #98: a boost saved at logout is applied once at login and taken off when it ends.
TEST_CASE(attribute_condition_rates_survive_logout_and_login)
{
	auto boost = attributes();
	CHECK(boost->setParam(CONDITION_PARAM_EXPERIENCERATE_BONUS, 50));
	const auto loaded = load(save({boost.get()}));
	CHECK(loaded.size() == 1);

	Player player(nullptr);
	CHECK(loaded.front()->startCondition(&player));
	requireRates(player, {100, 100, 150, 100});
	loaded.front()->endCondition(&player);
	requireRates(player, {100, 100, 100, 100});
}

TFS_TEST_MAIN()
