// Copyright 2023 The Forgotten Server Authors. All rights reserved.
// Use of this source code is governed by the GPL-2.0 License that can be found in the LICENSE file.

#include "otpch.h"

#include "save_manager.h"

#include "iomapserialize.h"

#include "bed.h"
#include "game.h"
#include "tools.h"
#include "logger.h"
#include <fmt/format.h>
#include "stats.h"

extern Game g_game;

namespace {
enum class BedOrigin { Legacy, Player, Map };
constexpr std::string_view bedOriginKey = "__tfs_house_bed_origin_v1";

// Keep the on-disk attribute format backward-readable. New saves put this
// reserved custom attribute first; consume it without mutating the live item.
bool readBedOrigin(PropStream& stream, BedOrigin& origin)
{
	auto probe = stream;
	uint8_t attribute;
	uint64_t count;
	if (!probe.read(attribute) || attribute != ATTR_CUSTOM_ATTRIBUTES || !probe.read(count) || count != 1) return true;
	const auto [key, ok] = probe.readString();
	if (!ok || key != bedOriginKey) return true;
	ItemAttributes::CustomAttribute value;
	if (!value.unserialize(probe)) return false;
	const auto* flag = std::get_if<int64_t>(&value.value);
	if (!flag || (*flag != 0 && *flag != 1)) return false;
	origin = *flag == 1 ? BedOrigin::Map : BedOrigin::Player;
	stream = probe;
	return true;
}

bool mapSerializeCylinderOwnsThing(const Cylinder* cylinder, const Thing* thing)
{
	return cylinder && thing && thing->getParent() == cylinder && cylinder->getThingIndex(thing) != -1;
}

std::array<uint16_t, 5> getBedTransformIds(const ItemType& itemType)
{
	if (!itemType.isBed()) {
		return {};
	}

	return {itemType.id, itemType.transformToFree, itemType.transformToOnUse[PLAYERSEX_FEMALE],
	        itemType.transformToOnUse[PLAYERSEX_MALE], itemType.rotateTo};
}

std::string_view persistentFixtureTypeName(const ItemType& itemType)
{
	if (itemType.isBed()) {
		return "bed";
	}
	if (itemType.isDoor()) {
		return "door";
	}
	return "static";
}

void logStaleHouseFixture(const Tile* tile, uint16_t mapId, uint16_t persistedId, std::string_view fixtureType)
{
	if (!tile) {
		return;
	}

	const Position& position = tile->getPosition();
	g_logger().warn("[HousePersistence] stale fixture ignored: position={},{},{} mapId={} persistedId={} type={} "
	                "reason=different-family action=keep-map-fixture",
	                position.x, position.y, position.z, mapId, persistedId, fixtureType);
}

Container* findReplacementStaticContainer(Tile* tile)
{
	Container* replacement = nullptr;
	const TileItemVector* items = tile ? tile->getItemList() : nullptr;
	if (!items) {
		return nullptr;
	}

	for (const auto& item : *items) {
		const ItemType& itemType = Item::items[item->getID()];
		Container* candidate = item->getContainer();
		if (!candidate || itemType.moveable || itemType.forceSerialize) {
			continue;
		}
		if (replacement) {
			return nullptr;
		}
		replacement = candidate;
	}
	return replacement;
}

void transferContainerContents(Container* source, Container* destination)
{
	if (!source || !destination) {
		return;
	}

	const ItemVector contents = source->getItems();
	for (const auto& item : contents) {
		if (destination->size() >= destination->capacity()) {
			break;
		}
		if (!item || source->getThingIndex(item.get()) == -1) {
			continue;
		}

		source->removeThing(item.get(), item->getItemCount());
		destination->internalAddThing(item.get());
		if (!mapSerializeCylinderOwnsThing(destination, item.get())) {
			// Keep ownership in the temporary container so the caller can try a
			// fallback destination without losing the item.
			source->internalAddThing(item.get());
		}
	}
}
} // namespace

