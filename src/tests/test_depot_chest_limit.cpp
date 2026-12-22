// Regression tests for the selective upstream fixes to the depot chest item limit
// (forgottenserver-downgrade #64 and #109), adapted to Baiak Black's depot boxes.

#include "../otpch.h"

#include "../container.h"
#include "../depotchest.h"
#include "../depotlocker.h"
#include "../item.h"
#include "../player.h"
#include "../tile.h"

#include "test_support.h"

#include <filesystem>

namespace {

void ensureItemTypesLoaded()
{
	if (Item::items.size() != 0) {
		return;
	}

	const auto itemsPath = std::filesystem::path(__FILE__).parent_path().parent_path().parent_path() /
	                       "data/items/items.otb";
	CHECK(Item::items.loadFromOtb(itemsPath.string()));
}

struct ItemTypesLoaded
{
	ItemTypesLoaded() { ensureItemTypesLoaded(); }
};

// An opened depot: the locker on a tile, the chest in the locker, one depot box in the chest, a bag in
// the box and a stack of coins in the bag. The chest holds 4 items (box, bag, coins, platinum) and is full.
struct OpenedDepot : ItemTypesLoaded
{
	explicit OpenedDepot(bool onTile = true)
	{
		CHECK(boxItem && bagItem && coins && platinum);
		CHECK(box() && bag());
		if (onTile) {
			tile->internalAddThing(locker.get());
		}
		locker->internalAddThing(chest.get());
		chest->internalAddThing(boxItem.get());
		box()->internalAddThing(bagItem.get());
		bag()->internalAddThing(coins.get());
		chest->internalAddThing(platinum.get());
		chest->setMaxDepotItems(chest->getItemHoldingCount());
	}

	Container* box() const { return boxItem->getContainer(); }
	Container* bag() const { return bagItem->getContainer(); }

	std::unique_ptr<StaticTile> tile = std::make_unique<StaticTile>(100, 100, 7);
	std::shared_ptr<DepotLocker> locker = std::make_shared<DepotLocker>(ITEM_LOCKER);
	std::shared_ptr<DepotChest> chest = std::make_shared<DepotChest>(ITEM_DEPOT);
	std::shared_ptr<Item> boxItem = Item::CreateItem(ITEM_DEPOT_BOX_1);
	std::shared_ptr<Item> bagItem = Item::CreateItem(ITEM_BAG);
	std::shared_ptr<Item> coins = Item::CreateItem(ITEM_GOLD_COIN, 10);
	std::shared_ptr<Item> platinum = Item::CreateItem(ITEM_PLATINUM_COIN, 1);
};

ReturnValue add(Cylinder& to, const std::shared_ptr<Item>& item, uint32_t count, uint32_t flags = 0)
{
	return to.queryAdd(INDEX_WHEREEVER, *item, count, flags);
}

} // namespace

TEST_CASE(find_depot_chest_walks_the_parents)
{
	OpenedDepot depot;
	CHECK(findDepotChest(depot.coins->getParent()) == depot.chest.get());
	CHECK(findDepotChest(depot.bag()) == depot.chest.get());
	CHECK(findDepotChest(depot.chest.get()) == depot.chest.get());
	CHECK(findDepotChest(depot.locker.get()) == nullptr);
	CHECK(findDepotChest(nullptr) == nullptr);
}

// #64: nothing new enters a full chest, directly or through the containers in it.
TEST_CASE(a_full_depot_chest_takes_no_new_items_directly_or_nested)
{
	OpenedDepot depot;
	auto more = Item::CreateItem(ITEM_PLATINUM_COIN, 1);
	CHECK(add(*depot.chest, more, 1) == RETURNVALUE_DEPOTISFULL);
	CHECK(add(*depot.box(), more, 1) == RETURNVALUE_DEPOTISFULL);
	CHECK(add(*depot.bag(), more, 1) == RETURNVALUE_DEPOTISFULL);
}

// #64: a container brings everything it holds.
TEST_CASE(a_container_with_items_counts_all_it_holds)
{
	OpenedDepot depot;
	depot.chest->setMaxDepotItems(depot.chest->getItemHoldingCount() + 2);
	auto backpack = Item::CreateItem(ITEM_BAG);
	auto inside1 = Item::CreateItem(ITEM_PLATINUM_COIN, 1);
	auto inside2 = Item::CreateItem(ITEM_PLATINUM_COIN, 1);
	backpack->getContainer()->internalAddThing(inside1.get());
	CHECK(add(*depot.box(), backpack, 1) == RETURNVALUE_NOERROR); // bag + 1 = 2
	backpack->getContainer()->internalAddThing(inside2.get());
	CHECK(add(*depot.box(), backpack, 1) == RETURNVALUE_DEPOTISFULL); // bag + 2 = 3
}

// #109: items can be rearranged inside a full chest: between its boxes, containers and the chest.
TEST_CASE(moves_inside_a_full_depot_chest_are_allowed)
{
	OpenedDepot depot;
	CHECK(add(*depot.box(), depot.coins, 10) == RETURNVALUE_NOERROR);
	CHECK(add(*depot.bag(), depot.platinum, 1) == RETURNVALUE_NOERROR);
	CHECK(add(*depot.chest, depot.coins, 10) == RETURNVALUE_NOERROR);
}

// #109: the same holds while the depot is closed (the locker hangs from no tile).
TEST_CASE(moves_inside_a_closed_full_depot_chest_are_allowed)
{
	OpenedDepot depot(false);
	CHECK(add(*depot.box(), depot.coins, 10) == RETURNVALUE_NOERROR);
	auto more = Item::CreateItem(ITEM_PLATINUM_COIN, 1);
	CHECK(add(*depot.bag(), more, 1) == RETURNVALUE_DEPOTISFULL);
}

