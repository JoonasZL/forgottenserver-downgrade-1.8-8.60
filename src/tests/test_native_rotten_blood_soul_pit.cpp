// SPDX-License-Identifier: GPL-2.0-only
#include "../otpch.h"

#include "../configmanager.h"
#include "../monsters.h"
#include "../player.h"
#include "../rotten_blood.h"
#include "../soul_pit.h"
#include "test_support.h"

TEST_CASE(rotten_blood_regions_preserve_floor_specific_boundaries)
{
	using RottenBlood::Area;
	CHECK(RottenBlood::areaAt({33800, 31651, 13}) == Area::Jaded);
	CHECK(RottenBlood::areaAt({33800, 31651, 14}) == Area::None);
	CHECK(RottenBlood::areaAt({34135, 31931, 15}) == Area::Darklight);
	CHECK(RottenBlood::areaAt({33937, 31931, 14}) == Area::Gloom);
	CHECK(RottenBlood::areaAt({34002, 31658, 13}) == Area::Putrefactory);
	CHECK(RottenBlood::areaAt({32972, 32336, 15}) == Area::IchgahalLever);
	CHECK(RottenBlood::areaAt({32972, 32336, 14}) == Area::None);
	CHECK(RottenBlood::areaAt({155, 49, 7}) == Area::None);
}

TEST_CASE(rotten_blood_daily_checkpoint_uses_the_existing_storages)
{
	Player player{nullptr};
	const auto day = RottenBlood::dailyDate();
	player.loadStorageValue(90753, day - 1);
	player.loadStorageValue(90754, 4);
	CHECK(RottenBlood::dailyStage(player) == 1);
	CHECK(RottenBlood::advanceDailyStage(player, "Vemiath") == 0);
	CHECK(RottenBlood::advanceDailyStage(player, "Murcion") == 2);
	CHECK(RottenBlood::defeatedToday(player, "murcion"));
	CHECK(RottenBlood::advanceDailyStage(player, "Murcion") == 0);
	CHECK(player.getStorageValue(90753) == day);
	CHECK(player.getStorageValue(90754) == 2);
}

TEST_CASE(rotten_blood_daily_rounds_match_the_published_brasilia_schedule)
{
	using namespace std::chrono;
	const auto utc = sys_days{year{2026} / December / day{9}};
	const auto dateAt = [utc](hours hour, minutes minute = minutes{0}) {
		return RottenBlood::dailyDate(duration_cast<seconds>((utc + hour + minute).time_since_epoch()).count());
	};
	CHECK(dateAt(hours{12}, minutes{59}) == 202612082);
	CHECK(dateAt(hours{13}) == 202612091);
	CHECK(dateAt(hours{21}, minutes{59}) == 202612091);
	CHECK(dateAt(hours{22}) == 202612092);
}

TEST_CASE(soul_pit_mastery_reads_legacy_races_and_uses_the_baiak_cap)
{
	using namespace ConfigManager;
	CHECK(setInteger(ANIMUS_MASTERY_INITIAL_BPS, 200));
	CHECK(setInteger(ANIMUS_MASTERY_INCREMENT_BPS, 49));
	CHECK(setInteger(ANIMUS_MASTERY_CREATURE_LIMIT, 200));
	CHECK(setInteger(ANIMUS_MASTERY_MAXIMUM_BPS, 10000));
	Player player{nullptr};
	CHECK(SoulPit::masteryRate(player) == 0);
	player.loadStorageValue(SoulPit::masteryStorageBase, -1);
	player.loadStorageValue(SoulPit::masteryStorageBase + 18, 1);
	player.loadStorageValue(SoulPit::masteryStorageBase + 86, 0);
	CHECK(SoulPit::masteryCount(player) == 1);
	CHECK(SoulPit::hasMastery(player, 18));
	CHECK(!SoulPit::hasMastery(player, 86));
	CHECK(SoulPit::masteryRate(player) == 249);
	player.loadStorageValue(SoulPit::masteryStorageBase, 199);
	CHECK(SoulPit::masteryRate(player) == 9951);
	player.loadStorageValue(SoulPit::masteryStorageBase, 200);
	CHECK(SoulPit::masteryRate(player) == 10000);
	player.loadStorageValue(SoulPit::masteryStorageBase, 450);
	CHECK(SoulPit::masteryRate(player) == 10000);
}

TEST_CASE(soul_pit_configuration_requires_one_boss_in_the_final_wave)
{
	SoulPit::ArenaConfig config;
	config.from = {20, 20, 8};
	config.to = {30, 30, 8};
	config.arrival = {21, 21, 8};
	config.boss = {25, 25, 8};
	config.entrance = {{19, 21, 8}};
	config.maximumPlayers = 1;
	config.waves = {{{1}, 2000}, {{5}, 3000}, {{15}, 4000}, {{40, 40}, 5000}};
	CHECK(!SoulPit::configure(config));
	config.waves.back().stacks.pop_back();
	CHECK(SoulPit::configure(config));
	config.waves.front().stacks.push_back(40);
	CHECK(!SoulPit::configure(config));
}

TFS_TEST_MAIN()