bool IOMapSerialize::isSamePersistentFixtureFamily(const ItemType& mapType, const ItemType& persistedType)
{
	if (mapType.id == 0 || persistedType.id == 0) {
		return false;
	}
	if (mapType.id == persistedType.id) {
		return true;
	}

	if (mapType.isBed() && persistedType.isBed()) {
		const auto mapTransforms = getBedTransformIds(mapType);
		const auto persistedTransforms = getBedTransformIds(persistedType);
		return std::ranges::any_of(mapTransforms, [&](uint16_t mapId) {
			return mapId != 0 && std::ranges::find(persistedTransforms, mapId) != persistedTransforms.end();
		});
	}

	if (mapType.persistentTransformFamily != 0 || persistedType.persistentTransformFamily != 0) {
		return mapType.persistentTransformFamily != 0 &&
		       mapType.persistentTransformFamily == persistedType.persistentTransformFamily;
	}

	return false;
}

void IOMapSerialize::loadHouseItems(Map* map)
{
    AutoStat stat("loadHouseItems", "full");
    int64_t start = OTSYS_TIME();
    
    DBResult_ptr result = Database::getInstance().storeQuery(
        "SELECT `house_id`, `data` FROM `tile_store` ORDER BY `house_id`"
    );
    
    if (!result) {
        return;
    }
    
    size_t tileCount = 0;
    size_t itemCount = 0;
    
    {
        AutoStat statParse("loadHouseItems", "parse_tiles");
        
        do {
            auto attr = result->getString("data");
            PropStream propStream;
            propStream.init(attr.data(), attr.size());
            
            uint16_t x, y;
            uint8_t z;
            if (!propStream.read<uint16_t>(x) || !propStream.read<uint16_t>(y) || !propStream.read<uint8_t>(z)) {
                continue;
            }
            
            Tile* tile = map->getTile(x, y, z);
            if (!tile) {
                continue;
            }
            
            uint32_t item_count;
            if (!propStream.read<uint32_t>(item_count)) {
                continue;
            }
            
            tileCount++;
            itemCount += item_count;
            
            std::vector<Item*> restoredMapBeds;
            while (item_count--) {
                if (!loadItem(propStream, tile, &restoredMapBeds)) break;
            }
        } while (result->next());
    }
    
    LOG_INFO(fmt::format(">> Loaded house items in: [\033[1;33m{:.3f}\033[0m] s ([\033[1;33m{}\033[0m] tiles, [\033[1;33m{}\033[0m] items)",
                         (OTSYS_TIME() - start) / 1000., tileCount, itemCount));
}

namespace {
// tile_store rows last committed by saveHouseItems, per house, as the exact bytes
// of every row (length-prefixed). Dispatcher thread only. When this snapshot is
// invalid, the next save compares against the rows currently in the database.
struct CommittedHouseItems
{
	std::unordered_map<uint32_t, std::string> rows;
	bool valid = false;

	void invalidate()
	{
		rows.clear();
		valid = false;
	}
};

CommittedHouseItems committedHouseItems;

void appendHouseTileSnapshot(std::string& snapshot, std::string_view attributes)
{
	const auto size = static_cast<uint32_t>(attributes.size());
	snapshot.append(reinterpret_cast<const char*>(&size), sizeof(size));
	snapshot.append(attributes);
}

bool loadCommittedHouseItems(Database& db, std::unordered_map<uint32_t, std::string>& rows)
{
	auto result = db.storeQuery("SELECT `house_id`, `data` FROM `tile_store` ORDER BY `house_id`");
	if (!result) {
		return db.getLastErrno() == 0;
	}
	do {
		appendHouseTileSnapshot(rows[result->getNumber<uint32_t>("house_id")], result->getString("data"));
	} while (result->next());
	return true;
}
} // namespace

