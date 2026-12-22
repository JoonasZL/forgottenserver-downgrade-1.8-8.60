// Regression tests for the selective upstream fixes to damage condition timing
// (forgottenserver-downgrade #71 and #72), adapted to Baiak Black.

#include "../otpch.h"

#include "../condition.h"
#include "../creature.h"
#include "../tools.h"

#include "test_support.h"

namespace {

class SuppressedDamageCreature final : public Creature
{
public:
	const std::string& getName() const override { return name; }
	const std::string& getNameDescription() const override { return name; }
	std::string getDescription(int32_t) const override { return name; }
	CreatureType_t getType() const override { return CREATURETYPE_MONSTER; }
	void setID() override {}
	void removeList() override {}
	void addList() override {}
	bool isSuppress(ConditionType_t) const override { return true; }

private:
	std::string name = "condition damage timing test creature";
};

SuppressedDamageCreature& creature()
{
	static SuppressedDamageCreature instance;
	return instance;
}

ConditionDamage fieldDamage(int32_t rounds)
{
	ConditionDamage condition(CONDITIONID_COMBAT, CONDITION_FIRE);
	CHECK(condition.setParam(CONDITION_PARAM_DELAYED, 1));
	CHECK(condition.addDamage(rounds, 1'000, -10));
	return condition;
}

} // namespace

// #71: a condition built long ago (a field's damage from items.xml, condition:addDamage at load) and
// copied when it is applied lasts its ticks from its start. Baiak's Condition copy constructor already
// drops the end time, so clone() starts clean; this test pins that behaviour.
TEST_CASE(a_copy_of_a_condition_built_earlier_lasts_its_ticks_from_its_start)
{
	ConditionDamage field = fieldDamage(7);
	field.setEndTime(1); // as if built when the server started, hours ago

	const Condition_ptr applied = field.clone();
	const int64_t startedAt = OTSYS_TIME();
	CHECK(applied->startCondition(&creature()));
	CHECK(applied->getEndTime() >= startedAt + field.getTicks());
	CHECK(applied->executeCondition(&creature(), 1'000));
}

// #71: a constant condition keeps the end time it was saved and loaded with.
TEST_CASE(a_constant_condition_keeps_the_end_time_it_was_loaded_with)
{
	const Condition_ptr condition = Condition::createCondition(CONDITIONID_DEFAULT, CONDITION_MUTED, 60'000);
	condition->setConstant(true);
	const int64_t savedEndTime = OTSYS_TIME() + 30'000;
	condition->setEndTime(savedEndTime);

	CHECK(condition->startCondition(&creature()));
	CHECK(condition->getEndTime() == savedEndTime);
}

// #72: the think interval drifting past the end time does not drop the last damage.
TEST_CASE(the_last_damage_runs_when_the_think_interval_drifts_past_the_end_time)
{
	const Condition_ptr condition = fieldDamage(3).clone();
	CHECK(condition->startCondition(&creature()));
	auto* damage = static_cast<ConditionDamage*>(condition.get());
	CHECK(damage->getTotalDamage() == 30);

	CHECK(condition->executeCondition(&creature(), 1'000));
	CHECK(condition->executeCondition(&creature(), 1'000));
	CHECK(damage->getTotalDamage() == 10);

	// The clock reached the end time while the last damage is still 100 ms away on the think interval.
	condition->setEndTime(OTSYS_TIME() - 1);
	CHECK(condition->executeCondition(&creature(), 900));
	CHECK(damage->getTotalDamage() == 10);
	CHECK(condition->getEndTime() >= OTSYS_TIME()); // hasCondition still sees it
	CHECK(condition->getTicks() == 100);             // and getTicks/the saved ticks agree

	// One think later the clock is past the moved end time too: the last damage runs and the condition
	// ends on that same call, with no extra tick.
	condition->setEndTime(OTSYS_TIME() - 1);
	CHECK(!condition->executeCondition(&creature(), 100));
	CHECK(damage->getTotalDamage() == 0);
}

// #72: once its damage list is done, a condition past its end time ends at once.
TEST_CASE(a_finished_damage_list_ends_the_condition_at_its_end_time)
{
	const Condition_ptr condition = fieldDamage(1).clone();
	CHECK(condition->startCondition(&creature()));
	condition->setEndTime(OTSYS_TIME() - 1);
	CHECK(!condition->executeCondition(&creature(), 1'000));
	CHECK(static_cast<ConditionDamage*>(condition.get())->getTotalDamage() == 0);
}

// #72: the extension is bounded by the damage list, whatever the intervals.
TEST_CASE(a_drifting_damage_condition_never_outlives_its_damage_list)
{
	const Condition_ptr condition = fieldDamage(5).clone();
	CHECK(condition->startCondition(&creature()));

	// The clock always ahead of the think interval: the worst drift.
	int32_t calls = 0;
	for (;;) {
		condition->setEndTime(OTSYS_TIME() - 1);
		if (!condition->executeCondition(&creature(), 700)) {
			break;
		}
		CHECK(++calls < 20);
	}
	CHECK(static_cast<ConditionDamage*>(condition.get())->getTotalDamage() == 0);
}

// #72: periodic damage (rounds = -1) keeps its own lifetime rules.
TEST_CASE(periodic_damage_conditions_are_unchanged)
{
	ConditionDamage periodic(CONDITIONID_COMBAT, CONDITION_POISON);
	CHECK(periodic.setParam(CONDITION_PARAM_DELAYED, 1));
	CHECK(periodic.addDamage(-1, 2'000, -5));
	const Condition_ptr condition = periodic.clone();
	CHECK(condition->startCondition(&creature()));
	condition->setEndTime(OTSYS_TIME() - 1);
	CHECK(condition->executeCondition(&creature(), 1'000)); // ticks == -1: endless until removed
	CHECK(condition->getTicks() == -1);
}

TFS_TEST_MAIN()
