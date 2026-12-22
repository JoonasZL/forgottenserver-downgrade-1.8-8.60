// Use of this source code is governed by the GPL-2.0 License in the LICENSE file.

#ifndef FS_AUTO_SELL_H
#define FS_AUTO_SELL_H

#include "item.h"

namespace AutoSell {
inline constexpr uint32_t PermanentStorage = 2999999;
inline constexpr uint32_t ExpiryStorage = 2999997;
inline constexpr uint32_t ExtraSlotsStorage = 2999996;
inline constexpr uint32_t PausedStorage = 2999995;
inline constexpr int64_t TimedDuration = 86400;
inline constexpr int64_t SlotsPerPurchase = 15;
inline constexpr int64_t SlotPurchaseLimit = 2;

[[nodiscard]] inline uint64_t unitPrice(const Item& item)
{
	const auto& type = Item::items[item.getID()];
	constexpr auto specialAttributes = static_cast<itemAttrTypes>(
	    ITEM_ATTRIBUTE_CUSTOM | ITEM_ATTRIBUTE_NAME | ITEM_ATTRIBUTE_DESCRIPTION |
	    ITEM_ATTRIBUTE_TEXT | ITEM_ATTRIBUTE_OWNER | ITEM_ATTRIBUTE_REWARDID |
	    ITEM_ATTRIBUTE_ATTACK | ITEM_ATTRIBUTE_ATTACK_SPEED | ITEM_ATTRIBUTE_ARMOR |
	    ITEM_ATTRIBUTE_DEFENSE | ITEM_ATTRIBUTE_EXTRADEFENSE | ITEM_ATTRIBUTE_HITCHANCE |
	    ITEM_ATTRIBUTE_SHOOTRANGE | ITEM_ATTRIBUTE_CLASSIFICATION | ITEM_ATTRIBUTE_DROPBONUS);

	if (type.sellPrice <= 0 || type.worth != 0 || item.getContainer() || !item.isCleanable() ||
	    !item.isMoveable() || item.getBed() || item.isStoreItem() || item.getTier() != 0 || item.hasImbuements() ||
	    item.hasAttribute(specialAttributes) || item.getImbuementSlots() > type.imbuementSlot ||
	    (item.hasAttribute(ITEM_ATTRIBUTE_CHARGES) && item.getCharges() != type.charges) ||
	    item.hasAttribute(ITEM_ATTRIBUTE_FLUIDTYPE)) {
		return 0;
	}
	return static_cast<uint64_t>(type.sellPrice);
}
} // namespace AutoSell

#endif