IOMapSerialize::HouseSnapshot IOMapSerialize::captureHouses(bool metadata, bool items)
{
	HouseSnapshot snapshot;
	PropWriteStream stream;
	for (const auto& [id, house] : g_game.map.houses.getHouses()) {
		auto& state = snapshot[id];
		state.blocked = house->isPersistenceBlocked();
		if (state.blocked) {
			continue;
		}
		if (metadata) {
			state.type = static_cast<uint32_t>(house->getType());
			state.owner = house->getOwner();
			state.paid = house->getPaidUntil();
			state.warnings = house->getPayRentWarnings();
			state.protectedHouse = house->getProtected();
			state.name = house->getName();
			state.town = house->getTownId();
			state.rent = house->getRent();
			state.size = house->getTileCount();
			state.beds = house->getBedCount();
			auto addList = [&](uint32_t listId, std::optional<std::string_view> value) {
				if (value && !value->empty()) {
					state.lists.emplace_back(listId, *value);
				}
			};
			addList(tfs::to_underlying(GUEST_LIST), house->getAccessList(GUEST_LIST));
			addList(tfs::to_underlying(SUBOWNER_LIST), house->getAccessList(SUBOWNER_LIST));
			for (const auto& door : house->getDoors()) {
				addList(door->getDoorId(), door->getAccessList());
			}
			std::ranges::sort(state.lists);
		}
		if (items) {
			for (const auto& weakTile : house->getTiles()) {
				if (auto tile = weakTile.lock()) {
					saveTile(stream, tile.get());
					if (const auto data = stream.getStream(); !data.empty()) {
						appendHouseTileSnapshot(state.tileSnapshot, data);
						state.tiles.emplace_back(data);
						stream.clear();
					}
				}
			}
		}
	}
	return snapshot;
}

bool IOMapSerialize::saveHouseItems()
{
	g_saveManager.waitForWorldSave();
	return saveHouseItems(captureHouses(false, true));
}

bool IOMapSerialize::saveHouseItems(const HouseSnapshot& houses)
{
	const auto start = std::chrono::steady_clock::now();
	Database& db = Database::getInstance();

	// Snapshots point into the owning immutable map. A null snapshot removes a retired house.
	std::vector<std::pair<uint32_t, const HouseState*>> changed;
	const bool cold = !committedHouseItems.valid;
	DBTransaction transaction;
	if (cold && !transaction.begin()) {
		return false;
	}
	std::unordered_map<uint32_t, std::string> persisted;
	if (cold && !loadCommittedHouseItems(db, persisted)) {
		return false;
	}
	const auto& previous = cold ? persisted : committedHouseItems.rows;
	size_t tileRows = 0;
	for (const auto& [id, state] : houses) {
		if (state.blocked) {
			committedHouseItems.rows.erase(id);
			persisted.erase(id);
			continue;
		}
		tileRows += state.tiles.size();
		const auto committed = previous.find(id);
		if (committed != previous.end() && committed->second == state.tileSnapshot) {
			continue;
		}
		if (cold && committed == previous.end() && state.tileSnapshot.empty()) {
			persisted.try_emplace(id);
			continue;
		}
		changed.emplace_back(id, &state);
	}

	for (auto it = persisted.begin(); it != persisted.end();) {
		if (!houses.contains(it->first)) {
			changed.emplace_back(it->first, nullptr);
			it = persisted.erase(it);
		} else {
			++it;
		}
	}

	if (changed.empty()) {
		if (cold) {
			if (!transaction.commit()) {
				return false;
			}
			committedHouseItems.rows = std::move(persisted);
			committedHouseItems.valid = true;
		}
		LOG_INFO(fmt::format(">> Saved house items in: \033[1;33m{:.3f}\033[0m s (unchanged, {} tile rows)",
		                     std::chrono::duration<double>(std::chrono::steady_clock::now() - start).count(), tileRows));
		return true;
	}

	if (!cold && !transaction.begin()) {
		return false;
	}

	std::string query = "DELETE FROM `tile_store` WHERE `house_id` IN (";
	for (size_t i = 0; i < changed.size(); ++i) {
		query += fmt::format("{}{:d}", i ? "," : "", changed[i].first);
	}
	query += ')';
	if (!db.executeQuery(query)) {
		committedHouseItems.invalidate();
		return false;
	}

	DBInsert stmt("INSERT INTO `tile_store` (`house_id`, `data`) VALUES ");
	{
		AutoStat statExec("saveHouseItems", "execute_query");
		for (const auto& [id, state] : changed) {
			if (!state) {
				continue;
			}
			for (const auto& attributes : state->tiles) {
				if (!stmt.addRow(fmt::format("{:d}, {:s}", id, db.escapeString(attributes)))) {
					committedHouseItems.invalidate();
					return false;
				}
			}
		}
		if (!stmt.execute()) {
			committedHouseItems.invalidate();
			return false;
		}
	}

	if (!transaction.commit()) {
		// The outcome may be unknown: forget everything so the next save rewrites all houses.
		committedHouseItems.invalidate();
		return false;
	}

	if (cold) {
		committedHouseItems.rows = std::move(persisted);
	}
	for (const auto& [id, state] : changed) {
		if (state) {
			committedHouseItems.rows.insert_or_assign(id, state->tileSnapshot);
		}
	}
	committedHouseItems.valid = true;
	LOG_INFO(fmt::format(">> Saved house items in: \033[1;33m{:.3f}\033[0m s ({} of {} house(s) written, {} tile rows, {})",
	                     std::chrono::duration<double>(std::chrono::steady_clock::now() - start).count(),
	                     changed.size(), houses.size(), tileRows,
	                     cold ? "database baseline" : "incremental"));
	return true;
}

