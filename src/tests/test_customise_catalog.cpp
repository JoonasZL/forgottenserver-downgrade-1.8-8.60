#include "../customise_catalog.h"
#include "../mount_identifier.h"

#include "test_support.h"

#include <numeric>
#include <string>

namespace {

namespace Catalog = CustomiseCatalog;

// A list of `count` entries with names of 8 to 31 characters, like mounts.xml.
std::vector<std::size_t> syntheticSizes(std::size_t count)
{
	std::vector<std::size_t> sizes;
	sizes.reserve(count);
	for (std::size_t i = 0; i < count; ++i) {
		sizes.push_back(Catalog::entryWireSize(8 + i % 24));
	}
	return sizes;
}

std::size_t sum(const std::vector<std::size_t>& sizes, const std::vector<std::size_t>& indices)
{
	std::size_t total = 0;
	for (std::size_t index : indices) {
		total += sizes[index];
	}
	return total;
}

// Walks a list the way the DLL does and returns the number of requests.
std::size_t walkPages(const std::vector<std::size_t>& sizes)
{
	std::size_t first = 0, requests = 0, received = 0;
	do {
		const std::size_t count = Catalog::pageLength(sizes, first);
		++requests;
		CHECK(first == sizes.size() || count != 0);
		std::size_t body = 4 + 1 + 2 + 2 + 2;
		for (std::size_t i = first; i < first + count; ++i) {
			body += sizes[i];
		}
		CHECK(count <= Catalog::PageMaxEntries);
		CHECK(body <= Catalog::MaxBodyLength);
		received += count;
		first += count;
	} while (first < sizes.size());
	CHECK(received == sizes.size());
	return requests;
}

} // namespace

TEST_CASE(test_mount_identifier_boundaries)
{
	for (const char* rejected : {"0", "65536", "65792", "70000", "-1", "", " ", "abc", "256abc", "0x10", "1.5", "+5"}) {
		CHECK(!parseMountIdentifier(rejected).has_value());
	}
	for (uint32_t accepted : {1u, 254u, 255u, 256u, 257u, 263u, 512u, 1024u, 32767u, 32768u, 65534u, 65535u}) {
		const auto parsed = parseMountIdentifier(std::to_string(accepted));
		CHECK(parsed.has_value());
		CHECK(*parsed == accepted);
	}
	CHECK(parseMountIdentifier(" 263\t") == uint16_t{263});
}

TEST_CASE(test_legacy_catalogue_keeps_every_mount_that_fits)
{
	// Production shape: 263 mounts with the real name lengths fit together
	// with the outfit list, so the IDs 256-263 are no longer dropped.
	for (std::size_t mounts : {255u, 256u, 263u, 400u}) {
		const auto mountSizes = syntheticSizes(mounts), outfitSizes = syntheticSizes(120);
		const std::vector<uint8_t> mountOwned(mounts, 1), outfitOwned(120, 1);
		const std::size_t available = Catalog::MaxBodyLength - 200;
		const auto plan = Catalog::planLegacy(mountSizes, mountOwned, mounts - 1, outfitSizes, outfitOwned, 0, available);
		const std::size_t used = sum(mountSizes, plan.mounts) + sum(outfitSizes, plan.outfits);
		CHECK(used <= available);
		if (std::accumulate(mountSizes.begin(), mountSizes.end(), std::size_t{0}) +
		        std::accumulate(outfitSizes.begin(), outfitSizes.end(), std::size_t{0}) <=
		    available) {
			CHECK(!plan.truncated);
			CHECK(plan.mounts.size() == mounts);
		}
		CHECK(plan.outfits.size() == 120);
		CHECK(!plan.mounts.empty() && plan.mounts.back() == mounts - 1);
	}
}

TEST_CASE(test_legacy_catalogue_limits_and_priorities)
{
	for (std::size_t mounts : {401u, 500u, 1000u, 65535u}) {
		const auto mountSizes = syntheticSizes(mounts), outfitSizes = syntheticSizes(300);
		std::vector<uint8_t> mountOwned(mounts, 0), outfitOwned(300, 1);
		mountOwned[mounts - 2] = 1; // an owned mount at the end of the list
		const std::size_t current = mounts - 1;
		const std::size_t available = Catalog::MaxBodyLength - 200;
		const auto plan = Catalog::planLegacy(mountSizes, mountOwned, current, outfitSizes, outfitOwned, 7, available);
		CHECK(plan.truncated);
		CHECK(plan.mounts.size() <= Catalog::LegacyMaxEntries);
		CHECK(plan.outfits.size() <= Catalog::LegacyMaxEntries);
		CHECK(sum(mountSizes, plan.mounts) + sum(outfitSizes, plan.outfits) <= available);
		CHECK(std::is_sorted(plan.mounts.begin(), plan.mounts.end()));
		// The current mount and the owned mount survive; offers fill the rest.
		CHECK(std::find(plan.mounts.begin(), plan.mounts.end(), current) != plan.mounts.end());
		CHECK(std::find(plan.mounts.begin(), plan.mounts.end(), mounts - 2) != plan.mounts.end());
		CHECK(std::find(plan.outfits.begin(), plan.outfits.end(), std::size_t{7}) != plan.outfits.end());
		CHECK(plan.outfits.size() == 300);
	}
}

TEST_CASE(test_pages_cover_every_entry)
{
	for (std::size_t count : {0u, 1u, 255u, 256u, 263u, 400u, 401u, 500u, 1000u, 65535u}) {
		const auto sizes = syntheticSizes(count);
		const std::size_t requests = walkPages(sizes);
		// The server accepts 512 paged requests per 10 s; a full list of
		// 65535 mounts plus outfits must fit well inside it.
		CHECK(requests <= 200);
	}
	// Maximum-length names still advance one entry per page at least.
	const std::vector<std::size_t> longest(3000, Catalog::entryWireSize(Catalog::MaxNameLength));
	CHECK(walkPages(longest) > 1);
	CHECK(Catalog::pageLength(longest, longest.size()) == 0);
}

TEST_CASE(test_revision_detects_changes)
{
	Catalog::Revision a, b, c;
	for (auto* revision : {&a, &b, &c}) {
		revision->add(uint32_t{263});
		revision->add(uint32_t{1985});
	}
	a.add(std::string_view{"Hand krueger"});
	b.add(std::string_view{"Hand krueger"});
	c.add(std::string_view{"Hand Krueger"});
	CHECK(a.value() == b.value());
	CHECK(a.value() != c.value());
}

TFS_TEST_MAIN()
