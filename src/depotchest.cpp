// Copyright 2023 The Forgotten Server Authors. All rights reserved.
// Use of this source code is governed by the GPL-2.0 License that can be found in the LICENSE file.

#include "otpch.h"

#include "depotchest.h"

#include "player.h"
#include "tools.h"

DepotChest::DepotChest(uint16_t type) : Container(type) {}

ReturnValue DepotChest::queryAdd(int32_t index, const Thing& thing, uint32_t count, uint32_t flags,
                                 Creature* actor /* = nullptr*/) const
{
	const Item* item = thing.getItem();
	if (item == nullptr) {
		return RETURNVALUE_NOTPOSSIBLE;
	}

	bool skipLimit = hasBitSet(FLAG_NOLIMIT, flags);
	if (!skipLimit) {
		uint32_t addCount = 0;

		// Splitting a stack makes a new item even inside this chest.
		if ((item->isStackable() && item->getItemCount() != count)) {
			addCount = 1;
		}

		// The top parent of anything in the chest is the locker, never the chest, so the chest has to be
		// looked for among the item's parents: a move inside this chest (between its boxes and the
		// containers in them) adds nothing, while an item from anywhere else brings all it holds.
		if (findDepotChest(item->getParent()) != this) {
			if (const Container* container = item->getContainer()) {
				addCount = container->getItemHoldingCount() + 1;
			} else {
				addCount = 1;
			}
		}

		// A whole stack merged into a stack already in the chest adds no item either.
		if (addCount != 0 && mergesWholeIntoStack(*this, *item, index, count, actor)) {
			addCount = 0;
		}

		// Only a move that adds items is checked, so a chest at or over its limit (a premium account that
		// expired) can still be rearranged while nothing new enters it.
		if (addCount != 0 && getItemHoldingCount() + addCount > maxDepotItems) {
			return RETURNVALUE_DEPOTISFULL;
		}
	}

	return Container::queryAdd(index, thing, count, flags, actor);
}

bool mergesWholeIntoStack(const Container& container, const Item& item, int32_t index, uint32_t count,
                          const Creature* actor)
{
	// Mirrors the merge in Game::internalMoveItem: Container::queryDestination points index at the
	// stack, and the move merges into it when the items are equal, the stack is in the destination
	// instance (the actor's, for a container on a tile) and it has room for the whole count. Without a
	// player the instance is not known here, so nothing is taken as a merge and the limit still applies.
	if (index < 0 || count == 0 || !item.isStackable()) {
		return false;
	}

	const Player* player = actor ? actor->getPlayer() : nullptr;
	if (!player) {
		return false;
	}

	const auto stack = container.getItemByIndex(index);
	if (!stack || stack.get() == &item || !stack->equalsIgnoringInstance(&item)) {
		return false;
	}

	const uint32_t destinationInstanceId = container.getTile() ? player->getInstanceID() : 0;
	if (stack->getInstanceID() != destinationInstanceId) {
		return false;
	}

	return stack->getItemCount() < stack->getStackSize() &&
	       count <= static_cast<uint32_t>(stack->getStackSize() - stack->getItemCount());
}

const DepotChest* findDepotChest(const Cylinder* cylinder)
{
	for (; cylinder; cylinder = cylinder->getParent()) {
		if (const DepotChest* chest = dynamic_cast<const DepotChest*>(cylinder)) {
			return chest;
		}
	}
	return nullptr;
}

ReturnValue DepotChest::queryRemove(const Thing& thing, uint32_t count, uint32_t flags,
                                    Creature* actor /* = nullptr */) const
{
	const Item* item = thing.getItem();
	if (item && item->getID() >= ITEM_DEPOT_BOX_1 && item->getID() <= ITEM_DEPOT_BOX_17) {
		return RETURNVALUE_NOTPOSSIBLE;
	}

	return Container::queryRemove(thing, count, flags, actor);
}

Cylinder* DepotChest::queryDestination(int32_t& index, const Thing& thing, Item** destItem, uint32_t& flags,
                                       uint32_t destinationInstanceId)
{
	const Item* item = thing.getItem();
	if (item && item->getID() >= ITEM_DEPOT_BOX_1 && item->getID() <= ITEM_DEPOT_BOX_17) {
		return Container::queryDestination(index, thing, destItem, flags, destinationInstanceId);
	}

	if (index == INDEX_WHEREEVER) {
		for (const auto& it : itemlist) {
			if (it->getID() >= ITEM_DEPOT_BOX_1 && it->getID() <= ITEM_DEPOT_BOX_17) {
				Container* box = it->getContainer();
				if (box && box->getItemHoldingCount() < box->capacity()) {
					index = INDEX_WHEREEVER;
					*destItem = nullptr;
					return box->queryDestination(index, thing, destItem, flags, destinationInstanceId);
				}
			}
		}
	}

	return Container::queryDestination(index, thing, destItem, flags, destinationInstanceId);
}

void DepotChest::postAddNotification(Thing* thing, const Cylinder* oldParent, int32_t index, cylinderlink_t)
{
	Cylinder* parent = getParent();
	if (parent != nullptr) {
		parent->postAddNotification(thing, oldParent, index, LINK_PARENT);
	}

	save = true;
}

void DepotChest::postRemoveNotification(Thing* thing, const Cylinder* newParent, int32_t index, cylinderlink_t)
{
	Cylinder* parent = getParent();
	if (parent != nullptr) {
		parent->postRemoveNotification(thing, newParent, index, LINK_PARENT);
	}

	save = true;
}

DepotBox::DepotBox(uint16_t type) : Container(type) {}

/*Cylinder* DepotChest::getParent() const
{
    if (parent) {
        return parent->getParent();
    }
    return nullptr;
}*/