bool IOMapSerialize::loadContainer(PropStream& propStream, Container* container)
{
	while (container->serializationCount > 0) {
		if (!loadItem(propStream, container)) {
			LOG_WARN(fmt::format("[Warning - IOMapSerialize::loadContainer] Unserialization error for container item: {}", container->getID()));
			return false;
		}
		container->serializationCount--;
	}

	uint8_t endAttr;
	if (!propStream.read<uint8_t>(endAttr) || endAttr != 0) {
		LOG_WARN(fmt::format("[Warning - IOMapSerialize::loadContainer] Unserialization error for container item: {}", container->getID()));
		return false;
	}
	return true;
}

bool IOMapSerialize::loadItem(PropStream& propStream, Cylinder* parent, std::vector<Item*>* restoredMapBeds)
{
	uint16_t id;
	if (!propStream.read<uint16_t>(id)) {
		return false;
	}

	Tile* tile = nullptr;
	if (parent->getParent() == nullptr) {
		tile = parent->getTile();
	}

	const ItemType& iType = Item::items[id];
	BedOrigin origin = BedOrigin::Legacy;
	if (iType.isBed() && !readBedOrigin(propStream, origin)) return false;
	// A map-installed bed may have moveable OTB flags. Restore its saved state
	// onto that fixture instead of creating a duplicate on each startup. Beds
	// placed by players (and unrelated families) retain normal item restoration.
	Item* mapBed = nullptr;
	if (tile && iType.isBed() && origin != BedOrigin::Player) {
		if (const auto* items = tile->getItemList()) {
			for (const auto& candidate : *items) {
				if (!candidate->isLoadedFromMap() || !candidate->getBed() ||
				    (restoredMapBeds && std::ranges::find(*restoredMapBeds, candidate.get()) != restoredMapBeds->end()) ||
				    !isSamePersistentFixtureFamily(Item::items[candidate->getID()], iType)) {
					continue;
				}
				if (!mapBed || candidate->getID() == id) mapBed = candidate.get();
				if (mapBed->getID() == id) break; // Exact identity wins over related states.
			}
		}
	}
	if (origin == BedOrigin::Map && !mapBed) {
		// Proven map-origin state with no matching fixture is stale. Consume
		// attributes without BedItem's sleeper registration / database effects.
		Item discarded(id);
		if (!discarded.unserializeAttr(propStream)) return false;
		const auto current = tile ? tile->getBedItem() : nullptr;
		logStaleHouseFixture(tile, current ? current->getID() : 0, id, "bed");
		return true;
	}
	const bool unmatchedLegacyBed = origin == BedOrigin::Legacy && iType.isBed() && !mapBed &&
	                                restoredMapBeds && !restoredMapBeds->empty();
	if (origin == BedOrigin::Player || unmatchedLegacyBed ||
	    (!mapBed && (iType.moveable || iType.forceSerialize || !tile))) {
		// create a new item
		auto item = Item::CreateItem(id);
		if (item) {
			if (item->unserializeAttr(propStream)) {
				Container* container = item->getContainer();
				if (container && !loadContainer(propStream, container)) {
					return false;
				}

				Item* raw = item.get();
				parent->internalAddThing(raw);
				if (!mapSerializeCylinderOwnsThing(parent, raw)) {
					return false;
				}

				raw->startDecaying();
				item.reset();
			} else {
				LOG_WARN(fmt::format("WARNING: Unserialization error in IOMapSerialize::loadItem() {}", id));
				return false;
			}
		}
	} else {
		// Stationary items like doors/beds/blackboards/bookcases. Exact identity
		// always wins; a transformed state is accepted only with family proof.
		Item* staticItem = mapBed;
		bool exactMatch = staticItem && staticItem->getID() == id;
		if (const TileItemVector* items = tile->getItemList(); items && !staticItem) {
			for (const auto& findItem : *items) {
				if (findItem->getID() == id) {
					staticItem = findItem.get();
					exactMatch = true;
					break;
				}
			}

			if (!staticItem && (iType.isDoor() || iType.isBed())) {
				for (const auto& findItem : *items) {
					const ItemType& mapType = Item::items[findItem->getID()];
					if (isSamePersistentFixtureFamily(mapType, iType)) {
						staticItem = findItem.get();
						break;
					}
				}
			}
		}

		if (staticItem) {
			if (staticItem->unserializeAttr(propStream)) {
				if (mapBed && restoredMapBeds) restoredMapBeds->push_back(mapBed);
				Container* container = staticItem->getContainer();
				if (container && !loadContainer(propStream, container)) {
					return false;
				}

				if (!exactMatch) {
					g_game.transformItem(staticItem, id);
				}
			} else {
				LOG_WARN(fmt::format("WARNING: Unserialization error in IOMapSerialize::loadItem() {}", id));
			}
		} else if (iType.isCarpet() || iType.wrapableTo != 0) {
			auto loadedItem = Item::CreateItem(id);
			if (loadedItem) {
				if (loadedItem->unserializeAttr(propStream)) {
					Container* container = loadedItem->getContainer();
					if (container && !loadContainer(propStream, container)) {
						return false;
					}

					Item* raw = loadedItem.get();
					parent->internalAddThing(raw);
					if (!mapSerializeCylinderOwnsThing(parent, raw)) {
						return false;
					}

					raw->startDecaying();
					loadedItem.reset();
				} else {
					LOG_WARN(fmt::format("WARNING: Unserialization error in IOMapSerialize::loadItem() {}", id));
					return false;
				}
			}
		} else {
			// The map changed since the last save, just read the attributes
			Item* changedFixture = nullptr;
			if (const TileItemVector* items = tile->getItemList(); items && (iType.isDoor() || iType.isBed())) {
				for (const auto& findItem : *items) {
					const ItemType& mapType = Item::items[findItem->getID()];
					if ((iType.isDoor() && mapType.isDoor()) || (iType.isBed() && mapType.isBed())) {
						changedFixture = findItem.get();
						break;
					}
				}
			}

			auto dummy = Item::CreateItem(id);
			if (dummy) {
				if (!dummy->unserializeAttr(propStream)) {
					LOG_WARN(fmt::format("WARNING: Unserialization error in IOMapSerialize::loadItem() {}", id));
					return false;
				}
				Container* container = dummy->getContainer();
				if (container) {
					if (!loadContainer(propStream, container)) {
						return false;
					}

					const size_t persistedContentCount = container->size();
					Container* replacementContainer = findReplacementStaticContainer(tile);
					if (replacementContainer) {
						transferContainerContents(container, replacementContainer);
					}

					// If there is no unambiguous replacement container, or a child
					// cannot be transferred, retain the old container itself as a
					// no-loss fallback instead of destroying player-owned data.
					if (!container->empty()) {
						Item* raw = dummy.get();
						tile->internalAddThing(raw);
						if (!mapSerializeCylinderOwnsThing(tile, raw)) {
							const Position& position = tile->getPosition();
							LOG_ERROR(fmt::format("[HousePersistence] could not preserve stale container {} at {},{},{}",
							                      id, position.x, position.y, position.z));
							return false;
						}
						raw->startDecaying();
						dummy.reset();
					}

					if (persistedContentCount != 0) {
						const Position& position = tile->getPosition();
						g_logger().warn("[HousePersistence] preserved {} item(s) from replaced static container {} "
						                "at {},{},{}",
						                persistedContentCount, id, position.x, position.y, position.z);
					}
				} else if (BedItem* bedItem = dynamic_cast<BedItem*>(dummy.get())) {
					uint32_t sleeperGUID = bedItem->getSleeper();
					if (sleeperGUID != 0) {
						g_game.removeBedSleeper(sleeperGUID);
					}
				}
			}

			if (changedFixture) {
				logStaleHouseFixture(tile, changedFixture->getID(), id, persistentFixtureTypeName(iType));
			}
		}
	}
	return true;
}

