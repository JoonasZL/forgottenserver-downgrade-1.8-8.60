// Copyright 2023 The Forgotten Server Authors. All rights reserved.
// Use of this source code is governed by the GPL-2.0 License that can be found in the LICENSE file.

#ifndef FS_CUSTOMISE_CATALOG_H
#define FS_CUSTOMISE_CATALOG_H

// Sizing rules for the CHC1 Customise Character catalogue of the CIP 8.60
// DLL. They are free of engine state so tests can check them in isolation.
//
// An entry is U16 id (LookType or mount ClientID), string (U16 length plus at
// most 64 bytes), U8 addons and U32 store offer.

#include <algorithm>
#include <cstddef>
#include <cstdint>
#include <limits>
#include <span>
#include <string_view>
#include <vector>

namespace CustomiseCatalog {

constexpr std::size_t MaxNameLength = 64;
// DLLs up to 1.0.63 reject a list longer than 400 entries and a frame body
// longer than 15000 bytes, and then discard the whole catalogue.
constexpr std::size_t LegacyMaxEntries = 400;
constexpr std::size_t MaxBodyLength = 15000;
// Paged catalogue (request revision 2).
constexpr uint8_t PagedRevision = 2;
constexpr uint8_t HeaderFrameVersion = 8;
constexpr uint8_t PageFrameVersion = 9;
constexpr uint8_t PartHeader = 0, PartMounts = 1, PartOutfits = 2;
constexpr std::size_t PageBodyBudget = 12000;
constexpr std::size_t PageMaxEntries = 1024;
// List totals and page offsets travel as U16.
constexpr std::size_t MaxListEntries = std::numeric_limits<uint16_t>::max();

constexpr std::size_t entryWireSize(std::size_t nameLength)
{
	return 2 + 2 + std::min(nameLength, MaxNameLength) + 1 + 4;
}

constexpr std::size_t npos = std::numeric_limits<std::size_t>::max();

struct LegacyPlan
{
	std::vector<std::size_t> mounts, outfits; // ascending indices to send
	bool truncated = false;
};

// One catalogue frame for DLLs without paging. Everything is sent when it
// fits. Otherwise the current entries come first, then owned entries, then
// store offers; outfits before mounts within each step, list order kept.
// `available` is the body space left for both lists, excluding the two U16
// counts. The plan never exceeds LegacyMaxEntries per list or `available`.
inline LegacyPlan planLegacy(std::span<const std::size_t> mountSizes, std::span<const uint8_t> mountOwned,
                             std::size_t mountCurrent, std::span<const std::size_t> outfitSizes,
                             std::span<const uint8_t> outfitOwned, std::size_t outfitCurrent, std::size_t available)
{
	LegacyPlan plan;
	std::size_t total = 0;
	for (std::size_t size : mountSizes) {
		total += size;
	}
	for (std::size_t size : outfitSizes) {
		total += size;
	}
	if (mountSizes.size() <= LegacyMaxEntries && outfitSizes.size() <= LegacyMaxEntries && total <= available) {
		plan.mounts.resize(mountSizes.size());
		plan.outfits.resize(outfitSizes.size());
		for (std::size_t i = 0; i < plan.mounts.size(); ++i) {
			plan.mounts[i] = i;
		}
		for (std::size_t i = 0; i < plan.outfits.size(); ++i) {
			plan.outfits[i] = i;
		}
		return plan;
	}

	plan.truncated = true;
	std::vector<bool> takeMount(mountSizes.size()), takeOutfit(outfitSizes.size());
	std::size_t used = 0, mountCount = 0, outfitCount = 0;
	const auto take = [&](std::vector<bool>& taken, std::span<const std::size_t> sizes, std::size_t& count,
	                      std::size_t index) {
		if (index >= sizes.size() || taken[index] || count >= LegacyMaxEntries || sizes[index] > available - used) {
			return;
		}
		taken[index] = true;
		used += sizes[index];
		++count;
	};
	take(takeOutfit, outfitSizes, outfitCount, outfitCurrent);
	take(takeMount, mountSizes, mountCount, mountCurrent);
	for (bool owned : {true, false}) {
		for (std::size_t i = 0; i < outfitSizes.size(); ++i) {
			if ((outfitOwned[i] != 0) == owned) {
				take(takeOutfit, outfitSizes, outfitCount, i);
			}
		}
		for (std::size_t i = 0; i < mountSizes.size(); ++i) {
			if ((mountOwned[i] != 0) == owned) {
				take(takeMount, mountSizes, mountCount, i);
			}
		}
	}
	for (std::size_t i = 0; i < takeMount.size(); ++i) {
		if (takeMount[i]) {
			plan.mounts.push_back(i);
		}
	}
	for (std::size_t i = 0; i < takeOutfit.size(); ++i) {
		if (takeOutfit[i]) {
			plan.outfits.push_back(i);
		}
	}
	return plan;
}

// Number of entries of a page starting at `first`. A non-empty remainder
// always yields at least one entry, because one entry is far below the
// budget, so a client walking the pages always advances.
inline std::size_t pageLength(std::span<const std::size_t> sizes, std::size_t first,
                              std::size_t budget = PageBodyBudget, std::size_t maxEntries = PageMaxEntries)
{
	std::size_t count = 0, used = 0;
	for (std::size_t i = first; i < sizes.size() && count < maxEntries; ++i) {
		if (count != 0 && sizes[i] > budget - used) {
			break;
		}
		used += sizes[i];
		++count;
	}
	return count;
}

// FNV-1a over the fields a client keeps, so pages built from a different
// list (a mount bought or a store change in between) are detected.
class Revision
{
public:
	void add(uint32_t value)
	{
		for (int shift = 0; shift < 32; shift += 8) {
			byte(static_cast<uint8_t>(value >> shift));
		}
	}
	void add(std::string_view text)
	{
		text = text.substr(0, MaxNameLength);
		add(static_cast<uint32_t>(text.size()));
		for (char c : text) {
			byte(static_cast<uint8_t>(c));
		}
	}
	uint32_t value() const { return hash; }

private:
	void byte(uint8_t value)
	{
		hash ^= value;
		hash *= 16777619u;
	}
	uint32_t hash = 2166136261u;
};

} // namespace CustomiseCatalog

#endif
