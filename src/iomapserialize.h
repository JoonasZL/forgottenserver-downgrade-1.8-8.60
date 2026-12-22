// Copyright 2023 The Forgotten Server Authors. All rights reserved.
// Use of this source code is governed by the GPL-2.0 License that can be found in the LICENSE file.

#ifndef FS_IOMAPSERIALIZE_H
#define FS_IOMAPSERIALIZE_H

#include "database.h"
#include "house.h"
#include "map.h"

class IOMapSerialize
{
public:
	// Dispatcher captures owning values. The persistence worker never dereferences map objects.
	struct HouseState
	{
		bool blocked = false;
		uint32_t type = 0, owner = 0, warnings = 0;
		bool protectedHouse = false;
		time_t paid = 0;
		std::string name;
		uint32_t town = 0, rent = 0, beds = 0;
		size_t size = 0;
		std::vector<std::pair<uint32_t, std::string>> lists;
		std::string tileSnapshot;
		std::vector<std::string> tiles;
	};
	using HouseSnapshot = std::unordered_map<uint32_t, HouseState>;
	static HouseSnapshot captureHouses(bool metadata, bool items);
	static bool saveHouseItems(const HouseSnapshot& houses);
	static bool saveHouseInfo(const HouseSnapshot& houses);

	static void loadHouseItems(Map* map);
	static bool saveHouseItems();
	static bool loadHouseInfo();
	static bool saveHouseInfo();

	static bool saveHouse(const House* house);
	static bool saveHouseInTransaction(const House* house, const std::unordered_set<const BedItem*>& releasedBeds);

	// Exact IDs always match. Different IDs only match when item metadata
	// proves that they are transform states of the same static fixture.
	static bool isSamePersistentFixtureFamily(const ItemType& mapType, const ItemType& persistedType);

private:
	friend struct IOMapSerializeTestAccess;
	static void saveItem(PropWriteStream& stream, const Item* item,
	                     const std::unordered_set<const BedItem*>* releasedBeds = nullptr);
	static void saveTile(PropWriteStream& stream, const Tile* tile,
	                     const std::unordered_set<const BedItem*>* releasedBeds = nullptr);

	static bool loadContainer(PropStream& propStream, Container* container);
	static bool loadItem(PropStream& propStream, Cylinder* parent, std::vector<Item*>* restoredMapBeds = nullptr);
};

#endif