void IOMapSerialize::saveItem(PropWriteStream& stream, const Item* item,
                              const std::unordered_set<const BedItem*>* releasedBeds)
{
	const Container* container = item->getContainer();

	// Write ID & props
	const auto bed = item->getBed();
	const bool release = bed && releasedBeds && releasedBeds->contains(bed.get());
	const auto freeId = release ? Item::items[item->getID()].transformToFree : 0;
	stream.write<uint16_t>(freeId && Item::items[freeId].isBed() ? freeId : item->getID());
	if (bed) {
		stream.write<uint8_t>(ATTR_CUSTOM_ATTRIBUTES);
		stream.write<uint64_t>(1);
		stream.writeString(bedOriginKey);
		const bool mapFixture = item->isLoadedFromMap() && item->getParent() == item->getTile();
		ItemAttributes::CustomAttribute(int64_t{mapFixture ? 1 : 0}).serialize(stream);
	}
	if (!release) {
		item->serializeAttr(stream);
	}

	if (container) {
		// Hack our way into the attributes
		stream.write<uint8_t>(ATTR_CONTAINER_ITEMS);
		stream.write<uint32_t>(container->size());
		for (auto it = container->getReversedItems(), end = container->getReversedEnd(); it != end; ++it) {
			saveItem(stream, it->get(), releasedBeds);
		}
	}

	stream.write<uint8_t>(0x00); // attr end
}