// #64/#109: splitting a stack makes a new item even inside the chest.
TEST_CASE(splitting_a_stack_inside_a_full_depot_chest_is_refused)
{
	OpenedDepot depot;
	CHECK(add(*depot.box(), depot.coins, 4) == RETURNVALUE_DEPOTISFULL);
	CHECK(add(*depot.chest, depot.coins, 4) == RETURNVALUE_DEPOTISFULL);

	depot.chest->setMaxDepotItems(depot.chest->getItemHoldingCount() + 1);
	CHECK(add(*depot.box(), depot.coins, 4) == RETURNVALUE_NOERROR);
}

// #109: a chest over its limit (premium expired) can be rearranged, and nothing new enters it.
TEST_CASE(a_depot_chest_over_its_limit_can_be_rearranged_but_takes_nothing_new)
{
	OpenedDepot depot;
	depot.chest->setMaxDepotItems(1);
	CHECK(add(*depot.box(), depot.coins, 10) == RETURNVALUE_NOERROR);
	CHECK(add(*depot.chest, depot.coins, 10) == RETURNVALUE_NOERROR);

	auto more = Item::CreateItem(ITEM_PLATINUM_COIN, 1);
	CHECK(add(*depot.box(), more, 1) == RETURNVALUE_DEPOTISFULL);
}

// An item from another depot is new to this one.
TEST_CASE(items_from_another_depot_chest_count_as_new)
{
	OpenedDepot first;
	OpenedDepot second;
	CHECK(add(*second.box(), first.coins, 10) == RETURNVALUE_DEPOTISFULL);
	second.chest->setMaxDepotItems(second.chest->getItemHoldingCount() + 1);
	CHECK(add(*second.box(), first.coins, 10) == RETURNVALUE_NOERROR);
}

// FLAG_NOLIMIT (scripts, item:moveTo) still skips the limit, nested or not.
TEST_CASE(the_no_limit_flag_skips_the_depot_chest_limit)
{
	OpenedDepot depot;
	auto more = Item::CreateItem(ITEM_PLATINUM_COIN, 1);
	CHECK(add(*depot.chest, more, 1, FLAG_NOLIMIT) == RETURNVALUE_NOERROR);
	CHECK(add(*depot.bag(), more, 1, FLAG_NOLIMIT) == RETURNVALUE_NOERROR);
}

// A player's whole stack merged into a stack already in a full chest adds no item.
TEST_CASE(merging_a_whole_stack_into_a_full_depot_chest_is_allowed)
{
	OpenedDepot depot;
	Player player(nullptr);
	auto more = Item::CreateItem(ITEM_GOLD_COIN, 5);
	const int32_t coinsIndex = depot.bag()->getThingIndex(depot.coins.get());
	CHECK(coinsIndex >= 0);
	CHECK(depot.bag()->queryAdd(coinsIndex, *more, 5, 0, &player) == RETURNVALUE_NOERROR);

	// Straight into a stack lying in the chest itself.
	auto platinum = Item::CreateItem(ITEM_PLATINUM_COIN, 1);
	const int32_t platinumIndex = depot.chest->getThingIndex(depot.platinum.get());
	CHECK(platinumIndex >= 0);
	CHECK(depot.chest->queryAdd(platinumIndex, *platinum, 1, 0, &player) == RETURNVALUE_NOERROR);
}

// Anything that is not a whole merge the move would really do still counts as new.
TEST_CASE(partial_or_unproven_merges_into_a_full_depot_chest_are_refused)
{
	OpenedDepot depot;
	Player player(nullptr);
	const int32_t coinsIndex = depot.bag()->getThingIndex(depot.coins.get());

	// The stack has room for 90 more: 95 would leave a new remainder stack.
	auto many = Item::CreateItem(ITEM_GOLD_COIN, 95);
	CHECK(depot.bag()->queryAdd(coinsIndex, *many, 95, 0, &player) == RETURNVALUE_DEPOTISFULL);

	// No player (a script): the destination instance is unknown, the limit applies.
	auto more = Item::CreateItem(ITEM_GOLD_COIN, 5);
	CHECK(depot.bag()->queryAdd(coinsIndex, *more, 5, 0) == RETURNVALUE_DEPOTISFULL);

	// Another item kind at that index.
	auto platinum = Item::CreateItem(ITEM_PLATINUM_COIN, 1);
	CHECK(depot.bag()->queryAdd(coinsIndex, *platinum, 1, 0, &player) == RETURNVALUE_DEPOTISFULL);

	// No index: the move goes wherever, not into a known stack.
	CHECK(depot.bag()->queryAdd(INDEX_WHEREEVER, *more, 5, 0, &player) == RETURNVALUE_DEPOTISFULL);

	// A stack of another instance is never merged into by Game::internalMoveItem.
	depot.coins->setInstanceID(7);
	CHECK(depot.bag()->queryAdd(coinsIndex, *more, 5, 0, &player) == RETURNVALUE_DEPOTISFULL);
}

// Containers outside any depot are untouched.
TEST_CASE(containers_outside_a_depot_are_unchanged)
{
	ensureItemTypesLoaded();
	auto bagItem = Item::CreateItem(ITEM_BAG);
	auto more = Item::CreateItem(ITEM_PLATINUM_COIN, 1);
	CHECK(add(*bagItem->getContainer(), more, 1) == RETURNVALUE_NOERROR);
}

TFS_TEST_MAIN()