void IOMapSerialize::saveTile(PropWriteStream& stream, const Tile* tile,
                              const std::unordered_set<const BedItem*>* releasedBeds)
{
	const TileItemVector* tileItems = tile->getItemList();
	if (!tileItems) {
		return;
	}

	std::forward_list<Item*> items;
	uint16_t count = 0;
	for (const auto& item : *tileItems) {
		const ItemType& it = Item::items[item->getID()];

		// Note that these are NEGATED, ie. these are the items that will be saved.
		if (!(it.moveable || it.forceSerialize || it.isCarpet() || it.wrapableTo != 0 || item->getDoor() ||
		      (item->getContainer() && !item->getContainer()->empty()) || it.canWriteText || item->getBed())) {
			continue;
		}

		items.push_front(item.get());
		++count;
	}

	if (!items.empty()) {
		const Position& tilePosition = tile->getPosition();
		stream.write<uint16_t>(tilePosition.x);
		stream.write<uint16_t>(tilePosition.y);
		stream.write<uint8_t>(tilePosition.z);

		stream.write<uint32_t>(count);
		for (const Item* item : items) {
			saveItem(stream, item, releasedBeds);
		}
	}
}

bool IOMapSerialize::loadHouseInfo()
{
	Database& db = Database::getInstance();

	DBResult_ptr result = db.storeQuery("SELECT `id`, CAST(`type` as UNSIGNED) AS `type`, `owner`, `paid`, `warnings`, `is_protected` FROM `houses`");
	if (!result) {
		return false;
	}

	do {
			auto house = g_game.map.houses.getHouse(result->getNumber<uint32_t>("id"));
			if (house) {
				std::string_view typeStr = result->getString("type");
				uint32_t typeVal = house->getType();
				if (caseInsensitiveEqual(typeStr, "guildhall") || typeStr == "2") {
					typeVal = HOUSE_TYPE_GUILDHALL;
				} else if (caseInsensitiveEqual(typeStr, "house") || caseInsensitiveEqual(typeStr, "normal") || typeStr == "1") {
					typeVal = (house->getType() == HOUSE_TYPE_GUILDHALL) ? HOUSE_TYPE_GUILDHALL : HOUSE_TYPE_NORMAL;
				}
			house->setType(static_cast<HouseType_t>(typeVal));
        uint32_t ownerValue = result->getNumber<uint32_t>("owner");
        house->setOwner(ownerValue, false);
        std::string_view isProtectedRaw = result->getString("is_protected");
        char isProtectedChar = isProtectedRaw.empty() ? '0' : isProtectedRaw[0];
        bool protect = (isProtectedChar == '1');
        if (ownerValue == 0) {
            protect = false;
        }
        house->setProtected(protect);
			house->setPaidUntil(result->getNumber<time_t>("paid"));
			house->setPayRentWarnings(result->getNumber<uint32_t>("warnings"));
		}
	} while (result->next());

	result = db.storeQuery("SELECT `house_id`, `listid`, `list` FROM `house_lists`");
	if (result) {
		do {
			auto house = g_game.map.houses.getHouse(result->getNumber<uint32_t>("house_id"));
			if (house) {
				house->setAccessList(result->getNumber<uint32_t>("listid"), result->getString("list"));
			}
		} while (result->next());
	}

	// Load house protection guests
	result = db.storeQuery("SELECT `house_id`, `player_id` FROM `house_guests`");
	if (result) {
		do {
			auto house = g_game.map.houses.getHouse(result->getNumber<uint32_t>("house_id"));
			if (house) {
				house->getProtectionGuests().insert(result->getNumber<uint32_t>("player_id"));
			}
		} while (result->next());
	}
	return true;
}

bool IOMapSerialize::saveHouseInfo()
{
	g_saveManager.waitForWorldSave();
	return saveHouseInfo(captureHouses(true, false));
}

bool IOMapSerialize::saveHouseInfo(const HouseSnapshot& houses)
{
	const auto start = std::chrono::steady_clock::now();
	Database& db = Database::getInstance();
	DBTransaction transaction;
	if (!transaction.begin()) {
		return false;
	}

	std::unordered_set<uint32_t> unchanged;
	auto metadata = db.storeQuery("SELECT `id`, `type`, `owner`, `paid`, `warnings`, `is_protected`, "
	                              "`name`, `town_id`, `rent`, `size`, `beds` FROM `houses`");
	if (metadata) {
		do {
			const auto id = metadata->getNumber<uint32_t>("id");
			auto entry = houses.find(id);
			if (entry == houses.end() || entry->second.blocked) {
				continue;
			}
			const auto& house = entry->second;
			if (metadata->getNumber<uint32_t>("type") == house.type &&
			    metadata->getNumber<uint32_t>("owner") == house.owner &&
			    metadata->getNumber<time_t>("paid") == house.paid &&
			    metadata->getNumber<uint32_t>("warnings") == house.warnings &&
			    metadata->getNumber<uint32_t>("is_protected") == static_cast<uint32_t>(house.protectedHouse) &&
			    metadata->getString("name") == house.name &&
			    metadata->getNumber<uint32_t>("town_id") == house.town &&
			    metadata->getNumber<uint32_t>("rent") == house.rent &&
			    metadata->getNumber<size_t>("size") == house.size &&
			    metadata->getNumber<uint32_t>("beds") == house.beds) {
				unchanged.insert(id);
			}
		} while (metadata->next());
	} else if (db.getLastErrno() != 0) {
		return false;
	}

	using AccessLists = std::vector<std::pair<uint32_t, std::string>>;
	std::unordered_map<uint32_t, AccessLists> savedLists;
	auto lists = db.storeQuery("SELECT `house_id`, `listid`, `list` FROM `house_lists`");
	if (lists) {
		do {
			savedLists[lists->getNumber<uint32_t>("house_id")].emplace_back(
			    lists->getNumber<uint32_t>("listid"), lists->getString("list"));
		} while (lists->next());
	} else if (db.getLastErrno() != 0) {
		return false;
	}

	DBInsert housesQuery("INSERT INTO `houses` (`id`, `type`, `owner`, `paid`, `warnings`, `is_protected`, "
	                     "`name`, `town_id`, `rent`, `size`, `beds`) VALUES ");
	housesQuery.upsert({"owner", "type", "paid", "warnings", "is_protected", "name", "town_id", "rent", "size", "beds"});

	size_t changedMetadata = 0;
	std::unordered_map<uint32_t, AccessLists> changedLists;
	for (const auto& [id, house] : houses) {
		if (house.blocked) {
			savedLists.erase(id);
			continue;
		}
		if (!unchanged.contains(id)) {
			if (!housesQuery.addRow(fmt::format("{}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}",
			                                  id, house.type, house.owner,
			                                  house.paid, house.warnings,
			                                  static_cast<uint32_t>(house.protectedHouse), db.escapeString(house.name),
			                                  house.town, house.rent, house.size,
			                                  house.beds))) {
				return false;
			}
			++changedMetadata;
		}

		const auto& desired = house.lists;
		auto saved = savedLists.find(id);
		if (saved == savedLists.end()) {
			if (!desired.empty()) {
				changedLists.emplace(id, desired);
			}
		} else {
			std::ranges::sort(saved->second);
			if (saved->second != desired) {
				changedLists.emplace(id, desired);
			}
			savedLists.erase(saved);
		}
	}
	for (const auto& [id, entries] : savedLists) {
		// Lists for houses no longer present in the map were cleared by the old full save.
		changedLists.try_emplace(id);
	}

	if (!housesQuery.execute()) {
		return false;
	}

	if (!changedLists.empty()) {
		std::string query = "DELETE FROM `house_lists` WHERE `house_id` IN (";
		std::string_view separator;
		for (const auto& [id, entries] : changedLists) {
			query += fmt::format("{}{}", separator, id);
			separator = ", ";
		}
		query += ')';
		if (!db.executeQuery(query)) {
			return false;
		}

		DBInsert insert("INSERT INTO `house_lists` (`house_id`, `listid`, `list`) VALUES ");
		for (const auto& [id, entries] : changedLists) {
			for (const auto& [listId, text] : entries) {
				if (!insert.addRow(fmt::format("{}, {}, {}", id, listId, db.escapeString(text)))) {
					return false;
				}
			}
		}
		if (!insert.execute()) {
			return false;
		}
	}

	if (!transaction.commit()) {
		return false;
	}
	LOG_INFO(fmt::format("[HousePersistence] metadata_written={} lists_written={} elapsed_ms={}",
	                     changedMetadata, changedLists.size(),
	                     std::chrono::duration_cast<std::chrono::milliseconds>(
	                         std::chrono::steady_clock::now() - start).count()));
	return true;
}

bool IOMapSerialize::saveHouse(const House* house)
{
	g_saveManager.waitForWorldSave();
	DBTransaction transaction;
	return !house->isPersistenceBlocked() && transaction.begin() &&
	       saveHouseInTransaction(house, {}) && transaction.commit();
}

bool IOMapSerialize::saveHouseInTransaction(const House* house,
                                           const std::unordered_set<const BedItem*>& releasedBeds)
{
	Database& db = Database::getInstance();
	if (!db.isInTransaction() || house->isPersistenceBlocked()) {
		return false;
	}

	uint32_t houseId = house->getId();
	// This write may still be rolled back by the caller's transaction: let the next
	// hourly save rewrite this house instead of trusting the remembered rows.
	committedHouseItems.rows.erase(houseId);

	// clear old tile data
	if (!db.executeQuery(fmt::format("DELETE FROM `tile_store` WHERE `house_id` = {:d}", houseId))) {
		return false;
	}

	DBInsert stmt("INSERT INTO `tile_store` (`house_id`, `data`) VALUES ");

	PropWriteStream stream;
	for (const auto& weakTile : house->getTiles()) {
		if (auto tile = weakTile.lock()) {
			saveTile(stream, tile.get(), &releasedBeds);

			if (auto attributes = stream.getStream(); !attributes.empty()) {
				if (!stmt.addRow(fmt::format("{:d}, {:s}", houseId, db.escapeString(attributes)))) {
					return false;
				}
				stream.clear();
			}
		}
	}

	return stmt.execute();
}
