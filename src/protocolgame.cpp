// Copyright 2023 The Forgotten Server Authors. All rights reserved.
// Use of this source code is governed by the GPL-2.0 License that can be found in the LICENSE file.

#include "otpch.h"
#include "market.h"
#include "money.h"

#include "actions.h"
#include "astraclient.h"
#include "bestiary_charm.h"
#include "fonticakclient.h"
#include "ban.h"
#include "character_bazaar.h"
#include "account_coins.h"
#include "store/store_catalog.h"
#include "store/store_name_validator.h"
#include "store/store_protocol.h"
#include "store/store_repository.h"
#include "store/store_service.h"
#include "store/store_types.h"
#include "configmanager.h"
#include "condition.h"
#include "customise_catalog.h"
#include "depotchest.h"
#include "creatureevent.h"
#include "echo_raid.h"
#include "game.h"
#include "iologindata.h"
#include "save_manager.h"
#include "instance_utils.h"
#include "monster.h"
#include "monsters.h"
#include "outputmessage.h"
#include "performance_metrics.h"
#include "player.h"
#include "stash.h"
#include "protocolgame.h"
#include "databasetasks.h"
#include "protocollogin.h"
#include "protocolspectator.h"
#include "imbuement.h"
#include "familiar.h"
#include "logger.h"
#include "scheduler.h"
#include "smallnetworkmessage.h"
#include "scriptmanager.h"
#include "spells.h"
#include "thread_pool.h"

#include <algorithm>
#include <array>
#include <atomic>
#include <charconv>
#include <cmath>
#include <cstdlib>
#include <limits>
#include <map>
#include <mutex>
#include <optional>
#include <random>
#include <string_view>
#include <unordered_map>
#include <vector>

#include <simdutf.h>

uint32_t ProtocolGame::spectatorId = 1;
std::set<std::string> ProtocolGame::spectatorNames;
extern Monsters g_monsters;

namespace {

bool traceMovementFor(const Player* viewer)
{
	// Explicit, process-local opt-in for one test session; never log credentials.
	static const uint32_t target = [] {
		const char* value = std::getenv("TFS_WALK_TRACE_PLAYER_GUID");
		uint32_t result = 0;
		if (!value) return result;
		const char* end = value + std::char_traits<char>::length(value);
		const auto parsed = std::from_chars(value, end, result);
		return parsed.ec == std::errc{} && parsed.ptr == end ? result : uint32_t{0};
	}();
	return target != 0 && viewer && viewer->getGUID() == target;
}

// 0x3C is reserved for native ZoneId weather on negotiated custom clients.
constexpr uint8_t ZONE_WEATHER_OPCODE = 0x3C;
constexpr uint8_t ZONE_WEATHER_PACKET_VERSION = 1;
constexpr std::array<uint8_t, 8> DLL_WEATHER_SERVER_MAGIC = {
	0xD7, 0x2B, 0x91, 0x4E, 0xC3, 0x68, 0xAF, 0x15
};
constexpr uint8_t DLL_WEATHER_PROTOCOL_VERSION = 2;
constexpr uint32_t DLL_WEATHER_BUILD_ID = 20260719;
constexpr uint32_t DLL_WEATHER_LOGIN_MAGIC = 0x4C44575A; // "ZWDL"
constexpr uint8_t DLL_WEATHER_LOGIN_VERSION = 1;
constexpr uint8_t DLL_WEATHER_LOGIN_TAG_HIGH = 0xA5;
constexpr uint8_t DLL_WEATHER_LOGIN_TAG_LOW = 0x86;
constexpr uint32_t DLL_ITEM_TIER_LOGIN_MAGIC = 0x31525449; // "ITR1"
constexpr uint32_t DLL_FORGE_LOGIN_MAGIC = 0x31475246; // "FRG1"
constexpr uint32_t DLL_MARKET_LOGIN_MAGIC = 0x31544B4D; // "MKT1"
constexpr uint32_t DLL_STASH_LOGIN_MAGIC = 0x32485453; // "STH2"
constexpr uint8_t DLL_STASH_SERVER_OPCODE = 0x29;
constexpr uint8_t DLL_MARKET_SERVER_OPCODE = 0xDB;
constexpr uint32_t DLL_NPC_TRADE_MAGIC = 0x3154504E; // NPT1
constexpr uint8_t DLL_NPC_TRADE_OPCODE = 0x4E;
constexpr uint32_t DLL_UPGRADE_FORGE_MAGIC = 0x31465055; // UPF1
constexpr uint8_t DLL_UPGRADE_FORGE_OPCODE = 0x56;
constexpr uint32_t DLL_IMBUEMENT_MAGIC = 0x31554249; // IBU1
constexpr uint8_t DLL_IMBUEMENT_OPCODE = 0x57;
constexpr uint8_t DLL_CREATURE_VISUAL_OPCODE = 0x58;
constexpr uint8_t DLL_CYCLOPEDIA_OPCODE = 0x59;
constexpr uint8_t DLL_PROFICIENCY_OPCODE = 0x5A;
constexpr uint32_t DLL_PROFICIENCY_MARKER = 0x31465057; // WPF1
constexpr uint32_t DLL_CYCLOPEDIA_MAGIC = 0x31435943; // CYC1
constexpr uint8_t DLL_EQUIPMENT_PRESET_CHANNEL = 0xE0;
constexpr uint32_t DLL_CREATURE_VISUAL_MAGIC = 0x31495643; // CVI1
constexpr uint32_t DLL_SKILLS_LOGIN_MAGIC = 0x314C4B53; // "SKL1"
constexpr uint8_t DLL_SKILLS_SERVER_OPCODE = 0x3B;
constexpr uint32_t DLL_SKILLS_V2_LOGIN_MAGIC = 0x324C4B53; // "SKL2"
constexpr uint32_t DLL_STORE_OPEN_MAGIC = 0x31525453; // "STR1"
constexpr uint8_t DLL_SKILLS_V2_SERVER_OPCODE = 0x3A;
constexpr uint32_t DLL_SKILL_DETAILS_MAGIC = 0x334C4B53; // SKL3
constexpr uint8_t CIP_SKILL_DETAILS = 0x23;
constexpr uint32_t DLL_ELEMENTAL_SKILLS_MAGIC = 0x344C4B53; // SKL4
constexpr uint8_t CIP_SKILL_DETAILS_VERSION = 1;
constexpr uint8_t CIP_ELEMENTAL_SKILLS_VERSION = 2;
// CIP 8.60's receive buffer is 0x400A bytes, including framing and padding.
constexpr uint16_t DLL_NATIVE_MAX_BODY_LENGTH = 16 * 1024 - 16;
constexpr uint8_t DLL_ITEM_TIER_OPCODE = 0xFE;
constexpr uint32_t DLL_ITEM_INDICATORS_MAGIC = 0x314D5449; // ITM1
constexpr uint32_t DLL_ANALYTICS_LOGIN_MAGIC = 0x314C4E41; // ANL1
constexpr uint32_t CUSTOMISE_CHARACTER_MAGIC = 0x31434843; // CHC1
constexpr uint8_t CUSTOMISE_CHARACTER_VERSION = 1;

void addCustomiseCapabilities(NetworkMessage& msg, const Player& player)
{
	msg.addByte(0xC8);
	msg.add<uint32_t>(CUSTOMISE_CHARACTER_MAGIC);
	msg.addByte(CUSTOMISE_CHARACTER_VERSION);
	msg.add<uint16_t>(1);
	msg.addByte(1 | 8 | 16 | 32 | 64 | 128 | (getBoolean(ConfigManager::PREY_SYSTEM_ENABLED) ? 2 : 0) |
	            (player.getAccountType() >= ACCOUNT_TYPE_TUTOR ? 4 : 0));
}
constexpr uint8_t CIP_COUNT_UPDATE = 0x16;
constexpr uint8_t CIP_SPELL_COOLDOWN = 0x20, CIP_GROUP_COOLDOWN = 0x21, CIP_USE_COOLDOWN = 0x22;
constexpr uint16_t CIP_ITEM_STATE_SIZE = 9;
constexpr uint16_t CIP_COUNT_RECORD_SIZE = 7;
constexpr uint32_t DLL_CONTAINER_ITEM_LIMIT = 36;
constexpr uint16_t DLL_TIER_RECORD_SIZE = 3; // u16 client item ID, u8 tier

enum class DllItemTierUpdate : uint8_t {
	Inventory,
	OpenContainer,
	CloseContainer,
	InsertItem,
	ReplaceItem,
	RemoveItem,
};

void addDllItemTierHeader(NetworkMessage& msg, DllItemTierUpdate update, uint8_t id, uint16_t extraBytes)
{
	msg.addByte(DLL_ITEM_TIER_OPCODE);
	msg.add<uint16_t>(2 + extraBytes);
	msg.addByte(static_cast<uint8_t>(update));
	msg.addByte(id);
}

void addCipIndicatorHeader(NetworkMessage& msg, uint8_t type, uint8_t index, uint16_t extra)
{
	msg.addByte(DLL_ITEM_TIER_OPCODE);
	msg.add<uint16_t>(2 + extra);
	msg.addByte(type);
	msg.addByte(index);
}

void addCipItemStateHeader(NetworkMessage& msg, DllItemTierUpdate update, uint8_t id, uint16_t extra)
{
	addCipIndicatorHeader(msg, 0x10 + static_cast<uint8_t>(update), id, extra);
}

void addCipItemStateRecord(NetworkMessage& msg, const Item* item, bool magiciansForge)
{
	const auto* type = item ? &Item::items[item->getID()] : nullptr;
	const auto* quiver = item && item->getWeaponType() == WEAPON_QUIVER ? item->getContainer() : nullptr;
	const auto* equippedType = type && type->transformEquipTo ? &Item::items[type->transformEquipTo] : nullptr;
	const auto* storedType = type && type->transformDeEquipTo ? &Item::items[type->transformDeEquipTo] : nullptr;
	const bool hasDuration = type && (type->showDuration || type->wearOut || type->clockExpire ||
		type->expire || type->expireStop || type->stopTime ||
		(storedType && (storedType->stopTime || storedType->showDuration)));
	uint32_t duration = hasDuration ? static_cast<uint32_t>(std::max<int32_t>(0, item->getDuration())) : 0;
	// Fresh paused items can obtain their full duration only on the equip transform.
	if (hasDuration && !duration && !item->hasAttribute(ITEM_ATTRIBUTE_DURATION) && equippedType &&
	    (!equippedType->decayTimeMax || equippedType->decayTimeMin == equippedType->decayTimeMax)) {
		duration = static_cast<uint32_t>(
		    std::min<uint64_t>(static_cast<uint64_t>(equippedType->decayTimeMin) * 1000, INT32_MAX));
	}
	const bool hasCharges = type && (item->hasAttribute(ITEM_ATTRIBUTE_CHARGES) ||
	                                 (!type->stackable && (type->charges || type->showCharges)));
	const uint16_t charges = hasCharges ? item->getCharges() : 0;
	const uint16_t amount = quiver ? static_cast<uint16_t>(std::min<uint32_t>(65535, quiver->getAmmoCount())) : charges;
	uint8_t flags = quiver ? 4 : hasCharges ? 2 : 0;
	if (duration && item->getDecaying() == DECAYING_TRUE) {
		flags |= 1;
	}
	if (magiciansForge && item) {
		if (const auto enchant = MagiciansForge::read(*item)) {
			flags |= static_cast<uint8_t>(enchant->element) << 3;
		}
	}
	msg.add<uint16_t>(item ? item->getClientID() : 0);
	msg.addByte(flags);
	msg.add<uint32_t>(duration);
	msg.add<uint16_t>(amount);
}

void addDllItemTierRecord(NetworkMessage& msg, const Item* item)
{
	msg.add<uint16_t>(item ? item->getClientID() : 0);
	msg.addByte(item ? item->getTier() : 0);
}

std::atomic<uint32_t> dllWeatherSequenceCounter{0x86193C01};

uint32_t nextDllWeatherSequence()
{
	uint32_t sequence = dllWeatherSequenceCounter.fetch_add(1, std::memory_order_relaxed);
	if (sequence == 0) {
		sequence = dllWeatherSequenceCounter.fetch_add(1, std::memory_order_relaxed);
	}
	return sequence;
}

uint64_t customPingProcessEntropy() noexcept
{
	uint64_t entropy = static_cast<uint64_t>(std::chrono::steady_clock::now().time_since_epoch().count());
	entropy ^= static_cast<uint64_t>(std::chrono::system_clock::now().time_since_epoch().count()) +
	           0x9E37'79B9'7F4A'7C15ULL + (entropy << 6) + (entropy >> 2);

	try {
		std::random_device random;
		entropy ^= (static_cast<uint64_t>(random()) << 32) ^ static_cast<uint64_t>(random());
	} catch (...) {
		// The two clocks still give restarts a different process-local cycle.
	}
	return entropy;
}

std::size_t getReadableBytes(const NetworkMessage& msg)
{
	return msg.getReadableBytes();
}

std::deque<std::pair<int64_t, uint32_t>> waitList; // (timeout, player guid)
std::size_t priorityCount = 0;
constexpr int64_t CAST_SWITCH_COOLDOWN_MS = 500;
constexpr uint8_t HELPER_OPCODE_CAVEBOT = 210;
constexpr uint8_t HELPER_OPCODE_CAST_ON_FOOT = 211;
constexpr uint8_t HELPER_OPCODE_SMART_FOLLOW = 212;
constexpr uint32_t STORAGE_ASTRA_HELPER_CAVEBOT = 99997;
constexpr uint32_t STORAGE_ASTRA_HELPER_SMART_FOLLOW = 99998;
constexpr uint8_t ITEM_VALUES_OPCODE = 0xC6;
constexpr uint8_t DLL_ITEM_RARITY_OPCODE = 0x5B;
constexpr uint32_t DLL_ITEM_RARITY_MARKER = 0x31524149; // IAR1
constexpr uint32_t DLL_LOOT_PREFERENCE_MARKER = 0x32524149; // IAR2
constexpr uint32_t DLL_WHITE_LOOT_MARKER = 0x33524149; // IAR3
constexpr uint16_t DLL_LOOT_SIDECAR = 0xFFFF;
constexpr size_t DLL_ITEM_RARITY_CHUNK = 1024;
constexpr size_t ITEM_VALUE_WIRE_SIZE = sizeof(uint16_t) + sizeof(uint32_t);
constexpr size_t ITEM_VALUES_PACKET_HEADER_SIZE = sizeof(uint8_t) + sizeof(uint16_t);
constexpr size_t MAX_ITEM_VALUES_PER_PACKET =
    (NetworkMessage::MAX_PROTOCOL_BODY_LENGTH - ITEM_VALUES_PACKET_HEADER_SIZE) / ITEM_VALUE_WIRE_SIZE;

struct ItemValuesCache {
	std::vector<NetworkMessage> packets;
	std::vector<NetworkMessage> rarityPackets;
	bool valid = false;
};

ItemValuesCache itemValuesCache;
std::mutex itemValuesCacheMutex;

uint8_t rarityForValue(uint64_t value)
{
	constexpr uint64_t thresholds[]{50, 1000, 10000, 100000, 1000000};
	return static_cast<uint8_t>(std::upper_bound(std::begin(thresholds), std::end(thresholds), value) -
	                            std::begin(thresholds));
}

uint8_t itemRarity(uint16_t id, uint64_t value)
{
	// The Astra ItemsDatabase uses the face value for all three currencies.
	switch (id) {
		case 3031: value = 1; break;
		case 3035: value = 100; break;
		case 3043: value = 10000; break;
		default: break;
	}
	return rarityForValue(value);
}

uint64_t itemUnitValue(const ItemType& itemType)
{
	return itemType.sellPrice > 0 ? itemType.sellPrice :
	       (itemType.buyPrice > 0 ? itemType.buyPrice : itemType.worth);
}

struct LootText
{
	struct Span { uint16_t begin, end, id; uint8_t rank; };
	std::string plain;
	std::vector<Span> spans;
};

LootText readLootMarkup(std::string_view text, bool collectSpans)
{
	LootText result;
	result.plain.reserve(text.size());
	size_t wireLength = 0;
	const auto appendPlain = [&](std::string_view part) {
		result.plain.append(part);
		wireLength += simdutf::latin1_length_from_utf8(part.data(), part.size());
	};
	const auto number = [](std::string_view token, auto& value) {
		const auto [end, error] = std::from_chars(token.data(), token.data() + token.size(), value);
		return error == std::errc{} && end == token.data() + token.size();
	};
	bool valid = true;
	for (size_t cursor = 0; cursor < text.size();) {
		const auto start = text.find('{', cursor);
		appendPlain(text.substr(cursor, start == text.npos ? text.npos : start - cursor));
		if (start == text.npos) {
			break;
		}
		const auto finish = text.find('}', start + 1);
		const auto separator = text.find('|', start + 1);
		if (finish == text.npos || separator >= finish || start + 1 >= separator ||
		    text[start + 1] < '0' || text[start + 1] > '9') {
			appendPlain("{");
			cursor = start + 1;
			continue;
		}
		const auto header = text.substr(start + 1, separator - start - 1);
		const auto colon = header.find(':');
		uint16_t item = 0;
		uint64_t value = 0;
		const bool validHeader = number(header.substr(0, colon), item) && item >= 100 &&
		                         (colon == header.npos || number(header.substr(colon + 1), value));
		// The native string is serialized in Latin-1. IAR2 ranges must use those byte offsets.
		const auto begin = wireLength;
		appendPlain(text.substr(separator + 1, finish - separator - 1));
		const auto end = wireLength;
		if (!validHeader || begin >= end || end > DLL_LOOT_TEXT_LIMIT || result.spans.size() >= DLL_LOOT_SPAN_LIMIT) {
			valid = false;
		} else if (collectSpans && valid) {
			// A report may aggregate stacks. Use the same unit rank as the IAR1 frame catalog.
			const ItemType& itemType = Item::items.getItemType(item);
			const uint8_t rank = itemType.id == item ? itemRarity(item, itemUnitValue(itemType)) : 0;
			result.spans.push_back({static_cast<uint16_t>(begin), static_cast<uint16_t>(end), item, rank});
		}
		cursor = finish + 1;
	}
	if (!valid || wireLength > DLL_LOOT_TEXT_LIMIT) {
		result.spans.clear();
	}
	return result;
}

std::string anonymizeIPv4ForFile(uint32_t ip)
{
	std::string address = convertIPToString(ip);
	const size_t lastOctet = address.rfind('.');
	if (lastOctet == std::string::npos) {
		return "redacted";
	}
	address.replace(lastOctet + 1, std::string::npos, "0");
	return address;
}

void logPlayerSession(const Player& player, uint32_t ip, bool login)
{
	if (!isLoggerInitialized()) {
		return;
	}

	const auto formatMessage = [&player](std::string_view address) {
		return fmt::format("{} | Lvl:{} | Voc:{} | IP:{}", player.getName(), player.getLevel(),
		                   player.getVocation()->getVocName(), address);
	};
	const std::string consoleMessage = formatMessage(convertIPToString(ip));
	const std::string persistedMessage = formatMessage(anonymizeIPv4ForFile(ip));
	if (login) {
		g_logger().login(std::string_view{consoleMessage}, std::string_view{persistedMessage});
	} else {
		g_logger().logout(std::string_view{consoleMessage}, std::string_view{persistedMessage});
	}
}

using PlayerInventoryKey = std::pair<uint16_t, uint8_t>;
using PlayerInventoryCounts = std::map<PlayerInventoryKey, uint32_t>;

uint32_t getPlayerInventoryItemAmount(const Item* item)
{
	if (!item) {
		return 0;
	}

	const ItemType& itemType = Item::items[item->getID()];
	if (itemType.stackable) {
		return std::max<uint32_t>(1, item->getItemCount());
	}

	return 1;
}

void addPlayerInventoryItem(PlayerInventoryCounts& counts, const Item* item, bool cip = false)
{
	if (!item) {
		return;
	}

	const uint16_t clientId = item->getClientID();
	if (clientId == 0) {
		return;
	}

	const auto& type = Item::items[item->getID()];
	const uint8_t variant = cip ? (type.isSplash() || type.isFluidContainer() ? fluidMap[item->getFluidType() & 7] : 0) :
		(item->getClassification() > 0 ? item->getTier() : 0);
	const PlayerInventoryKey key{clientId, variant};
	counts[key] += getPlayerInventoryItemAmount(item);

	if (const Container* container = item->getContainer()) {
		for (const auto& child : container->getItemList()) {
			addPlayerInventoryItem(counts, child.get(), cip);
		}
	}
}

void addPackedPlayerInventoryCount(NetworkMessage& msg, uint32_t count)
{
	if (count < 0x40) {
		msg.addByte(static_cast<uint8_t>(count));
	} else if (count < 0x4000) {
		msg.addByte(static_cast<uint8_t>((count >> 8) + 0x40));
		msg.addByte(static_cast<uint8_t>(count & 0xFF));
	} else if (count < 0x1000000) {
		msg.addByte(0x80);
		msg.addByte(static_cast<uint8_t>((count >> 16) & 0xFF));
		msg.addByte(static_cast<uint8_t>((count >> 8) & 0xFF));
		msg.addByte(static_cast<uint8_t>(count & 0xFF));
	} else {
		msg.addByte(0xC0);
		msg.addByte(static_cast<uint8_t>((count >> 24) & 0xFF));
		msg.addByte(static_cast<uint8_t>((count >> 16) & 0xFF));
		msg.addByte(static_cast<uint8_t>((count >> 8) & 0xFF));
		msg.addByte(static_cast<uint8_t>(count & 0xFF));
	}
}

uint32_t getStatPercent(uint32_t current, uint32_t maximum)
{
	if (maximum == 0) {
		return 0;
	}
	return static_cast<uint32_t>((static_cast<uint64_t>(current) * 100) / maximum);
}

bool shouldSendPercentStats(const Player* player)
{
	const auto storedValue = player->getStorageValue(STORAGE_HEALTH_DISPLAY);
	if (storedValue) {
		return storedValue.value() == 1;
	}
	return getBoolean(ConfigManager::DEFAULT_HEALTH_DISPLAY_PERCENT);
}

bool isOtclientOperatingSystem(OperatingSystem_t operatingSystem)
{
	switch (operatingSystem) {
		case CLIENTOS_OTCLIENT_LINUX:
		case CLIENTOS_OTCLIENT_WINDOWS:
		case CLIENTOS_OTCLIENT_MAC:
		case CLIENTOS_OTCLIENTV8_LINUX:
		case CLIENTOS_OTCLIENTV8_WINDOWS:
		case CLIENTOS_OTCLIENTV8_MAC:
		case CLIENTOS_OTCLIENTV8_ANDROID:
		case CLIENTOS_OTCLIENTV8_IOS:
		case CLIENTOS_OTCLIENTV8_WEB:
			return true;
		default:
			return false;
	}
}

bool looksLikeLegacyRuleViolationReport(const uint8_t* payload, std::size_t remaining)
{
	if (remaining < 6) {
		return false;
	}

	const uint16_t targetNameLength = payload[0] | (payload[1] << 8);
	if (targetNameLength == 0 || targetNameLength > 32 || static_cast<std::size_t>(targetNameLength) + 6 > remaining) {
		return false;
	}

	for (uint16_t i = 0; i < targetNameLength; ++i) {
		const uint8_t ch = payload[2 + i];
		if (ch < 32 || ch > 126) {
			return false;
		}
	}
	return true;
}

std::size_t getUnreadBytes(const NetworkMessage& msg)
{
	const std::size_t endPosition = static_cast<std::size_t>(msg.getLength()) + NetworkMessage::INITIAL_BUFFER_POSITION;
	const std::size_t currentPosition = msg.getBufferPosition();
	return currentPosition < endPosition ? endPosition - currentPosition : 0;
}

void skipUnreadBytes(NetworkMessage& msg)
{
	const auto unread = std::min<std::size_t>(getUnreadBytes(msg), std::numeric_limits<int16_t>::max());
	msg.skipBytes(static_cast<int16_t>(unread));
}

bool requireUnreadBytes(NetworkMessage& msg, std::size_t required)
{
	if (getUnreadBytes(msg) >= required) {
		return true;
	}

	skipUnreadBytes(msg);
	return false;
}

bool canUseAstraHirelingProtocol(bool isAstraClient)
{
	return isAstraClient && getBoolean(ConfigManager::HIRELING_SYSTEM_ENABLED) &&
	       getBoolean(ConfigManager::ASTRA_HIRELING_PROTOCOL_ENABLED);
}

constexpr std::size_t HIRELING_OUTFIT_REQUEST_SIZE = 9;
constexpr std::size_t HIRELING_OUTFIT_CHANGE_SIZE = 16;
constexpr uint8_t HIRELING_TARGET_TYPE = 1;

bool hasHirelingOutfitMarker(const uint8_t* payload)
{
	return payload[0] == 'H' && payload[1] == 'R' && payload[2] == 'L' && payload[3] == 'G' &&
	       payload[4] == HIRELING_TARGET_TYPE;
}

bool isHirelingOutfitRequestPacket(const NetworkMessage& msg, bool isAstraClient)
{
	if (!canUseAstraHirelingProtocol(isAstraClient) ||
	    getUnreadBytes(msg) != HIRELING_OUTFIT_REQUEST_SIZE) {
		return false;
	}

	const uint8_t* payload = msg.getBuffer() + msg.getBufferPosition();
	return hasHirelingOutfitMarker(payload);
}

bool isHirelingOutfitChangePacket(const NetworkMessage& msg, bool isAstraClient)
{
	if (!canUseAstraHirelingProtocol(isAstraClient) ||
	    getUnreadBytes(msg) != HIRELING_OUTFIT_CHANGE_SIZE) {
		return false;
	}

	const uint8_t* payload = msg.getBuffer() + msg.getBufferPosition();
	return hasHirelingOutfitMarker(payload);
}

uint8_t getRuleViolationTypeFromLegacyAction(uint8_t action)
{
	if (action == 6) {
		return REPORT_TYPE_STATEMENT;
	}

	if (action == 1 || action == 3 || action == 5) {
		return REPORT_TYPE_NAME;
	}

	return REPORT_TYPE_BOT;
}

bool isEnabledHelperBuffer(std::string_view buffer)
{
	return buffer == "1" || buffer == "true" || buffer == "on" || buffer == "enabled";
}

std::optional<uint32_t> getHelperStateStorageKey(uint8_t opcode)
{
	switch (opcode) {
		case HELPER_OPCODE_CAVEBOT:
			return STORAGE_ASTRA_HELPER_CAVEBOT;
		case HELPER_OPCODE_SMART_FOLLOW:
			return STORAGE_ASTRA_HELPER_SMART_FOLLOW;
		default:
			return std::nullopt;
	}
}

auto findClient(uint32_t guid)
{
	std::size_t slot = 1;
	for (auto it = waitList.begin(), end = waitList.end(); it != end; ++it, ++slot) {
		if (it->second == guid) {
			return std::make_pair(it, slot);
		}
	}

	return std::make_pair(waitList.end(), static_cast<std::size_t>(0));
}

constexpr int64_t getWaitTime(std::size_t slot)
{
	if (slot < 5) {
		return 5;
	} else if (slot < 10) {
		return 10;
	} else if (slot < 20) {
		return 20;
	} else if (slot < 50) {
		return 60;
	}
	return 120;
}

constexpr int64_t getTimeout(std::size_t slot)
{
	// timeout is set to 15 seconds longer than expected retry attempt
	return getWaitTime(slot) + 15;
}

std::size_t clientLogin(const Player& player)
{
	// Currentslot = position in wait list, 0 for direct access
	if (player.hasFlag(PlayerFlag_CanAlwaysLogin) || player.getAccountType() >= ACCOUNT_TYPE_GAMEMASTER) {
		return 0;
	}

	const uint32_t maxPlayers = static_cast<uint32_t>(getInteger(ConfigManager::MAX_PLAYERS));
	if (maxPlayers == 0 || (waitList.empty() && g_game.getPlayersOnline() < maxPlayers)) {
		return 0;
	}

	int64_t time = OTSYS_TIME();

	std::size_t index = 0;
	std::erase_if(waitList, [time, &index](const auto& entry) {
		const bool expired = (entry.first - time) <= 0;
		if (expired && index < priorityCount && priorityCount > 0) {
			--priorityCount;
		}
		++index;
		return expired;
	});

	std::size_t slot;
	auto it = waitList.end();
	std::tie(it, slot) = findClient(player.getGUID());
	if (it != waitList.end()) {
		// If server has capacity for this client, let him in even though his current slot might be higher than 0.
		if ((g_game.getPlayersOnline() + slot) <= maxPlayers) {
			if (slot <= priorityCount && priorityCount > 0) {
				--priorityCount;
			}
			waitList.erase(it);
			return 0;
		}

		// let them wait a bit longer
		it->first = time + (getTimeout(slot) * 1000);
		return slot;
	}

	if (player.isPremium()) {
		const std::size_t insertIndex = std::min(priorityCount, waitList.size());
		auto insertPos = waitList.begin();
		std::advance(insertPos, insertIndex);
		waitList.emplace(insertPos, time + (getTimeout(insertIndex + 1) * 1000), player.getGUID());
		++priorityCount;
		return priorityCount;
	}
	waitList.emplace_back(time + (getTimeout(waitList.size() + 1) * 1000), player.getGUID());
	return waitList.size();
}

} // namespace

ProtocolGame::~ProtocolGame()
{
#ifdef PROTOCOLGAME_BACKLOG_DIAGNOSTICS
	if (packetBacklog.peak() != 0 || packetBacklog.rejected() != 0) {
		LOG_NETWORK("[ProtocolGame] Packet backlog summary: peak={} rejected={}", packetBacklog.peak(),
		            packetBacklog.rejected());
	}
#endif
}

void ProtocolGame::sendBlessingWindow()
{
	if (!player || (!isAstraClient && !isFonticakClient)) return;

	NetworkMessage msg;
	msg.addByte(0x9B);
	msg.addByte(0x08);

	for (uint8_t i = 1; i <= 8; i++) {
		msg.add<uint16_t>(1 << i);
		msg.addByte(player->getBlessingCount(i));
		msg.addByte(0);
	}

	uint8_t blessCount = player->getBlessingReduction();
	bool isPromoted = player->isPromoted();
	uint8_t skillReduction = blessCount * 8;
	uint8_t promotionReduction = isPromoted ? 30 : 0;
	uint8_t minReduction = skillReduction + promotionReduction;
	uint8_t maxPvpReduction = 80 + (2 * blessCount) - (blessCount / 3);
	if (blessCount == 5) maxPvpReduction -= 1;
	if (isPromoted) maxPvpReduction += 6;

	msg.addByte(isPromoted ? 1 : 0);
	msg.addByte(30);
	msg.addByte(minReduction);
	msg.addByte(maxPvpReduction);
	msg.addByte(minReduction);

	bool hasSkull = player->getSkull() == SKULL_RED || player->getSkull() == SKULL_BLACK;
	auto amulet = player->getInventoryItem(CONST_SLOT_NECKLACE);
	bool usingAol = amulet && amulet->getID() == ITEM_AMULETOFLOSS;

	if (hasSkull) {
		msg.addByte(100); msg.addByte(100);
	} else if (usingAol) {
		msg.addByte(0); msg.addByte(0);
	} else {
		msg.addByte(static_cast<uint8_t>(player->getEquipmentLossPercent(true)));
		msg.addByte(static_cast<uint8_t>(player->getEquipmentLossPercent(false)));
	}
	msg.addByte(hasSkull ? 1 : 0);
	msg.addByte(usingAol ? 1 : 0);

	// Death history log
	auto& deathLog = player->getDeathLog();
	msg.addByte(static_cast<uint8_t>(deathLog.size()));
	for (const auto& entry : deathLog) {
		msg.add<uint32_t>(entry.timestamp);
		msg.addByte(entry.color);
		msg.addString(entry.message);
	}

	writeToOutputBuffer(msg);
}

void ProtocolGame::sendDllBlessingState()
{
	if (!supportsCustomiseCharacter || !player || isSpectator || player->isAccountManager()) {
		return;
	}
	uint16_t mask = 0;
	std::array<uint8_t, 8> counts{};
	for (uint8_t index = 1; index <= counts.size(); ++index) {
		counts[index - 1] = player->getBlessingCount(index);
		if (counts[index - 1]) {
			mask |= 1u << index;
		}
	}
	// Bit zero is reserved for an explicit Adventurer's Blessing. ProtectLevel
	// is a separate gameplay mechanic and does not grant that blessing.
	if (lastDllBlessingCounts && *lastDllBlessingCounts == counts) {
		return;
	}
	lastDllBlessingCounts = counts;
	const auto world = getString(ConfigManager::SERVER_NAME).substr(0, 64);
	NetworkMessage msg;
	msg.addByte(0xC8);
	msg.add<uint32_t>(CUSTOMISE_CHARACTER_MAGIC);
	msg.addByte(5);
	msg.add<uint16_t>(static_cast<uint16_t>(4 + counts.size() + world.size()));
	msg.add<uint16_t>(mask);
	for (const auto count : counts) {
		msg.addByte(count);
	}
	msg.addString(world);
	writeToOutputBuffer(msg);
}

void ProtocolGame::requestDllBlessingWindow(uint32_t serial, bool reductions)
{
	const int64_t now = OTSYS_TIME();
	if (!player || isSpectator || player->isAccountManager() ||
	    (lastDllBlessingRequest && now - lastDllBlessingRequest < 650)) {
		return;
	}
	lastDllBlessingRequest = now;
	const uint32_t guid = player->getGUID();
	const std::weak_ptr<ProtocolGame> weak = getThis();
	auto query = fmt::format("SELECT `time`, `level`, `killed_by` FROM `player_deaths` WHERE `player_id` = {:d} "
	                         "ORDER BY `time` DESC LIMIT 16", guid);
	if (!g_databaseTasks.addTask(std::move(query), [weak, guid, now, serial, reductions](DBResult_ptr rows, bool ok, uint64_t) {
		if (const auto self = weak.lock(); self && self->player && self->player->getGUID() == guid &&
		    self->lastDllBlessingRequest == now && OTSYS_TIME() - now < 7000) {
			self->sendDllBlessingWindow(serial, std::move(rows), ok, reductions);
		}
	}, true)) {
		sendDllBlessingWindow(serial, nullptr, false, reductions);
	}
}

void ProtocolGame::sendDllBlessingWindow(uint32_t serial, DBResult_ptr history, bool historyAvailable, bool reductions)
{
	NetworkMessage body;
	body.add<uint32_t>(serial);
	for (uint8_t index = 1; index <= 8; ++index) {
		body.addByte(player->getBlessingCount(index));
	}

	const auto percent = [](double ratio) -> uint16_t {
		return std::isfinite(ratio) ? static_cast<uint16_t>(std::lround(std::clamp(ratio, 0., 1.) * 10000.)) : 0xFFFF;
	};
	const bool promoted = player->isPromoted();
	const double loss = player->getLostPercent();
	const double withoutPromotion = promoted ? player->getLostPercentForPromotion(false) : loss;
	constexpr uint16_t unknown = 0xFFFF;
	uint16_t containerLoss = unknown, itemLoss = unknown;
	const auto deathEvents = player->getCreatureEvents(CREATURE_EVENT_DEATH);
	if (std::any_of(deathEvents.begin(), deathEvents.end(), [](const CreatureEvent* event) {
		return event->getName() == "DropLoot";
	})) {
		const auto skull = player->getSkull();
		const bool marked = skull == SKULL_RED || skull == SKULL_BLACK;
		const auto amulet = player->getInventoryItem(CONST_SLOT_NECKLACE);
		if (player->hasFlag(PlayerFlag_NotGenerateLoot) || player->getVocationId() == VOCATION_NONE ||
		    (skull == SKULL_RED && amulet && amulet->getID() == 9802) ||
		    (!marked && amulet && amulet->getID() == ITEM_AMULETOFLOSS)) {
			containerLoss = itemLoss = 0;
		} else if (marked) {
			containerLoss = itemLoss = 10000;
		} else {
			containerLoss = 100 * std::max(0, player->getRegularBlessingLootThreshold(true) - 1);
			itemLoss = 100 * player->getRegularBlessingLootThreshold(false);
		}
	}
	const auto flags = (player->isPremium() ? 1 : 0) | (promoted ? 2 : 0) | 0;
	body.addByte(flags);
	if (reductions) {
		// Compare with the same player and promotion but no common blessings.
		// Twist of Fate preserves blessings on PvP death; it does not change this rate.
		const double baseLoss = player->getLostPercentForPromotion(promoted, false);
		const uint16_t reduction = percent(baseLoss > 0 ? (baseLoss - loss) / baseLoss : 0);
		body.add<uint16_t>(reduction); // Ordinary PvP, outside protected arenas.
		body.add<uint16_t>(reduction); // Ordinary PvE.
	} else {
		body.add<uint16_t>(percent(player->getVocationId() == VOCATION_NONE || player->getLevel() > 7 ? loss : 0));
		body.add<uint16_t>(0xFFFF);
	}
	body.add<uint16_t>(percent(withoutPromotion > 0 ? (withoutPromotion - loss) / withoutPromotion : 0));
	body.add<uint16_t>(containerLoss);
	body.add<uint16_t>(itemLoss);
	body.addByte(historyAvailable ? 1 : 0);
	std::vector<DeathLogEntry> entries;
	if (history) {
		entries.reserve(16);
		do {
			const auto killer = history->getString("killed_by").substr(0, 100);
			entries.push_back({history->getNumber<uint32_t>("time"), 0,
			                   fmt::format("Died at level {} by {}", history->getNumber<uint32_t>("level"), killer)});
		} while (entries.size() < 16 && history->next());
	}
	body.addByte(static_cast<uint8_t>(entries.size()));
	for (const auto& entry : entries) {
		body.add<uint32_t>(entry.timestamp);
		body.addString(std::string_view(entry.message).substr(0, 144));
	}
	OutputMessage msg;
	msg.addByte(0xC8);
	msg.add<uint32_t>(CUSTOMISE_CHARACTER_MAGIC);
	msg.addByte(reductions ? 7 : 6);
	msg.add<uint16_t>(body.getLength());
	if (msg.append(body)) {
		writeToOutputBuffer(msg);
	}
}

void ProtocolGame::sendBlessStatus()
{
	sendDllBlessingState();
	if (!player || (!isAstraClient && !isFonticakClient)) return;

	uint8_t totalCount = 0;
	for (uint8_t i = 2; i <= 8; i++) {
		if (player->hasBlessing(i)) totalCount++;
	}

	NetworkMessage msg;
	msg.addByte(0x9C);
	bool glow = player->getVocationId() > 0 && (totalCount >= 4 || player->getLevel() < 21);
	msg.add<uint16_t>(glow ? 1 : 0);
	msg.addByte(totalCount >= 6 ? 3 : (totalCount >= 4 ? 2 : 1));
	writeToOutputBuffer(msg);
}

void ProtocolGame::release()
{
	// dispatcher thread
	if (extendedView) {
		extendedView = false;
		extendedViewers.fetch_sub(1, std::memory_order_relaxed);
	}
	if (player) {
		if (isSpectator) {
			auto clientRef = player->client;
			if (clientRef) {
				clientRef->removeSpectator(getThis());
			}
			spectatorNames.erase(asLowerCaseString(spectator_name));
		} else {
			StoreService::getInstance().clearRateLimit(player->getID());
			auto clientRef = player->client;
			if (clientRef) {
				auto clientProtocol = clientRef->protocol();
				if (clientProtocol && clientProtocol == shared_from_this()) {
					clientRef->setOwner(nullptr);
				}
			}
		}
		player.reset();
	}

	discardIncomingPackets();

	OutputMessagePool::getInstance().removeProtocolFromAutosend(shared_from_this());
	Protocol::release();
}

bool ProtocolGame::shouldSendQuickLootFlags() const
{
	return (isAstraClient || isFonticakClient) && getBoolean(ConfigManager::QUICK_LOOT_ENABLED);
}

bool ProtocolGame::shouldSendContainerTypes() const
{
	return supportsContainerTypes;
}

void ProtocolGame::appendItem(NetworkMessage& msg, const Item* item) const
{
	msg.addItem(item, shouldSendItemTierData(), shouldSendItemTierByte(), isOTC, shouldSendQuickLootFlags(),
	            canSendAstraItemState(), shouldSendAstraQuiverCountU16(), canSendAstraItemMetadata(),
	            shouldSendContainerTypes(), player.get());
}

void ProtocolGame::appendItem(NetworkMessage& msg, uint16_t itemId, uint8_t count) const
{
	msg.addItem(itemId, count, shouldSendItemTierData(), shouldSendItemTierByte(), shouldSendQuickLootFlags(),
	            canSendAstraItemState(), shouldSendAstraQuiverCountU16(), canSendAstraItemMetadata(),
	            shouldSendContainerTypes(), player.get());
}

bool ProtocolGame::shouldSendContainerPagination() const
{
	return isOTCv8 || isAstraClient || isMehah;
}

bool ProtocolGame::shouldPaginateContainer(const Container* container) const
{
	if (!container) {
		return false;
	}

	return container->hasPagination() || (isAstraClient && container->getRewardChest());
}

bool ProtocolGame::canSendAstraItemState() const
{
	if (!player || !player->client || (!isAstraClient && !isFonticakClient) || isSpectator ||
	    !getBoolean(ConfigManager::ASTRA_ITEM_STATE_ENABLED)) {
		return false;
	}

	const ProtocolGame_ptr ownerProtocol = player->client->protocol();
	return ownerProtocol.get() == this;
}

bool ProtocolGame::canSendAstraItemMetadata() const
{
	return canSendAstraItemState() && isAstraClient;
}

bool ProtocolGame::canSendCipItemIndicators() const
{
	return supportsDllItemIndicators && player && player->client && !isSpectator &&
	       player->client->protocol().get() == this;
}

bool ProtocolGame::canSendPackedPlayerInventory() const
{
	return canSendCipItemIndicators() || (canSendAstraItemState() && (isAstraClient || isFonticakClient));
}

bool ProtocolGame::shouldSendAstraQuiverCountU16() const
{
	return isAstraClient || isFonticakClient;
}

bool ProtocolGame::shouldSendItemTierByte() const
{
	return useItemTierByte && getBoolean(ConfigManager::ITEM_TIER_DISPLAY);
}

bool ProtocolGame::shouldSendDllItemTiers() const
{
	return supportsDllItemTiers && getBoolean(ConfigManager::ITEM_TIER_DISPLAY);
}

bool ProtocolGame::shouldSendThingUpgradeClassification() const
{
	if (!getBoolean(ConfigManager::ITEM_TIER_DISPLAY)) {
		return false;
	}

	if (isMehah) {
		return getBoolean(ConfigManager::ITEM_UPGRADE_CLASSIFICATION);
	}

	// OTCv8 Classic uses this feature as the Lua-side gate for drawing tier icons.
	// Keep the actual item wire format tied to GameItemTierByte so CIP and
	// non-tier-aware OTC clients never receive unexpected item bytes.
	return isOTCv8 && !isAstraClient && shouldSendItemTierByte();
}

bool ProtocolGame::shouldSendItemTierData() const
{
	return shouldSendItemTierByte() || shouldSendThingUpgradeClassification();
}

bool ProtocolGame::usesExtendedSpellIds() const
{
	return isAstraClient || isFonticakClient || getVersion() >= 1300;
}

bool ProtocolGame::usesExtendedSpellCooldownIds() const
{
	// The 0x9F spell list has an independent U16 contract. Only 0xA4 is negotiated.
	return isAstraClient ? supportsAstraExtendedSpellIds : usesExtendedSpellIds();
}

void ProtocolGame::login(uint32_t characterId, uint32_t accountId, OperatingSystem_t operatingSystem)
{
	if (CharacterBazaar::isPlayerOnActiveAuction(characterId)) {
		disconnectClient("This character is currently listed on the Character Bazaar and cannot enter the game until the auction finishes or is cancelled.");
		return;
	}

	// OTCv8 and Mehah features and extended opcodes
	if (isOTC) {
		// Player loading can emit status packets before finishLogin(). Astra and
		// Fonticak need item-state wire-format features advertised before map/inventory.
		sendFeatures(isAstraClient || isFonticakClient);

		NetworkMessage opcodeMessage;
		opcodeMessage.addByte(0x32);
		opcodeMessage.addByte(0x00);
		opcodeMessage.add<uint16_t>(0x00);
		writeToOutputBuffer(opcodeMessage);
	}

	// dispatcher thread
	auto foundPlayer = g_game.getPlayerByGUID(characterId);
	if (foundPlayer && foundPlayer->isServerControlled()) {
		// A real connection always takes ownership of the character. Execute the
		// bot death synchronously so its corpse is created at the current tile and
		// its runtime object leaves the global player registry before we load the
		// clean human session from the database.
		serverBotTakeoverLogin = true;
		serverBotTakeoverSpawn = foundPlayer->getServerBotSpawnPosition();

		foundPlayer->prepareServerBotLoginTakeover();
		foundPlayer->changeHealth(-std::max<int32_t>(1, foundPlayer->getHealth()));
		g_game.executeDeath(foundPlayer->getID());
		if (!foundPlayer->isRemoved()) {
			LOG_ERROR(fmt::format(
			    "[ServerPlayerBots] Could not remove bot '{}' during real-player login takeover.",
			    foundPlayer->getName()));
			disconnectClient("The server bot could not release this character. Please try again.");
			return;
		}

		LOG_INFO(fmt::format("[ServerPlayerBots] Bot '{}' died and released the character for a real login.",
		                     foundPlayer->getName()));
		foundPlayer.reset();
	}

	std::string name;
	if (foundPlayer) {
		name = foundPlayer->getName();
	}
	if (!foundPlayer || name == "Account Manager" || getBoolean(ConfigManager::ALLOW_CLONES)) {
		player = std::make_shared<Player>(getThis());
		player->setGUID(characterId);
		player->setID();

		if (!IOLoginData::preloadPlayer(player.get())) {
			disconnectClient("Your character could not be loaded.");
			return;
		}

		name = player->getName();
		if (name == "Account Manager") {
			if (player->getAccount() != 1 || !getBoolean(ConfigManager::ACCOUNT_MANAGER)) {
				disconnectClient("The Account Manager is unavailable.");
				return;
			}
			player->setAccountManagerMode(accountId == 1 ? ACCOUNT_MANAGER_NEW : ACCOUNT_MANAGER_ACCOUNT);
			if (accountId != 1) {
				player->setAccountManagerData(accountId);
				player->setManagerTalkState(1, true);
			}
		} else if (accountId == 1 || player->getAccount() != accountId) {
			disconnectClient("Your character could not be loaded.");
			return;
		}

		if (IOBan::isPlayerNamelocked(player->getGUID()) && accountId != 1) {
			if (ConfigManager::getBoolean(ConfigManager::NAMELOCK_MANAGER)) {
				std::string originalName = player->getName();

				player->setName("Account Manager");
				player->setAccountManagerMode(ACCOUNT_MANAGER_NAMELOCK);
				player->accountNumber = accountId;
				player->setAccountManagerData(accountId);
				player->managerData.string2 = originalName;
			} else {
				disconnectClient("Your character has been namelocked.");
				return;
			}
		} else if (IOBan::isPlayerNamelocked(player->getGUID())) {
			disconnectClient("Your character has been namelocked.");
			return;
		}

		if (g_game.getGameState() == GAME_STATE_CLOSING && !player->hasFlag(PlayerFlag_CanAlwaysLogin)) {
			disconnectClient("The game is just going down.\nPlease try again later.");
			return;
		}

		if (g_game.getGameState() == GAME_STATE_CLOSED && !player->hasFlag(PlayerFlag_CanAlwaysLogin)) {
			disconnectClient("Server is currently closed.\nPlease try again later.");
			return;
		}

		if (getBoolean(ConfigManager::ONE_PLAYER_ON_ACCOUNT) && name != "Account Manager" &&
		    player->getAccountType() < ACCOUNT_TYPE_GAMEMASTER && g_game.getPlayerByAccount(player->getAccount())) {
			disconnectClient("You may only login with one character\nof your account at the same time.");
			return;
		}

		if (!player->hasFlag(PlayerFlag_CannotBeBanned)) {
			BanInfo banInfo;
			if (IOBan::isAccountBanned(accountId, banInfo)) {
				if (banInfo.reason.empty()) {
					banInfo.reason = "(none)";
				}

				if (banInfo.expiresAt > 0) {
					disconnectClient(
					    fmt::format("Your account has been banned until {:s} by {:s}.\n\nReason specified:\n{:s}",
					                formatDateShort(banInfo.expiresAt), banInfo.bannedBy, banInfo.reason));
				} else {
					disconnectClient(
					    fmt::format("Your account has been permanently banned by {:s}.\n\nReason specified:\n{:s}",
					                banInfo.bannedBy, banInfo.reason));
				}
				return;
			}
		}

		if (std::size_t currentSlot = clientLogin(*player)) {
			uint8_t retryTime = getWaitTime(currentSlot);
			auto output = OutputMessagePool::getOutputMessage();
			output->addByte(0x16);
			output->addString(
			    fmt::format("Too many players online.\nYou are at place {:d} on the waiting list.", currentSlot));
			output->addByte(retryTime);
			send(output);
			disconnect();
			return;
		}

		const uint32_t reservedGuid = player->getGUID();
		if (!g_game.reserveLogin(reservedGuid)) {
			disconnectClient("You are already logging in.");
			return;
		}

		if (g_saveManager.hasFailedRecovery(reservedGuid)) {
			g_game.releaseLogin(reservedGuid);
			disconnectClient(
			    "Your character data is in a recoverable state. Please contact an administrator to resolve this issue.");
			return;
		}

		const auto loginPlayer = player;
		g_threadPool.detach_task([self = getThis(), loginPlayer, reservedGuid, accountId, operatingSystem]() {
			// Shared atomic: guards mutual exclusion between timeout and callback
			auto completed = std::make_shared<std::atomic<bool>>(false);

			const uint32_t timeoutEventId = g_scheduler.addEvent(10000, [self, reservedGuid, completed]() {
				if (completed->exchange(true)) {
					return; // callback already handled
				}
				g_dispatcher.addTask([self, reservedGuid]() {
					g_game.releaseLogin(reservedGuid);
					if (self->player) {
						self->disconnectClient("Login timed out waiting for save to complete.");
					}
				});
			});

			g_saveManager.drainPlayerFlushAsync(reservedGuid,
				[self, reservedGuid, accountId, loginPlayer, operatingSystem, timeoutEventId, completed](bool drained) {
				g_scheduler.stopEvent(timeoutEventId);
				if (completed->exchange(true)) {
					// Timeout already handled this login
					return;
				}

				if (!drained) {
					g_dispatcher.addTask([self, reservedGuid]() {
						g_game.releaseLogin(reservedGuid);
						if (self->player) {
							self->disconnectClient(
								"Character data is still being saved. Please try again in a few seconds.");
						}
					});
					return;
				}

				g_threadPool.detach_task([self, reservedGuid, accountId, loginPlayer, operatingSystem]() {
					const bool loaded = IOLoginData::loadPlayerById(loginPlayer.get(), reservedGuid, true);
					g_dispatcher.addTask([self, reservedGuid, accountId, loaded, operatingSystem]() {
						self->finishLogin(reservedGuid, accountId, loaded, operatingSystem);
					});
				});
			});
		});
		return;
	} else {
		if (accountId == 1 || foundPlayer->getAccount() != accountId) {
			disconnectClient("Your character could not be loaded.");
			return;
		}
		if (eventConnect != 0 || !getBoolean(ConfigManager::REPLACE_KICK_ON_LOGIN)) {
			// Already trying to connect
			disconnectClient("You are already logged in.");
			return;
		}

		auto clientRef = foundPlayer->client;
		if (clientRef && clientRef->protocol()) {
			clientRef->disconnectClient(
			    "You are already logged in.\nSomeone is trying to access your account?");
			clientRef->disconnect();
			clientRef->setOwner(nullptr);
			g_scheduler.addEvent(
			    createSchedulerTask(1000, ([=, thisPtr = getThis(), playerID = foundPlayer->getID()]() {
				                        thisPtr->connect(playerID, operatingSystem);
			                        })));
			return;
		} else {
			connect(foundPlayer->getID(), operatingSystem);
		}
	}
}

void ProtocolGame::finishLogin(uint32_t reservedGuid, uint32_t accountId, bool loaded, OperatingSystem_t operatingSystem)
{
	if (!player || isConnectionExpired()) {
		g_game.releaseLogin(reservedGuid);
		return;
	}

	if (!loaded) {
		g_game.releaseLogin(reservedGuid);
		disconnectClient("Your character could not be loaded.");
		return;
	}

	// The worker reloaded the character after the login reservation was made.
	const auto mode = player->getAccountManagerMode();
	if (mode == ACCOUNT_MANAGER_NEW || mode == ACCOUNT_MANAGER_ACCOUNT) {
		if (player->getName() != "Account Manager" || player->getAccount() != 1 || !getBoolean(ConfigManager::ACCOUNT_MANAGER)) {
			g_game.releaseLogin(reservedGuid);
			disconnectClient("The Account Manager is unavailable.");
			return;
		}
		player->accountNumber = accountId;
	} else if (accountId == 1 || player->getAccount() != accountId) {
		g_game.releaseLogin(reservedGuid);
		disconnectClient("Your character could not be loaded.");
		return;
	}
	if (player->isAccountManager()) {
		player->setMovementBlocked(true);
	}
	IOLoginData::loadPlayerWorldData(player.get());
	if (serverBotTakeoverLogin) {
		if (serverBotTakeoverSpawn.x != 0 && serverBotTakeoverSpawn.y != 0) {
			player->setLoginPosition(serverBotTakeoverSpawn);
		}
		player->setInstanceID(0);
		serverBotTakeoverLogin = false;
	}


	player->client->setOwner(getThis());
	player->setOperatingSystem(operatingSystem);
	player->client->isOTCv8 = isOTCv8;
	player->client->isMehah = isMehah;
	player->client->isOTC = isOTC;
	player->client->isAstraClient = isAstraClient;
	player->client->isFonticakClient = isFonticakClient;
	if (!g_game.placeCreature(player.get(), player->getLoginPosition())) {
		if (!g_game.placeCreature(player.get(), player->getTemplePosition(), false, true)) {
			g_game.releaseLogin(reservedGuid);
			disconnectClient("Temple position is wrong. Contact the administrator.");
			return;
		}
	}
	sendLootContainers();

	if (isOTC) {
		player->registerCreatureEvent("ExtendedOpcode");
	}

	if (mode == ACCOUNT_MANAGER_NEW) {
		player->sendTextMessage(
		    MESSAGE_STATUS_CONSOLE_ORANGE,
		    "Account Manager: Welcome! You are now speaking with the Account Manager. To create a new account, type {account}. If you already have one and need to recover it, type {recover}. Type {cancel} anytime to restart this conversation.");
	} else if (mode == ACCOUNT_MANAGER_ACCOUNT) {
		player->sendTextMessage(
		    MESSAGE_STATUS_CONSOLE_ORANGE,
		    "Account Manager: Welcome back. Type {account} to manage your account, {character} to create a new character, or {cancel} to start over.");
	}

	player->lastIP = player->getIP();
	player->lastLoginSaved = std::max<time_t>(time(nullptr), player->lastLoginSaved + 1);
	player->onlineTimeSessionStart = time(nullptr);
	// Loading ran only after SaveManager drained this GUID. Deliver on the dispatcher,
	// after world/login hooks, so the item and receipt can share a player snapshot.
	if (!player->isAccountManager()) {
		(void)Market::processDeliveries(player.get());
	}
	if (g_saveManager.hasFailedRecovery(player->getGUID())) {
		g_game.releaseLogin(reservedGuid);
		return;
	}
	acceptPackets = true;
	logPlayerSession(*player, player->lastIP, true);
	g_game.releaseLogin(reservedGuid);
}

void ProtocolGame::spectate(const std::string& name, const std::string& password, uint32_t clientIP)
{
	//dispatcher thread
	if (isConnectionExpired()) {
		LoginAttemptLimiter::getInstance().releaseReservation(clientIP, "");
		return;
	}

	// OTC features and extended opcodes
	if (isOTC) {
		sendFeatures();
		NetworkMessage opcodeMessage;
		opcodeMessage.addByte(0x32);
		opcodeMessage.addByte(0x00);
		opcodeMessage.add<uint16_t>(0x00);
		writeToOutputBuffer(opcodeMessage);
	}

	auto foundPlayer = g_game.getPlayerByName(name);
	auto castClient = foundPlayer ? foundPlayer->client : nullptr;
	if (!foundPlayer || foundPlayer->isAccountManager() || !castClient || !castClient->isBroadcasting()) {
		LoginAttemptLimiter::getInstance().releaseReservation(clientIP, "");
		disconnectClient("That cast is not available anymore.");
		return;
	}

	if (!castClient->password().empty() && asLowerCaseString(castClient->password()) != asLowerCaseString(password)) {
		// A cast password is a credential like any other, so a rejected guess has to
		// count. It is recorded with an empty account name, which registers against
		// the per-IP spray guard only - a cast has no account dimension, and keying
		// it by the streamer's name would let anyone lock a streamer's viewers out.
		recordRejectedCastPassword(clientIP);
		disconnectClient("Wrong password for that cast.");
		return;
	}

	if (castClient->isBanned(getIP())) {
		LoginAttemptLimiter::getInstance().releaseReservation(clientIP, "");
		disconnectClient("You are banned on this cast.");
		return;
	}
	LoginAttemptLimiter::getInstance().commitSuccess(clientIP, "");

	player = foundPlayer;
	isSpectator = true;

	do {
		spectator_name = std::string("Spectator_") + std::to_string(spectatorId);
		spectatorId += 1;
	} while (spectatorNames.contains(asLowerCaseString(spectator_name)));
	spectatorNames.insert(asLowerCaseString(spectator_name));

	sendAddCreature(player.get(), player->getPosition(), 0, CONST_ME_NONE);
	sendCastChannel();
	syncOpenContainers();

	player->client->addSpectator(getThis());
	player->resetIdleTime();
	acceptPackets = true;
	sendWelcomeMessage();

}

void ProtocolGame::recordRejectedCastPassword(uint32_t ip)
{
	LoginAttemptLimiter::getInstance().commitFailure(ip, "");
}

void ProtocolGame::connect(uint32_t playerId, OperatingSystem_t operatingSystem)
{
	eventConnect = 0;

	auto foundPlayer = g_game.getPlayerByID(playerId);
	if (!foundPlayer) {
		disconnectClient("You are already logged in.");
		return;
	}

	auto clientRef = foundPlayer->client;
	if (clientRef && clientRef->protocol()) {
		disconnectClient("You are already logged in.");
		return;
	}

	if (isConnectionExpired()) {
		// ProtocolGame::release() has been called at this point and the Connection object
		// no longer exists, so we return to prevent leakage of the Player.
		return;
	}

	player = foundPlayer;

	player->clearModalWindows();
	g_chat->removeUserFromAllChannels(*player);
	player->setOperatingSystem(operatingSystem);
	player->isConnecting = false;

	if (!player->client) {
		player->client = std::make_shared<ProtocolSpectator>(getThis());
	} else {
		player->client->setOwner(getThis());
	}
	player->client->isOTCv8 = isOTCv8;
	player->client->isMehah = isMehah;
	player->client->isOTC = isOTC;
	player->client->isAstraClient = isAstraClient;
	player->client->isFonticakClient = isFonticakClient;
	sendAddCreature(player.get(), player->getPosition(), 0);
	sendLootContainers();
	player->lastIP = player->getIP();
	player->lastLoginSaved = std::max<time_t>(time(nullptr), player->lastLoginSaved + 1);
	player->resetIdleTime();
	player->lastPing = OTSYS_TIME();
	acceptPackets = true;
	logPlayerSession(*player, player->lastIP, true);

	g_creatureEvents->playerReconnect(player.get());
}

void ProtocolGame::logout(bool displayEffect, bool forced)
{
	// dispatcher thread
	if (!player) {
		return;
	}

	if (!player->isRemoved()) {
		if (!forced) {
			if (player->getAccountType() < ACCOUNT_TYPE_GOD) {
				if (player->getTile()->hasFlag(TILESTATE_NOLOGOUT)) {
					player->sendCancelMessage(RETURNVALUE_YOUCANNOTLOGOUTHERE);
					return;
				}

				if (!player->getTile()->hasFlag(TILESTATE_PROTECTIONZONE) && player->hasCondition(CONDITION_INFIGHT)) {
					player->sendCancelMessage(RETURNVALUE_YOUMAYNOTLOGOUTDURINGAFIGHT);
					return;
				}
			}

			// scripting event - onLogout
			if (!g_creatureEvents->playerLogout(player.get())) {
				// Let the script handle the error message
				return;
			}
		}

		if (displayEffect && !player->isDead() && !player->isInGhostMode()) {
			g_game.addMagicEffect(player->getPosition(), CONST_ME_POFF, player->getInstanceID());
		}
	}

	StoreService::getInstance().clearRateLimit(player->getID());
	logPlayerSession(*player, player->getIP(), false);
	player->client->clear();
	disconnect();

	g_game.removeCreature(player.get());
}

void ProtocolGame::onRecvFirstMessage(NetworkMessage& msg)
{
	if (g_game.getGameState() == GAME_STATE_SHUTDOWN) {
		disconnect();
		return;
	}

	OperatingSystem_t operatingSystem = static_cast<OperatingSystem_t>(msg.get<uint16_t>());
	clientOperatingSystem = operatingSystem;
	version = msg.get<uint16_t>();

	if (!Protocol::RSA_decrypt(msg)) {
		disconnect();
		return;
	}

	xtea::key key;
	key[0] = msg.get<uint32_t>();
	key[1] = msg.get<uint32_t>();
	key[2] = msg.get<uint32_t>();
	key[3] = msg.get<uint32_t>();
	enableXTEAEncryption();
	setXTEAKey(key);

	msg.skipBytes(1); // gamemaster flag

	auto accountName = msg.getString();
	auto characterName = msg.getString();
	auto password = msg.getString();

	uint32_t timeStamp = msg.get<uint32_t>();
	uint8_t randNumber = msg.getByte();

	if (challengeTimestamp != timeStamp || challengeRandom != randNumber) {
		disconnect();
		return;
	}

	if (operatingSystem == CLIENTOS_CUSTOM_DLL) {
		constexpr std::size_t markerSize = sizeof(uint32_t) + (sizeof(uint8_t) * 4);
		if (getReadableBytes(msg) >= markerSize) {
			const uint32_t magic = msg.get<uint32_t>();
			const uint8_t markerVersion = msg.getByte();
			const uint8_t weatherOpcode = msg.getByte();
			const uint8_t tagHigh = msg.getByte();
			const uint8_t tagLow = msg.getByte();
			supportsDllZoneWeather = magic == DLL_WEATHER_LOGIN_MAGIC &&
			                         markerVersion == DLL_WEATHER_LOGIN_VERSION &&
			                         weatherOpcode == ZONE_WEATHER_OPCODE &&
			                         tagHigh == DLL_WEATHER_LOGIN_TAG_HIGH &&
			                         tagLow == DLL_WEATHER_LOGIN_TAG_LOW;
		}

		if (!supportsDllZoneWeather) {
			disconnectClient("This custom client does not support the required Zone Weather protocol.");
			return;
		}
		const auto consumeDllMarker = [&msg](uint32_t expected) {
			if (getReadableBytes(msg) < sizeof(expected)) {
				return false;
			}
			const auto position = msg.getBufferPosition();
			if (msg.get<uint32_t>() == expected) {
				return true;
			}
			msg.setBufferPosition(position - NetworkMessage::INITIAL_BUFFER_POSITION);
			return false;
		};
		supportsDllItemTiers = consumeDllMarker(DLL_ITEM_TIER_LOGIN_MAGIC);
		supportsDllForge = consumeDllMarker(DLL_FORGE_LOGIN_MAGIC);
		supportsDllMarket = consumeDllMarker(DLL_MARKET_LOGIN_MAGIC);
		supportsDllStash = consumeDllMarker(DLL_STASH_LOGIN_MAGIC);
		supportsDllSkills = consumeDllMarker(DLL_SKILLS_LOGIN_MAGIC);
		supportsDllSkillsV2 = supportsDllSkills && consumeDllMarker(DLL_SKILLS_V2_LOGIN_MAGIC);
		supportsDllNpcTrade = consumeDllMarker(DLL_NPC_TRADE_MAGIC);
		supportsDllUpgradeForge = consumeDllMarker(DLL_UPGRADE_FORGE_MAGIC);
		supportsDllImbuement = consumeDllMarker(DLL_IMBUEMENT_MAGIC);
		supportsDllCreatureVisuals = consumeDllMarker(DLL_CREATURE_VISUAL_MAGIC);
		// Accept both deployed DLL marker orders: ANL1/ITM1/BPS1 and ITM1/BPS1/ANL1.
		supportsDllAnalytics = consumeDllMarker(DLL_ANALYTICS_LOGIN_MAGIC);
		supportsDllItemIndicators = consumeDllMarker(DLL_ITEM_INDICATORS_MAGIC);
		supportsDllProgression = consumeDllMarker(0x31535042); // BPS1
		supportsDllAnalytics = consumeDllMarker(DLL_ANALYTICS_LOGIN_MAGIC) || supportsDllAnalytics;
		supportsCustomiseCharacter = consumeDllMarker(CUSTOMISE_CHARACTER_MAGIC);
		supportsDllSkillDetails = supportsDllSkillsV2 && consumeDllMarker(DLL_SKILL_DETAILS_MAGIC);
		supportsDllElementalSkills = supportsDllSkillDetails && consumeDllMarker(DLL_ELEMENTAL_SKILLS_MAGIC);
		supportsDllMagiciansForge = supportsDllUpgradeForge && consumeDllMarker(0x3147464D); // MFG1
		dllWeatherSequence = nextDllWeatherSequence();
	}

	// OTCv8 version detection
	bool requestedEffectSource = false;
	if (msg.getBufferPosition() < msg.getLength()) {
		uint16_t otcV8StringLength = msg.get<uint16_t>();
		if (otcV8StringLength == 5 && msg.getString(5) == "OTCv8") {
			isOTCv8 = true;
			msg.get<uint16_t>();

			while (msg.getBufferPosition() + 2 <= msg.getLength()) {
				uint16_t markerLength = msg.get<uint16_t>();
				if (markerLength == 0) {
					break;
				}

				if (markerLength > 64 || msg.getBufferPosition() + markerLength > msg.getLength()) {
					break;
				}

				const auto marker = msg.getString(markerLength);
				if (marker == "OTCv8TierByte") {
					useItemTierByte = true;
				} else if (marker == "OTCv8ZoneWeather") {
					supportsZoneWeather = true;
				} else if (marker == AstraClient::LOGIN_MARKER) {
					if (msg.getBufferPosition() + sizeof(uint32_t) > msg.getLength()) {
						break;
					}
					isAstraClient =
					    msg.get<uint32_t>() ==
					    AstraClient::generateSignature(static_cast<uint16_t>(operatingSystem), version, key,
					                                   challengeTimestamp, challengeRandom);
				} else if (marker == AstraClient::CAPABILITIES_MARKER) {
					if (!isAstraClient || getReadableBytes(msg) < sizeof(uint8_t)) {
						break;
					}
					const uint8_t capabilities = msg.getByte();
					supportsGameStoreHighlights =
					    (capabilities & AstraClient::StoreHighlights) != 0;
					supportsAstraSingleCreatureMarks =
					    (capabilities & AstraClient::SingleCreatureMarks) != 0;
					supportsAstraEchoRaidVisuals =
					    supportsAstraSingleCreatureMarks && (capabilities & AstraClient::EchoRaidVisuals) != 0;
					supportsAstraStoreBasePrice =
					    (capabilities & AstraClient::StoreBasePrice) != 0;
					supportsAstraStoreCatalogChunks =
					    (capabilities & AstraClient::StoreCatalogChunks) != 0;
					supportsAstraBestiaryBannerCreatureData =
					    (capabilities & AstraClient::BestiaryBannerCreatureData) != 0;
					supportsAstraExtendedSpellIds =
					    (capabilities & AstraClient::ExtendedSpellIds) != 0;
					supportsAstraShopBuyAmountU16 =
					    (capabilities & AstraClient::ShopBuyAmountU16) != 0;
				} else if (marker == AstraClient::STORE_HIGHLIGHTS_MARKER) {
					supportsGameStoreHighlights = isAstraClient;
				} else if (marker == AstraClient::SINGLE_CREATURE_MARKS_MARKER) {
					supportsAstraSingleCreatureMarks = isAstraClient;
				} else if (marker == AstraClient::ECHO_RAID_VISUALS_MARKER) {
					supportsAstraEchoRaidVisuals = isAstraClient && supportsAstraSingleCreatureMarks;
				} else if (marker == FonticakClient::LOGIN_MARKER) {
					if (msg.getBufferPosition() + sizeof(uint32_t) > msg.getLength()) {
						break;
					}
					isFonticakClient =
					    msg.get<uint32_t>() ==
					    FonticakClient::generateSignature(static_cast<uint16_t>(operatingSystem), version, key,
					                                   challengeTimestamp, challengeRandom);
				} else if (marker == "ES") {
					requestedEffectSource = true;
				} else if (marker == FonticakClient::STORE_HIGHLIGHTS_MARKER) {
					supportsGameStoreHighlights = isFonticakClient;
				} else {
					break;
				}
			}
		}
	}

	supportsEffectSource = requestedEffectSource && isFonticakClient && !isAstraClient;

	// mehah detect
	if (operatingSystem == CLIENTOS_OTCLIENT_WINDOWS) {
		isMehah = true;
	}

	isOTC = isOTCv8 || isMehah || isOtclientOperatingSystem(operatingSystem);

	if (getBoolean(ConfigManager::ASTRA_CLIENT_ONLY)) {
		if (!isAstraClient) {
			LOG_WARN("[AstraClient] Client rejected: AstraClient required");
			disconnectClient(AstraClient::REQUIRED_MESSAGE);
			return;
		}
	}

	if (getBoolean(ConfigManager::FONTICAK_CLIENT_ONLY)) {
		if (!isFonticakClient) {
			LOG_WARN("[FonticakClient] Client rejected: OTC-Fonticak required");
			disconnectClient(FonticakClient::REQUIRED_MESSAGE);
			return;
		}
	}

	if (isAstraClient) {
		LOG_NETWORK("Client connected: AstraClient");
	} else if (isFonticakClient) {
		LOG_NETWORK("Client connected: FonticakClient");
	}

	if (version < CLIENT_VERSION_MIN || version > CLIENT_VERSION_MAX) {
		disconnectClient(fmt::format("Only clients with protocol {:s} allowed!", CLIENT_VERSION_STR));
		return;
	}

	if (g_game.getGameState() == GAME_STATE_STARTUP) {
		disconnectClient("Gameworld is starting up. Please wait.");
		return;
	}

	if (g_game.getGameState() == GAME_STATE_MAINTAIN) {
		disconnectClient("Gameworld is under maintenance. Please re-connect in a while.");
		return;
	}

	// Brute force protection. The login server applies this limiter on its own
	// port, but the game world validates the same account name and password
	// independently, so without the check here an attacker can skip the login
	// server entirely and guess credentials at connection speed.
	//
	// The account name is passed so failures are counted per account. A cast
	// (spectator) request carries no account name and is authenticated against the
	// cast password instead, so it only meets the per-IP spray guard - watching a
	// stream keeps working while one account on the same address is locked out.
	const uint32_t clientIP = getIP();
	std::string accountLimiterKey;
	if (!reserveBruteForceLogin(clientIP, accountName, accountLimiterKey)) {
		disconnectClient("Too many failed login attempts. Please try again later.");
		return;
	}

	// Authenticate and resolve account/character IDs
	const auto authentication = IOLoginData::gameworldAuthentication(accountName, password, characterName);
	if (authentication.cast) {
		g_dispatcher.addTask([thisPtr = getThis(), name = std::string(characterName), pass = std::string(password),
		                      clientIP]() { thisPtr->spectate(name, pass, clientIP); });
		return;
	}
	const uint32_t accountId = authentication.accountId;
	const uint32_t characterId = authentication.characterId;

	if (authentication.status == IOLoginData::AuthenticationResult::Rejected) {
		LoginAttemptLimiter::getInstance().commitFailure(clientIP, accountLimiterKey);
	} else if (authentication.status == IOLoginData::AuthenticationResult::Success) {
		LoginAttemptLimiter::getInstance().commitSuccess(clientIP, accountLimiterKey);
	} else {
		LoginAttemptLimiter::getInstance().releaseReservation(clientIP, accountLimiterKey);
		disconnectClient("The login service is temporarily unavailable. Please try again later.");
		return;
	}

	BanInfo banInfo;
	if (IOBan::isIpBanned(getIP(), banInfo)) {
		if (banInfo.reason.empty()) {
			banInfo.reason = "(none)";
		}

		disconnectClient(fmt::format("Your IP has been banned until {:s} by {:s}.\n\nReason specified:\n{:s}",
		                             formatDateShort(banInfo.expiresAt), banInfo.bannedBy, banInfo.reason));
		return;
	}

	if (accountId == 0) {
		disconnectClient("Account name or password is not correct.");
		return;
	}
	if (characterId != 0 && CharacterBazaar::isPlayerOnActiveAuction(characterId)) {
		disconnectClient("This character is currently listed on the Character Bazaar and cannot enter the game until the auction finishes or is cancelled.");
		return;
	}

	g_dispatcher.addTask([=, thisPtr = getThis()]() { thisPtr->login(characterId, accountId, operatingSystem); });
}

void ProtocolGame::onConnect()
{
	auto output = OutputMessagePool::getOutputMessage();
	// thread_local: onConnect() runs on the io_context threads, and the server
	// spawns several of them for parallel I/O, so incoming connections are handled
	// concurrently. A shared engine and distribution here were raced on every
	// simultaneous connect, which is also how the login challenge is drawn.
	static thread_local std::ranlux24 generator(std::random_device{}());
	static thread_local std::uniform_int_distribution<uint16_t> randNumber(0x00, 0xFF);

	// Skip checksum
	output->skipBytes(sizeof(uint32_t));

	// Packet length & type
	output->add<uint16_t>(0x0006);
	output->addByte(0x1F);

	// Add timestamp & random number
	challengeTimestamp = static_cast<uint32_t>(time(nullptr));
	output->add<uint32_t>(challengeTimestamp);

	challengeRandom = randNumber(generator);
	output->addByte(challengeRandom);

	// Go back and write checksum
	output->skipBytes(-12);
	output->add<uint32_t>(adlerChecksum(output->getOutputBuffer() + sizeof(uint32_t), 8));

	send(output);
}

void ProtocolGame::disconnectClient(std::string_view message) const
{
	auto output = OutputMessagePool::getOutputMessage();
	output->addByte(0x14);
	output->addString(message);
	send(output);
	disconnect();
}

void ProtocolGame::dispatchCancelMessage(ReturnValue message) const
{
	if (player) {
		player->sendCancelMessage(message);
	}
}

void ProtocolGame::writeToOutputBuffer(const NetworkMessage& msg)
{
	writeToOutputBuffer(std::span<const uint8_t>{
	    msg.getBuffer() + NetworkMessage::INITIAL_BUFFER_POSITION, msg.getLength()});
}

void ProtocolGame::writeToOutputBuffer(std::span<const uint8_t> bytes)
{
	if (bytes.empty()) {
		return;
	}
	const uint8_t opcode = bytes.front();
	const bool cipNpcTrade = supportsDllNpcTrade &&
	    (opcode == DLL_NPC_TRADE_OPCODE || opcode == 0x7A || opcode == 0x7B || opcode == 0x7C);
	const bool cipUpgradeForge = (supportsDllUpgradeForge || supportsDllMagiciansForge) && opcode == DLL_UPGRADE_FORGE_OPCODE;
	const bool cipRoulette = opcode == DLL_UPGRADE_FORGE_OPCODE && supportsDllRouletteTransport() &&
	    bytes.size() > 3 && bytes[3] == 3;
	const bool cipAscension = opcode == DLL_UPGRADE_FORGE_OPCODE && supportsDllAscension && bytes.size() > 3 && bytes[3] == 4;
	const bool cipImbuement = supportsDllImbuement && opcode == DLL_IMBUEMENT_OPCODE;
	const bool cipItemRarity = dllItemRaritiesSent && opcode == DLL_ITEM_RARITY_OPCODE;
	const bool cipProficiency = clientOperatingSystem == CLIENTOS_CUSTOM_DLL && opcode == DLL_PROFICIENCY_OPCODE;
	if (cipProficiency && !dllProficiencySubscribed) {
		return;
	}
	if (cipItemRarity || cipProficiency || cipUpgradeForge || cipRoulette || cipAscension || cipImbuement || cipNpcTrade ||
	    (supportsDllStash && opcode == DLL_STASH_SERVER_OPCODE) ||
	    (supportsDllStore && opcode == StoreProtocol::ServerOpcode)) {
		if (bytes.size() > DLL_NATIVE_MAX_BODY_LENGTH) {
			return;
		}
		if (auto& pending = getCurrentBuffer(); pending) {
			send(std::move(pending));
		}
		g_performanceMetrics.recordOutgoingGameChunk(opcode, bytes.size());
		auto frame = OutputMessagePool::getOutputMessage();
		if (!frame->append(bytes)) [[unlikely]] {
			LOG_ERROR("[ProtocolGame] Failed to append isolated DLL frame (opcode=0x{:02x}, bytes={}).",
			          opcode, bytes.size());
			return;
		}
		send(std::move(frame));
		return;
	}
	if (supportsDllMarket && opcode == DLL_MARKET_SERVER_OPCODE) {
		// Autosend can otherwise concatenate the complete catalog into one encrypted frame.
		if (auto& pending = getCurrentBuffer(); pending) {
			send(std::move(pending));
		}
		auto frame = OutputMessagePool::getOutputMessage();
		if (bytes.size() <= DLL_NATIVE_MAX_BODY_LENGTH) {
			g_performanceMetrics.recordOutgoingGameChunk(opcode, bytes.size());
			if (!frame->append(bytes)) [[unlikely]] {
				LOG_ERROR("[ProtocolGame] Failed to append Market DLL frame (bytes={}).", bytes.size());
				return;
			}
		} else {
			frame->addByte(DLL_MARKET_SERVER_OPCODE);
			frame->addByte(0); // Market status message
			frame->addString("This Market response exceeds the client packet limit.");
			g_performanceMetrics.recordOutgoingGameChunk(DLL_MARKET_SERVER_OPCODE, frame->getLength());
		}
		send(std::move(frame));
		return;
	}

	const size_t maxPayloadLength = std::min<size_t>(
	    getMaxOutgoingPayloadLength(), static_cast<size_t>(OutputMessage::MAX_PAYLOAD_LENGTH));
	if (bytes.size() > maxPayloadLength) [[unlikely]] {
		LOG_ERROR("[ProtocolGame] Refusing to enqueue oversized outgoing chunk (opcode=0x{:02x}, bytes={}, max={}).",
		          opcode, bytes.size(), maxPayloadLength);
		// Dropping the chunk silently would desync the client: builders such as the
		// map description have already committed state (knownCreatureSet) for it.
		disconnect();
		return;
	}
	// Keep negotiated indicator deltas within the native client's receive buffer.
	if (supportsDllItemIndicators) {
		if (auto& pending = getCurrentBuffer(); pending &&
		    pending->getLength() + bytes.size() > DLL_NATIVE_MAX_BODY_LENGTH) {
			send(std::move(pending));
		}
	}
	g_performanceMetrics.recordOutgoingGameChunk(opcode, bytes.size());
	auto out = getOutputBuffer(static_cast<int32_t>(bytes.size()));
	if (traceMovementFor(player.get())) {
		if ((opcode >= 0x64 && opcode <= 0x6D) || opcode == 0xC6 || opcode == 0xC7) {
			LOG_INFO("[NetworkWalkTrace] ms={} viewer={} opcode=0x{:02x} output_offset={} bytes={}",
			         OTSYS_TIME(), player->getID(), opcode, out->getLength(), bytes.size());
		}
	}
	// Own a copy before the sender's stack buffer goes out of scope.
	if (!out->append(bytes)) [[unlikely]] {
		LOG_ERROR("[ProtocolGame] Failed to append outgoing chunk (opcode=0x{:02x}, bytes={}, out_len={}).",
		          bytes.front(), bytes.size(), out->getLength());
	}
}

void ProtocolGame::parsePacket(NetworkMessage& msg)
{
	if (msg.getLength() == 0 || getReadableBytes(msg) == 0) {
		return;
	}

	const auto connection = getConnection();
	if (!connection || connection->isClosed()) {
		return;
	}

	const uint8_t opcode = msg.getBuffer()[msg.getBufferPosition()];
	auto admission = packetBacklog.tryAcquire();
	if (!admission) {
		g_performanceMetrics.recordPacketBacklogRejection();
		if (admission.requestDisconnect) {
			LOG_NETWORK("[ProtocolGame] Packet backlog limit exceeded. Closing connection. pending={} limit={}",
			            admission.observedPending, packetBacklog.limit());
			// Close directly from the network strand so flooding peers stop reading
			// and decrypting immediately instead of waiting behind the dispatcher queue.
			disconnect();
		}
		return;
	}

#ifdef PROTOCOLGAME_BACKLOG_DIAGNOSTICS
	if (admission.newPeak >= 16 &&
	    (admission.newPeak == packetBacklog.limit() || (admission.newPeak & (admission.newPeak - 1)) == 0)) {
		LOG_NETWORK("[ProtocolGame] New packet backlog peak: pending={} limit={}", admission.newPeak,
		            packetBacklog.limit());
	}
#endif

	// The ASIO thread only owns the incoming bytes. Copy only the active payload
	// slice and keep at most one drain task per connection in the reactor so a
	// flooding client cannot monopolize the dispatcher ahead of legitimate players.
	auto packet = tfs::net::clone_incoming_packet(msg);
	const bool expiring = tfs::net::shouldExpireQueuedGamePacket(opcode);
	const bool instanceBound = expiring || opcode == 0x7D || opcode == 0x7F || opcode == 0xA1 || opcode == 0xA2;
	const auto viewRevision = instanceBound
	    ? std::optional<uint32_t>{instanceViewRevision.load(std::memory_order_acquire)} : std::nullopt;
	const bool metricsEnabled = g_performanceMetrics.isEnabled();
	const auto now = (expiring || metricsEnabled) ? std::chrono::steady_clock::now()
	                                              : std::chrono::steady_clock::time_point{};
	const auto deadline = expiring ? (now + std::chrono::milliseconds(DISPATCHER_TASK_EXPIRATION))
	                               : std::chrono::steady_clock::time_point::max();
	const auto enqueuedAt = metricsEnabled ? now : std::chrono::steady_clock::time_point{};

	bool shouldSchedule = false;
	{
		std::scoped_lock lock(incomingPacketsMutex);
		// A receive callback may have started before a dispatcher-side disconnect.
		if (connection->isClosed()) {
			return;
		}
		incomingPackets.push_back(QueuedGamePacket{std::move(packet), std::move(admission.ticket), deadline, enqueuedAt, viewRevision});
		if (!incomingDrainScheduled) {
			incomingDrainScheduled = true;
			shouldSchedule = true;
		}
	}

	if (shouldSchedule) {
		scheduleIncomingDrain(*connection);
	}
}

void ProtocolGame::discardIncomingPackets()
{
	std::scoped_lock lock(incomingPacketsMutex);
	incomingPackets.clear();
	incomingDrainScheduled = false;
}

void ProtocolGame::drainIncomingPacketsOnDispatcher()
{
	assert(g_dispatcher.isDispatcherThread() && "ProtocolGame packet state must be handled by the dispatcher");

	// Drain a bounded batch per turn. One packet per turn capped each connection at
	// one packet per dispatcher queue latency, so legitimate clients could overflow
	// the backlog under load. A small batch keeps round-robin fairness (still at
	// most one queued drain task per connection) while restoring throughput.
	static constexpr size_t MAX_PACKETS_PER_DRAIN = 8;

	const auto connection = getConnection();
	if (!connection) {
		discardIncomingPackets();
		return;
	}

	const auto finishDrain = [&] {
		{
			std::scoped_lock lock(incomingPacketsMutex);
			if (connection->isClosed()) {
				incomingPackets.clear();
			}
			if (incomingPackets.empty()) {
				incomingDrainScheduled = false;
				return;
			}
		}
		scheduleIncomingDrain(*connection);
	};

	uint64_t expiredCount = 0;
	bool morePackets = true;
	for (size_t processed = 0; processed < MAX_PACKETS_PER_DRAIN && morePackets && !connection->isClosed();
	     ++processed) {
		QueuedGamePacket next;
		{
			std::scoped_lock lock(incomingPacketsMutex);
			if (incomingPackets.empty()) {
				break;
			}
			next = std::move(incomingPackets.front());
			incomingPackets.pop_front();
			morePackets = !incomingPackets.empty();
		}

		if (next.instanceRevision && *next.instanceRevision != instanceViewRevision.load(std::memory_order_acquire)) {
			continue;
		}

		const bool expiring = next.deadline != std::chrono::steady_clock::time_point::max();
		const bool measureLatency =
		    next.enqueuedAt != std::chrono::steady_clock::time_point{} && g_performanceMetrics.isEnabled();
		if (expiring || measureLatency) {
			// Only read the clock when this packet actually needs it.
			const auto now = std::chrono::steady_clock::now();
			if (expiring && next.deadline <= now) {
				// Dropped packets still consume the per-turn budget so one connection
				// cannot discard an unbounded backlog in a single dispatcher turn.
				++expiredCount;
				continue;
			}
			if (measureLatency) {
				const auto waitDuration = now > next.enqueuedAt ? (now - next.enqueuedAt)
				                                                : std::chrono::steady_clock::duration::zero();
				g_performanceMetrics.record(
				    PerformanceMetric::ProtocolGameQueueLatency,
				    static_cast<uint64_t>(std::chrono::duration_cast<std::chrono::nanoseconds>(waitDuration).count()));
			}
		}

		if (connection->isClosed()) {
			break;
		}
		try {
			parsePacketOnDispatcher(next.packet);
		} catch (...) {
			// Keep the queue consistent, then let the reactor report the failure.
			finishDrain();
			if (expiredCount > 0) {
				g_performanceMetrics.recordTaskExpired(expiredCount);
			}
			throw;
		}
	}

	if (expiredCount > 0) {
		g_performanceMetrics.recordTaskExpired(expiredCount);
	}

	finishDrain();
}

void ProtocolGame::scheduleIncomingDrain(Connection& connection) noexcept
{
	// incomingDrainScheduled is still true here, so the network thread will not
	// schedule a second drain. If we cannot schedule, the queued input would be
	// stranded forever: drop it and close the connection instead of going silent.
	try {
		if (!connection.isClosed() &&
		    g_dispatcher.addTask([thisPtr = getThis()]() { thisPtr->drainIncomingPacketsOnDispatcher(); })) {
			return;
		}
	} catch (...) {
	}
	try {
		if (!connection.isClosed()) {
			connection.close();
		}
	} catch (...) {
	}
	discardIncomingPackets();
}

void ProtocolGame::parsePacketOnDispatcher(NetworkMessage_ptr& packet)
{
	assert(g_dispatcher.isDispatcherThread() && "ProtocolGame packet state must be handled by the dispatcher");
	NetworkMessage& msg = *packet;

	if (!acceptPackets || g_game.getGameState() == GAME_STATE_SHUTDOWN || msg.getLength() == 0) {
		return;
	}

	uint8_t recvbyte = msg.getByte();
	g_performanceMetrics.recordIncomingGamePacket(recvbyte, msg.getLength());

	if (!player) {
		if (recvbyte == 0x0F) {
			disconnect();
		}

		return;
	}

	if (player->isPersistenceQuarantined() || g_saveManager.hasFailedRecovery(player->getGUID())) {
		disconnect();
		return; // including logout: no Lua or new snapshot after an uncertain commit
	}
	// a dead player can not performs actions
	if (player->isRemoved() || player->isDead()) {
		if (recvbyte == 0x0F) {
			disconnect();
			return;
		}

		if (recvbyte != 0x14) {
			return;
		}
	}

	// Spy mode: GOD can only talk, ping, and logout while spying
	if (spyActive_) {
		switch (recvbyte) {
			case 0x14: // logout
			case 0x1E: // ping
			case 0x40: // extended ping (OTC)
			case 0x96: // say (allows /unspy)
				break; // allowed — fall through to normal processing
			default:
				sendCancelWalk();
				return; // block all other actions
		}
	}

	// Account Manager sessions may only talk, ping, and logout.
	// Block all gameplay, Store, Market, Character Bazaar, VIP, extended opcodes, and Lua packet handlers.
	if (player->isAccountManager() && !isOpcodeAllowedForAccountManager(recvbyte)) {
		skipUnreadBytes(msg);
		sendCancelWalk();
		return;
	}

	if (isSpectator) {
		switch (recvbyte) {
			case 0x14: disconnect(); break;
			case 0x1E:
				if (clientOperatingSystem == CLIENTOS_CUSTOM_DLL) {
					parseCustomClientPing(msg);
				} else {
					g_game.playerReceivePing(player->getID());
				}
				break;
			case 0x32:
				if (isOTC) {
					parseExtendedOpcode(msg);
				}
				break; // otclient extended opcode
			case 0x40:
				if (isOTC) {
					parseNewPing(msg);
				}
				break; // GameClientExtendedPing
			case 0x6F:
			case 0x71:
				spectatorTurn(recvbyte - 0x6F);
				break;
			case 0x70: // Turn East - used for Next Cast (CTRL + RIGHT)
				if (canProcessCastSwitch()) {
					parseSwitchCast(uint8_t(1));
				}
				break;
			case 0x72: // Turn West - used for Prev Cast (CTRL + LEFT)
				if (canProcessCastSwitch()) {
					parseSwitchCast(uint8_t(0));
				}
				break;
			case 0x8C: parseLookAt(msg); break; // Look at tile/item
			case 0x96: parseSpectatorSay(msg); break;
			case 0x97:
				sendCastChannel();
				break;
			default:
				sendCancelWalk();
				break;
		}
		return;
	}

	auto handlePlayerNetworkMessage = [&](uint8_t byte) {
		g_game.parsePlayerNetworkMessage(player->getID(), byte, packet);
	};

	// Preserve the CYC1 Lua handler for every subcommand outside Equipment Preset.
	if (recvbyte == DLL_CYCLOPEDIA_OPCODE && clientOperatingSystem == CLIENTOS_CUSTOM_DLL &&
	    canSendCipItemIndicators() && getUnreadBytes(msg) >= 5) {
		const auto start = msg.getBufferPosition() - NetworkMessage::INITIAL_BUFFER_POSITION;
		const auto marker = msg.get<uint32_t>();
		const auto channel = msg.getByte();
		if (marker == DLL_CYCLOPEDIA_MAGIC && channel == DLL_EQUIPMENT_PRESET_CHANNEL) {
			parseEquipmentPreset(msg);
			return;
		}
		msg.setBufferPosition(start);
	}

	switch (recvbyte) {
		case 0x14:
			logout(true, false);
			break;
		case 0x1E:
			if (clientOperatingSystem == CLIENTOS_CUSTOM_DLL) {
				parseCustomClientPing(msg);
			} else {
				g_game.playerReceivePing(player->getID());
			}
			break;
		case 0x32:
			if (isOTC) {
				parseExtendedOpcode(msg);
			}
			break; // otclient extended opcode
		case 0x40:
			if (isOTC) {
				parseNewPing(msg);
			}
			break; // GameClientExtendedPing
		case 0x60:
			parseImbuementDurations(msg);
			break;
		case CharacterBazaar::CLIENT_PACKET:
			if (isAstraClient) {
				parseCharacterBazaar(msg);
			} else if (clientOperatingSystem == CLIENTOS_CUSTOM_DLL &&
			           getBoolean(ConfigManager::WHEEL_SYSTEM_ENABLED)) {
				handlePlayerNetworkMessage(recvbyte); // WOD1, gated and decoded by the Wheel handler
			} else {
				skipUnreadBytes(msg);
			}
			break;
		case 0x64:
			parseAutoWalk(msg);
			break;
		case 0x65:
			g_game.playerMove(player->getID(), DIRECTION_NORTH);
			break;
		case 0x66:
			g_game.playerMove(player->getID(), DIRECTION_EAST);
			break;
		case 0x67:
			g_game.playerMove(player->getID(), DIRECTION_SOUTH);
			break;
		case 0x68:
			g_game.playerMove(player->getID(), DIRECTION_WEST);
			break;
		case 0x69:
			g_game.playerStopAutoWalk(player->getID());
			break;
		case 0x6A:
			g_game.playerMove(player->getID(), DIRECTION_NORTHEAST);
			break;
		case 0x6B:
			g_game.playerMove(player->getID(), DIRECTION_SOUTHEAST);
			break;
		case 0x6C:
			g_game.playerMove(player->getID(), DIRECTION_SOUTHWEST);
			break;
		case 0x6D:
			g_game.playerMove(player->getID(), DIRECTION_NORTHWEST);
			break;
		case 0x6F:
			g_game.playerTurn(player->getID(), DIRECTION_NORTH);
			break;
		case 0x70:
			g_game.playerTurn(player->getID(), DIRECTION_EAST);
			break;
		case 0x71:
			g_game.playerTurn(player->getID(), DIRECTION_SOUTH);
			break;
		case 0x72:
			g_game.playerTurn(player->getID(), DIRECTION_WEST);
			break;
		case 0x77:
			if (isAstraClient || isFonticakClient) {
				parseHotkeyEquip(msg);
			} else {
				skipUnreadBytes(msg);
			}
			break;
		case 0x78:
			parseThrow(msg);
			break;
		case 0x79:
			parseLookInShop(msg);
			break;
		case 0x7A:
			parsePlayerPurchase(msg);
			break;
		case 0x7B:
			parsePlayerSale(msg);
			break;
		case 0x7C:
			g_game.playerCloseShop(player->getID());
			break;
		case 0x7D:
			parseRequestTrade(msg);
			break;
		case 0x7E:
			parseLookInTrade(msg);
			break;
		case 0x7F:
			g_game.playerAcceptTrade(player->getID());
			break;
		case 0x80:
			g_game.playerCloseTrade(player->getID());
			break;
		case 0x82:
			parseUseItem(msg);
			break;
		case 0x83:
			parseUseItemEx(msg);
			break;
		case 0x84:
			parseUseWithCreature(msg);
			break;
		case 0x85:
			parseRotateItem(msg);
			break;
		case 0x87:
			parseCloseContainer(msg);
			break;
		case 0x88:
			parseUpArrowContainer(msg);
			break;
		case 0x89:
			parseTextWindow(msg);
			break;
		case 0x8A:
			parseHouseWindow(msg);
			break;
		case 0x8B:
			parseWrapableItem(msg);
			break;
		case 0x8C:
			parseLookAt(msg);
			break;

		case 0x8D:
			parseLookInBattleList(msg);
			break;

		case 0x8E: /* join aggression */
			break;

		case 0x8F:
			if (shouldSendQuickLootFlags()) {
				parseQuickLoot(msg);
			} else {
				skipUnreadBytes(msg);
			}
			break;

		case 0x90:
			if (shouldSendQuickLootFlags() ||
			    (supportsDllStash && getBoolean(ConfigManager::QUICK_LOOT_ENABLED))) {
				parseLootContainer(msg);
			} else {
				skipUnreadBytes(msg);
			}
			break;

		case 0x91:
			if (shouldSendQuickLootFlags()) {
				parseQuickLootBlackWhitelist(msg);
			} else {
				skipUnreadBytes(msg);
			}
			break;

		case 0x96:
			parseSay(msg);
			break;

		case 0x97:
			g_game.playerRequestChannels(player->getID());
			break;

		case 0x98:
			parseOpenChannel(msg);
			break;

		case 0x99:
			parseCloseChannel(msg);
			break;

		case 0x9A:
			parseOpenPrivateChannel(msg);
			break;

		case 0x9E:
			g_game.playerCloseNpcChannel(player->getID());
			break;

		case 0x9F:
			if (isAstraClient) {
				parseSetMonsterPodium(msg);
			}
			break;

		case 0xA1:
			parseAttack(msg);
			break;

		case 0xA2:
			parseFollow(msg);
			break;

		case 0xA3:
			parseInviteToParty(msg);
			break;

		case 0xA4:
			parseJoinParty(msg);
			break;

		case 0xA5:
			parseRevokePartyInvite(msg);
			break;

		case 0xA6:
			parsePassPartyLeadership(msg);
			break;

		case 0xA7:
			g_game.playerLeaveParty(player->getID());
			break;

		case 0xA8:
			parseEnableSharedPartyExperience(msg);
			break;

		case 0xAA:
			g_game.playerCreatePrivateChannel(player->getID());
			break;

		case 0xAB:
			parseChannelInvite(msg);
			break;

		case 0xAC:
			parseChannelExclude(msg);
			break;

		case 0xBE:
			g_game.playerCancelAttackAndFollow(player->getID());
			break;

		case 0xCF:
			if (isAstraClient || isFonticakClient) {
				sendBlessingWindow();
			} else if (supportsCustomiseCharacter) {
				const auto size = getReadableBytes(msg);
				if (size == sizeof(uint32_t) || size == sizeof(uint32_t) + 1) {
					const auto serial = msg.get<uint32_t>();
					if (size == sizeof(uint32_t)) {
						requestDllBlessingWindow(serial, false);
					} else if (msg.getByte() == 7) {
						requestDllBlessingWindow(serial, true);
					}
				}
			}
			break;

		case 0xC8:
			parseSelectSpellAim(msg);
			break;

		case 0xC9: /* update tile */
			break;

		case 0xCA:
			parseUpdateContainer(msg);
			break;

		case 0xCB:
			if (shouldSendContainerPagination() || (supportsCustomiseCharacter && !isSpectator)) {
				parseBrowseField(msg);
			} else {
				skipUnreadBytes(msg);
			}
			break;

		case 0xCC:
			if (shouldSendContainerPagination() || (supportsCustomiseCharacter && !isSpectator)) {
				parseSeekInContainer(msg);
			} else {
				skipUnreadBytes(msg);
			}
			break;

		case 0xCD:
			if (isAstraClient || isFonticakClient) {
				parseInspectionObject(msg);
			} else if (supportsCustomiseCharacter && !isSpectator) {
				parseCipItemInspection(msg);
			} else {
				skipUnreadBytes(msg);
			}
			break;

		case 0xD2:
			if (clientOperatingSystem == CLIENTOS_CUSTOM_DLL && getReadableBytes(msg) != 0) {
				// 5 bytes: CHC1 marker and version, the single-frame catalogue.
				// 9 bytes: plus revision 2, part (header, mounts or outfits) and
				// the U16 first entry of the requested page.
				const std::size_t requestLength = getReadableBytes(msg);
				CustomiseCatalogRequest request;
				bool validRequest = (requestLength == 5 || requestLength == 9) &&
				                    msg.get<uint32_t>() == CUSTOMISE_CHARACTER_MAGIC &&
				                    msg.getByte() == CUSTOMISE_CHARACTER_VERSION;
				if (validRequest && requestLength == 9) {
					request.revision = msg.getByte();
					request.part = msg.getByte();
					request.first = msg.get<uint16_t>();
					validRequest = request.revision == CustomiseCatalog::PagedRevision &&
					               request.part <= CustomiseCatalog::PartOutfits &&
					               (request.part != CustomiseCatalog::PartHeader || request.first == 0);
				}
				if (validRequest && !isSpectator && !player->isAccountManager() &&
				    getBoolean(ConfigManager::ALLOW_CHANGEOUTFIT) &&
				    (request.revision != CustomiseCatalog::PagedRevision || acceptCustomiseCatalogRequest())) {
					if (!supportsCustomiseCharacter) {
						supportsCustomiseCharacter = true;
						NetworkMessage capabilities;
						addCustomiseCapabilities(capabilities, *player);
						writeToOutputBuffer(capabilities);
						sendDllBlessingState();
					}
					customiseRequest = request;
					g_game.playerRequestOutfit(player->getID());
					customiseRequest = {};
				} else {
					skipUnreadBytes(msg);
				}
			} else if (isHirelingOutfitRequestPacket(msg, isAstraClient)) {
				handlePlayerNetworkMessage(recvbyte);
			} else {
				g_game.playerRequestOutfit(player->getID());
			}
			break;

		case 0xD3:
			if (isHirelingOutfitChangePacket(msg, isAstraClient)) {
				handlePlayerNetworkMessage(recvbyte);
			} else {
				parseSetOutfit(msg);
			}
			break;

		case 0xDC:
			parseAddVip(msg);
			break;

		case 0xDD:
			parseRemoveVip(msg);
			break;

		case 0xE6:
			parseBugReport(msg);
			break;

		case 0xE5: // Cyclopedia character info request
			{
				// Achievement requests are handled by the Lua PacketHandler. Rewind the
				// payload after checking its type so the handler can read it normally.
				const auto requestPosition = msg.getBufferPosition();
				if (getReadableBytes(msg) >= sizeof(uint32_t) + sizeof(uint8_t)) {
					msg.get<uint32_t>();
					const uint8_t infoType = msg.getByte();
					msg.skipBytes(-static_cast<int16_t>(msg.getBufferPosition() - requestPosition));
					if (infoType == 5 || infoType == 11) {
						handlePlayerNetworkMessage(recvbyte);
						break;
					}
				}
				parseCyclopediaCharacterInfo(msg);
			}
			break;

		case DLL_UPGRADE_FORGE_OPCODE:
			// Version 3 shares the existing CIP Forge transport and negotiates in game.
			if (supportsDllZoneWeather && !isSpectator && getUnreadBytes(msg) > 0) {
				const uint8_t version = msg.getByte();
				msg.skipBytes(-1);
				if (version == 3) {
					handlePlayerNetworkMessage(recvbyte);
					break;
				}
			}
			if (parseAscension(msg)) {
				break;
			}
			if (supportsDllZoneWeather && parseMagiciansForge(msg)) {
				break;
			}
			if (supportsDllUpgradeForge) {
				handlePlayerNetworkMessage(recvbyte);
			}
			break;

		case DLL_IMBUEMENT_OPCODE:
			if (supportsDllImbuement) {
				handlePlayerNetworkMessage(recvbyte);
			}
			break;

		case DLL_ITEM_RARITY_OPCODE: {
			const auto size = getUnreadBytes(msg);
			if (clientOperatingSystem != CLIENTOS_CUSTOM_DLL || !supportsDllZoneWeather || isSpectator ||
			    (size != sizeof(uint32_t) && size != sizeof(uint32_t) + sizeof(uint8_t))) {
				break;
			}
			const auto marker = msg.get<uint32_t>();
			if (!dllItemRaritiesSent && size == sizeof(uint32_t) && marker == DLL_ITEM_RARITY_MARKER) {
				sendCipItemRarities();
			} else if (dllItemRaritiesSent && size == sizeof(uint32_t) + sizeof(uint8_t) &&
			           (marker == DLL_LOOT_PREFERENCE_MARKER || marker == DLL_WHITE_LOOT_MARKER)) {
				const auto enabled = msg.getByte();
				if (enabled <= 1) {
					dllColorizeLoot = enabled != 0;
					dllWhiteLootChannel |= marker == DLL_WHITE_LOOT_MARKER;
				}
			}
			break;
		}

		case DLL_PROFICIENCY_OPCODE: {
			if (clientOperatingSystem != CLIENTOS_CUSTOM_DLL || !supportsDllZoneWeather ||
			    !getBoolean(ConfigManager::WEAPON_PROFICIENCY_SYSTEM_ENABLED) || getUnreadBytes(msg) < 13) {
				break;
			}
			const auto start = msg.getBufferPosition() - NetworkMessage::INITIAL_BUFFER_POSITION;
			const auto marker = msg.get<uint32_t>();
			const auto nonce = msg.get<uint32_t>();
			const auto action = msg.getByte();
			const auto serial = msg.get<uint32_t>();
			if (marker != DLL_PROFICIENCY_MARKER || nonce == 0 || serial == 0) {
				break;
			}
			if ((action == 1 || action == 0x80) && getUnreadBytes(msg) == 0) {
				dllProficiencySubscribed = true;
			}
			if (dllProficiencySubscribed) {
				msg.setBufferPosition(start);
				handlePlayerNetworkMessage(recvbyte);
			}
			break;
		}

		case 0x81: // Character title selection
			handlePlayerNetworkMessage(recvbyte);
			break;

		case 0xE7: /* thank you / custom wheel gem action */
			handlePlayerNetworkMessage(recvbyte);
			break;

		case 0xF2:
			parseRuleViolationReport(msg);
			break;

		case 0xF3: /* get object info */
			break;

		case 0xF8: /* custom store transfer */
			if (isOTC || supportsDllStore) {
				parseStoreTransfer(msg);
			} else {
				skipUnreadBytes(msg);
			}
			break;

		case 0xFA: /* custom store history */
			if (isOTC || supportsDllStore) {
				parseStoreHistory(msg);
			} else {
				skipUnreadBytes(msg);
			}
			break;

		case 0xFB: /* custom store open */
			if (isOTC || (clientOperatingSystem == CLIENTOS_CUSTOM_DLL && supportsDllZoneWeather)) {
				parseStoreOpen(msg);
			} else {
				skipUnreadBytes(msg);
			}
			break;

		case 0xFC: /* custom store buy */
			if (isOTC || supportsDllStore) {
				parseStorePurchase(msg);
			} else {
				skipUnreadBytes(msg);
			}
			break;

		case 0xF9:
			parseModalWindowAnswer(msg);
			break;

		default:
			handlePlayerNetworkMessage(recvbyte);
			break;
	}

	if (msg.isOverrun()) {
		disconnect();
	}
}

void ProtocolGame::parseEquipmentPreset(NetworkMessage& msg)
{
	using Result = Game::EquipmentPresetResult;
	enum Action : uint8_t { Hello, Copy, Identify, Activate };
	constexpr uint8_t version = 1;
	constexpr uint16_t headerSize = 17;
	constexpr uint16_t rowSize = 21;
	if (getUnreadBytes(msg) < 2 || msg.getByte() != version) {
		return;
	}
	const auto action = msg.getByte();
	const auto now = OTSYS_TIME();
	if (now < equipmentPresetRequestAt || action > Activate) {
		return;
	}
	equipmentPresetRequestAt = now + 125;

	struct Row {
		uint8_t slot;
		uint16_t sprite;
		uint8_t subtype;
		uint8_t tier;
		std::string identity;
	};
	std::vector<Row> rows;
	auto result = Result::Ok;
	uint32_t cooldown = 0;
	uint32_t serial = 0;
	if (action == Hello) {
		if (getUnreadBytes(msg) != 0) {
			return;
		}
		if (!equipmentPresetNonce) {
			std::random_device random;
			do {
				equipmentPresetNonce = random();
			} while (!equipmentPresetNonce);
		}
	} else {
		if (getUnreadBytes(msg) < 8 || !equipmentPresetNonce || msg.get<uint32_t>() != equipmentPresetNonce) {
			return;
		}
		serial = msg.get<uint32_t>();
		if (serial <= equipmentPresetSerial) {
			return;
		}
		equipmentPresetSerial = serial;
		const auto identify = [&](uint8_t slot, Item* item) {
			if (!item) {
				return Result::Missing;
			}
			std::string identity;
			const auto validation = g_game.identifyEquipmentPresetItem(*player, static_cast<slots_t>(slot), *item, identity);
			if (validation == Result::Ok) {
				rows.push_back({slot, item->getClientID(), static_cast<uint8_t>(std::min<uint16_t>(255, item->getSubType())),
				                item->getTier(), std::move(identity)});
			}
			return validation;
		};
		if (action == Copy) {
			if (getUnreadBytes(msg) != 0) {
				return;
			}
			for (int slot = CONST_SLOT_FIRST; slot <= CONST_SLOT_LAST; ++slot) {
				if (auto* item = player->getInventoryItem(static_cast<uint32_t>(slot))) {
					const auto rc = identify(static_cast<uint8_t>(slot), item);
					if (rc != Result::Ok) {
						result = rc;
					}
				}
			}
		} else if (action == Identify) {
			if (getUnreadBytes(msg) != 6) {
				return;
			}
			const auto slot = msg.getByte();
			const auto position = msg.get<uint16_t>();
			const auto index = msg.getByte();
			const auto sprite = msg.get<uint16_t>();
			std::shared_ptr<Item> source;
			if (position >= CONST_SLOT_FIRST && position <= CONST_SLOT_LAST && !index) {
				source = player->getInventoryItemShared(static_cast<slots_t>(position));
			} else if (position >= 0x40 && position <= 0x4F) {
				const auto cid = static_cast<uint8_t>(position & 15);
				if (auto container = player->getContainerByIDRef(cid)) {
					source = container->getItemByIndex(player->getContainerIndex(cid) + index);
				}
			}
			result = identify(slot, source && source->getClientID() == sprite ? source.get() : nullptr);
		} else {
			if (getUnreadBytes(msg) < 1) {
				return;
			}
			const auto count = msg.getByte();
			if (count < 1 || count > 10 || getUnreadBytes(msg) != count * (1 + Game::EQUIPMENT_PRESET_ID_SIZE)) {
				return;
			}
			if (now < equipmentPresetActivateAt) {
				cooldown = static_cast<uint32_t>(equipmentPresetActivateAt - now);
				result = Result::Cooldown;
			} else {
				std::vector<Game::EquipmentPresetEntry> entries;
				entries.reserve(count);
				for (unsigned i = 0; i < count; ++i) {
					const auto slot = static_cast<slots_t>(msg.getByte());
					const auto* identity = reinterpret_cast<const char*>(msg.getBuffer() + msg.getBufferPosition());
					entries.push_back({slot, std::string(identity, Game::EQUIPMENT_PRESET_ID_SIZE)});
					msg.skipBytes(Game::EQUIPMENT_PRESET_ID_SIZE);
				}
				equipmentPresetActivateAt = now + 500;
				result = g_game.applyEquipmentPreset(*player, entries, cooldown);
				if (cooldown) {
					equipmentPresetActivateAt = (std::max)(equipmentPresetActivateAt, now + cooldown);
				}
			}
			constexpr std::string_view status[] = {
				"Equipment preset applied.",
				"An item in this preset is no longer carried.",
				"An item in this preset cannot be equipped.",
				"A charged item in this preset cannot be equipped.",
				"Make room in your carried containers before changing equipment.",
				"Equipment preset cooldown is active.",
				"You cannot change equipment right now.",
			};
			if (result != Result::Ok || cooldown) {
				player->sendTextMessage(MESSAGE_STATUS_SMALL, status[static_cast<size_t>(result)]);
			}
		}
	}

	NetworkMessage out;
	out.addByte(DLL_CYCLOPEDIA_OPCODE);
	out.add<uint16_t>(static_cast<uint16_t>(headerSize + rows.size() * rowSize));
	out.addByte(DLL_EQUIPMENT_PRESET_CHANNEL);
	out.addByte(version);
	out.addByte(action);
	out.add<uint32_t>(equipmentPresetNonce);
	out.add<uint32_t>(serial);
	out.addByte(static_cast<uint8_t>(result));
	out.add<uint32_t>(cooldown);
	out.addByte(static_cast<uint8_t>(rows.size()));
	for (const auto& row : rows) {
		out.addByte(row.slot);
		out.add<uint16_t>(row.sprite);
		out.addByte(row.subtype);
		out.addByte(row.tier);
		out.addBytes(row.identity.data(), row.identity.size());
	}
	writeToOutputBuffer(out);
}

void ProtocolGame::parseCharacterBazaar(NetworkMessage& msg)
{
	if (!player || player->isAccountManager() || !isAstraClient ||
	    !ConfigManager::getBoolean(ConfigManager::CHARACTER_BAZAAR_ENABLED) || !requireUnreadBytes(msg, 1)) {
		skipUnreadBytes(msg);
		return;
	}

	const uint8_t action = msg.getByte();
	if (action == CharacterBazaar::ACTION_REQUEST_REQUIREMENTS) {
		if (getUnreadBytes(msg) != 0) {
			skipUnreadBytes(msg);
			return;
		}
		CharacterBazaar::sendRequirements(player.get());
		return;
	}

	if (action != CharacterBazaar::ACTION_CREATE_AUCTION ||
	    !requireUnreadBytes(msg, sizeof(uint32_t) * 2 + sizeof(uint16_t))) {
		skipUnreadBytes(msg);
		return;
	}

	const uint32_t startPrice = msg.get<uint32_t>();
	const uint32_t duration = msg.get<uint32_t>();
	const std::string description = msg.getString();
	if (msg.isOverrun() || getUnreadBytes(msg) != 0 || description.size() > 512) {
		skipUnreadBytes(msg);
		return;
	}

	std::string result;
	const bool success = CharacterBazaar::createAuction(player.get(), startPrice, duration, description, result);
	CharacterBazaar::sendCreateResult(player.get(), success, result);
}

void ProtocolGame::parseStoreOpen(NetworkMessage& msg)
{
	if (!player || player->isAccountManager()) {
		skipUnreadBytes(msg);
		return;
	}
	if (clientOperatingSystem == CLIENTOS_CUSTOM_DLL && supportsDllZoneWeather) {
		if (getUnreadBytes(msg) != sizeof(DLL_STORE_OPEN_MAGIC) || msg.get<uint32_t>() != DLL_STORE_OPEN_MAGIC) {
			skipUnreadBytes(msg);
			return;
		}
		supportsDllStore = true;
	} else if (!isOTC || getUnreadBytes(msg) != 0) {
		skipUnreadBytes(msg);
		return;
	}
	const auto now = std::chrono::steady_clock::now();
	auto& rateLimit = StoreService::getInstance().getRateLimit(player->getID());
	if (now - rateLimit.lastCatalog < StoreService::CatalogCooldown) {
		return;
	}
	rateLimit.lastCatalog = now;
	if (!getBoolean(ConfigManager::GAME_STORE_ENABLED)) {
		sendStoreError("Store is currently unavailable.");
		return;
	}
	sendStoreCatalog();
}

void ProtocolGame::parseStorePurchase(NetworkMessage& msg)
{
	if (!player || player->isAccountManager() || !(isOTC || supportsDllStore)) {
		skipUnreadBytes(msg);
		return;
	}
	if (!getBoolean(ConfigManager::GAME_STORE_ENABLED)) {
		skipUnreadBytes(msg);
		sendStoreError("Store is currently unavailable.");
		return;
	}
	if (!requireUnreadBytes(msg, sizeof(uint32_t))) {
		skipUnreadBytes(msg);
		return;
	}

	const uint32_t offerId = msg.get<uint32_t>();
	const auto catalog = StoreManager::getInstance().catalogSnapshot();
	if (!catalog) {
		sendStoreError("Store is currently unavailable.");
		return;
	}

	const auto* offer = catalog->findOffer(offerId);
	if (!offer) {
		sendStoreError("Offer not found.");
		return;
	}

	StorePurchaseExtra extra;
	if (offer->type == StoreOfferType::ChangeName) {
		if (getUnreadBytes(msg) < sizeof(uint16_t)) {
			sendStoreError("You need to choose a new character name.");
			return;
		}
		const uint16_t nameLength = msg.get<uint16_t>();
		if (nameLength == 0 || nameLength > CharacterNameValidator::MaxNameLength ||
		    getUnreadBytes(msg) != nameLength) {
			skipUnreadBytes(msg);
			sendStoreError("You need to choose a new character name.");
			return;
		}
		extra.name = msg.getString(nameLength);
	} else if (offer->type == StoreOfferType::Hireling) {
		if (getUnreadBytes(msg) < sizeof(uint16_t) + 1) {
			sendStoreError("You need to choose a hireling name.");
			return;
		}
		const uint16_t nameLength = msg.get<uint16_t>();
		if (nameLength == 0 || nameLength > 20 ||
		    getUnreadBytes(msg) != static_cast<std::size_t>(nameLength) + 1) {
			skipUnreadBytes(msg);
			sendStoreError("You need to choose a hireling name.");
			return;
		}
		extra.name = msg.getString(nameLength);
		extra.sex = msg.getByte();
	} else if (getUnreadBytes(msg) != 0) {
		skipUnreadBytes(msg);
		sendStoreError("Malformed purchase request.");
		return;
	}

	if (msg.isOverrun() || getUnreadBytes(msg) != 0) {
		skipUnreadBytes(msg);
		sendStoreError("Malformed purchase request.");
		return;
	}

	const auto result = StoreService::getInstance().purchase(*player, offerId, extra);
	if (!result.success) {
		sendStoreError(result.message);
		return;
	}

	const uint32_t currentCoins = static_cast<uint32_t>(std::min<uint64_t>(
		AccountCoins::get(player->getAccount()), UINT32_MAX));
	sendStorePurchaseSuccess(offerId, result.message, currentCoins);
}

void ProtocolGame::parseStoreHistory(NetworkMessage& msg)
{
	if (!player || player->isAccountManager() || !(isOTC || supportsDllStore)) {
		skipUnreadBytes(msg);
		return;
	}
	if (getUnreadBytes(msg) != 0) {
		skipUnreadBytes(msg);
		return;
	}
	const auto now = std::chrono::steady_clock::now();
	auto& rateLimit = StoreService::getInstance().getRateLimit(player->getID());
	if (now - rateLimit.lastHistory < StoreService::HistoryCooldown) {
		return;
	}
	rateLimit.lastHistory = now;
	if (!getBoolean(ConfigManager::GAME_STORE_ENABLED)) {
		sendStoreError("Store is currently unavailable.");
		return;
	}
	sendStoreHistory();
}

void ProtocolGame::parseStoreTransfer(NetworkMessage& msg)
{
	if (!player || player->isAccountManager() || !(isOTC || supportsDllStore)) {
		skipUnreadBytes(msg);
		return;
	}
	if (!getBoolean(ConfigManager::GAME_STORE_ENABLED)) {
		skipUnreadBytes(msg);
		sendStoreError("Store is currently unavailable.");
		return;
	}
	if (getUnreadBytes(msg) < sizeof(uint16_t) + sizeof(uint32_t)) {
		skipUnreadBytes(msg);
		return;
	}

	const uint16_t targetNameLength = msg.get<uint16_t>();
	if (targetNameLength == 0 || targetNameLength > 50 ||
	    getUnreadBytes(msg) != targetNameLength + sizeof(uint32_t)) {
		skipUnreadBytes(msg);
		return;
	}
	const std::string targetName = asTrimmedString(msg.getString(targetNameLength));

	const uint32_t amount = msg.get<uint32_t>();
	if (msg.isOverrun() || getUnreadBytes(msg) != 0) {
		skipUnreadBytes(msg);
		return;
	}
	const auto result = StoreService::getInstance().transferCoins(*player, targetName, amount);
	if (!result.success) {
		sendStoreError(result.message);
		return;
	}

	const uint32_t currentCoins = static_cast<uint32_t>(std::min<uint64_t>(
		AccountCoins::get(player->getAccount()), UINT32_MAX));
	sendStorePurchaseSuccess(0, result.message, currentCoins);
	sendStoreHistory();

	const auto targetPlayer = g_game.getPlayerByName(targetName);
	if (targetPlayer && targetPlayer->client) {
		const auto targetProtocol = targetPlayer->client->protocol();
		if (targetProtocol) {
			targetProtocol->sendStoreCatalog();
			targetProtocol->sendStoreHistory();
		}
	}
}

void ProtocolGame::GetTileDescription(const Tile* tile, NetworkMessage& msg)
{
	const auto stack = tile->getClientStack(player.get());
	for (size_t index = 0; index < stack.size; ++index) {
		if (const auto* item = stack.things[index]->getItem()) {
			appendItem(msg, item);
		} else if (const auto* creature = stack.things[index]->getCreature()) {
			auto [known, removedKnown] = isKnownCreature(creature->getID());
			AddCreature(msg, creature, known, removedKnown);
		}
	}
}

void ProtocolGame::GetMapDescription(int32_t x, int32_t y, int32_t z, int32_t width, int32_t height,
                                     NetworkMessage& msg)
{
	int32_t skip = -1;
	int32_t startz, endz, zstep;

	if (z > 7) {
		startz = z - 2;
		endz = std::min<int32_t>(MAP_MAX_LAYERS - 1, z + 2);
		zstep = 1;
	} else {
		startz = 7;
		endz = 0;
		zstep = -1;
	}

	for (int32_t nz = startz; nz != endz + zstep; nz += zstep) {
		GetFloorDescription(msg, x, y, nz, width, height, z - nz, skip);
	}

	if (skip >= 0) {
		msg.addByte(static_cast<uint8_t>(skip));
		msg.addByte(0xFF);
	}
}

void ProtocolGame::GetFloorDescription(NetworkMessage& msg, int32_t x, int32_t y, int32_t z, int32_t width,
                                       int32_t height, int32_t offset, int32_t& skip)
{
	for (int32_t nx = 0; nx < width; nx++) {
		for (int32_t ny = 0; ny < height; ny++) {
			Tile* tile = g_game.map.getTile(static_cast<uint16_t>(x + nx + offset),
			                                static_cast<uint16_t>(y + ny + offset), static_cast<uint8_t>(z));
			if (tile) {
				if (skip >= 0) {
					msg.addByte(static_cast<uint8_t>(skip));
					msg.addByte(0xFF);
				}

				skip = 0;
				GetTileDescription(tile, msg);
			} else if (skip == 0xFE) {
				msg.addByte(0xFF);
				msg.addByte(0xFF);
				skip = -1;
			} else {
				++skip;
			}
		}
	}
}

std::pair<bool, uint32_t> ProtocolGame::isKnownCreature(uint32_t id)
{
	auto result = knownCreatureSet.insert(id);
	if (!result.second) {
		return {true, 0};
	}

	const size_t knownCreatureBudget = isOTC ? 1300 : 250;
	if (knownCreatureSet.size() > knownCreatureBudget) {
		auto unseenIt = std::find_if(knownCreatureSet.begin(), knownCreatureSet.end(), [this, id](uint32_t creatureId) {
			if (creatureId == id || (player && creatureId == player->getID())) {
				return false;
			}
			auto creatureRef = g_game.getCreatureByIDShared(creatureId);
			Creature* creature = creatureRef.get();
			return !canSee(creature);
		});
		if (unseenIt != knownCreatureSet.end()) {
			uint32_t removedCreatureId = *unseenIt;
			knownCreatureSet.erase(unseenIt);
			pendingCreatureEmblems.erase(removedCreatureId);
			return {false, removedCreatureId};
		}

		// An OTC viewport can contain more creatures than the pruning budget.
		// Evicting a visible ID makes the client forget it while it remains on
		// screen, invalidating later known-creature and outfit/passability updates.
		if (isOTC) {
			return {false, 0};
		}

		// Preserve the legacy CIP cache bound, without evicting the local player
		// or the ID being introduced by this packet.
		auto it = std::find_if(knownCreatureSet.begin(), knownCreatureSet.end(), [this, id](uint32_t creatureId) {
			return creatureId != id && (!player || creatureId != player->getID());
		});
		if (it != knownCreatureSet.end()) {
			uint32_t removedId = *it;
			knownCreatureSet.erase(it);
			pendingCreatureEmblems.erase(removedId);
			return {false, removedId};
		}
	}
	return {false, 0};
}

bool ProtocolGame::canSee(const Creature* c) const
{
	if (!c || !player || c->isRemoved()) {
		return false;
	}

	if (!player->canSeeCreature(c)) {
		return false;
	}

	// Spy mode: bypass instance check (GOD sees target's instance)
	if (!spyActive_ && c != player.get() && !player->compareInstance(c->getInstanceID())) {
		return false;
	}

	return canSee(c->getPosition());
}

bool ProtocolGame::canSee(const Position& pos) const { return canSee(pos.x, pos.y, pos.z); }

bool ProtocolGame::canSee(int32_t x, int32_t y, int32_t z) const
{
	if (!player) {
		return false;
	}

	const Position& myPos = spyActive_ ? spyViewportPos_ : player->getPosition();
	if (myPos.z <= 7) {
		// we are on ground level or above (7 -> 0)
		// view is from 7 -> 0
		if (z > 7) {
			return false;
		}
	} else { // if (myPos.z >= 8) {
		// we are underground (8 -> 15)
		// view is +/- 2 from the floor we stand on
		if (std::abs(myPos.getZ() - z) > 2) {
			return false;
		}
	}

	// negative offset means that the action taken place is on a lower floor than ourself
	int32_t offsetz = myPos.getZ() - z;
	if ((x >= myPos.getX() - clientViewportX + offsetz) &&
	    (x <= myPos.getX() + (clientViewportX + 1) + offsetz) &&
	    (y >= myPos.getY() - clientViewportY + offsetz) &&
	    (y <= myPos.getY() + (clientViewportY + 1) + offsetz)) {
		return true;
	}
	return false;
}

// Parse methods
void ProtocolGame::parseChannelInvite(NetworkMessage& msg)
{
	auto name = msg.getString();
	g_game.playerChannelInvite(player->getID(), name);
}

void ProtocolGame::parseChannelExclude(NetworkMessage& msg)
{
	auto name = msg.getString();
	g_game.playerChannelExclude(player->getID(), name);
}

void ProtocolGame::parseOpenChannel(NetworkMessage& msg)
{
	uint16_t channelId = msg.get<uint16_t>();
	g_game.playerOpenChannel(player->getID(), channelId);
}

void ProtocolGame::parseCloseChannel(NetworkMessage& msg)
{
	uint16_t channelId = msg.get<uint16_t>();
	g_game.playerCloseChannel(player->getID(), channelId);
}

void ProtocolGame::parseOpenPrivateChannel(NetworkMessage& msg)
{
	auto receiver = msg.getString();
	g_game.playerOpenPrivateChannel(player->getID(), std::move(receiver));
}

void ProtocolGame::parseAutoWalk(NetworkMessage& msg)
{
	uint8_t numdirs = msg.getByte();
	if (numdirs == 0 || (msg.getBufferPosition() + numdirs) != (msg.getLength() + 8)) {
		return;
	}

	msg.skipBytes(numdirs);

	std::vector<Direction> path;
	path.reserve(numdirs);

	for (uint8_t i = 0; i < numdirs; ++i) {
		uint8_t rawdir = msg.getPreviousByte();
		switch (rawdir) {
			case 1:
				path.push_back(DIRECTION_EAST);
				break;
			case 2:
				path.push_back(DIRECTION_NORTHEAST);
				break;
			case 3:
				path.push_back(DIRECTION_NORTH);
				break;
			case 4:
				path.push_back(DIRECTION_NORTHWEST);
				break;
			case 5:
				path.push_back(DIRECTION_WEST);
				break;
			case 6:
				path.push_back(DIRECTION_SOUTHWEST);
				break;
			case 7:
				path.push_back(DIRECTION_SOUTH);
				break;
			case 8:
				path.push_back(DIRECTION_SOUTHEAST);
				break;
			default:
				break;
		}
	}

	if (path.empty()) {
		return;
	}

	g_game.playerAutoWalk(player->getID(), path);
}

void ProtocolGame::parseSetOutfit(NetworkMessage& msg)
{
	if (player->isAccountManager()) {
		dispatchCancelMessage(RETURNVALUE_NOTPOSSIBLE);
		return;
	}

	// The CHC1 client sends D3 with its own fixed, versioned body.
	if (supportsCustomiseCharacter && getUnreadBytes(msg) == 17) {
		if (msg.get<uint32_t>() != CUSTOMISE_CHARACTER_MAGIC || msg.getByte() != CUSTOMISE_CHARACTER_VERSION) {
			skipUnreadBytes(msg);
			return;
		}
		Outfit_t outfit;
		outfit.lookType = msg.get<uint16_t>();
		outfit.lookHead = msg.getByte();
		outfit.lookBody = msg.getByte();
		outfit.lookLegs = msg.getByte();
		outfit.lookFeet = msg.getByte();
		outfit.lookAddons = msg.getByte();
		const uint16_t selectedMount = msg.get<uint16_t>();
		outfit.lookFamiliar = msg.get<uint16_t>();
		const uint8_t flags = msg.getByte();
		const auto* outfitType = Outfits::getInstance().getOutfitByLookType(outfit.lookType, player->getSex());
		const auto familiar = Familiar::getFamiliarInfo(player.get());
		const Mount* mount = selectedMount ? g_game.mounts.getMountByClientID(selectedMount) : nullptr;
		const bool outfitAvailable = outfitType
		    ? (ConfigManager::getBoolean(ConfigManager::MONK_VOCATION_ENABLED) || outfitType->name != "Monk") &&
		          player->canWear(outfit.lookType, outfit.lookAddons)
		    : outfit.lookType == 75 && player->isAccessPlayer() && outfit.lookAddons == 0;
		if (isSpectator || !getBoolean(ConfigManager::ALLOW_CHANGEOUTFIT) || !outfitAvailable ||
		    outfit.lookAddons > 3 || (flags & ~3) || outfit.lookHead >= 133 || outfit.lookBody >= 133 ||
		    outfit.lookLegs >= 133 || outfit.lookFeet >= 133 ||
		    (selectedMount && (!mount || !player->hasMount(mount))) ||
		    ((flags & 1) && (!mount || !outfitType || player->hasCondition(CONDITION_OUTFIT) ||
		        (!player->isAccessPlayer() && !getBoolean(ConfigManager::ALLOW_MOUNT_IN_PZ) &&
		         player->getTile() && player->getTile()->hasFlag(TILESTATE_PROTECTIONZONE)))) ||
		    ((flags & 2) && !player->hasMounts()) ||
		    (outfit.lookFamiliar && (!familiar || outfit.lookFamiliar != familiar->lookType))) {
			dispatchCancelMessage(RETURNVALUE_NOTPOSSIBLE);
			return;
		}
		outfit.lookMount = (flags & 1) ? selectedMount : 0;
		g_game.playerChangeOutfit(player->getID(), outfit, (flags & 2) != 0);
		if (!(flags & 1)) {
			player->setCurrentMount(mount ? mount->id : 0);
		}
		return;
	}

	Outfit_t newOutfit;
	newOutfit.lookType = msg.get<uint16_t>();
	newOutfit.lookHead = msg.getByte();
	newOutfit.lookBody = msg.getByte();
	newOutfit.lookLegs = msg.getByte();
	newOutfit.lookFeet = msg.getByte();
	newOutfit.lookAddons = msg.getByte();
	if (isOTC || getVersion() != 861) {
		newOutfit.lookMount = msg.get<uint16_t>();
		if (newOutfit.lookMount != 0 && !player->isMounted()) {
			const Mount* mount = g_game.mounts.getMountByClientID(newOutfit.lookMount);
			if (mount && mount->id == player->getCurrentMount()) {
				newOutfit.lookMount = 0;
			}
		}
	} else {
		newOutfit.lookMount = 0;
	}
	if (isAstraClient || isFonticakClient) {
		const uint16_t requestedFamiliar = msg.get<uint16_t>();
		const auto familiar = Familiar::getFamiliarInfo(player.get());
		newOutfit.lookFamiliar =
		    familiar && requestedFamiliar == familiar->lookType ? requestedFamiliar : 0;
	}
	g_game.playerChangeOutfit(player->getID(), newOutfit);
}

void ProtocolGame::parseCipItemInspection(NetworkMessage& msg)
{
	const auto size = getUnreadBytes(msg);
	if ((size != 12 && size != 13) || !player || player->isAccountManager()) {
		skipUnreadBytes(msg);
		return;
	}
	const Position pos = msg.getPosition();
	const uint16_t clientId = msg.get<uint16_t>();
	const uint8_t stack = msg.getByte();
	const uint32_t serial = msg.get<uint32_t>();
	const bool extended = size == 13;
	if (extended && msg.getByte() != 1) {
		return;
	}
	const auto now = OTSYS_TIME();
	if (!serial || clientId < 100 || now - lastCipItemInspection < 300) {
		return;
	}
	lastCipItemInspection = now;

	const bool world = pos.x != 0xFFFF;
	if (world ? (!canSee(pos) || stack >= 10) :
	            (pos.y & 0x40 ? pos.y > 0x4F : pos.y < CONST_SLOT_HEAD || pos.y > CONST_SLOT_AMMO)) {
		return;
	}

	Thing* thing = g_game.internalGetThing(player.get(), pos, stack, clientId, STACKPOS_USEITEM);
	auto* item = thing ? thing->getItem() : nullptr;
	if (!item || item->getClientID() != clientId || !item->isMoveable() || !item->isPickupable() ||
	    !InstanceUtils::canSeeItemInInstance(player->getInstanceID(), item)) {
		return;
	}
	if (world) {
		const auto* tile = item->getTile();
		if (!tile || tile->getStackposOfItem(player.get(), item) != stack) {
			return;
		}
	}
	if (auto exact = g_game.getItemSharedRef(item)) {
		const uint8_t count = static_cast<uint8_t>(std::min<uint16_t>(255, item->getItemCount()));
		sendItemInspection(std::move(exact), item->getID(), count, INSPECT_NORMALOBJECT, serial, extended);
	}
}

void ProtocolGame::parseInspectionObject(NetworkMessage& msg)
{
	if (!requireUnreadBytes(msg, 1)) {
		return;
	}

	const uint8_t inspectionType = msg.getByte();
	if (inspectionType == INSPECT_NORMALOBJECT) {
		if (!requireUnreadBytes(msg, 5)) {
			return;
		}

		const Position position = msg.getPosition();
		g_game.playerInspectItem(player->getID(), position);
		return;
	}

	if (inspectionType != INSPECT_NPCTRADE && inspectionType != INSPECT_CYCLOPEDIA &&
	    inspectionType != INSPECT_PROFICIENCY) {
		return;
	}

	if (!requireUnreadBytes(msg, 3)) {
		return;
	}

	const uint16_t itemId = msg.get<uint16_t>();
	const uint8_t itemCount = msg.getByte();
	g_game.playerInspectItem(player->getID(), itemId, itemCount, inspectionType);
}

void ProtocolGame::parseSetMonsterPodium(NetworkMessage& msg)
{
	if (!requireUnreadBytes(msg, 15)) {
		return;
	}

	const uint32_t raceId = msg.get<uint32_t>();
	const Position position = msg.getPosition();
	const uint16_t itemId = msg.get<uint16_t>();
	const uint8_t stackPos = msg.getByte();
	const uint8_t direction = msg.getByte();
	const bool podiumVisible = msg.getByte() != 0;
	const bool creatureVisible = msg.getByte() != 0;

	g_game.playerSetMonsterPodium(player->getID(), raceId, position, stackPos, itemId, direction, podiumVisible,
	                              creatureVisible);
}

void ProtocolGame::parseUseItem(NetworkMessage& msg)
{
	if (player->isAccountManager()) {
		dispatchCancelMessage(RETURNVALUE_NOTPOSSIBLE);
		return;
	}

	Position pos = msg.getPosition();
	uint16_t spriteId = msg.get<uint16_t>();
	uint8_t stackpos = msg.getByte();
	uint8_t index = msg.getByte();
	g_game.playerUseItem(player->getID(), pos, stackpos, index, spriteId);
}

void ProtocolGame::parseBrowseField(NetworkMessage& msg)
{
	if (player->isAccountManager() || !requireUnreadBytes(msg, 5)) {
		return;
	}

	const Position pos = msg.getPosition();
	g_game.playerBrowseField(player->getID(), pos);
}

void ProtocolGame::parseSeekInContainer(NetworkMessage& msg)
{
	if (player->isAccountManager() || !requireUnreadBytes(msg, 3)) {
		return;
	}

	const uint8_t containerId = msg.getByte();
	const uint16_t index = msg.get<uint16_t>();
	if (!shouldSendContainerPagination()) {
		if (getUnreadBytes(msg) != 0) {
			return;
		}
		if (containerId == 0xFF && index == 1) {
			cipContainerPagination = true;
			return;
		}
		if (!hasCipContainerPage(containerId)) {
			return;
		}
	}
	g_game.playerSeekInContainer(player->getID(), containerId, index);
}

void ProtocolGame::parseHotkeyEquip(NetworkMessage& msg)
{
	const std::size_t packetSize = getUnreadBytes(msg);
	if (!player || (!isAstraClient && !isFonticakClient) || isSpectator || player->isAccountManager()) {
		skipUnreadBytes(msg);
		return;
	}

	if (packetSize != 2 && packetSize != 3) {
		skipUnreadBytes(msg);
		return;
	}

	uint16_t itemId = msg.get<uint16_t>();
	if (itemId == 0 || itemId >= Item::items.size() || Item::items[itemId].id == 0) {
		skipUnreadBytes(msg);
		return;
	}

	uint8_t tier = 0;
	bool hasTier = getBoolean(ConfigManager::ITEM_TIER_DISPLAY) &&
	               (useItemTierByte || (getBoolean(ConfigManager::ITEM_UPGRADE_CLASSIFICATION) &&
	                                   Item::items[itemId].classification > 0));
	if (packetSize != (hasTier ? 3 : 2)) {
		skipUnreadBytes(msg);
		return;
	}

	if (hasTier) {
		tier = msg.getByte();
	}

	g_game.playerEquipItem(player->getID(), itemId, hasTier, tier);
}

void ProtocolGame::parseUseItemEx(NetworkMessage& msg)
{
	if (player->isAccountManager()) {
		dispatchCancelMessage(RETURNVALUE_NOTPOSSIBLE);
		return;
	}

	Position fromPos = msg.getPosition();
	uint16_t fromSpriteId = msg.get<uint16_t>();
	uint8_t fromStackPos = msg.getByte();
	Position toPos = msg.getPosition();
	uint16_t toSpriteId = msg.get<uint16_t>();
	uint8_t toStackPos = msg.getByte();
	g_game.playerUseItemEx(player->getID(), fromPos, fromStackPos, fromSpriteId, toPos, toStackPos, toSpriteId);
}

void ProtocolGame::parseUseWithCreature(NetworkMessage& msg)
{
	if (player->isAccountManager()) {
		dispatchCancelMessage(RETURNVALUE_NOTPOSSIBLE);
		return;
	}

	Position fromPos = msg.getPosition();
	uint16_t spriteId = msg.get<uint16_t>();
	uint8_t fromStackPos = msg.getByte();
	uint32_t creatureId = msg.get<uint32_t>();
	g_game.playerUseWithCreature(player->getID(), fromPos, fromStackPos, creatureId, spriteId);
}

void ProtocolGame::parseCloseContainer(NetworkMessage& msg)
{
	uint8_t cid = msg.getByte();
	g_game.playerCloseContainer(player->getID(), cid);
}

void ProtocolGame::parseUpArrowContainer(NetworkMessage& msg)
{
	uint8_t cid = msg.getByte();
	g_game.playerMoveUpContainer(player->getID(), cid);
}

void ProtocolGame::parseUpdateContainer(NetworkMessage& msg)
{
	uint8_t cid = msg.getByte();
	g_game.playerUpdateContainer(player->getID(), cid);
}

void ProtocolGame::parseQuickLoot(NetworkMessage& msg)
{
	if (!player || !shouldSendQuickLootFlags()) {
		skipUnreadBytes(msg);
		return;
	}

	if (!requireUnreadBytes(msg, 6)) {
		return;
	}

	const uint8_t variant = msg.getByte();
	Position pos = msg.getPosition();

	if (variant == 2) {
		g_game.playerLootNearby(player->getID());
		skipUnreadBytes(msg);
		return;
	}

	if (!requireUnreadBytes(msg, 3)) {
		return;
	}

	uint16_t itemId = msg.get<uint16_t>();
	uint8_t stackpos = msg.getByte();
	const bool lootAllCorpses = variant == 1;
	g_game.playerQuickLoot(player->getID(), pos, itemId, stackpos, lootAllCorpses);
}

void ProtocolGame::parseLootContainer(NetworkMessage& msg)
{
	if (!player || (!shouldSendQuickLootFlags() &&
	    !(supportsDllStash && getBoolean(ConfigManager::QUICK_LOOT_ENABLED)))) {
		skipUnreadBytes(msg);
		return;
	}

	if (!requireUnreadBytes(msg, 1)) {
		return;
	}

	uint8_t action = msg.getByte();
	switch (action) {
		case 7:
			if (supportsDllStash) {
				dllLootWindowRequested = true;
				sendLootContainers();
			}
			break;
		case 8:
			if (supportsDllStash && requireUnreadBytes(msg, 4)) {
				const auto filter = msg.getByte();
				const auto operation = msg.getByte();
				const auto itemId = msg.get<uint16_t>();
				if (filter <= QUICKLOOTFILTER_ACCEPTEDLOOT && operation <= 3) {
					player->updateQuickLootList(static_cast<QuickLootFilter_t>(filter), operation, itemId);
					sendLootContainers();
				}
			}
			break;
		case 9:
		case 10:
			if (supportsDllStash && requireUnreadBytes(msg, 14)) {
				const auto category = static_cast<ObjectCategory_t>(msg.getByte());
				const auto y = msg.get<uint16_t>();
				const auto z = msg.getByte();
				const auto itemId = msg.get<uint16_t>();
				const auto uid = msg.get<uint64_t>();
				const Position pos(0xffff, y, z);
				Thing* thing = g_game.internalGetThing(player.get(), pos, 0, itemId, STACKPOS_USEITEM);
				Item* item = thing ? thing->getItem() : nullptr;
				if (uid != 0 && item && item->getItemUID() == uid) {
					g_game.playerSetManagedLootContainer(player->getID(), category, pos, itemId, 0, action == 9);
				} else {
					player->sendCancelMessage(RETURNVALUE_NOTPOSSIBLE);
					sendLootContainers();
				}
			}
			break;
		case 0:
		case 4: {
			if (!requireUnreadBytes(msg, 9)) {
				return;
			}

			auto category = static_cast<ObjectCategory_t>(msg.getByte());
			Position pos = msg.getPosition();
			uint16_t itemId = msg.get<uint16_t>();
			uint8_t stackpos = msg.getByte();
			const bool isLootContainer = action == 0;
			g_game.playerSetManagedLootContainer(player->getID(), category, pos, itemId, stackpos, isLootContainer);
			break;
		}
		case 1:
		case 5: {
			if (!requireUnreadBytes(msg, 1)) {
				return;
			}

			auto category = static_cast<ObjectCategory_t>(msg.getByte());
			const bool isLootContainer = action == 1;
			g_game.playerClearManagedLootContainer(player->getID(), category, isLootContainer);
			break;
		}
		case 2:
		case 6: {
			if (!requireUnreadBytes(msg, 1)) {
				return;
			}

			auto category = static_cast<ObjectCategory_t>(msg.getByte());
			const bool isLootContainer = action == 2;
			g_game.playerOpenManagedLootContainer(player->getID(), category, isLootContainer);
			break;
		}
		case 3: {
			if (!requireUnreadBytes(msg, 1)) {
				return;
			}

			bool useMainAsFallback = msg.getByte() == 1;
			g_game.playerSetQuickLootFallback(player->getID(), useMainAsFallback);
			break;
		}
		default:
			skipUnreadBytes(msg);
			break;
	}
}

void ProtocolGame::parseQuickLootBlackWhitelist(NetworkMessage& msg)
{
	if (!player || !shouldSendQuickLootFlags()) {
		skipUnreadBytes(msg);
		return;
	}

	if (!requireUnreadBytes(msg, 3)) {
		return;
	}

	const uint8_t filterByte = msg.getByte();
	if (filterByte != QUICKLOOTFILTER_SKIPPEDLOOT && filterByte != QUICKLOOTFILTER_ACCEPTEDLOOT) {
		skipUnreadBytes(msg);
		return;
	}

	auto filter = static_cast<QuickLootFilter_t>(filterByte);
	const uint16_t size = msg.get<uint16_t>();
	if (size > 4096 || getUnreadBytes(msg) < static_cast<std::size_t>(size) * sizeof(uint16_t)) {
		skipUnreadBytes(msg);
		return;
	}

	std::vector<uint16_t> listedItems;
	listedItems.reserve(size);

	for (uint16_t i = 0; i < size; ++i) {
		listedItems.push_back(msg.get<uint16_t>());
	}

	g_game.playerQuickLootBlackWhitelist(player->getID(), filter, std::move(listedItems));
}

void ProtocolGame::parseThrow(NetworkMessage& msg)
{
	if (player->isAccountManager()) {
		dispatchCancelMessage(RETURNVALUE_NOTPOSSIBLE);
		return;
	}

	Position fromPos = msg.getPosition();
	uint16_t spriteId = msg.get<uint16_t>();
	uint8_t fromStackpos = msg.getByte();
	Position toPos = msg.getPosition();
	uint8_t count = msg.getByte();

	if (toPos != fromPos) {
		g_game.playerMoveThing(player->getID(), fromPos, spriteId, fromStackpos, toPos, count);
	}
}

void ProtocolGame::parseLookAt(NetworkMessage& msg)
{
	Position pos = msg.getPosition();
	msg.skipBytes(2); // spriteId
	uint8_t stackpos = msg.getByte();

	if (!player) {
		return;
	}

	if (isSpectator && pos.x != 0xFFFF && !canSee(pos)) {
		return;
	}

	g_game.playerLookAt(player->getID(), pos, stackpos);
}

void ProtocolGame::parseLookInBattleList(NetworkMessage& msg)
{
	uint32_t creatureId = msg.get<uint32_t>();
	g_game.playerLookInBattleList(player->getID(), creatureId);
}

void ProtocolGame::parseSelectSpellAim(NetworkMessage& msg)
{
	if (!player) {
		return;
	}

	if (getUnreadBytes(msg) < 1) {
		return;
	}

	const uint8_t spellListSize = msg.getByte();
	const size_t entriesSize = static_cast<size_t>(spellListSize) * 3;
	if (getUnreadBytes(msg) < entriesSize) {
		return;
	}

	std::unordered_map<uint16_t, uint8_t> spellAimUpdates;
	for (uint8_t i = 0; i < spellListSize; ++i) {
		const uint16_t spellId = msg.get<uint16_t>();
		const uint8_t spellAim = msg.getByte();
		spellAimUpdates[spellId] = spellAim;
	}

	if (msg.isOverrun()) {
		return;
	}

	if (!isFonticakClient) {
		return;
	}

	for (const auto& [spellId, spellAim] : spellAimUpdates) {
		player->setSpellAimAtTargetEnabled(spellId, spellAim);
	}
}

void ProtocolGame::parseSay(NetworkMessage& msg)
{
	std::string receiver;
	uint16_t channelId;

	SpeakClasses type = static_cast<SpeakClasses>(msg.getByte());
	if (player->isAccountManager()) {
		if (type == TALKTYPE_SAY) {
			const auto dialogue = msg.getString();
			if (!msg.isOverrun() && !dialogue.empty() && dialogue.size() <= 255) {
				player->manageAccount(dialogue);
			}
		}
		skipUnreadBytes(msg);
		return;
	}
	switch (type) {
		case TALKTYPE_PRIVATE:
		case TALKTYPE_PRIVATE_RED:
			receiver = msg.getString();
			channelId = 0;
			break;

		case TALKTYPE_CHANNEL_Y:
		case TALKTYPE_CHANNEL_R1:
		case TALKTYPE_CHANNEL_R2:
			channelId = msg.get<uint16_t>();
			break;

		default:
			channelId = 0;
			break;
	}

	auto text = msg.getString();
	const bool forceCastOnFoot = consumeHelperCastOnFoot();
	Position spellAimPos;
	bool hasSpellAimPos = false;
	if (getUnreadBytes(msg) >= 6) {
		const uint8_t aimMode = msg.getByte();
		if (aimMode != 0 && getUnreadBytes(msg) >= 5) {
			spellAimPos = msg.getPosition();
			hasSpellAimPos = true;
		}
	}
	if (text.length() > 255) {
		return;
	}

	if (hasSpellAimPos) {
		player->setSpellAimPosition(spellAimPos);
	} else {
		player->clearSpellAimPosition();
	}
	g_game.playerSay(player->getID(), channelId, type, receiver, text, forceCastOnFoot);
	player->clearSpellAimPosition();
}

void ProtocolGame::parseAttack(NetworkMessage& msg)
{
	if (player->isAccountManager()) {
		dispatchCancelMessage(RETURNVALUE_NOTPOSSIBLE);
		return;
	}

	uint32_t creatureId = msg.get<uint32_t>();
	if (isMehah) {
		msg.get<uint32_t>(); // attack sequence
	}
	g_game.playerSetAttackedCreature(player->getID(), creatureId);
}

void ProtocolGame::parseFollow(NetworkMessage& msg)
{
	uint32_t creatureId = msg.get<uint32_t>();
	if (isMehah) {
		msg.get<uint32_t>(); // follow sequence
	}
	g_game.playerFollowCreature(player->getID(), creatureId);
}

void ProtocolGame::parseTextWindow(NetworkMessage& msg)
{
	uint32_t windowTextID = msg.get<uint32_t>();
	auto newText = msg.getString();
	g_game.playerWriteItem(player->getID(), windowTextID, newText);
}

void ProtocolGame::parseHouseWindow(NetworkMessage& msg)
{
	uint8_t doorId = msg.getByte();
	uint32_t id = msg.get<uint32_t>();
	auto text = msg.getString();
	g_game.playerUpdateHouseWindow(player->getID(), doorId, id, text);
}

void ProtocolGame::parseLookInShop(NetworkMessage& msg)
{
	uint16_t id = msg.get<uint16_t>();
	uint8_t count = msg.getByte();
	g_game.playerLookInShop(player->getID(), id, count);
}

void ProtocolGame::parsePlayerPurchase(NetworkMessage& msg)
{
	uint16_t id = msg.get<uint16_t>();
	uint8_t count = msg.getByte();
	const uint16_t amount = (isFonticakClient || supportsAstraShopBuyAmountU16)
	                            ? msg.get<uint16_t>()
	                            : msg.getByte();
	bool ignoreCap = msg.getByte() != 0;
	bool inBackpacks = msg.getByte() != 0;
	g_game.playerPurchaseItem(player->getID(), id, count, amount, ignoreCap, inBackpacks);
}

void ProtocolGame::parsePlayerSale(NetworkMessage& msg)
{
	uint16_t id = msg.get<uint16_t>();
	uint8_t count = msg.getByte();
	uint16_t amount = (isAstraClient || isFonticakClient) ? msg.get<uint16_t>() : msg.getByte();
	bool ignoreEquipped = msg.getByte() != 0;
	g_game.playerSellItem(player->getID(), id, count, amount, ignoreEquipped);
}

void ProtocolGame::parseRequestTrade(NetworkMessage& msg)
{
	if (player->isAccountManager()) {
		dispatchCancelMessage(RETURNVALUE_NOTPOSSIBLE);
		return;
	}

	Position pos = msg.getPosition();
	uint16_t spriteId = msg.get<uint16_t>();
	uint8_t stackpos = msg.getByte();
	uint32_t playerId = msg.get<uint32_t>();
	g_game.playerRequestTrade(player->getID(), pos, stackpos, playerId, spriteId);
}

void ProtocolGame::parseLookInTrade(NetworkMessage& msg)
{
	bool counterOffer = (msg.getByte() == 0x01);
	uint8_t index = msg.getByte();
	g_game.playerLookInTrade(player->getID(), counterOffer, index);
}

void ProtocolGame::parseAddVip(NetworkMessage& msg)
{
	auto name = msg.getString();
	g_game.playerRequestAddVip(player->getID(), name);
}

void ProtocolGame::parseRemoveVip(NetworkMessage& msg)
{
	uint32_t guid = msg.get<uint32_t>();
	g_game.playerRequestRemoveVip(player->getID(), guid);
}

void ProtocolGame::parseRotateItem(NetworkMessage& msg)
{
	Position pos = msg.getPosition();
	uint16_t spriteId = msg.get<uint16_t>();
	uint8_t stackpos = msg.getByte();
	g_game.playerRotateItem(player->getID(), pos, stackpos, spriteId);
}

void ProtocolGame::parseWrapableItem(NetworkMessage& msg)
{
	const bool cipDecoration = clientOperatingSystem == CLIENTOS_CUSTOM_DLL && supportsDllZoneWeather;
	if ((!isOTC && !isOTCv8 && !isAstraClient && !cipDecoration) ||
	    (cipDecoration && getUnreadBytes(msg) != 8)) {
		skipUnreadBytes(msg);
		return;
	}

	Position pos = msg.getPosition();
	uint16_t spriteId = msg.get<uint16_t>();
	uint8_t stackpos = msg.getByte();
	g_game.playerWrapableItem(player->getID(), pos, stackpos, spriteId);
}

void ProtocolGame::parseRuleViolationReport(NetworkMessage& msg)
{
	uint8_t reportType;
	uint8_t reportReason;
	std::string targetName;
	std::string comment;
	std::string translation;

	if (looksLikeLegacyRuleViolationReport(msg.getRemainingBuffer(), getReadableBytes(msg))) {
		targetName = msg.getString();
		reportReason = msg.getByte();
		reportType = getRuleViolationTypeFromLegacyAction(msg.getByte());
		comment = msg.getString();
		translation = msg.getString();
		if (getReadableBytes(msg) >= sizeof(uint16_t)) {
			msg.get<uint16_t>(); // legacy statement id
		}
		if (getReadableBytes(msg) >= 1) {
			msg.getByte(); // legacy IP banishment flag
		}
	} else {
		reportType = msg.getByte();
		reportReason = msg.getByte();
		targetName = msg.getString();
		comment = msg.getString();
		if (reportType == REPORT_TYPE_NAME) {
			translation = msg.getString();
		} else if (reportType == REPORT_TYPE_STATEMENT) {
			translation = msg.getString();
			msg.get<uint32_t>(); // statement id, used to get whatever player have said, we don't log that.
		}
	}

	g_game.playerReportRuleViolation(player->getID(), targetName, reportType, reportReason, comment, translation);
}

void ProtocolGame::parseBugReport(NetworkMessage& msg)
{
	const auto bytes = getUnreadBytes(msg);
	auto message = msg.getString();
	constexpr std::string_view marker = "[CIP-R1 ";
	if (!std::string_view(message).starts_with(marker)) {
		g_game.playerReportBug(player->getID(), message);
		return;
	}
	if (!supportsCustomiseCharacter || isSpectator || player->isAccountManager() ||
	    player->getAccountType() < ACCOUNT_TYPE_TUTOR || getUnreadBytes(msg) || bytes > 1034) {
		return;
	}
	const auto end = message.find("]\n", marker.size());
	if (end == std::string::npos || end > 32) {
		return;
	}
	const char* cursor = message.data() + marker.size();
	const char* headerEnd = message.data() + end;
	std::array<uint16_t, 4> fields{};
	for (std::size_t i = 0; i < fields.size(); ++i) {
		const auto [next, ec] = std::from_chars(cursor, headerEnd, fields[i]);
		if (ec != std::errc{} || (i + 1 == fields.size() ? next != headerEnd : next == headerEnd || *next != ' ')) {
			return;
		}
		cursor = next;
		if (cursor < headerEnd) {
			++cursor;
		}
	}
	const auto [category, x, y, z] = fields;
	if (category > BUG_CATEGORY_OTHER || x == 0 || x == 0xFFFF || y == 0 || y == 0xFFFF || z >= MAP_MAX_LAYERS ||
	    !canSee(Position{x, y, static_cast<uint8_t>(z)})) {
		return;
	}
	const auto description = std::string_view(message).substr(end + 2);
	const auto first = description.find_first_not_of(" \t\r\n");
	if (bytes < end + 4 || bytes - (end + 4) > 1000 || first == std::string_view::npos ||
	    description.find_last_not_of(" \t\r\n") - first < 5 ||
	    std::any_of(description.begin(), description.end(), [](unsigned char ch) {
		    return (ch < 32 && ch != '\n' && ch != '\r' && ch != '\t') || ch == 127;
	    })) {
		return;
	}
	const auto now = OTSYS_TIME();
	if (now - lastCipBugReport < 5000) {
		player->sendTextMessage(MESSAGE_EVENT_DEFAULT, "Please wait before sending another bug report.");
		return;
	}
	lastCipBugReport = now;
	g_game.playerReportBug(player->getID(), message);
}

void ProtocolGame::parseInviteToParty(NetworkMessage& msg)
{
	uint32_t targetId = msg.get<uint32_t>();
	g_game.playerInviteToParty(player->getID(), targetId);
}

void ProtocolGame::parseJoinParty(NetworkMessage& msg)
{
	uint32_t targetId = msg.get<uint32_t>();
	g_game.playerJoinParty(player->getID(), targetId);
}

void ProtocolGame::parseRevokePartyInvite(NetworkMessage& msg)
{
	uint32_t targetId = msg.get<uint32_t>();
	g_game.playerRevokePartyInvitation(player->getID(), targetId);
}

void ProtocolGame::parsePassPartyLeadership(NetworkMessage& msg)
{
	uint32_t targetId = msg.get<uint32_t>();
	g_game.playerPassPartyLeadership(player->getID(), targetId);
}

void ProtocolGame::parseEnableSharedPartyExperience(NetworkMessage& msg)
{
	bool sharedExpActive = msg.getByte() == 1;
	g_game.playerEnableSharedPartyExperience(player->getID(), sharedExpActive);
}

void ProtocolGame::parseModalWindowAnswer(NetworkMessage& msg)
{
	if ((!isOTC && clientOperatingSystem != CLIENTOS_CUSTOM_DLL) ||
	    getUnreadBytes(msg) < sizeof(uint32_t) + 2 * sizeof(uint8_t)) {
		return;
	}

	uint32_t id = msg.get<uint32_t>();
	uint8_t button = msg.getByte();
	uint8_t choice = msg.getByte();
	g_game.playerAnswerModalWindow(player->getID(), id, button, choice);
}

// Send methods
void ProtocolGame::sendOpenPrivateChannel(std::string_view receiver)
{
	NetworkMessage msg;
	msg.addByte(0xAD);
	msg.addString(receiver);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendCreatureOutfit(const Creature* creature, const Outfit_t& outfit)
{
	if (!canSee(creature) || !knownCreatureSet.contains(creature->getID())) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0x8E);
	msg.add<uint32_t>(creature->getID());
	AddOutfit(msg, outfit);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendCreatureEmblem(const Creature* creature)
{
	if (!canSee(creature)) {
		return;
	}

	if (isAstraClient) {
		if (const Monster* monster = creature->getMonster(); monster && monster->isFamiliar()) {
			return;
		}
	}

	// Remove creature from client and re-add to update
	Position pos = creature->getPosition();
	int32_t stackpos = creature->getTile()->getClientIndexOfCreature(player.get(), creature);
	if (stackpos < 0) return;
	if (stackpos >= MAX_STACKPOS_THINGS) {
		// Keep the client's known cache in sync until the creature reappears.
		// Unknown creatures already receive a full description on their next add.
		if (knownCreatureSet.contains(creature->getID())) {
			pendingCreatureEmblems.insert(creature->getID());
		}
		sendUpdateTile(creature->getTile(), pos);
		return;
	}
	sendRemoveTileThing(pos, stackpos);
	NetworkMessage msg;
	msg.addByte(0x6A);
	msg.addPosition(pos);
	msg.addByte(stackpos);
	AddCreature(msg, creature, false, creature->getID());
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendCreatureLight(const Creature* creature)
{
	if (!canSee(creature)) {
		return;
	}

	// The client drops (or debugs on) updates for creature IDs it no longer knows;
	// the next full creature description carries this state anyway.
	if (!knownCreatureSet.contains(creature->getID())) {
		return;
	}

	NetworkMessage msg;
	AddCreatureLight(msg, creature);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendWorldLight(LightInfo lightInfo)
{
	NetworkMessage msg;
	AddWorldLight(msg, lightInfo);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendDllAnalytics(uint8_t kind, const NetworkMessage& body)
{
	if (!supportsDllAnalyticsProtocol() || body.getLength() > 7500) {
		return;
	}
	NetworkMessage msg;
	msg.addByte(0xD1);
	msg.add<uint16_t>(body.getLength() + 6);
	msg.add<uint32_t>(DLL_ANALYTICS_LOGIN_MAGIC);
	msg.addByte(1);
	msg.addByte(kind);
	msg.addBytes(reinterpret_cast<const char*>(body.getBuffer() + NetworkMessage::INITIAL_BUFFER_POSITION),
	             body.getLength());
	writeToOutputBuffer(msg);
}

void ProtocolGame::recordDllAnalyticsExperience(uint64_t gain, uint64_t raw)
{
	if (supportsDllAnalyticsProtocol()) {
		analytics.xp += gain;
		analytics.rawXp += raw;
	}
}

void ProtocolGame::recordDllAnalyticsSupply(uint16_t itemId, uint32_t count)
{
	if (!supportsDllAnalyticsProtocol() || itemId == 0 || count == 0) {
		return;
	}
	for (auto& item : analytics.supplies) {
		if (item.item == itemId && item.count <= UINT32_MAX - count) {
			item.count += count;
			return;
		}
	}
	if (analytics.supplies.size() == 48) {
		flushDllAnalytics();
	}
	analytics.supplies.push_back({itemId, count});
}

void ProtocolGame::flushDllAnalytics()
{
	if (!supportsDllAnalyticsProtocol()) {
		return;
	}
	if (!analytics.hits.empty()) {
		NetworkMessage body;
		body.addByte(static_cast<uint8_t>(analytics.hits.size()));
		for (const auto& hit : analytics.hits) {
			body.addByte(hit.type);
			body.addByte(hit.element);
			body.add<uint64_t>(hit.amount);
			body.add<uint32_t>(hit.peak);
			body.addString(hit.source);
		}
		sendDllAnalytics(1, body);
		analytics.hits.clear();
	}
	if (!analytics.supplies.empty()) {
		NetworkMessage body;
		body.addByte(static_cast<uint8_t>(analytics.supplies.size()));
		for (const auto& supply : analytics.supplies) {
			const auto& item = Item::items[supply.item];
			body.add<uint16_t>(item.id);
			body.add<uint32_t>(supply.count);
			body.add<uint32_t>(item.buyPrice > 0 ? item.buyPrice : item.sellPrice > 0 ? item.sellPrice : item.worth);
			body.addString(std::string_view(item.name).substr(0, 80));
		}
		sendDllAnalytics(2, body);
		analytics.supplies.clear();
	}
	if (analytics.xp || analytics.rawXp) {
		NetworkMessage body;
		body.add<uint64_t>(analytics.xp);
		body.add<uint64_t>(analytics.rawXp);
		sendDllAnalytics(3, body);
		analytics.xp = analytics.rawXp = 0;
	}
}

void ProtocolGame::sendCharmActivated(uint8_t charmId)
{
	if (supportsDllAnalyticsProtocol()) {
		NetworkMessage body;
		body.addByte(0);
		body.addByte(charmId);
		body.add<uint32_t>(1);
		sendDllAnalytics(7, body);
		return;
	}
	if (!isAstraClient) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0x2D);
	msg.addByte(charmId);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendKillTrackerUpdate(const std::shared_ptr<Container>& corpse, std::string_view monsterName,
                                         const Outfit_t& monsterOutfit)
{
	if (!corpse || (!supportsDllAnalyticsProtocol() && !isAstraClient && !isOTC && !isOTCv8 && !isMehah)) {
		return;
	}

	if (supportsDllAnalyticsProtocol()) {
		std::vector<const Item*> entries;
		const auto collect = [&](const auto& self, const Container& container, unsigned depth) -> void {
			if (depth > 8) {
				return;
			}
			for (const auto& item : container.getItemList()) {
				if (entries.size() == 64) {
					return;
				}
				if (!item) {
					continue;
				}
				if (auto* child = item->getContainer()) {
					self(self, *child, depth + 1);
				} else {
					entries.push_back(item.get());
				}
			}
		};
		// The kill is shared; the corpse value is credited only to its owner.
		if (player && corpse->getCorpseOwner() == player->getID()) {
			entries.reserve(12);
			collect(collect, *corpse, 1);
		}
		NetworkMessage body;
		body.addString(monsterName.substr(0, 80));
		body.add<uint16_t>(monsterOutfit.lookType);
		body.addByte(monsterOutfit.lookHead);
		body.addByte(monsterOutfit.lookBody);
		body.addByte(monsterOutfit.lookLegs);
		body.addByte(monsterOutfit.lookFeet);
		body.addByte(monsterOutfit.lookAddons);
		body.addByte(static_cast<uint8_t>(entries.size()));
		for (const auto* item : entries) {
			const auto& type = Item::items[item->getID()];
			const auto value = type.sellPrice > 0 ? type.sellPrice : item->getWorth() > 0 ? item->getWorth() : type.buyPrice;
			body.add<uint16_t>(item->getClientID());
			body.add<uint32_t>(std::max<uint32_t>(1, item->getItemCount()));
			body.add<uint32_t>(value);
			body.addString(std::string_view(item->getName()).substr(0, 80));
		}
		sendDllAnalytics(4, body);
		return;
	}

	constexpr size_t MAX_ITEMS_PER_CONTAINER = 255;
	constexpr uint8_t MAX_CONTAINER_DEPTH = 4;

	NetworkMessage msg;
	msg.addByte(0xD1);
	msg.addString(monsterName);
	const bool hasCreatureOutfit = monsterOutfit.lookType != 0;
	msg.add<uint16_t>(hasCreatureOutfit ? monsterOutfit.lookType : 21);
	msg.addByte(hasCreatureOutfit ? monsterOutfit.lookHead : 0);
	msg.addByte(hasCreatureOutfit ? monsterOutfit.lookBody : 0);
	msg.addByte(hasCreatureOutfit ? monsterOutfit.lookLegs : 0);
	msg.addByte(hasCreatureOutfit ? monsterOutfit.lookFeet : 0);
	msg.addByte(hasCreatureOutfit ? monsterOutfit.lookAddons : 0);

	const auto addContainerItems = [&](const auto& self, const std::shared_ptr<Container>& container,
	                                   uint8_t depth) -> void {
		if (!container || depth > MAX_CONTAINER_DEPTH) {
			msg.addByte(0);
			return;
		}

		const auto& items = container->getItemList();
		const size_t itemCount = std::min(items.size(), MAX_ITEMS_PER_CONTAINER);
		msg.addByte(static_cast<uint8_t>(itemCount));

		for (size_t index = 0; index < itemCount; ++index) {
			const auto& item = items[index];
			if (!item) {
				msg.add<uint16_t>(0);
				msg.addByte(0);
				msg.add<uint16_t>(0);
				msg.addString("");
				continue;
			}

			const ItemType& itemType = Item::items[item->getID()];
			msg.add<uint16_t>(item->getClientID());

			if (auto childContainer = std::dynamic_pointer_cast<Container>(item)) {
				self(self, childContainer, static_cast<uint8_t>(depth + 1));
				continue;
			}

			msg.addByte(static_cast<uint8_t>(std::min<uint32_t>(item->getItemCount(), UINT8_MAX)));
			const uint32_t price = itemType.sellPrice > 0 ? itemType.sellPrice : item->getWorth();
			msg.add<uint16_t>(static_cast<uint16_t>(std::min<uint32_t>(price, UINT16_MAX)));
			msg.addString(item->getName());
		}
	};

	addContainerItems(addContainerItems, corpse, 1);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendItemValues()
{
	if (!isAstraClient && !isFonticakClient) {
		return;
	}

	std::vector<NetworkMessage> packets;
	for (;;) {
		{
			std::lock_guard<std::mutex> lock(itemValuesCacheMutex);
			if (itemValuesCache.valid) {
				packets = itemValuesCache.packets;
				break;
			}
		}

		rebuildItemValuesCache();
	}

	for (const auto& packet : packets) {
		writeToOutputBuffer(packet);
	}
}

void ProtocolGame::sendCipItemRarities()
{
	std::vector<NetworkMessage> packets;
	for (;;) {
		{
			std::lock_guard<std::mutex> lock(itemValuesCacheMutex);
			if (itemValuesCache.valid) {
				packets = itemValuesCache.rarityPackets;
				break;
			}
		}
		rebuildItemValuesCache();
	}
	dllItemRaritiesSent = true;
	for (const auto& packet : packets) {
		writeToOutputBuffer(packet);
	}
}

void ProtocolGame::rebuildItemValuesCache()
{
	std::lock_guard<std::mutex> lock(itemValuesCacheMutex);

	std::vector<std::pair<uint16_t, uint32_t>> entries;
	entries.reserve(Item::items.size());
	std::vector<std::pair<uint16_t, uint8_t>> levels;
	for (size_t id = 0, size = Item::items.size(); id < size; ++id) {
		const ItemType& itemType = Item::items.getItemType(id);
		const uint64_t value = itemUnitValue(itemType);
		if (itemType.id >= 100) {
			if (const auto level = itemRarity(itemType.id, value); level) {
				levels.emplace_back(itemType.id, level);
			}
		}
		if (itemType.id != 0 && value > 0) {
			entries.emplace_back(
			    itemType.id,
			    static_cast<uint32_t>(std::min<uint64_t>(value, std::numeric_limits<uint32_t>::max())));
		}
	}

	std::vector<NetworkMessage> packets;
	packets.reserve((entries.size() + MAX_ITEM_VALUES_PER_PACKET - 1) / MAX_ITEM_VALUES_PER_PACKET);
	for (size_t offset = 0; offset < entries.size(); offset += MAX_ITEM_VALUES_PER_PACKET) {
		const size_t chunkSize = std::min(MAX_ITEM_VALUES_PER_PACKET, entries.size() - offset);
		NetworkMessage& msg = packets.emplace_back();
		msg.addByte(ITEM_VALUES_OPCODE);
		msg.add<uint16_t>(static_cast<uint16_t>(chunkSize));
		for (size_t index = offset; index < offset + chunkSize; ++index) {
			msg.add<uint16_t>(entries[index].first);
			msg.add<uint32_t>(entries[index].second);
		}
	}

	std::vector<NetworkMessage> rarityPackets;
	rarityPackets.reserve((levels.size() + DLL_ITEM_RARITY_CHUNK - 1) / DLL_ITEM_RARITY_CHUNK + 1);
	for (size_t offset = 0; offset < levels.size(); offset += DLL_ITEM_RARITY_CHUNK) {
		const auto count = std::min(DLL_ITEM_RARITY_CHUNK, levels.size() - offset);
		auto& packet = rarityPackets.emplace_back();
		packet.addByte(DLL_ITEM_RARITY_OPCODE);
		packet.add<uint16_t>(static_cast<uint16_t>(count));
		for (size_t i = offset; i < offset + count; ++i) {
			packet.add<uint16_t>(levels[i].first);
			packet.addByte(levels[i].second);
		}
	}
	auto& end = rarityPackets.emplace_back();
	end.addByte(DLL_ITEM_RARITY_OPCODE);
	end.add<uint16_t>(0);

	itemValuesCache.rarityPackets = std::move(rarityPackets);
	itemValuesCache.packets = std::move(packets);
	itemValuesCache.valid = true;
}

void ProtocolGame::invalidateItemValuesCache()
{
	std::lock_guard<std::mutex> lock(itemValuesCacheMutex);
	itemValuesCache.valid = false;
}

void ProtocolGame::sendImpactTracker(uint8_t analyzerType, uint32_t amount, CombatType_t combatType,
                                     std::string_view targetName)
{
	if ((!supportsDllAnalyticsProtocol() && !isAstraClient && !isFonticakClient) || amount == 0) {
		return;
	}

	uint8_t effect = 0;
	switch (combatType) {
		case COMBAT_FIREDAMAGE: effect = 1; break;
		case COMBAT_EARTHDAMAGE: effect = 2; break;
		case COMBAT_ENERGYDAMAGE: effect = 3; break;
		case COMBAT_ICEDAMAGE: effect = 4; break;
		case COMBAT_HOLYDAMAGE: effect = 5; break;
		case COMBAT_DEATHDAMAGE: effect = 6; break;
		case COMBAT_HEALING: effect = 7; break;
		case COMBAT_DROWNDAMAGE: effect = 8; break;
		case COMBAT_LIFEDRAIN: effect = 9; break;
		case COMBAT_MANADRAIN: effect = 10; break;
		default: break;
	}

	if (supportsDllAnalyticsProtocol()) {
		const auto source = analyzerType == 2 ? (targetName.empty() ? std::string_view("Environment") : targetName.substr(0, 80))
		                                     : std::string_view{};
		for (auto& hit : analytics.hits) {
			if (hit.type == analyzerType && hit.element == effect && hit.source == source) {
				hit.amount += amount;
				hit.peak = std::max(hit.peak, amount);
				return;
			}
		}
		if (analytics.hits.size() == 64) {
			flushDllAnalytics();
		}
		analytics.hits.push_back({amount, amount, analyzerType, effect, std::string(source)});
		return;
	}

	NetworkMessage msg;
	msg.addByte(0xCC);
	msg.addByte(analyzerType);
	msg.add<uint32_t>(amount);
	if (analyzerType == 1) {
		msg.addByte(effect);
	} else if (analyzerType == 2) {
		msg.addByte(effect);
		msg.addString(targetName.empty() ? "Environment" : targetName);
	}
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendCreatureWalkthrough(const Creature* creature, bool walkthrough)
{
	if (!canSee(creature) || !knownCreatureSet.contains(creature->getID())) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0x92);
	msg.add<uint32_t>(creature->getID());
	msg.addByte(walkthrough ? 0x00 : 0x01);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendCreatureShield(const Creature* creature)
{
	if (!canSee(creature)) {
		return;
	}

	// The client drops (or debugs on) updates for creature IDs it no longer knows;
	// the next full creature description carries this state anyway.
	if (!knownCreatureSet.contains(creature->getID())) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0x91);
	msg.add<uint32_t>(creature->getID());
	msg.addByte(player->getPartyShield(creature->getPlayer()));
	writeToOutputBuffer(msg);
}

Skulls_t ProtocolGame::getCreatureSkullForClient(const Creature* creature) const
{
	const auto skull = player->getSkullClient(creature);
	if (supportsDllCreatureVisuals && skull == SKULL_GREEN) {
		if (const auto* monster = creature->getMonster(); monster && monster->isInfluenced()) {
			return SKULL_NONE;
		}
	}
	return skull;
}

void ProtocolGame::sendCreatureSkull(const Creature* creature)
{
	// Allow influenced/fiendish monsters to show skull regardless of world type
	bool isForgeMonster = false;
	if (const Monster* monster = creature->getMonster()) {
		isForgeMonster = monster->isInfluenced() || monster->isFiendish();
	}

	if (!isForgeMonster && g_game.getWorldType() != WORLD_TYPE_PVP) {
		return;
	}

	if (!canSee(creature) || !knownCreatureSet.contains(creature->getID())) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0x90);
	msg.add<uint32_t>(creature->getID());
	msg.addByte(getCreatureSkullForClient(creature));
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendCreatureSquare(const Creature* creature, SquareColor_t color)
{
	if (!creature || !canSee(creature)) {
		return;
	}

	// The client drops (or debugs on) updates for creature IDs it no longer knows;
	// the next full creature description carries this state anyway.
	if (!knownCreatureSet.contains(creature->getID())) {
		return;
	}

	SmallNetworkMessage<6> msg;
	msg.addByte(0x86);
	msg.add<uint32_t>(creature->getID());
	msg.addByte(color == SQ_COLOR_NONE ? 0xFF : color);
	writeToOutputBuffer(msg.bytes());
}

void ProtocolGame::sendCreatureWeaponAttackMark(const Creature* target, uint8_t weaponType)
{
	if ((!isFonticakClient && !(isAstraClient && supportsAstraSingleCreatureMarks)) || !target ||
	    weaponType == 0 || !canSee(target)) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(AstraClient::SINGLE_CREATURE_MARK_OPCODE);
	msg.add<uint32_t>(target->getID());
	msg.addByte(SQ_PLAYER_ATTACK);
	msg.addByte(weaponType);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendTutorial(uint8_t tutorialId)
{
	NetworkMessage msg;
	msg.addByte(0xDC);
	msg.addByte(tutorialId);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendAddMarker(const Position& pos, uint8_t markType, std::string_view desc)
{
	NetworkMessage msg;
	msg.addByte(0xDD);
	msg.addPosition(pos);
	msg.addByte(markType);
	msg.addString(desc);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendReLoginWindow()
{
	NetworkMessage msg;
	msg.addByte(0x28);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendStats()
{
	NetworkMessage msg;
	AddPlayerStats(msg);
	addDllSkillsStats(msg);
	addDllSkillDetails(msg, false);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendDllMagicLevelProgress()
{
	if (!supportsDllElementalSkills || !lastDllSkillDetails || isSpectator) {
		return;
	}
	NetworkMessage msg;
	addDllSkillDetails(msg, false);
	if (msg.getLength() != 0) {
		writeToOutputBuffer(msg);
	}
}

void ProtocolGame::sendBasicData()
{
	if (!player || (!isAstraClient && !isFonticakClient)) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0x9F);

	// premium
	msg.addByte(player->isPremium() ? 0x01 : 0x00);

	// vocation
	msg.addByte(static_cast<uint8_t>(player->getVocationId()));

	// prey - OTC client expects 1 byte for prey status when GamePrey feature is enabled
	msg.addByte(0x00);

	// AstraClient and Fonticak read U16 spell ids when GameUshortSpell is enabled.
	const bool usesU16SpellIds = usesExtendedSpellIds();
	constexpr uint16_t maxU8SpellId = std::numeric_limits<uint8_t>::max();

	std::vector<uint16_t> knownSpells;
	if (g_spells) {
		for (const auto& entry : g_spells->getInstantSpells()) {
			const auto& spell = entry.second;
			const uint16_t spellId = spell.getId();

			if (spellId == 0 || !spell.canCast(player.get())) {
				continue;
			}

			// Protocols without GameUshortSpell read one byte per spell.
			// Skip unsupported IDs instead of truncating them on the wire.
			if (!usesU16SpellIds && spellId > maxU8SpellId) {
				continue;
			}

			knownSpells.push_back(spellId);
		}
	}

	std::ranges::sort(knownSpells);
	knownSpells.erase(std::unique(knownSpells.begin(), knownSpells.end()), knownSpells.end());

	msg.add<uint16_t>(static_cast<uint16_t>(knownSpells.size()));
	for (const uint16_t spellId : knownSpells) {
		if (usesU16SpellIds) {
			msg.add<uint16_t>(spellId);
		} else {
			msg.addByte(static_cast<uint8_t>(spellId));
		}
	}

	// AstraClient always reads the magic shield byte after the spell list, so
	// send it for Astra even on protocols older than 1281.
	if (isAstraClient || getVersion() >= 1281) {
		const auto* vocation = player->getVocation();
		msg.addByte(vocation ? vocation->getMagicShield() : 0);
	}

	writeToOutputBuffer(msg);
}

void ProtocolGame::sendTextMessage(const TextMessage& message)
{
	sendTextMessage(message.type, message.text);
}

void ProtocolGame::sendTextMessage(MessageClasses mclass, const std::string& message)
{
	// An undefined Lua message constant can arrive here as zero.
	// The native 8.60 reader requires a recognized text mode.
	if (mclass < MESSAGE_STATUS_CONSOLE_RED || mclass > MESSAGE_STATUS_CONSOLE_BLUE) {
		mclass = MESSAGE_EVENT_DEFAULT;
	}

	if (message.size() <= 256) {
		SmallNetworkMessage<260> msg;
		msg.addByte(0xB4);
		msg.addByte(mclass);
		msg.addString(message);
		writeToOutputBuffer(msg.bytes());
		return;
	}
	NetworkMessage msg;
	msg.addByte(0xB4);
	msg.addByte(mclass);
	msg.addString(message);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendClosePrivate(uint16_t channelId)
{
	NetworkMessage msg;
	msg.addByte(0xB3);
	msg.add<uint16_t>(channelId);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendCreatePrivateChannel(uint16_t channelId, std::string_view channelName)
{
	NetworkMessage msg;
	msg.addByte(0xB2);
	msg.add<uint16_t>(channelId);
	msg.addString(channelName);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendChannelsDialog()
{
	if (!player) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0xAB);

	const ChannelList& list = g_chat->getChannelList(*player);
	if (player->client->isBroadcasting()) {
		msg.addByte(list.size() + 1);
		msg.add<uint16_t>(CHANNEL_CAST);
		msg.addString("Cast Channel");
		for (const ChatChannel* channel : list) {
			msg.add<uint16_t>(channel->getId());
			msg.addString(channel->getName());
		}
	} else {
		msg.addByte(list.size());
		for (const ChatChannel* channel : list) {
			msg.add<uint16_t>(channel->getId());
			msg.addString(channel->getName());
		}
	}

	writeToOutputBuffer(msg);
}

void ProtocolGame::sendChannel(uint16_t channelId, std::string_view channelName)
{
	NetworkMessage msg;
	msg.addByte(0xAC);
	msg.add<uint16_t>(channelId);
	msg.addString(channelName);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendChannelMessage(std::string_view author, std::string_view text, SpeakClasses type,
                                      uint16_t channel)
{
	if (!player) {
		return;
	}

	ChatChannel* varChannel = g_chat->getChannelById(channel);
	std::string messageText(text);

	const bool isLootChannel = (channel == CHANNEL_LOOT);
	const bool isPlayerInChannel = (varChannel && varChannel->getUsers().contains(player->getID()));
	const bool whiteRewardText = type == TALKTYPE_CHANNEL_W;
	const auto itemStart = text.find('{');
	const bool styledLootReport = isLootChannel && author.empty() &&
	    (type == TALKTYPE_CHANNEL_O || whiteRewardText) &&
	    (text.starts_with("Loot of ") || text.starts_with("Loot de ")) && itemStart != text.npos;

	if (styledLootReport && !isAstraClient && !isFonticakClient) {
		const auto loot = readLootMarkup(text, supportsCipColorizedLoot());
		NetworkMessage msg;
		if (!loot.spans.empty()) {
			msg.addByte(DLL_ITEM_RARITY_OPCODE);
			msg.add<uint16_t>(DLL_LOOT_SIDECAR);
			msg.add<uint16_t>(static_cast<uint16_t>(1 + loot.spans.size() * 7));
			msg.addByte(static_cast<uint8_t>(loot.spans.size()));
			for (const auto& span : loot.spans) {
				msg.add<uint16_t>(span.begin);
				msg.add<uint16_t>(span.end);
				msg.add<uint16_t>(span.id);
				msg.addByte(span.rank);
			}
		}
		if (isPlayerInChannel) {
			msg.addByte(0xAA);
			msg.add<uint32_t>(0);
			msg.addString(author);
			msg.add<uint16_t>(0);
			// Older DLLs only apply IAR2 item colors to orange channel messages.
			msg.addByte(whiteRewardText && !loot.spans.empty() && !dllWhiteLootChannel ? TALKTYPE_CHANNEL_O : type);
			msg.add<uint16_t>(channel);
		} else {
			msg.addByte(0xB4);
			msg.addByte(MESSAGE_INFO_DESCR);
		}
		msg.addString(loot.plain);
		writeToOutputBuffer(msg);
		return;
	}

	if (isLootChannel && !isPlayerInChannel) {
		player->sendTextMessage(MESSAGE_INFO_DESCR, messageText);
		return;
	}

	NetworkMessage msg;
	msg.addByte(0xAA);
	msg.add<uint32_t>(0x00);
	msg.addString(author);
	msg.add<uint16_t>(0x00);
	msg.addByte(type);
	msg.add<uint16_t>(channel);
	if (styledLootReport && whiteRewardText) {
		// A styled prefix keeps Astra's ordinary green loot prefix rule out of this white report.
		msg.addString(fmt::format("{{{}:1|{}}}{}", ITEM_REWARD_CONTAINER, text.substr(0, itemStart),
		                          text.substr(itemStart)));
	} else {
		msg.addString(text);
	}
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendIcons(uint16_t icons)
{
	NetworkMessage msg;
	msg.addByte(0xA2);
	msg.add<uint16_t>(icons);
	writeToOutputBuffer(msg);
}

void ProtocolGame::queueCipStanceSync(bool force)
{
	if (!supportsDllCreatureVisuals || !player || isSpectator) {
		return;
	}
	if (force) {
		lastCipStances.reset();
	}
	if (cipStanceSyncQueued) {
		return;
	}
	// Resolve at the end of the dispatcher turn, after a stance cast has removed and applied conditions.
	cipStanceSyncQueued = g_dispatcher.addTask([weak = std::weak_ptr<ProtocolGame>(getThis())]() {
		const auto session = weak.lock();
		if (!session) {
			return;
		}
		session->cipStanceSyncQueued = false;
		const auto& owner = session->player;
		if (!owner || owner->isRemoved() || !owner->client || owner->client->protocol().get() != session.get()) {
			return;
		}
		const auto snapshot = owner->getActiveCipStanceSpells();
		if (session->lastCipStances == snapshot) {
			return;
		}
		const uint8_t count = (snapshot[0] != 0) + (snapshot[1] != 0);
		NetworkMessage msg;
		msg.addByte(DLL_CREATURE_VISUAL_OPCODE);
		msg.add<uint16_t>(3 + 2 * count);
		msg.addByte(1); // CVI1 version
		msg.addByte(7); // Active stances
		msg.addByte(count);
		for (const auto id : snapshot) {
			if (id) {
				msg.add<uint16_t>(id);
			}
		}
		session->writeToOutputBuffer(msg);
		session->lastCipStances = snapshot;
	});
}

void ProtocolGame::sendCipMonkData(uint8_t harmony, bool serene, uint8_t virtue)
{
	if (!supportsDllCreatureVisuals || !player) {
		return;
	}
	const bool monk = player->isMonk();
	const uint8_t activeVirtue = monk && virtue <= VIRTUE_SUSTAIN ? virtue : uint8_t{0};
	if (lastCipMonkVirtue != activeVirtue) {
		NetworkMessage msg;
		msg.addByte(DLL_CREATURE_VISUAL_OPCODE);
		msg.add<uint16_t>(3);
		msg.addByte(1);
		msg.addByte(6);
		msg.addByte(activeVirtue);
		writeToOutputBuffer(msg);
		lastCipMonkVirtue = activeVirtue;
	}
	const std::array<uint8_t, 3> snapshot{
		monk, monk ? std::min<uint8_t>(harmony, 5) : uint8_t{0}, monk && serene};
	if (lastCipMonkData == snapshot) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(DLL_CREATURE_VISUAL_OPCODE);
	msg.add<uint16_t>(5);
	msg.addByte(1);
	msg.addByte(3);
	for (const auto value : snapshot) {
		msg.addByte(value);
	}
	writeToOutputBuffer(msg);
	lastCipMonkData = snapshot;
}

void ProtocolGame::sendIcons(uint64_t icons, IconBakragore_t bakragoreIcon)
{
	if (!player) {
		return;
	}

	if (supportsDllCreatureVisuals) {
		const auto timers = player->getClientIconTimers(icons);
		NetworkMessage payload;
		payload.addByte(1);
		payload.addByte(2);
		payload.add<uint64_t>(icons);
		payload.addByte(static_cast<uint8_t>(bakragoreIcon));
		payload.addByte(static_cast<uint8_t>(timers.size()));
		for (const auto& [bit, remaining] : timers) {
			payload.addByte(bit);
			payload.add<uint32_t>(remaining);
		}
		const auto now = static_cast<uint64_t>(OTSYS_TIME());
		const auto& custom = player->getVisualStatuses();
		const auto visible = [now](const auto& entry) {
			return !entry.second.expires || entry.second.expires > now;
		};
		payload.addByte(static_cast<uint8_t>(std::count_if(custom.begin(), custom.end(), visible)));
		for (const auto& entry : custom) {
			if (!visible(entry)) {
				continue;
			}
			const auto& status = entry.second;
			payload.addByte(status.icon.serialize());
			payload.addByte(static_cast<uint8_t>(status.icon.category));
			payload.add<uint16_t>(status.icon.count);
			payload.add<uint32_t>(status.expires ? static_cast<uint32_t>(status.expires - now) : 0);
			payload.addString(status.title);
			payload.addString(status.description);
		}
		NetworkMessage frame;
		frame.addByte(DLL_CREATURE_VISUAL_OPCODE);
		frame.add<uint16_t>(payload.getLength());
		frame.addBytes(reinterpret_cast<const char*>(payload.getBuffer() + NetworkMessage::INITIAL_BUFFER_POSITION),
		               payload.getLength());
		writeToOutputBuffer(frame);
	}
	if (!supportsAstraCreatureIcons()) {
		return;
	}
	NetworkMessage msg;
	msg.addByte(0xA2);
	msg.add<uint64_t>(icons);
	msg.addByte(static_cast<uint8_t>(bakragoreIcon));
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendCreatureIcon(const Creature* creature)
{
	sendCipCreatureVisual(creature, 0, true);
	if (!creature || !player || !supportsCreatureIcons()) {
		return;
	}

	if (!canSee(creature)) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0x8B);
	msg.add<uint32_t>(creature->getID());
	msg.addByte(14);
	AddCreatureIcon(msg, creature);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendCipCreatureVisual(const Creature* creature, uint32_t forgotten, bool force)
{
	if (!supportsDllCreatureVisuals || !player || !creature || !canSee(creature) ||
	    !player->canSeeCreature(creature)) {
		return;
	}

	const uint32_t id = creature->getID();
	if (forgotten && forgotten != id) {
		cipBattleTraits.erase(forgotten);
	}
	uint8_t traits = 0;
	if (const auto* other = creature->getPlayer()) {
		if (const auto* vocation = other->getVocation()) {
			// Use the configured client vocation, including promotions.
			constexpr uint8_t filterByVocation[] = {0, 1, 2, 4, 3, 5};
			const auto clientId = vocation->getClientId();
			if (clientId < std::size(filterByVocation)) {
				traits = filterByVocation[clientId];
			}
		}
		if (player->getGuild() && player->getGuild() == other->getGuild()) {
			traits |= 0x10;
		}
	} else if (creature->getMonster() && creature->isSummon()) {
		traits |= 0x08;
	}
	const auto cachedTraits = cipBattleTraits.find(id);
	if (forgotten || (traits && cachedTraits == cipBattleTraits.end()) ||
	    (cachedTraits != cipBattleTraits.end() && cachedTraits->second != traits) ||
	    (creature == player.get() && cachedTraits == cipBattleTraits.end())) {
		cipBattleTraits.insert_or_assign(id, traits);
		NetworkMessage battle;
		battle.addByte(DLL_CREATURE_VISUAL_OPCODE);
		battle.add<uint16_t>(11);
		battle.addByte(1); // CVI1 version
		battle.addByte(5); // Battle List creature metadata
		battle.add<uint32_t>(id);
		battle.add<uint32_t>(forgotten);
		battle.addByte(traits);
		writeToOutputBuffer(battle);
	}

	auto style = creature->getVisualStyle();
	const auto now = OTSYS_TIME();
	if (style.expires && style.expires <= static_cast<uint64_t>(now)) {
		style = {};
	}
	if (!style.flags) {
		if (const auto* monster = creature->getMonster()) {
			const auto state = monster->getEchoRaidVisualState();
			if (state != EchoRaidVisualState::None) {
				style.flags = CreatureVisualName | CreatureVisualGlow | CreatureVisualPulse;
				style.name = state == EchoRaidVisualState::Warden ? 0xFF3030 : 0xFFAA62;
				style.glow = state == EchoRaidVisualState::Warden ? 0xFF1717 : 0xE96A23;
				style.intensity = 140;
				style.period = 1300;
				if (state == EchoRaidVisualState::Warden) {
					style.flags |= CreatureVisualAura;
					style.aura = 0xCC1010;
				}
			}
		}
	}
	const auto* npc = creature->getNpc();
	const uint8_t bubble = npc ? npc->getSpeechBubble() : 0;
	std::array<CreatureIcon, 8> icons;
	const auto count = static_cast<uint8_t>(creature->getIcons(icons));
	if (!force && !forgotten && !style.flags && !bubble && count == 0) {
		return;
	}
	NetworkMessage payload;
	payload.addByte(1);
	payload.addByte(1);
	payload.add<uint32_t>(creature->getID());
	payload.add<uint32_t>(forgotten);
	payload.addByte(bubble);
	payload.addByte(count);
	payload.addByte(style.flags);
	payload.addByte(style.intensity);
	payload.add<uint16_t>(style.period);
	payload.add<uint16_t>(style.effect);
	payload.add<uint32_t>(style.expires ? static_cast<uint32_t>(style.expires - now) : 0);
	for (const uint32_t color : {style.name, style.glow, style.outline, style.aura}) {
		payload.add<uint32_t>(color);
	}
	for (size_t i = 0; i < count; ++i) {
		payload.addByte(icons[i].serialize());
		payload.addByte(static_cast<uint8_t>(icons[i].category));
		payload.add<uint16_t>(icons[i].count);
	}
	NetworkMessage frame;
	frame.addByte(DLL_CREATURE_VISUAL_OPCODE);
	frame.add<uint16_t>(payload.getLength());
	frame.addBytes(reinterpret_cast<const char*>(payload.getBuffer() + NetworkMessage::INITIAL_BUFFER_POSITION),
	               payload.getLength());
	writeToOutputBuffer(frame);
}

void ProtocolGame::sendCreatureEchoRaidVisual(const Creature* creature, bool force)
{
	if (!force) {
		sendCipCreatureVisual(creature, 0, true);
	}
	if (!creature || !player || !supportsAstraEchoRaidVisuals || !canSee(creature) ||
	    !player->canSeeCreature(creature)) {
		return;
	}

	const Monster* monster = creature->getMonster();
	const EchoRaidVisualState state = monster ? monster->getEchoRaidVisualState() : EchoRaidVisualState::None;
	const auto cached = echoRaidVisualCache.find(creature->getID());
	if (state == EchoRaidVisualState::None) {
		if (cached == echoRaidVisualCache.end()) {
			return;
		}
	} else if (!force && cached != echoRaidVisualCache.end() && cached->second == state) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(AstraClient::SINGLE_CREATURE_MARK_OPCODE);
	msg.add<uint32_t>(creature->getID());
	msg.addByte(AstraClient::ECHO_RAID_VISUAL_MARK_TYPE);
	msg.addByte(state == EchoRaidVisualState::None ? 0xFF : static_cast<uint8_t>(state));
	writeToOutputBuffer(msg);

	if (state == EchoRaidVisualState::None) {
		echoRaidVisualCache.erase(creature->getID());
	} else {
		echoRaidVisualCache[creature->getID()] = state;
	}
}

void ProtocolGame::sendVisibleEchoRaidVisuals(const Position& centerPos)
{
	if (!player || !supportsAstraEchoRaidVisuals) {
		echoRaidVisualCache.clear();
		return;
	}
	if (!g_echoRaidManager.hasActiveVisuals()) {
		echoRaidVisualCache.clear();
		return;
	}

	std::unordered_set<uint32_t> visibleEchoCreatures;
	SpectatorVec spectators;
	g_game.map.getSpectators(spectators, centerPos, true, false, clientViewportX,
	                         clientViewportX, clientViewportY, clientViewportY);
	for (const auto& spectator : spectators.monsters()) {
		const Monster* monster = spectator ? spectator->getMonster() : nullptr;
		if (!monster || monster->getEchoRaidVisualState() == EchoRaidVisualState::None ||
		    !canSee(monster) || !player->canSeeCreature(monster)) {
			continue;
		}
		visibleEchoCreatures.insert(monster->getID());
		sendCreatureEchoRaidVisual(monster);
	}

	for (auto it = echoRaidVisualCache.begin(); it != echoRaidVisualCache.end();) {
		if (!visibleEchoCreatures.contains(it->first)) {
			it = echoRaidVisualCache.erase(it);
		} else {
			++it;
		}
	}
}

void ProtocolGame::sendCreatureVocation(const Creature* creature)
{
	if (!creature || !player || (!isAstraClient && !isFonticakClient)) {
		return;
	}

	const Player* otherPlayer = creature->getPlayer();
	if (!otherPlayer || otherPlayer == player.get()) {
		return;
	}

	if (!canSee(creature)) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0x8B);
	msg.add<uint32_t>(creature->getID());
	msg.addByte(13);
	msg.addByte(static_cast<uint8_t>(otherPlayer->getVocationId()));
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendVisiblePlayerVocations(const Position& centerPos)
{
	if (!player || (!isAstraClient && !isFonticakClient)) {
		return;
	}

	SpectatorVec spectators;
	g_game.map.getSpectators(spectators, centerPos, false, true, clientViewportX, clientViewportX,
	                         clientViewportY, clientViewportY);
	for (const auto& spectator : spectators) {
		if (!spectator || spectator.get() == player.get()) {
			continue;
		}

		if (!spectator->getPlayer() || !player->canSeeCreature(spectator.get())) {
			continue;
		}

		sendCreatureVocation(spectator.get());
	}
}

void ProtocolGame::AddCreatureIcon(NetworkMessage& msg, const Creature* creature)
{
	if (!creature) {
		return;
	}

	std::array<CreatureIcon, 3> icons;
	const size_t count = creature->getIcons(icons, false);
	msg.addByte(static_cast<uint8_t>(count));
	for (size_t i = 0; i < count; ++i) {
		const auto& icon = icons[i];
		msg.addByte(icon.serialize());
		msg.addByte(static_cast<uint8_t>(icon.category));
		msg.add<uint16_t>(icon.count);
	}
}

void ProtocolGame::addCipContainerPage(NetworkMessage& msg, uint8_t cid, uint8_t capacity, uint16_t size, uint16_t first)
{
	if (!cipContainerPagination || cid >= cipPagedContainers.size() || (!capacity && !cipPagedContainers[cid])) {
		return;
	}
	cipPagedContainers[cid] = capacity != 0;
	msg.addByte(0xC8);
	msg.add<uint32_t>(CUSTOMISE_CHARACTER_MAGIC);
	msg.addByte(4);
	msg.add<uint16_t>(6);
	msg.addByte(cid);
	msg.addByte(capacity);
	msg.add<uint16_t>(size);
	msg.add<uint16_t>(first);
}

bool ProtocolGame::refreshCipContainerPage(uint8_t cid)
{
	if (!hasCipContainerPage(cid)) {
		return false;
	}
	const auto* container = player->getContainerByID(cid);
	if (!container || container->capacity() == 0) {
		return false;
	}
	const auto capacity = container->capacity();
	const auto size = std::min<uint32_t>(0xFFFF, container->size());
	const auto last = size > 0 ? ((size - 1) / capacity) * capacity : 0;
	const auto first = static_cast<uint16_t>(std::min<uint32_t>(last, player->getContainerIndex(cid)));
	player->setContainerIndex(cid, first);
	sendContainer(cid, container, containerHasParent(container, player.get()), first);
	return true;
}

void ProtocolGame::sendContainer(uint8_t cid, const Container* container, bool hasParent, uint16_t firstIndex)
{
	NetworkMessage msg;
	msg.addByte(0x6E);

	msg.addByte(cid);

	const bool sendContainerPagination = shouldSendContainerPagination();
	const bool paginateContainer = shouldPaginateContainer(container);
	if (container->getID() == ITEM_BROWSEFIELD) {
		appendItem(msg, ITEM_BAG, 1);
		msg.addString("Browse Field");
	} else {
		appendItem(msg, container);
		msg.addString(container->getName());
	}

	msg.addByte(static_cast<uint8_t>(container->capacity()));

	msg.addByte(hasParent ? 0x01 : 0x00);

	const uint32_t containerSize = container->size();
	if (sendContainerPagination) {
		msg.addByte(0x01); // drag and drop
		msg.addByte(paginateContainer ? 0x01 : 0x00);
		msg.add<uint16_t>(static_cast<uint16_t>(std::min<uint32_t>(0xFFFF, containerSize)));
		msg.add<uint16_t>(firstIndex);
	}

	const uint32_t maxItemsToSend = paginateContainer ? container->capacity() : 0xFF;
	const uint32_t itemCount = firstIndex >= containerSize ? 0 :
	                           std::min<uint32_t>(maxItemsToSend, containerSize - firstIndex);
	msg.addByte(static_cast<uint8_t>(std::min<uint32_t>(0xFF, itemCount)));

	const ItemDeque& itemList = container->getItemList();
	if (itemCount > 0) {
		uint32_t i = 0;
		for (ItemDeque::const_iterator cit = itemList.begin() + firstIndex, end = itemList.end();
		     i < itemCount && cit != end; ++cit, ++i) {
			appendItem(msg, cit->get());
		}
	}
	if (shouldSendDllItemTiers()) {
		const auto count = static_cast<uint8_t>(std::min(itemCount, DLL_CONTAINER_ITEM_LIMIT));
		addDllItemTierHeader(msg, DllItemTierUpdate::OpenContainer, cid, 1 + DLL_TIER_RECORD_SIZE * count);
		msg.addByte(count);
		for (uint8_t index = 0; index < count; ++index) {
			addDllItemTierRecord(msg, itemList[firstIndex + index].get());
		}
	}
	if (canSendCipItemIndicators()) {
		const auto count = static_cast<uint8_t>(std::min(itemCount, DLL_CONTAINER_ITEM_LIMIT));
		addCipItemStateHeader(msg, DllItemTierUpdate::OpenContainer, cid, 1 + CIP_ITEM_STATE_SIZE * count);
		msg.addByte(count);
		for (uint8_t index = 0; index < count; ++index) {
			addCipItemStateRecord(msg, itemList[firstIndex + index].get(), supportsDllMagiciansForge);
		}
	}
	if (!sendContainerPagination && cipContainerPagination) {
		const auto capacity = container->capacity();
		const bool valid = paginateContainer && capacity > 0 && capacity <= DLL_CONTAINER_ITEM_LIMIT;
		addCipContainerPage(msg, cid, valid ? static_cast<uint8_t>(capacity) : 0,
		    valid ? static_cast<uint16_t>(std::min<uint32_t>(containerSize, 0xFFFF)) : 0, valid ? firstIndex : 0);
	}
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendLootContainers()
{
	if (player && supportsDllStash && dllLootWindowRequested &&
	    getBoolean(ConfigManager::QUICK_LOOT_ENABLED)) {
		player->ensureQuickLootStateLoaded();
		auto writeHeader = [](NetworkMessage& message, uint8_t part) {
			message.addByte(DLL_STASH_SERVER_OPCODE);
			message.add<uint16_t>(0xFFFE);
			message.addByte(part);
		};
		NetworkMessage header;
		writeHeader(header, 0);
		header.addByte(player->isPremium());
		header.addByte(player->getQuickLootFallbackToMainContainer());
		header.addByte(player->getQuickLootFilter());
		header.addByte(OBJECTCATEGORY_LAST);
		// This panel displays explicit assignments. The gameplay resolver also
		// returns the Unassigned container for categories with no override.
		const auto& assignments = player->getManagedLootContainers();
		for (uint8_t id = OBJECTCATEGORY_FIRST; id <= OBJECTCATEGORY_LAST; ++id) {
			const auto assignment = assignments.find(static_cast<ObjectCategory_t>(id));
			header.add<uint16_t>(assignment == assignments.end() ? 0 : assignment->second.loot);
			header.add<uint16_t>(assignment == assignments.end() ? 0 : assignment->second.obtain);
		}
		struct Candidate {
			Item* item;
			uint16_t slot;
			uint8_t index;
		};
		std::vector<Candidate> candidates;
		auto consider = [&](Item* item, uint16_t slot, uint8_t index) {
			if (candidates.size() >= 96 || !item || !item->getContainer() ||
			    !item->isPickupable() || item->getTopParent() != player.get()) {
				return;
			}
			if (!item->hasItemUID()) {
				item->setItemUID(Item::generateItemUID());
			}
			candidates.push_back({item, slot, index});
		};
		for (uint16_t slot = CONST_SLOT_FIRST; slot <= CONST_SLOT_LAST; ++slot) {
			consider(player->getInventoryItem(slot), slot, 0);
		}
		for (uint16_t id = 0; id < 16; ++id) {
			Container* parent = player->getContainerByID(static_cast<uint8_t>(id));
			if (!parent || parent->getTopParent() != player.get()) {
				continue;
			}
			const auto offset = player->getContainerIndex(static_cast<uint8_t>(id));
			for (uint16_t i = 0; i + offset < parent->size() && i < 256; ++i) {
				const auto child = parent->getItemByIndex(offset + i);
				consider(child.get(), static_cast<uint16_t>(0x40 | id), static_cast<uint8_t>(i));
			}
		}
		header.addByte(static_cast<uint8_t>(candidates.size()));
		for (const auto& [item, slot, index] : candidates) {
			header.add<uint16_t>(slot);
			header.addByte(index);
			header.add<uint16_t>(item->getClientID());
			header.add<uint64_t>(item->getItemUID());
			header.addString(std::string_view(item->getName()).substr(0, 96));
		}
		writeToOutputBuffer(header);

		for (const auto filter : {QUICKLOOTFILTER_SKIPPEDLOOT, QUICKLOOTFILTER_ACCEPTEDLOOT}) {
			const auto& list = player->getQuickLootList(filter);
			std::vector<uint16_t> ids(list.begin(), list.end());
			std::ranges::sort(ids);
			for (size_t first = 0; first < ids.size(); first += 96) {
				const size_t count = std::min<size_t>(96, ids.size() - first);
				NetworkMessage chunk;
				writeHeader(chunk, 1);
				chunk.addByte(filter);
				chunk.add<uint16_t>(static_cast<uint16_t>(count));
				for (size_t index = first; index < first + count; ++index) {
					const auto itemId = ids[index];
					const auto& type = Item::items[itemId];
					chunk.add<uint16_t>(itemId);
					chunk.add<uint16_t>(type.id);
					chunk.addString(std::string_view(type.name).substr(0, 96));
				}
				writeToOutputBuffer(chunk);
			}
		}
		NetworkMessage end;
		writeHeader(end, 2);
		writeToOutputBuffer(end);
		return;
	}
	if (!player || !shouldSendQuickLootFlags()) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0xC0);

	player->ensureQuickLootStateLoaded();
	msg.addByte(player->getQuickLootFallbackToMainContainer() ? 1 : 0);

	const auto& containers = player->getManagedLootContainers();
	uint8_t lootContainerCount = 0;
	uint8_t obtainContainerCount = 0;
	for (const auto& [category, managedContainer] : containers) {
		if (managedContainer.loot != 0) {
			++lootContainerCount;
		}
		if (managedContainer.obtain != 0) {
			++obtainContainerCount;
		}
	}

	msg.addByte(lootContainerCount);
	for (const auto& [category, managedContainer] : containers) {
		if (managedContainer.loot == 0) {
			continue;
		}

		msg.addByte(static_cast<uint8_t>(category));
		msg.add<uint16_t>(managedContainer.loot);
	}

	// OTC-Fonticak (< 13.32) reads obtain as a second list when extra bytes are present; Astra uses the same layout.
	if (isAstraClient || isFonticakClient) {
		msg.addByte(obtainContainerCount);
		for (const auto& [category, managedContainer] : containers) {
			if (managedContainer.obtain == 0) {
				continue;
			}

			msg.addByte(static_cast<uint8_t>(category));
			msg.add<uint16_t>(managedContainer.obtain);
		}
	}
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendShop(const ShopInfoList& itemList)
{
	NetworkMessage msg;
	msg.addByte(0x7A);

	constexpr size_t maxPayloadBytes =
		NetworkMessage::MAX_BODY_LENGTH > (NetworkMessage::INITIAL_BUFFER_POSITION + 1)
			? (NetworkMessage::MAX_BODY_LENGTH - NetworkMessage::INITIAL_BUFFER_POSITION - 1)
			: 0;

	if (isAstraClient) {
		const size_t maxCount = std::min<size_t>(itemList.size(), std::numeric_limits<uint16_t>::max());
		uint16_t itemsToSend = 0;
		size_t currentBytes = sizeof(uint8_t) + sizeof(uint16_t); // 0x7A opcode + uint16 count

		for (const auto& item : itemList) {
			if (itemsToSend >= maxCount) {
				break;
			}
			const size_t itemBytes = sizeof(uint16_t) + sizeof(uint8_t) + sizeof(uint16_t) + item.realName.size() +
			                         sizeof(uint32_t) + sizeof(uint32_t) + sizeof(uint32_t);
			if (currentBytes + itemBytes > maxPayloadBytes) {
				break;
			}
			currentBytes += itemBytes;
			++itemsToSend;
		}

		msg.add<uint16_t>(itemsToSend);

		size_t written = 0;
		for (auto it = itemList.begin(); it != itemList.end() && written < itemsToSend; ++it, ++written) {
			AddShopItem(msg, *it);
		}
	} else {
		const size_t shopMaxPayloadBytes = std::min<size_t>(maxPayloadBytes, getMaxOutgoingPayloadLength());
		const size_t maxCount = std::min<size_t>(itemList.size(), std::numeric_limits<uint8_t>::max());
		const size_t frameLimit = supportsDllNpcTrade
		    ? std::min<size_t>(shopMaxPayloadBytes, DLL_NATIVE_MAX_BODY_LENGTH)
		    : shopMaxPayloadBytes;
		uint8_t itemsToSend = 0;
		size_t currentBytes = sizeof(uint8_t) + sizeof(uint8_t); // 0x7A opcode + uint8 count

		for (const auto& item : itemList) {
			if (itemsToSend >= maxCount) {
				break;
			}
			const size_t itemBytes = sizeof(uint16_t) + sizeof(uint8_t) + sizeof(uint16_t) + item.realName.size() +
			                         sizeof(uint32_t) + sizeof(uint32_t) + sizeof(uint32_t);
			if (currentBytes + itemBytes > frameLimit) {
				break;
			}
			currentBytes += itemBytes;
			++itemsToSend;
		}

		if (itemsToSend < maxCount) {
			LOG_DEBUG("[ProtocolGame] Shop list truncated by frame budget: sending {} of {} items.", itemsToSend,
			          itemList.size());
		}

		if (supportsDllNpcTrade && player) {
			if (const auto npc = player->shopOwner.lock()) {
				const auto outfit = npc->getCurrentOutfit();
				const uint16_t currency = npc->getMoneyType();
				const ItemType& bag = Item::items[ITEM_BACKPACK];

				NetworkMessage identity;
				identity.addByte(DLL_NPC_TRADE_OPCODE);
				NetworkMessage body;
				body.addByte(1); // version
				body.addByte(1); // merchant description, immediately before 0x7A
				body.addString(npc->getName().substr(0, 120));
				body.add<uint16_t>(outfit.lookType);
				body.add<uint16_t>(outfit.lookTypeEx);
				body.addByte(outfit.lookHead);
				body.addByte(outfit.lookBody);
				body.addByte(outfit.lookLegs);
				body.addByte(outfit.lookFeet);
				body.addByte(outfit.lookAddons);
				body.add<uint16_t>(currency);
				body.add<uint32_t>(bag.weight);
				body.addByte(static_cast<uint8_t>(std::clamp<int>(bag.maxItems, 1, 255)));
				body.addString(currency == 0 ? std::string("gold") : Item::items[currency].name.substr(0, 48));
				body.addByte(itemsToSend);
				uint8_t index = 0;
				for (const auto& offer : itemList) {
					if (index == itemsToSend) {
						break;
					}
					body.addByte(Item::items[offer.itemId].stackable ? 1 : 0);
					++index;
				}
				identity.add<uint16_t>(body.getLength());
				identity.addBytes(reinterpret_cast<const char*>(body.getBuffer() + NetworkMessage::INITIAL_BUFFER_POSITION),
				                  body.getLength());
				writeToOutputBuffer(identity);
			}
		}

		msg.addByte(itemsToSend);

		uint8_t written = 0;
		for (auto it = itemList.begin(); it != itemList.end() && written < itemsToSend; ++it, ++written) {
			AddShopItem(msg, *it);
		}
	}

	writeToOutputBuffer(msg);
}

void ProtocolGame::sendCloseShop()
{
	NetworkMessage msg;
	msg.addByte(0x7C);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendSaleItemList(const std::list<ShopInfo>& shop)
{
	NetworkMessage msg;
	msg.addByte(0x7B);

	auto shopOwnerPtr = player->shopOwner.lock();
	uint16_t moneyType = shopOwnerPtr ? shopOwnerPtr->getMoneyType() : 0;
	uint64_t money = 0;

	if (moneyType == 0) {
		money = player->getMoney();
		if (getBoolean(ConfigManager::NPCS_USING_BANK_MONEY)) {
			money = Money::saturatingAdd(money, player->getBankBalance());
		}
	} else {
		money = player->getItemTypeCount(moneyType);
	}

	if (isOTC) {
		msg.add<uint64_t>(money);
	} else {
		// CIP 8.60 has a fixed 32-bit balance field in this packet.
		msg.add<uint32_t>(static_cast<uint32_t>(std::min<uint64_t>(money, std::numeric_limits<uint32_t>::max())));
	}

	std::unordered_map<uint16_t, uint32_t> saleMap;

	if (shop.size() <= 5) {
		// For very small shops it's not worth it to create the complete map
		for (const ShopInfo& shopInfo : shop) {
			if (shopInfo.sellPrice == 0) {
				continue;
			}

			int8_t subtype = -1;

			const ItemType& itemType = Item::items[shopInfo.itemId];
			if (itemType.hasSubType() && !itemType.stackable) {
				subtype = (shopInfo.subType == 0 ? -1 : shopInfo.subType);
			}

			uint32_t count = player->countInventoryItems(shopInfo.itemId, subtype, false, true);
			if (count > 0) {
				saleMap[shopInfo.itemId] = count;
			}
		}
	} else {
		// Large shop, it's better to get a cached map of all item counts and use it
		// We need a temporary map since the finished map should only contain items
		// available in the shop
		std::unordered_map<uint32_t, uint32_t> tempSaleMap;
		player->countAllInventoryItems(tempSaleMap, true);

		// We must still check manually for the special items that require subtype matches
		// (That is, fluids such as potions etc., actually these items are very few since
		// health potions now use their own ID)
		for (const ShopInfo& shopInfo : shop) {
			if (shopInfo.sellPrice == 0) {
				continue;
			}

			int8_t subtype = -1;

			const ItemType& itemType = Item::items[shopInfo.itemId];
			if (itemType.hasSubType() && !itemType.stackable) {
				subtype = (shopInfo.subType == 0 ? -1 : shopInfo.subType);
			}

			if (subtype != -1) {
				uint32_t count = player->countInventoryItems(shopInfo.itemId, subtype, false, true);

				if (count > 0) {
					saleMap[shopInfo.itemId] = count;
				}
			} else {
				auto findIt = tempSaleMap.find(shopInfo.itemId);
				if (findIt != tempSaleMap.end() && findIt->second > 0) {
					saleMap[shopInfo.itemId] = findIt->second;
				}
			}
		}
	}

	uint8_t itemsToSend = std::min<size_t>(saleMap.size(), std::numeric_limits<uint8_t>::max());
	msg.addByte(itemsToSend);

	uint8_t i = 0;
	for (auto it = saleMap.begin(); i < itemsToSend; ++it, ++i) {
		msg.addItemId(it->first);
		if (isAstraClient || isFonticakClient) {
			const auto amount = static_cast<uint16_t>(
			    std::min<uint32_t>(it->second, std::numeric_limits<uint16_t>::max()));
			msg.add<uint16_t>(amount);
		} else {
			msg.addByte(static_cast<uint8_t>(
			    std::min<uint32_t>(it->second, std::numeric_limits<uint8_t>::max())));
		}
	}

	writeToOutputBuffer(msg);

	if (!supportsDllNpcTrade) {
		return;
	}
	// The legacy goods map collapses fluid variants and includes equipped items.
	// Send the exact sellable inventory separately to clients that opted in.
	struct Goods {
		uint16_t id;
		uint8_t wireSubtype;
		uint32_t count;
	};
	std::vector<Goods> goods;
	goods.reserve(std::min<size_t>(shop.size(), 255));
	size_t inspected = 0;
	for (const auto& offer : shop) {
		if (inspected++ == 255) {
			break;
		}
		const auto stock = saleMap.find(offer.itemId);
		if (offer.sellPrice <= 0 || stock == saleMap.end()) {
			continue;
		}
		const auto& type = Item::items[offer.itemId];
		const bool fluid = type.isSplash() || type.isFluidContainer();
		const int32_t subtype = type.hasSubType() && !type.stackable && offer.subType != 0 ? offer.subType : -1;
		const uint8_t wireSubtype = fluid ? serverFluidToClient(static_cast<uint8_t>(offer.subType)) : 0;
		uint32_t count = stock->second;
		if (type.hasSubType() && !type.stackable) {
			count = player->countInventoryItems(offer.itemId, subtype, true, true);
		} else {
			for (uint32_t slot = CONST_SLOT_FIRST; slot <= CONST_SLOT_LAST; ++slot) {
				const auto* item = player->getInventoryItem(slot);
				if (item && item->getID() == offer.itemId && item->getUpgradeBonus("uf_level") == 0) {
					count -= std::min(count, Item::countByType(item, -1));
				}
			}
		}
		if (count != 0) {
			goods.push_back({type.id, wireSubtype, count});
		}
	}

	NetworkMessage availability;
	availability.addByte(DLL_NPC_TRADE_OPCODE);
	availability.add<uint16_t>(2 + sizeof(uint64_t) + 1 + static_cast<uint16_t>(7 * goods.size()));
	availability.addByte(1); // version
	availability.addByte(2); // protected goods and full currency balance
	availability.add<uint64_t>(money);
	availability.addByte(static_cast<uint8_t>(goods.size()));
	for (const auto& entry : goods) {
		availability.add<uint16_t>(entry.id);
		availability.addByte(entry.wireSubtype);
		availability.add<uint32_t>(entry.count);
	}
	writeToOutputBuffer(availability);
}

void ProtocolGame::sendTradeItemRequest(std::string_view traderName, const Item* item, bool ack)
{
	NetworkMessage msg;

	if (ack) {
		msg.addByte(0x7D);
	} else {
		msg.addByte(0x7E);
	}

	msg.addString(traderName);

	if (const Container* tradeContainer = item->getContainer()) {
		std::list<const Container*> listContainer{tradeContainer};
		std::list<const Item*> itemList{tradeContainer};
		while (!listContainer.empty()) {
			const Container* container = listContainer.front();
			listContainer.pop_front();

			for (const auto& containerItem : container->getItemList()) {
				Container* tmpContainer = containerItem->getContainer();
				if (tmpContainer) {
					listContainer.push_back(tmpContainer);
				}
				itemList.push_back(containerItem.get());
			}
		}

		msg.addByte(itemList.size());
		for (const Item* listItem : itemList) {
			appendItem(msg, listItem);
		}
	} else {
		msg.addByte(0x01);
		appendItem(msg, item);
	}
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendCloseTrade()
{
	NetworkMessage msg;
	msg.addByte(0x7F);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendCloseContainer(uint8_t cid)
{
	NetworkMessage msg;
	msg.addByte(0x6F);
	msg.addByte(cid);
	if (shouldSendDllItemTiers()) {
		addDllItemTierHeader(msg, DllItemTierUpdate::CloseContainer, cid, 0);
	}
	if (canSendCipItemIndicators()) {
		addCipItemStateHeader(msg, DllItemTierUpdate::CloseContainer, cid, 0);
	}
	addCipContainerPage(msg, cid, 0, 0, 0);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendCreatureTurn(const Creature* creature, uint32_t stackpos)
{
	if (stackpos >= MAX_STACKPOS_THINGS || !canSee(creature)) {
		return;
	}

	uint8_t dir = static_cast<uint8_t>(creature->getDirection());
	if (dir > 3) {
		return;
	}

	SmallNetworkMessage<14> msg;
	msg.addByte(0x6B);
	msg.addPosition(creature->getPosition());
	msg.addByte(static_cast<uint8_t>(stackpos));

	msg.add<uint16_t>(0x63);
	msg.add<uint32_t>(creature->getID());
	msg.addByte(dir);
	writeToOutputBuffer(msg.bytes());
}

void ProtocolGame::sendCreatureSay(const Creature* creature, SpeakClasses type, std::string_view text,
                                   const Position* pos /* = nullptr*/)
{
	if (!player || !creature || !player->compareInstance(creature->getInstanceID())) {
		return;
	}

	const std::string& speakerName = creature->getName();
	uint16_t speakerLevel = 0x00;
	if (const Player* speaker = creature->getPlayer()) {
		if (!speaker->isAccessPlayer()) {
			speakerLevel = static_cast<uint16_t>(speaker->getLevel());
		}
	}
	const Position& targetPos = pos ? *pos : creature->getPosition();

	if (speakerName.size() + text.size() <= 280) {
		SmallNetworkMessage<320> msg;
		msg.addByte(0xAA);
		msg.add<uint32_t>(0x00);
		msg.addString(speakerName);
		msg.add<uint16_t>(speakerLevel);
		msg.addByte(type);
		msg.addPosition(targetPos);
		msg.addString(text);
		writeToOutputBuffer(msg.bytes());
		return;
	}

	NetworkMessage msg;
	msg.addByte(0xAA);
	msg.add<uint32_t>(0x00);
	msg.addString(speakerName);
	msg.add<uint16_t>(speakerLevel);
	msg.addByte(type);
	msg.addPosition(targetPos);
	msg.addString(text);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendToChannel(const Creature* creature, SpeakClasses type, std::string_view text, uint16_t channelId)
{
	if (!creature) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0xAA);
	msg.add<uint32_t>(0x00);

	if (type == TALKTYPE_CHANNEL_R2) {
		msg.addString("");
		type = TALKTYPE_CHANNEL_R1;
	} else {
		msg.addString(creature->getName());
		// Add level only for players
		if (const Player* speaker = creature->getPlayer()) {
			if (!speaker->isAccessPlayer()) {
				msg.add<uint16_t>(static_cast<uint16_t>(speaker->getLevel()));
			} else {
				msg.add<uint16_t>(0x00);
			}
		} else {
			msg.add<uint16_t>(0x00);
		}
	}

	msg.addByte(type);
	msg.add<uint16_t>(channelId);
	msg.addString(text);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendPrivateMessage(const Player* speaker, SpeakClasses type, std::string_view text)
{
	if (!speaker) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0xAA);
	static uint32_t statementId = 0;
	msg.add<uint32_t>(++statementId);
	msg.addString(speaker->getName());
	if (!speaker->isAccessPlayer()) {
		msg.add<uint16_t>(static_cast<uint16_t>(speaker->getLevel()));
	} else {
		msg.add<uint16_t>(0x00);
	}
	msg.addByte(type);
	msg.addString(text);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendCancelTarget()
{
	SmallNetworkMessage<5> msg;
	msg.addByte(0xA3);
	msg.add<uint32_t>(0x00);
	writeToOutputBuffer(msg.bytes());
}

void ProtocolGame::sendChangeSpeed(const Creature* creature, uint32_t speed)
{
	// The client drops (or debugs on) updates for creature IDs it no longer knows;
	// the next full creature description carries this state anyway.
	if (!knownCreatureSet.contains(creature->getID())) {
		return;
	}

	SmallNetworkMessage<7> msg;
	msg.addByte(0x8F);
	msg.add<uint32_t>(creature->getID());
	msg.add<uint16_t>(static_cast<uint16_t>(speed));
	writeToOutputBuffer(msg.bytes());
	if (creature == player.get() && lastDllSkillsStats) {
		NetworkMessage dllMsg;
		addDllSkillsStats(dllMsg);
		if (dllMsg.getLength() > 0) {
			writeToOutputBuffer(dllMsg);
		}
	}
}

void ProtocolGame::sendCancelWalk()
{
	SmallNetworkMessage<2> msg;
	msg.addByte(0xB5);
	msg.addByte(player->getDirection());
	writeToOutputBuffer(msg.bytes());
}

void ProtocolGame::sendSkills()
{
	NetworkMessage msg;
	AddPlayerSkills(msg);
	addDllSkillsStats(msg);
	addDllSkillDetails(msg, true);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendPing()
{
	if (clientOperatingSystem == CLIENTOS_CUSTOM_DLL) {
		if (customPingSequence == 0) {
			// Zero is never a live id, so it doubles as the unseeded marker.
			customPingSequence = nextCustomPingSeed();
		}

		customPingSequence = nextCustomPingId(customPingSequence);
		registerCustomPing(customPingSequence, OTSYS_TIME());
		sendCustomClientPing(customPingSequence);
		return;
	}

	SmallNetworkMessage<1> msg;
	msg.addByte(0x1E);
	writeToOutputBuffer(msg.bytes());
}

void ProtocolGame::sendCustomClientPing(uint32_t pingId)
{
	SmallNetworkMessage<5> msg;
	msg.addByte(0x1E);
	msg.add<uint32_t>(pingId);
	writeToOutputBuffer(msg.bytes());
}

uint32_t ProtocolGame::nextCustomPingId(uint32_t current)
{
	++current;
	return current == 0 ? 1 : current;
}

uint32_t ProtocolGame::customPingSeedFromEntropy(uint64_t entropy)
{
	// SplitMix64 finalizer: collision avoidance only, not a security boundary.
	entropy ^= entropy >> 30;
	entropy *= 0xBF58'476D'1CE4'E5B9ULL;
	entropy ^= entropy >> 27;
	entropy *= 0x94D0'49BB'1331'11EBULL;
	entropy ^= entropy >> 31;

	const uint32_t seed = static_cast<uint32_t>(entropy ^ (entropy >> 32));
	return seed == 0 ? 0x1E86'0001 : seed;
}

uint32_t ProtocolGame::nextCustomPingSeed()
{
	// A fresh process nonce prevents a restarted server from replaying the same
	// recent ids that a still-loaded DLL may retain as closed. The odd stride
	// then gives every connection a distinct point in that process-wide cycle.
	static std::atomic<uint32_t> customPingSeedCounter{customPingSeedFromEntropy(customPingProcessEntropy())};
	return customPingSeedCounter.fetch_add(0x9E37'79B9, std::memory_order_relaxed);
}

void ProtocolGame::cleanupCustomPings(int64_t now)
{
	for (CustomPingEntry& entry : customPings) {
		if (entry.id != 0 && now >= entry.stateSince && now - entry.stateSince >= CUSTOM_PING_TTL_MS) {
			entry = {};
		}
	}
}

bool ProtocolGame::registerCustomPing(uint32_t id, int64_t now)
{
	if (id == 0) {
		return false;
	}

	cleanupCustomPings(now);
	for (CustomPingEntry& entry : customPings) {
		if (entry.id == id) {
			entry = {id, now, false};
			return true;
		}
	}

	CustomPingEntry* selected = nullptr;
	for (CustomPingEntry& entry : customPings) {
		if (entry.id == 0) {
			selected = &entry;
			break;
		}
		if (!selected || entry.stateSince < selected->stateSince) {
			selected = &entry;
		}
	}

	*selected = {id, now, false};
	return true;
}

ProtocolGame::CustomPongResult ProtocolGame::receiveCustomPong(uint32_t id, int64_t now)
{
	cleanupCustomPings(now);
	if (id == 0) {
		return CustomPongResult::Unknown;
	}

	for (CustomPingEntry& entry : customPings) {
		if (entry.id != id) {
			continue;
		}
		if (entry.acknowledgementSent) {
			return CustomPongResult::Duplicate;
		}

		entry.acknowledgementSent = true;
		entry.stateSince = now;
		return CustomPongResult::Accepted;
	}
	return CustomPongResult::Unknown;
}

void ProtocolGame::sendDistanceShoot(const Position& from, const Position& to, uint16_t type, Creature* actor)
{
	if (!player || (actor && !player->compareInstance(actor->getInstanceID())) ||
	    (!canSee(from) && !canSee(to))) {
		return;
	}

	SmallNetworkMessage<14> msg;
	msg.addByte(0x85);
	msg.addPosition(from);
	msg.addPosition(to);
	msg.add<uint16_t>(type);
	if (shouldSendEffectSource()) {
		msg.addByte(actor ? (actor == player.get() ? 1 : (actor->getPlayer() ? 2 : 3)) : 0);
	}
	writeToOutputBuffer(msg.bytes());
}

void ProtocolGame::sendMagicEffect(const Position& pos, uint16_t type, Creature* actor)
{
	if (!player || (actor && !player->compareInstance(actor->getInstanceID())) || !canSee(pos)) {
		return;
	}

	Tile* tile = g_game.map.getTile(pos);
	if (!tile || !tile->getGround()) {
		return;
	}

	SmallNetworkMessage<9> msg;
	msg.addByte(0x83);
	msg.addPosition(pos);
	msg.add<uint16_t>(type);
	if (shouldSendEffectSource()) {
		msg.addByte(actor ? (actor == player.get() ? 1 : (actor->getPlayer() ? 2 : 3)) : 0);
	}
	writeToOutputBuffer(msg.bytes());
}

void ProtocolGame::sendAmbientSound(uint32_t ambientId)
{
	if (!isFonticakClient || isAstraClient) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0x47); // OTC-Fonticak location ambience; 0 stops the current ambience.
	msg.add<uint32_t>(ambientId);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendSingleSoundEffect(const Position& pos, uint16_t soundId, uint8_t source)
{
	if (!isFonticakClient || isAstraClient) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0x46); // OTC-Fonticak custom sound opcode
	msg.addPosition(pos);
	msg.addByte(source);
	msg.add<uint16_t>(soundId);
	msg.addByte(0); // no secondary effect
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendDoubleSoundEffect(const Position& pos, uint16_t mainSoundId, uint16_t secondarySoundId, uint8_t source)
{
	if (!isFonticakClient || isAstraClient) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0x46); // OTC-Fonticak custom sound opcode
	msg.addPosition(pos);
	msg.addByte(source);
	msg.add<uint16_t>(mainSoundId);
	msg.addByte(1); // secondary effect follows
	msg.addByte(source);
	msg.add<uint16_t>(secondarySoundId);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendCreatureHealth(const Creature* creature)
{
	// The client drops (or debugs on) updates for creature IDs it no longer knows;
	// the next full creature description carries this state anyway.
	if (!knownCreatureSet.contains(creature->getID())) {
		return;
	}

	SmallNetworkMessage<6> msg;
	msg.addByte(0x8C);
	msg.add<uint32_t>(creature->getID());

	if (creature->isHealthHidden()) {
		msg.addByte(0x00);
	} else {
		msg.addByte(std::ceil(
		    (static_cast<double>(creature->getHealth()) / std::max<int32_t>(creature->getMaxHealth(), 1)) * 100));
	}
	writeToOutputBuffer(msg.bytes());
}

void ProtocolGame::sendFYIBox(std::string_view message)
{
	NetworkMessage msg;
	msg.addByte(0x15);
	msg.addString(message);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendStoreCatalog()
{
	if (!player || !(isOTC || supportsDllStore)) {
		return;
	}
	if (!getBoolean(ConfigManager::GAME_STORE_ENABLED)) {
		sendStoreError("Store is currently unavailable.");
		return;
	}

	const auto catalog = StoreManager::getInstance().catalogSnapshot();
	if (!catalog) {
		sendStoreError("Store is currently unavailable.");
		return;
	}

	const uint32_t coins = static_cast<uint32_t>(std::min<uint64_t>(
		AccountCoins::get(player->getAccount()), UINT32_MAX));

	struct FilteredOffer {
		const StoreOffer* offer;
		uint16_t displayId;
		uint32_t price;
		uint32_t basePrice;
		StoreHighlightState state;
		uint32_t validUntilTimestamp;
	};
	struct FilteredCategory {
		const StoreCategory* category;
		std::vector<FilteredOffer> offers;
	};

	const bool isAstra = isAstraClient;
	const bool taskBoardStoreClient = isAstra || isFonticakClient;
	const bool sendHighlights = supportsGameStoreHighlights || supportsDllStore;
	const bool sendBasePrice = supportsAstraStoreBasePrice || supportsDllStore;
	const size_t chunkTarget = supportsDllStore ? DLL_NATIVE_MAX_BODY_LENGTH : StoreProtocol::CatalogChunkTargetSize;
	const size_t maximumChunk = supportsDllStore ? DLL_NATIVE_MAX_BODY_LENGTH :
	                                              static_cast<size_t>(NetworkMessage::MAX_PROTOCOL_BODY_LENGTH);
	const auto nowSeconds = std::chrono::duration_cast<std::chrono::seconds>(
	    std::chrono::system_clock::now().time_since_epoch()).count();
	const uint32_t nowTimestamp = static_cast<uint32_t>(std::clamp<int64_t>(
	    nowSeconds, int64_t{0}, static_cast<int64_t>(std::numeric_limits<uint32_t>::max())));
	const auto dailyOffers = StoreManager::getInstance().dailyOffersSnapshot(nowTimestamp);
	const bool taskEnabled = ConfigManager::getBoolean(ConfigManager::TASK_HUNTING_SYSTEM_ENABLED);
	const bool bountyEnabled = taskEnabled && ConfigManager::getBoolean(ConfigManager::BOUNTY_TASKS_ENABLED);
	const bool weeklyEnabled = taskEnabled && ConfigManager::getBoolean(ConfigManager::WEEKLY_TASKS_ENABLED);
	const bool battlePassEnabled = ConfigManager::getBoolean(ConfigManager::BATTLEPASS_SYSTEM_ENABLED) && isAstra;
	const bool hirelingEnabled = ConfigManager::getBoolean(ConfigManager::HIRELING_SYSTEM_ENABLED) &&
	                             ConfigManager::getBoolean(ConfigManager::ASTRA_HIRELING_PROTOCOL_ENABLED) && isAstra;

	StoreCategory recentCategory;
	recentCategory.name = "Recently Added";
	recentCategory.icon = "store_services";
	recentCategory.description = "Novidades da Store.";
	recentCategory.state = StoreHighlightState::New;
	std::vector<FilteredCategory> visibleCategories;
	std::unordered_map<std::string, StoreHighlightState> automaticCategoryStates;
	const auto includeCategoryState = [&automaticCategoryStates](std::string_view categoryName,
	                                                           StoreHighlightState state) {
		if (state != StoreHighlightState::Sale && state != StoreHighlightState::Timed) {
			return;
		}
		auto& current = automaticCategoryStates[std::string(categoryName)];
		if (current == StoreHighlightState::None || state == StoreHighlightState::Sale) {
			current = state;
		}
	};

	for (const auto& cat : catalog->categories()) {
		FilteredCategory fcat{&cat, {}};

		for (const auto& offer : cat.offers) {
			bool visible = true;
			switch (offer.type) {
				case StoreOfferType::BountyKillBoost:
					visible = taskBoardStoreClient && bountyEnabled;
					break;
				case StoreOfferType::WeeklyKillBoost:
				case StoreOfferType::WeeklyReducedItems:
				case StoreOfferType::WeeklyTaskExpansion:
					visible = taskBoardStoreClient && weeklyEnabled;
					break;
				case StoreOfferType::BattlePass:
					visible = battlePassEnabled;
					break;
				case StoreOfferType::Hireling:
				case StoreOfferType::HirelingSkill:
				case StoreOfferType::HirelingOutfit:
					visible = hirelingEnabled;
					break;
				default:
					break;
			}

			if (visible) {
				uint16_t displayId = offer.displayId;
				if (offer.type == StoreOfferType::Outfit && player->getSex() == PLAYERSEX_FEMALE && offer.femaleValue > 0) {
					displayId = static_cast<uint16_t>(offer.femaleValue);
				}
				const StoreDailyOffer* dailyOffer = dailyOffers.find(offer.id);
				fcat.offers.push_back({
				    &offer,
				    displayId,
				    dailyOffer ? dailyOffer->price : offer.price,
				    offer.price,
				    dailyOffer ? dailyOffer->state : offer.state,
				    dailyOffer ? dailyOffer->validUntilTimestamp : offer.saleValidUntilTimestamp,
				});
				if (dailyOffer) {
					includeCategoryState(cat.name, dailyOffer->state);
				}
			}
		}

		const bool isRestrictedCategory = !cat.offers.empty() && std::all_of(
		    cat.offers.begin(), cat.offers.end(), [](const StoreOffer& offer) {
			    return isHirelingOfferType(offer.type) ||
			           isTaskBoardOfferType(offer.type) ||
			           offer.type == StoreOfferType::BattlePass;
		    });

		if (!fcat.offers.empty() || !isRestrictedCategory) {
			visibleCategories.push_back(std::move(fcat));
		}
	}
	FilteredCategory recentOffers{&recentCategory, {}};
	for (const auto& category : visibleCategories) {
		for (const auto& offer : category.offers) {
			if (offer.state == StoreHighlightState::New) {
				recentOffers.offers.push_back(offer);
			}
		}
	}
	if (!recentOffers.offers.empty()) {
		visibleCategories.insert(visibleCategories.begin(), std::move(recentOffers));
	}

	// Bubble automatic highlights to parent category buttons without changing
	// the catalog itself. This keeps the category tree useful for Daily Offers.
	for (std::size_t pass = 0; pass < visibleCategories.size(); ++pass) {
		bool changed = false;
		for (const auto& fcat : visibleCategories) {
			const auto stateIt = automaticCategoryStates.find(fcat.category->name);
			if (stateIt == automaticCategoryStates.end() || fcat.category->parent.empty()) {
				continue;
			}
			const auto previous = automaticCategoryStates[fcat.category->parent];
			includeCategoryState(fcat.category->parent, stateIt->second);
			changed = changed || previous != automaticCategoryStates[fcat.category->parent];
		}
		if (!changed) {
			break;
		}
	}

	const auto banners = catalog->banners();
	if (visibleCategories.size() > std::numeric_limits<uint16_t>::max() ||
	    banners.size() > std::numeric_limits<uint8_t>::max()) {
		LOG_ERROR("[StoreCatalog] Catalog category or banner count exceeds the wire format.");
		sendStoreError("Store catalog contains too many categories or banners.");
		return;
	}

	const auto encodedStoreStringLength = [](std::string_view value) -> std::optional<size_t> {
		if (!simdutf::validate_utf8(value.data(), value.size())) {
			return std::nullopt;
		}
		const size_t latin1Length = simdutf::latin1_length_from_utf8(value.data(), value.size());
		if (latin1Length > NetworkMessage::MAX_STRING_LENGTH) {
			return std::nullopt;
		}
		if (value.empty()) {
			return 0;
		}
		std::string converted(latin1Length, '\0');
		if (simdutf::convert_utf8_to_latin1(value.data(), value.size(), converted.data()) != latin1Length) {
			return std::nullopt;
		}
		return latin1Length;
	};
	const bool usesEmptyStringFallback = std::any_of(
	    visibleCategories.begin(), visibleCategories.end(), [&](const FilteredCategory& fcat) {
		    if (!encodedStoreStringLength(fcat.category->name) || !encodedStoreStringLength(fcat.category->icon) ||
		        !encodedStoreStringLength(fcat.category->parent) ||
		        !encodedStoreStringLength(fcat.category->description)) {
			    return true;
		    }
		    return std::any_of(fcat.offers.begin(), fcat.offers.end(), [&](const FilteredOffer& fo) {
			    return !encodedStoreStringLength(fo.offer->name) || !encodedStoreStringLength(fo.offer->icon) ||
			           !encodedStoreStringLength(fo.offer->description) ||
			           !encodedStoreStringLength(storeOfferTypeToString(fo.offer->type));
		    });
	    }) ||
	    std::any_of(banners.begin(), banners.end(),
	                [&](const auto& banner) { return !encodedStoreStringLength(banner.image); });
	if (usesEmptyStringFallback) {
		LOG_WARN("[StoreCatalog] One or more text fields cannot be encoded and will be sent empty.");
	}

	const auto stringWireSize = [&](std::string_view value) {
		return sizeof(uint16_t) + encodedStoreStringLength(value).value_or(0);
	};
	const auto categoryHeaderWireSize = [&](const FilteredCategory& fcat) {
		return stringWireSize(fcat.category->name) + stringWireSize(fcat.category->icon) +
		       stringWireSize(fcat.category->parent) + stringWireSize(fcat.category->description) +
		       (sendHighlights ? sizeof(uint8_t) : 0) + sizeof(uint16_t);
	};
	const auto offerWireSize = [&](const FilteredOffer& fo) {
		size_t size = sizeof(uint32_t) + stringWireSize(fo.offer->name) + stringWireSize(fo.offer->icon) +
		              sizeof(uint32_t) + (sendBasePrice ? sizeof(uint32_t) : 0) + sizeof(uint16_t) * 2 +
		              stringWireSize(fo.offer->description) + stringWireSize(storeOfferTypeToString(fo.offer->type));
		if (sendHighlights) {
			const auto state = StoreProtocol::effectiveHighlightState(fo.state, fo.validUntilTimestamp, nowTimestamp);
			size += sizeof(uint8_t);
			if (storeHighlightHasExpiration(state)) {
				size += sizeof(uint32_t);
			}
		}
		return size;
	};
	const auto bannersWireSize = [&]() {
		size_t size = sizeof(uint8_t) + sizeof(uint8_t);
		for (const auto& banner : banners) {
			size += stringWireSize(banner.image) + sizeof(uint8_t) + sizeof(uint32_t);
		}
		return size;
	};

	const auto addCategoryPart = [&](NetworkMessage& msg, const FilteredCategory& fcat, size_t firstOffer,
	                                 size_t offerCount) {
		msg.addString(fcat.category->name);
		msg.addString(fcat.category->icon);
		msg.addString(fcat.category->parent);
		msg.addString(fcat.category->description);
		StoreHighlightState categoryState = fcat.category->state;
		if (const auto stateIt = automaticCategoryStates.find(fcat.category->name);
		    stateIt != automaticCategoryStates.end()) {
			categoryState = stateIt->second;
		}
		StoreProtocol::addCategoryHighlight(msg, sendHighlights, categoryState);
		msg.add<uint16_t>(static_cast<uint16_t>(offerCount));

		for (size_t offerIndex = firstOffer; offerIndex < firstOffer + offerCount; ++offerIndex) {
			const auto& fo = fcat.offers[offerIndex];
			msg.add<uint32_t>(fo.offer->id);
			msg.addString(fo.offer->name);
			msg.addString(fo.offer->icon);
			// The negotiated Astra layout carries both values so the client
			// never has to reconstruct the original price from a percentage.
			StoreProtocol::addOfferPrices(msg, sendBasePrice, fo.price, fo.basePrice);
			msg.add<uint16_t>(fo.displayId);
			msg.add<uint16_t>(fo.offer->count);
			msg.addString(fo.offer->description);
			msg.addString(storeOfferTypeToString(fo.offer->type));
			StoreProtocol::addOfferHighlight(msg, sendHighlights, fo.state, fo.validUntilTimestamp, nowTimestamp);
		}
	};

	const auto addBanners = [&](NetworkMessage& msg) {
		msg.addByte(static_cast<uint8_t>(banners.size()));
		for (const auto& banner : banners) {
			msg.addString(banner.image);
			msg.addByte(banner.action);
			msg.add<uint32_t>(banner.target);
		}
		msg.addByte(catalog->bannerDelay());
	};

	constexpr size_t legacyHeaderSize = sizeof(uint8_t) * 2 + sizeof(uint32_t) + sizeof(uint16_t);
	size_t estimatedLegacySize = legacyHeaderSize + bannersWireSize();
	size_t visibleOfferCount = 0;
	for (const auto& fcat : visibleCategories) {
		estimatedLegacySize += categoryHeaderWireSize(fcat);
		for (const auto& fo : fcat.offers) {
			estimatedLegacySize += offerWireSize(fo);
			++visibleOfferCount;
		}
	}

	// The DLL distinguishes the extended layout by the CatalogChunk response type.
	if (!supportsDllStore && StoreProtocol::shouldUseLegacyCatalog(estimatedLegacySize, supportsAstraStoreCatalogChunks)) {
		NetworkMessage msg;
		msg.addByte(StoreProtocol::ServerOpcode);
		msg.addByte(static_cast<uint8_t>(StoreProtocol::ResponseType::Catalog));
		msg.add<uint32_t>(coins);
		msg.add<uint16_t>(static_cast<uint16_t>(visibleCategories.size()));
		for (const auto& fcat : visibleCategories) {
			addCategoryPart(msg, fcat, 0, fcat.offers.size());
		}
		addBanners(msg);
		writeToOutputBuffer(msg);
		return;
	}
	if (!supportsAstraStoreCatalogChunks && !supportsDllStore) {
		LOG_WARN(
		    fmt::format("[StoreCatalog] Refusing to send an estimated {}-byte catalog to a client "
		                "without negotiated catalog chunk support.",
		                estimatedLegacySize));
		sendStoreError("This Store catalog requires an updated AstraClient.");
		return;
	}

	struct CategoryPart
	{
		const FilteredCategory* category = nullptr;
		size_t firstOffer = 0;
		size_t offerCount = 0;
	};
	struct CatalogChunk
	{
		std::vector<CategoryPart> parts;
		size_t estimatedSize = 0;
	};

	constexpr size_t chunkHeaderSize = sizeof(uint8_t) * 3 + sizeof(uint32_t) + sizeof(uint16_t) * 2;
	std::vector<CatalogChunk> chunks(1, CatalogChunk{{}, chunkHeaderSize});
	for (const auto& fcat : visibleCategories) {
		const size_t categorySize = categoryHeaderWireSize(fcat);
		if (fcat.offers.empty()) {
			if (!chunks.back().parts.empty() &&
			    chunks.back().estimatedSize + categorySize > chunkTarget) {
				chunks.push_back(CatalogChunk{{}, chunkHeaderSize});
			}
			chunks.back().parts.push_back(CategoryPart{&fcat, 0, 0});
			chunks.back().estimatedSize += categorySize;
			continue;
		}

		size_t offerIndex = 0;
		while (offerIndex < fcat.offers.size()) {
			const size_t firstOfferSize = offerWireSize(fcat.offers[offerIndex]);
			if (!chunks.back().parts.empty() &&
			    chunks.back().estimatedSize + categorySize + firstOfferSize > chunkTarget) {
				chunks.push_back(CatalogChunk{{}, chunkHeaderSize});
			}

			CategoryPart part{&fcat, offerIndex, 0};
			chunks.back().estimatedSize += categorySize;
			while (offerIndex < fcat.offers.size()) {
				const size_t size = offerWireSize(fcat.offers[offerIndex]);
				if (part.offerCount > 0 && chunks.back().estimatedSize + size > chunkTarget) {
					break;
				}
				chunks.back().estimatedSize += size;
				++part.offerCount;
				++offerIndex;
			}
			chunks.back().parts.push_back(part);
			if (offerIndex < fcat.offers.size()) {
				chunks.push_back(CatalogChunk{{}, chunkHeaderSize});
			}
		}
	}

	if (chunks.back().estimatedSize + bannersWireSize() > chunkTarget) {
		chunks.push_back(CatalogChunk{{}, chunkHeaderSize});
	}
	chunks.back().estimatedSize += bannersWireSize();

	if (std::any_of(chunks.begin(), chunks.end(), [maximumChunk](const CatalogChunk& chunk) {
		    return chunk.estimatedSize > maximumChunk;
	    })) {
		LOG_ERROR(fmt::format("[StoreCatalog] A catalog chunk exceeds the protocol limit ({} bytes).",
		                      static_cast<size_t>(NetworkMessage::MAX_PROTOCOL_BODY_LENGTH)));
		sendStoreError("Store catalog contains an entry that is too large.");
		return;
	}

	for (size_t chunkIndex = 0; chunkIndex < chunks.size(); ++chunkIndex) {
		const bool first = chunkIndex == 0;
		const bool last = chunkIndex + 1 == chunks.size();
		NetworkMessage msg;
		StoreProtocol::addCatalogChunkHeader(
		    msg, (first ? StoreProtocol::CatalogChunkStart : 0) | (last ? StoreProtocol::CatalogChunkEnd : 0), coins,
		    static_cast<uint16_t>(visibleCategories.size()), static_cast<uint16_t>(chunks[chunkIndex].parts.size()));
		for (const auto& part : chunks[chunkIndex].parts) {
			addCategoryPart(msg, *part.category, part.firstOffer, part.offerCount);
		}
		if (last) {
			addBanners(msg);
		}
		writeToOutputBuffer(msg);
	}

	LOG_DEBUG(fmt::format("[StoreCatalog] Sent {} offers in {} chunks (estimated {} bytes).", visibleOfferCount,
	                      chunks.size(), estimatedLegacySize));
}

void ProtocolGame::sendStoreError(std::string_view message)
{
	if (!isOTC && !supportsDllStore) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(StoreProtocol::ServerOpcode);
	msg.addByte(static_cast<uint8_t>(StoreProtocol::ResponseType::Error));
	msg.addString(message);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendStorePurchaseSuccess(uint32_t offerId, std::string_view message, uint32_t newBalance)
{
	if (!isOTC && !supportsDllStore) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(StoreProtocol::ServerOpcode);
	msg.addByte(static_cast<uint8_t>(StoreProtocol::ResponseType::Success));
	msg.add<uint32_t>(offerId);
	msg.addString(message);
	msg.add<uint32_t>(newBalance);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendStoreHistory()
{
	if (!player || !(isOTC || supportsDllStore)) {
		return;
	}
	if (!getBoolean(ConfigManager::GAME_STORE_ENABLED)) {
		sendStoreError("Store is currently unavailable.");
		return;
	}

	const auto history = StoreRepository::getInstance().loadHistory(player->getAccount(), 100);

	NetworkMessage msg;
	msg.addByte(StoreProtocol::ServerOpcode);
	msg.addByte(static_cast<uint8_t>(StoreProtocol::ResponseType::History));
	msg.add<uint16_t>(static_cast<uint16_t>(history.size()));

	for (const auto& entry : history) {
		msg.addString(entry.date);
		const uint64_t magnitude = (entry.price < 0) ? (0ULL - static_cast<uint64_t>(entry.price)) : static_cast<uint64_t>(entry.price);
		const uint32_t wirePrice = static_cast<uint32_t>(std::min<uint64_t>(magnitude, std::numeric_limits<uint32_t>::max()));
		msg.add<uint32_t>(wirePrice);
		msg.addByte(entry.price >= 0 ? 1 : 0);
		msg.addByte(entry.costSecond == 1 ? 1 : 0);
		msg.addString(entry.title);
		msg.add<uint16_t>(static_cast<uint16_t>(std::max<int32_t>(entry.count, 0)));
	}

	writeToOutputBuffer(msg);
}

// tile
void ProtocolGame::sendMapDescription(const Position& pos)
{
	if (clientViewportX > 8) {
		// A complete extended map can exceed the 16-bit transport frame. Start
		// with a valid empty map, then stream independent native tile updates.
		// No opcode is split across frames and the negotiated range is unchanged.
		const Position center = spyActive_ ? spyViewportPos_ : player->getPosition();
		const int first = pos.z > 7 ? pos.z - 2 : 7;
		const int last = pos.z > 7 ? std::min<int>(MAP_MAX_LAYERS - 1, pos.z + 2) : 0;
		const int step = pos.z > 7 ? 1 : -1;
		const int width = clientViewportX * 2 + 2;
		const int height = clientViewportY * 2 + 2;
		NetworkMessage chunk;
		chunk.addByte(0x64);
		chunk.addPosition(center);
		int remaining = width * height * (std::abs(first - last) + 1);
		while (remaining > 0) {
			const int count = std::min(remaining, 256);
			chunk.addByte(static_cast<uint8_t>(count - 1));
			chunk.addByte(0xFF);
			remaining -= count;
		}
		writeToOutputBuffer(chunk);
		chunk.reset();
		NetworkMessage tileMessage;
		for (int floor = first; floor != last + step; floor += step) {
			const int offset = pos.z - floor;
			for (int x = 0; x < width; ++x) {
				for (int y = 0; y < height; ++y) {
					const Position tilePos(pos.x - clientViewportX + x + offset,
					                       pos.y - clientViewportY + y + offset, floor);
					const Tile* tile = g_game.map.getTile(tilePos);
					if (!tile) continue;
					tileMessage.reset();
					tileMessage.addByte(0x69);
					tileMessage.addPosition(tilePos);
					GetTileDescription(tile, tileMessage);
					tileMessage.addByte(0);
					tileMessage.addByte(0xFF);
					if (chunk.getLength() + tileMessage.getLength() > 24000) {
						writeToOutputBuffer(chunk);
						chunk.reset();
					}
					chunk.addBytes(reinterpret_cast<const char*>(tileMessage.getBuffer() + NetworkMessage::INITIAL_BUFFER_POSITION), tileMessage.getLength());
				}
			}
		}
		if (chunk.getLength()) writeToOutputBuffer(chunk);
		sendVisiblePlayerVocations(pos);
		sendVisibleEchoRaidVisuals(pos);
		return;
	}
	NetworkMessage msg;
	msg.addByte(0x64);
	msg.addPosition(spyActive_ ? spyViewportPos_ : player->getPosition());
	GetMapDescription(pos.x - clientViewportX, pos.y - clientViewportY, pos.z,
	                  (clientViewportX * 2) + 2, (clientViewportY * 2) + 2, msg);
	writeToOutputBuffer(msg);
	sendVisiblePlayerVocations(pos);
	sendVisibleEchoRaidVisuals(pos);
}

void ProtocolGame::removeInstanceView(uint32_t nextInstanceId)
{
	if (!player || player->getInstanceID() == nextInstanceId) {
		return;
	}

	instanceViewRevision.fetch_add(1, std::memory_order_release);

	// The same-position map description is not a new login. Remove old tile
	// memberships (highest stack index first) and retain the 0x61/0x62 cache.
	std::vector<std::pair<Position, int32_t>> removals;
	for (const uint32_t id : knownCreatureSet) {
		if (id == player->getID()) {
			continue;
		}
		const auto creature = g_game.getCreatureByIDShared(id);
		if (!creature || !canSee(creature.get())) {
			continue;
		}
		if (const Tile* tile = creature->getTile()) {
			const int32_t stack = tile->getClientIndexOfCreature(player.get(), creature.get());
			if (stack >= 0 && stack < MAX_STACKPOS_THINGS) {
				removals.emplace_back(tile->getPosition(), stack);
			}
		}
	}
	std::sort(removals.begin(), removals.end(), [](const auto& a, const auto& b) {
		return a.first == b.first ? a.second > b.second : a.first < b.first;
	});

	if (supportsDllCreatureVisuals) {
		cipBattleTraits.clear();
		NetworkMessage frame;
		frame.addByte(DLL_CREATURE_VISUAL_OPCODE);
		frame.add<uint16_t>(12);
		frame.addByte(1); // CVI1 version
		frame.addByte(4); // instance view reset, before new tile snapshots
		frame.add<uint32_t>(player->getInstanceID());
		frame.add<uint32_t>(nextInstanceId);
		frame.add<uint16_t>(static_cast<uint16_t>(removals.size()));
		writeToOutputBuffer(frame);
	}

	NetworkMessage msg;
	for (const auto& [pos, stack] : removals) {
		RemoveTileThing(msg, pos, static_cast<uint32_t>(stack));
	}
	if (msg.getLength()) {
		writeToOutputBuffer(msg);
	}
	LOG_DEBUG("Instance view {} -> {}: {} creature removals, {} known IDs retained",
	          player->getInstanceID(), nextInstanceId, removals.size(), knownCreatureSet.size());
}

void ProtocolGame::refreshWorldView()
{
	sendMapDescription(player->getPosition());
	sendZoneWeather(player->getPosition(), true);
}

void ProtocolGame::sendZoneWeather(const Position& position, bool force)
{
	const bool weatherEnabled = zoneWeatherFeatureEnabled || supportsDllZoneWeather;
	if (!player || !supportsNativeZoneWeather() || !weatherEnabled) {
		return;
	}

	WeatherState state = ZoneWeather::getState(position);
	if (state.type > WeatherType::Sand) {
		state = {};
	}
	state.intensity = std::min<uint8_t>(state.intensity, 100);
	if (state.type == WeatherType::None) {
		state.intensity = 0;
		state.windX = 0;
		state.windY = 0;
	}

	// Reuse the outgoing transition only for unmapped areas without an explicit transition.
	if (state.type == WeatherType::None && state.transitionMs == 0 && lastZoneWeather) {
		state.transitionMs = lastZoneWeather->transitionMs;
	}

	const bool sameClientPayload = lastZoneWeather &&
	                               lastZoneWeather->type == state.type &&
	                               lastZoneWeather->intensity == state.intensity &&
	                               lastZoneWeather->windX == state.windX &&
	                               lastZoneWeather->windY == state.windY &&
	                               lastZoneWeather->transitionMs == state.transitionMs;
	if (!force && sameClientPayload) {
		return;
	}
	lastZoneWeather = state;

	NetworkMessage msg;
	msg.addByte(ZONE_WEATHER_OPCODE);
	if (clientOperatingSystem == CLIENTOS_CUSTOM_DLL) {
		for (const uint8_t value : DLL_WEATHER_SERVER_MAGIC) {
			msg.addByte(value);
		}
		msg.addByte(DLL_WEATHER_PROTOCOL_VERSION);
		msg.add<uint32_t>(DLL_WEATHER_BUILD_ID);
		msg.add<uint32_t>(dllWeatherSequence);
	} else {
		msg.addByte(ZONE_WEATHER_PACKET_VERSION);
	}
	msg.addByte(static_cast<uint8_t>(state.type));
	msg.addByte(state.intensity);
	msg.addByte(static_cast<uint8_t>(state.windX));
	msg.addByte(static_cast<uint8_t>(state.windY));
	msg.add<uint16_t>(state.transitionMs);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendAddTileItem(const Position& pos, uint32_t stackpos, const Item* item)
{
	if (stackpos >= MAX_STACKPOS_THINGS || !canSee(pos)) {
		return;
	}

	if (!InstanceUtils::canSeeItemInInstance(player->getInstanceID(), item)) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0x6A);
	msg.addPosition(pos);
	msg.addByte(static_cast<uint8_t>(stackpos));
	appendItem(msg, item);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendUpdateTileItem(const Position& pos, uint32_t stackpos, const Item* item)
{
	if (stackpos >= MAX_STACKPOS_THINGS || !canSee(pos)) {
		return;
	}

	if (!InstanceUtils::canSeeItemInInstance(player->getInstanceID(), item)) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0x6B);
	msg.addPosition(pos);
	msg.addByte(static_cast<uint8_t>(stackpos));
	appendItem(msg, item);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendRemoveTileThing(const Position& pos, uint32_t stackpos)
{
	if (!canSee(pos)) {
		return;
	}
	if (stackpos >= MAX_STACKPOS_THINGS) {
		if (stackpos != std::numeric_limits<uint32_t>::max()) {
			// Removal callers have already changed the tile. An old overflow
			// index cannot identify a client thing; replace the post-change tile.
			sendUpdateTile(g_game.map.getTile(pos), pos);
		}
		return;
	}

	SmallNetworkMessage<7> msg;
	msg.addByte(0x6C);
	msg.addPosition(pos);
	msg.addByte(static_cast<uint8_t>(stackpos));
	writeToOutputBuffer(msg.bytes());
}

void ProtocolGame::sendUpdateTileCreature(const Position& pos, uint32_t stackpos, const Creature* creature)
{
	if (stackpos >= MAX_STACKPOS_THINGS || !canSee(pos)) {
		return;
	}

	if (creature != player.get() && !player->canSeeCreature(creature)) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0x6B);
	msg.addPosition(pos);
	msg.addByte(static_cast<uint8_t>(stackpos));

	auto [known, removedKnown] = isKnownCreature(creature->getID());
	AddCreature(msg, creature, known, removedKnown);

	writeToOutputBuffer(msg);
}

void ProtocolGame::sendUpdateTile(const Tile* tile, const Position& pos)
{
	if (!canSee(pos)) {
		return;
	}

	// Reuse a dispatcher-thread scratch buffer instead of zero-initializing 64 KiB
	// on the stack for every spectator tile update in dense crowds.
	static thread_local NetworkMessage msg;
	msg.reset();
	msg.addByte(0x69);
	msg.addPosition(pos);

	if (tile) {
		GetTileDescription(tile, msg);
		msg.addByte(0x00);
		msg.addByte(0xFF);
	} else {
		msg.addByte(0x01);
		msg.addByte(0xFF);
	}

	writeToOutputBuffer(msg);
}

void ProtocolGame::sendFightModes()
{
	NetworkMessage msg;
	msg.addByte(0xA7);
	msg.addByte(player->fightMode);
	msg.addByte(player->chaseMode);
	msg.addByte(player->secureMode);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendAddCreature(const Creature* creature, const Position& pos, int32_t stackpos,
                                   MagicEffectClasses magicEffect /*= CONST_ME_NONE*/)
{
	if (!canSee(pos)) {
		return;
	}

	if (creature != player.get() && !player->canSeeCreature(creature)) {
		return;
	}

	if (creature != player.get()) {
		if (stackpos != -1 && stackpos < MAX_STACKPOS_THINGS) {
			NetworkMessage msg;
			msg.addByte(0x6A);
			msg.addPosition(pos);
			msg.addByte(static_cast<uint8_t>(stackpos));

			auto [known, removedKnown] = isKnownCreature(creature->getID());
			AddCreature(msg, creature, known, removedKnown);
			writeToOutputBuffer(msg);
			sendCreatureSquare(creature, player->getCreatureSquare(creature));
			sendCreatureVocation(creature);
			sendCreatureEchoRaidVisual(creature, true);
		}

		if (magicEffect != CONST_ME_NONE) {
			sendMagicEffect(pos, magicEffect);
		}
		return;
	}

	NetworkMessage msg;
	msg.addByte(0x0A);

	// A self-entry starts a new Skills snapshot, even when reusing this protocol.
	lastDllSkillsStats.reset();
	lastDllSkillDetails.reset();
	msg.add<uint32_t>(player->getID());
	msg.add<uint16_t>(0x32); // beat duration (50)

	// can report bugs?
	if (player->getAccountType() >= ACCOUNT_TYPE_TUTOR) {
		msg.addByte(0x01);
	} else {
		msg.addByte(0x00);
	}

	writeToOutputBuffer(msg);

	sendMapDescription(pos);
	for (const auto& visiblePlayer : g_game.getPlayers()) {
		if (visiblePlayer->getInstanceID() == player->getInstanceID() && canSee(visiblePlayer->getPosition()) &&
		    player->canSeeCreature(visiblePlayer.get())) {
			sendCreatureSquare(visiblePlayer.get(), player->getCreatureSquare(visiblePlayer.get()));
		}
	}
	sendZoneWeather(pos, true);

	if (magicEffect != CONST_ME_NONE) {
		sendMagicEffect(pos, magicEffect);
	}

	for (int i = CONST_SLOT_FIRST; i <= CONST_SLOT_LAST; ++i) {
		sendInventoryItem(static_cast<slots_t>(i), player->getInventoryItem(static_cast<slots_t>(i)));
	}

	if (isOTC) {
		sendInventoryItem(CONST_SLOT_STORE_INBOX, player->getStoreInbox());
	}

	sendPlayerInventory();
	sendCipCooldownSnapshot();
	queueCipStanceSync(true);
	player->sendStanceProtocol();

	sendStats();
	sendSkills();

	if (isAstraClient || isFonticakClient) {
		sendBasicData();
	}

	lastCipMonkData.reset();
	lastCipMonkVirtue.reset();
	if (supportsDllCreatureVisuals || ((isAstraClient || isFonticakClient) && player->isMonk())) {
		player->sendMonkData();
	}

	if (isAstraClient || isFonticakClient) {
		sendBlessStatus();
	}

	sendWorldLight(g_game.getWorldLightInfo());
	sendCreatureLight(creature);

	const std::forward_list<VIPEntry>& vipEntries = IOLoginData::getVIPEntries(player->getAccount());
	for (const VIPEntry& entry : vipEntries) {
		auto vipPlayer = g_game.getPlayerByGUID(entry.guid);

		sendVIP(entry.guid, entry.name,
		        static_cast<VipStatus_t>((vipPlayer && (!vipPlayer->isInGhostMode() || player->isAccessPlayer()))));
	}

	player->sendIcons();
	if (supportsCustomiseCharacter && !isSpectator && !player->isAccountManager()) {
		NetworkMessage capabilities;
		addCustomiseCapabilities(capabilities, *player);
		writeToOutputBuffer(capabilities);
		sendDllBlessingState();
	}
}

void ProtocolGame::sendMoveCreature(const Creature* creature, const Position& newPos, int32_t newStackPos,
                                    const Position& oldPos, int32_t oldStackPos, bool teleport)
{
	if (traceMovementFor(player.get())) {
		LOG_INFO("[NetworkWalkTrace] ms={} viewer={} creature={} old=({},{},{}) stack={} new=({},{},{}) stack={} teleport={}",
		         OTSYS_TIME(), player->getID(), creature->getID(), oldPos.x, oldPos.y, oldPos.z, oldStackPos,
		         newPos.x, newPos.y, newPos.z, newStackPos, teleport);
	}
	if (spyActive_ && creature->getID() == spyTargetCreatureId_) {
		spyViewportPos_ = newPos;
		if (clientViewportX > 8 && oldPos.z != newPos.z) {
			sendMapDescription(newPos);
			return;
		}

		if (teleport || oldStackPos < 0 || oldStackPos >= MAX_STACKPOS_THINGS ||
		    newStackPos < 0 || newStackPos >= MAX_STACKPOS_THINGS - 1) {
			sendRemoveTileThing(oldPos, oldStackPos);
			sendMapDescription(newPos);
			return;
		}

		NetworkMessage msg;
		if (oldPos.z == 7 && newPos.z >= 8) {
			RemoveTileThing(msg, oldPos, oldStackPos);
		} else {
			msg.addByte(0x6D);
			msg.addPosition(oldPos);
			msg.addByte(static_cast<uint8_t>(oldStackPos));
			msg.addPosition(newPos);
		}

		if (newPos.z > oldPos.z) {
			MoveDownCreature(msg, creature, newPos, oldPos);
		} else if (newPos.z < oldPos.z) {
			MoveUpCreature(msg, creature, newPos, oldPos);
		}

		if (oldPos.y > newPos.y) {
			msg.addByte(0x65);
			GetMapDescription(oldPos.x - clientViewportX, newPos.y - clientViewportY, newPos.z,
			                  (clientViewportX * 2) + 2, 1, msg);
		} else if (oldPos.y < newPos.y) {
			msg.addByte(0x67);
			GetMapDescription(oldPos.x - clientViewportX, newPos.y + (clientViewportY + 1),
			                  newPos.z, (clientViewportX * 2) + 2, 1, msg);
		}
		if (oldPos.x < newPos.x) {
			msg.addByte(0x66);
			GetMapDescription(newPos.x + (clientViewportX + 1), newPos.y - clientViewportY,
			                  newPos.z, 1, (clientViewportY * 2) + 2, msg);
		} else if (oldPos.x > newPos.x) {
			msg.addByte(0x68);
			GetMapDescription(newPos.x - clientViewportX, newPos.y - clientViewportY, newPos.z,
			                  1, (clientViewportY * 2) + 2, msg);
		}
		writeToOutputBuffer(msg);
		return;
	}

	if (creature != player.get() && !player->canSeeCreature(creature)) {
		if (oldStackPos != -1 && canSee(oldPos)) {
			sendRemoveTileThing(oldPos, oldStackPos);
		}
		return;
	}
	if (creature != player.get() &&
	    (oldStackPos < 0 || oldStackPos >= MAX_STACKPOS_THINGS ||
	     newStackPos < 0 || newStackPos >= MAX_STACKPOS_THINGS)) {
		// Both positions describe post-move state. Never move a creature into
		// the client's stack when the bounded destination actually omits it.
		if (canSee(oldPos)) sendUpdateTile(g_game.map.getTile(oldPos), oldPos);
		if (newPos != oldPos && canSee(newPos)) sendUpdateTile(creature->getTile(), newPos);
		if (newStackPos >= 0 && newStackPos < MAX_STACKPOS_THINGS && canSee(newPos)) {
			sendCreatureSquare(creature, player->getCreatureSquare(creature));
			sendCreatureVocation(creature);
			sendCreatureEchoRaidVisual(creature, true);
		}
		return;
	}

	if (creature == player.get()) {
		if (clientViewportX > 8 && oldPos.z != newPos.z) {
			sendMapDescription(newPos);
			sendZoneWeather(newPos);
			return;
		}
		// At the reserved last slot the client may still have a full cached
		// destination. A plain implicit insertion can immediately evict self.
		if (teleport || oldStackPos < 0 || oldStackPos >= MAX_STACKPOS_THINGS ||
		    newStackPos < 0 || newStackPos >= MAX_STACKPOS_THINGS - 1) {
			sendRemoveTileThing(oldPos, oldStackPos);
			sendMapDescription(newPos);
		} else {
			NetworkMessage msg;
			if (oldPos.z == 7 && newPos.z >= 8) {
				RemoveTileThing(msg, oldPos, oldStackPos);
			} else {
				msg.addByte(0x6D);
				msg.addPosition(oldPos);
				msg.addByte(static_cast<uint8_t>(oldStackPos));
				msg.addPosition(newPos);
			}

			if (newPos.z > oldPos.z) {
				MoveDownCreature(msg, creature, newPos, oldPos);
			} else if (newPos.z < oldPos.z) {
				MoveUpCreature(msg, creature, newPos, oldPos);
			}

			if (!isOTC && newStackPos >= MAX_STACKPOS_THINGS) {
				msg.addByte(0x64);
				msg.addPosition(player->getPosition());
				GetMapDescription(newPos.x - clientViewportX, newPos.y - clientViewportY, newPos.z,
				                  (clientViewportX * 2) + 2, (clientViewportY * 2) + 2, msg);
			} else {
				if (oldPos.y > newPos.y) {
					msg.addByte(0x65);
					GetMapDescription(oldPos.x - clientViewportX, newPos.y - clientViewportY, newPos.z,
					                  (clientViewportX * 2) + 2, 1, msg);
				} else if (oldPos.y < newPos.y) {
					msg.addByte(0x67);
					GetMapDescription(oldPos.x - clientViewportX, newPos.y + (clientViewportY + 1),
					                  newPos.z, (clientViewportX * 2) + 2, 1, msg);
				}
				if (oldPos.x < newPos.x) {
					msg.addByte(0x66);
					GetMapDescription(newPos.x + (clientViewportX + 1), newPos.y - clientViewportY,
					                  newPos.z, 1, (clientViewportY * 2) + 2, msg);
				} else if (oldPos.x > newPos.x) {
					msg.addByte(0x68);
					GetMapDescription(newPos.x - clientViewportX, newPos.y - clientViewportY, newPos.z,
					                  1, (clientViewportY * 2) + 2, msg);
				}
			}
			writeToOutputBuffer(msg);
		}
		if (oldStackPos == MAX_STACKPOS_THINGS - 1 && oldPos != newPos && canSee(oldPos)) {
			// Leaving self's reserved slot can expose a previously omitted thing.
			sendUpdateTile(g_game.map.getTile(oldPos), oldPos);
		}
		sendZoneWeather(newPos);
		sendVisibleEchoRaidVisuals(newPos);
		if (teleport || oldPos.z != newPos.z) {
			queueCipStanceSync(true);
		}
	} else if (canSee(oldPos) && canSee(creature->getPosition())) {
		if (teleport || (oldPos.z == 7 && newPos.z >= 8) || oldStackPos >= MAX_STACKPOS_THINGS) {
			sendRemoveTileThing(oldPos, oldStackPos);
			sendAddCreature(creature, newPos, newStackPos);
		} else {
			SmallNetworkMessage<12> msg;
			msg.addByte(0x6D);
			msg.addPosition(oldPos);
			msg.addByte(static_cast<uint8_t>(oldStackPos));
			msg.addPosition(creature->getPosition());
			writeToOutputBuffer(msg.bytes());
		}
	} else if (canSee(oldPos)) {
		sendRemoveTileThing(oldPos, oldStackPos);
	} else if (canSee(creature->getPosition())) {
		sendAddCreature(creature, newPos, newStackPos);
	}
}

void ProtocolGame::sendInventoryItem(slots_t slot, const Item* item)
{
	NetworkMessage msg;
	if (item) {
		msg.addByte(0x78);
		msg.addByte(slot);
		appendItem(msg, item);
	} else {
		msg.addByte(0x79);
		msg.addByte(slot);
	}
	if (shouldSendDllItemTiers()) {
		addDllItemTierHeader(msg, DllItemTierUpdate::Inventory, static_cast<uint8_t>(slot), DLL_TIER_RECORD_SIZE);
		addDllItemTierRecord(msg, item);
	}
	if (canSendCipItemIndicators()) {
		addCipItemStateHeader(msg, DllItemTierUpdate::Inventory, static_cast<uint8_t>(slot), CIP_ITEM_STATE_SIZE);
		addCipItemStateRecord(msg, item, supportsDllMagiciansForge);
	}
	if (lastDllSkillsStats) {
		addDllSkillsStats(msg);
	}
	writeToOutputBuffer(msg);

	if (imbuementTrackerOpen) {
		sendImbuementDurations(slot, item);
	}
}

void ProtocolGame::sendPlayerInventory()
{
	if (!canSendPackedPlayerInventory()) {
		return;
	}

	PlayerInventoryCounts counts;
	const bool cip = canSendCipItemIndicators();
	for (int32_t slot = CONST_SLOT_FIRST; slot <= CONST_SLOT_LAST; ++slot) {
		addPlayerInventoryItem(counts, player->getInventoryItem(static_cast<slots_t>(slot)), cip);
	}
	if (cip) {
		std::vector<std::pair<PlayerInventoryKey, uint32_t>> changes;
		for (const auto& [key, amount] : counts) {
			const auto old = cipInventoryCounts.find(key);
			if (!sentCipInventory || old == cipInventoryCounts.end() || old->second != amount) {
				changes.emplace_back(key, amount);
			}
		}
		for (const auto& [key, amount] : cipInventoryCounts) {
			if (!counts.contains(key)) {
				changes.emplace_back(key, 0);
			}
		}
		if (changes.empty() && sentCipInventory) {
			return;
		}
		std::size_t offset = 0;
		do {
			const auto size = static_cast<uint16_t>(std::min<std::size_t>(512, changes.size() - offset));
			NetworkMessage msg;
			addCipIndicatorHeader(msg, CIP_COUNT_UPDATE, sentCipInventory ? 0 : 1,
			                      sizeof(uint16_t) + size * CIP_COUNT_RECORD_SIZE);
			msg.add<uint16_t>(size);
			const auto stop = offset + size;
			for (; offset < stop; ++offset) {
				const auto& [key, amount] = changes[offset];
				msg.add<uint16_t>(key.first);
				msg.addByte(key.second);
				msg.add<uint32_t>(amount);
			}
			writeToOutputBuffer(msg);
			sentCipInventory = true;
		} while (offset < changes.size());
		cipInventoryCounts.swap(counts);
		return;
	}

	NetworkMessage msg;
	msg.addByte(0xF5);
	constexpr std::size_t astraInventorySlotMarkers = 11;
	const std::size_t inventoryEntries = counts.size() + astraInventorySlotMarkers;
	if (inventoryEntries > std::numeric_limits<uint16_t>::max()) {
		LOG_WARN("[AstraInventory] Inventory snapshot truncated for player {}", player->getName());
	}

	const std::size_t totalItems = std::min<std::size_t>(inventoryEntries, std::numeric_limits<uint16_t>::max());
	msg.add<uint16_t>(static_cast<uint16_t>(totalItems));

	std::size_t written = 0;
	for (uint16_t slotMarker = 1; slotMarker <= astraInventorySlotMarkers && written < totalItems; ++slotMarker) {
		msg.add<uint16_t>(slotMarker);
		msg.addByte(0);
		addPackedPlayerInventoryCount(msg, 1);
		++written;
	}

	for (const auto& [key, amount] : counts) {
		if (written >= totalItems) {
			break;
		}

		msg.add<uint16_t>(key.first);
		msg.addByte(key.second);
		addPackedPlayerInventoryCount(msg, amount);
		++written;
	}

	writeToOutputBuffer(msg);
}

void ProtocolGame::sendModalWindow(const ModalWindow& modalWindow)
{
	if (!isOTC && clientOperatingSystem != CLIENTOS_CUSTOM_DLL) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0xFA);

	msg.add<uint32_t>(modalWindow.id);
	msg.addString(modalWindow.title);
	msg.addString(modalWindow.message);

	msg.addByte(modalWindow.buttons.size());
	for (const auto& it : modalWindow.buttons) {
		msg.addString(it.first);
		msg.addByte(it.second);
	}

	msg.addByte(modalWindow.choices.size());
	for (const auto& it : modalWindow.choices) {
		msg.addString(it.first);
		msg.addByte(it.second);
	}

	// Astra's 8.60 parser expects Enter before Escape. The CIP DLL
	// and the other existing clients keep the original field order.
	if (isAstraClient && version <= 970) {
		msg.addByte(modalWindow.defaultEnterButton);
		msg.addByte(modalWindow.defaultEscapeButton);
	} else {
		msg.addByte(modalWindow.defaultEscapeButton);
		msg.addByte(modalWindow.defaultEnterButton);
	}
	msg.addByte(modalWindow.priority ? 0x01 : 0x00);

	writeToOutputBuffer(msg);
}

void ProtocolGame::sendAddContainerItem(uint8_t cid, const Item* item)
{
	sendAddContainerItem(cid, 0, item);
}

void ProtocolGame::sendAddContainerItem(uint8_t cid, uint16_t slot, const Item* item)
{
	if (refreshCipContainerPage(cid)) {
		return;
	}
	NetworkMessage msg;
	msg.addByte(0x70);
	msg.addByte(cid);
	if (shouldSendContainerPagination()) {
		msg.add<uint16_t>(slot);
	}
	appendItem(msg, item);
	if (shouldSendDllItemTiers()) {
		addDllItemTierHeader(msg, DllItemTierUpdate::InsertItem, cid, DLL_TIER_RECORD_SIZE);
		addDllItemTierRecord(msg, item);
	}
	if (canSendCipItemIndicators()) {
		addCipItemStateHeader(msg, DllItemTierUpdate::InsertItem, cid, CIP_ITEM_STATE_SIZE);
		addCipItemStateRecord(msg, item, supportsDllMagiciansForge);
	}
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendUpdateContainerItem(uint8_t cid, uint16_t slot, const Item* item)
{
	if (hasCipContainerPage(cid)) {
		const auto first = player->getContainerIndex(cid);
		if (slot < first || static_cast<uint32_t>(slot - first) >= DLL_CONTAINER_ITEM_LIMIT) {
			return;
		}
		slot -= first;
	}
	NetworkMessage msg;
	msg.addByte(0x71);
	msg.addByte(cid);
	if (shouldSendContainerPagination()) {
		msg.add<uint16_t>(slot);
	} else {
		msg.addByte(slot);
	}
	appendItem(msg, item);
	if (shouldSendDllItemTiers()) {
		addDllItemTierHeader(msg, DllItemTierUpdate::ReplaceItem, cid, 1 + DLL_TIER_RECORD_SIZE);
		msg.addByte(static_cast<uint8_t>(slot));
		addDllItemTierRecord(msg, item);
	}
	if (canSendCipItemIndicators()) {
		addCipItemStateHeader(msg, DllItemTierUpdate::ReplaceItem, cid, 1 + CIP_ITEM_STATE_SIZE);
		msg.addByte(static_cast<uint8_t>(slot));
		addCipItemStateRecord(msg, item, supportsDllMagiciansForge);
	}
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendRemoveContainerItem(uint8_t cid, uint16_t slot)
{
	sendRemoveContainerItem(cid, slot, nullptr);
}

void ProtocolGame::sendRemoveContainerItem(uint8_t cid, uint16_t slot, const Item* lastItem)
{
	if (refreshCipContainerPage(cid)) {
		return;
	}
	NetworkMessage msg;
	msg.addByte(0x72);
	msg.addByte(cid);
	if (shouldSendContainerPagination()) {
		msg.add<uint16_t>(slot);
		if (lastItem) {
			appendItem(msg, lastItem);
		} else {
			msg.add<uint16_t>(0x00);
		}
	} else {
		msg.addByte(slot);
	}
	if (shouldSendDllItemTiers()) {
		addDllItemTierHeader(msg, DllItemTierUpdate::RemoveItem, cid, 1);
		msg.addByte(static_cast<uint8_t>(slot));
	}
	if (canSendCipItemIndicators()) {
		addCipItemStateHeader(msg, DllItemTierUpdate::RemoveItem, cid, 1);
		msg.addByte(static_cast<uint8_t>(slot));
	}
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendTextWindow(uint32_t windowTextId, Item* item, uint16_t maxlen, bool canWrite)
{
	NetworkMessage msg;
	msg.addByte(0x96);
	msg.add<uint32_t>(windowTextId);
	msg.addItemId(item->getID());

	if (canWrite) {
		msg.add<uint16_t>(maxlen);
		msg.addString(item->getText());
	} else {
		auto text = item->getText();
		msg.add<uint16_t>(text.size());
		msg.addString(text);
	}

	auto writer = item->getWriter();
	if (!writer.empty()) {
		msg.addString(writer);
	} else {
		msg.add<uint16_t>(0x00);
	}

	time_t writtenDate = item->getDate();
	if (writtenDate != 0) {
		msg.addString(formatDateShort(writtenDate));
	} else {
		msg.add<uint16_t>(0x00);
	}

	writeToOutputBuffer(msg);
}

void ProtocolGame::sendTextWindow(uint32_t windowTextId, uint16_t itemId, std::string_view text)
{
	NetworkMessage msg;
	msg.addByte(0x96);
	msg.add<uint32_t>(windowTextId);
	msg.addItemId(itemId);
	msg.add<uint16_t>(text.size());
	msg.addString(text);
	msg.add<uint16_t>(0x00);
	msg.add<uint16_t>(0x00);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendHouseWindow(uint32_t windowTextId, std::string_view text)
{
	NetworkMessage msg;
	msg.addByte(0x97);
	msg.addByte(0x00);
	msg.add<uint32_t>(windowTextId);
	msg.addString(text);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendOutfitWindow()
{
	const auto& outfits = Outfits::getInstance().getOutfits(player->getSex());
	if (outfits.empty()) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0xC8);

	const bool monkVocationEnabled = ConfigManager::getBoolean(ConfigManager::MONK_VOCATION_ENABLED);
	const bool supportsOutfitStoreMode = (isAstraClient || isFonticakClient) && getVersion() == 860;
	auto isHiddenOutfit = [monkVocationEnabled](const Outfit* outfit) {
		return outfit && !monkVocationEnabled && outfit->name == "Monk";
	};
	auto firstVisibleOutfit = [&outfits, &isHiddenOutfit]() -> const Outfit* {
		for (const Outfit* outfit : outfits) {
			if (!isHiddenOutfit(outfit)) {
				return outfit;
			}
		}
		return nullptr;
	};

	Outfit_t currentOutfit = player->getDefaultOutfit();
	const Outfit* currentOutfitType = Outfits::getInstance().getOutfitByLookType(currentOutfit.lookType);
	if (currentOutfit.lookType == 0 || isHiddenOutfit(currentOutfitType)) {
		const Outfit* visibleOutfit = firstVisibleOutfit();
		if (!visibleOutfit) {
			return;
		}
		currentOutfit = {};
		currentOutfit.lookType = visibleOutfit->lookType;
	}

	Mount* currentMount = g_game.mounts.getMountByID(player->getCurrentMount());
	if (currentMount) {
		currentOutfit.lookMount = currentMount->clientId;
	}

	if (supportsCustomiseCharacter && !isSpectator) {
		if (!sendCustomiseCharacter(currentOutfit, outfits)) {
			player->sendCancelMessage(RETURNVALUE_NOTPOSSIBLE);
		}
		return;
	}
	AddOutfit(msg, currentOutfit);
	if (isAstraClient || isFonticakClient) {
		const auto familiar = Familiar::getFamiliarInfo(player.get());
		if (!familiar || currentOutfit.lookFamiliar != familiar->lookType) {
			currentOutfit.lookFamiliar = 0;
		}
		msg.add<uint16_t>(currentOutfit.lookFamiliar);
	}

	std::vector<ProtocolOutfit> protocolOutfits;
	if (player->isAccessPlayer()) {
		protocolOutfits.emplace_back("Gamemaster", 75, 0);
	}

	const auto storeCatalog = StoreManager::getInstance().catalogSnapshot();
	size_t maxProtocolOutfits = static_cast<size_t>(getInteger(ConfigManager::MAX_PROTOCOL_OUTFITS));
	if (isOTC) {
		maxProtocolOutfits = std::min<size_t>(maxProtocolOutfits, std::numeric_limits<uint8_t>::max());
	} else {
		maxProtocolOutfits = std::min<size_t>(maxProtocolOutfits, std::numeric_limits<uint16_t>::max());
	}

	for (const Outfit* outfit : outfits) {
		if (!outfit || isHiddenOutfit(outfit)) {
			continue;
		}

		uint8_t addons = 0;
		uint8_t mode = 0;
		uint32_t storeOfferId = 0;
		if (player->getOutfitAddons(*outfit, addons)) {
			// available outfit
		} else if (supportsOutfitStoreMode) {
			const auto* offerInfo = storeCatalog ? storeCatalog->findOutfitByLookType(outfit->lookType) : nullptr;
			if (!offerInfo) {
				continue;
			}

			mode = 1;
			addons = offerInfo->addons;
			storeOfferId = offerInfo->offerId;
		} else {
			continue;
		}

		protocolOutfits.emplace_back(outfit->name, outfit->lookType, addons, mode, storeOfferId);
		if (protocolOutfits.size() >= maxProtocolOutfits) {
			break;
		}
	}

	if (isOTC || supportsOutfitStoreMode) {
		msg.addByte(static_cast<uint8_t>(protocolOutfits.size()));
	} else {
		msg.add<uint16_t>(static_cast<uint16_t>(protocolOutfits.size()));
	}

	for (const ProtocolOutfit& outfit : protocolOutfits) {
		msg.add<uint16_t>(outfit.lookType);
		msg.addString(outfit.name);
		msg.addByte(outfit.addons);
		if (supportsOutfitStoreMode) {
			msg.addByte(outfit.mode);
			if (outfit.mode == 1) {
				msg.add<uint32_t>(outfit.storeOfferId);
			}
		}
	}

	if (isOTC || supportsOutfitStoreMode || getVersion() != 861) {
		std::vector<const Mount*> mounts;
		for (const auto& [id, mount] : g_game.mounts.getMounts()) {
			if (player->hasMount(&mount)) {
				mounts.push_back(&mount);
			}
		}

		// These clients read the mount count as one byte. Send at most 255
		// entries, keeping the current mount, so the declared count always
		// equals the entries written. CHC1 clients get every mount through
		// sendCustomiseCharacter instead.
		constexpr std::size_t maxLegacyMounts = std::numeric_limits<uint8_t>::max();
		if (mounts.size() > maxLegacyMounts) {
			const auto current = std::find_if(mounts.begin(), mounts.end(), [&currentOutfit](const Mount* mount) {
				return mount->clientId == currentOutfit.lookMount;
			});
			if (current != mounts.end() && static_cast<std::size_t>(current - mounts.begin()) >= maxLegacyMounts) {
				mounts[maxLegacyMounts - 1] = *current;
			}
			LOG_WARN("[ProtocolGame::sendOutfitWindow] {} owns {} mounts; this client accepts {} per window",
			         player->getName(), mounts.size(), maxLegacyMounts);
			mounts.resize(maxLegacyMounts);
		}

		msg.addByte(static_cast<uint8_t>(mounts.size()));
		for (const Mount* mount : mounts) {
			msg.add<uint16_t>(mount->clientId);
			msg.addString(mount->name);
		}
	}

	if (isAstraClient || isFonticakClient) {
		const auto familiar = Familiar::getFamiliarInfo(player.get());
		msg.add<uint16_t>(familiar ? 1 : 0);
		if (familiar) {
			msg.add<uint16_t>(familiar->lookType);
			msg.addString(familiar->name);
			msg.addByte(0);
		}
	}

	writeToOutputBuffer(msg);
}

bool ProtocolGame::sendCustomiseCharacter(const Outfit_t& current, const std::vector<const Outfit*>& outfits)
{
	const auto catalog = StoreManager::getInstance().catalogSnapshot();
	const bool monkEnabled = ConfigManager::getBoolean(ConfigManager::MONK_VOCATION_ENABLED);

	std::vector<ProtocolOutfit> entries;
	if (player->isAccessPlayer()) {
		entries.emplace_back("Gamemaster", 75, 0);
	}
	for (const Outfit* outfit : outfits) {
		if (!outfit || (outfit->lookType == 75 && !player->isAccessPlayer()) ||
		    (!monkEnabled && outfit->name == "Monk")) {
			continue;
		}
		uint8_t addons = 0;
		if (player->getOutfitAddons(*outfit, addons)) {
			entries.emplace_back(outfit->name, outfit->lookType, addons & 3);
		} else if (const auto* offer = catalog ? catalog->findOutfitByLookType(outfit->lookType) : nullptr) {
			entries.emplace_back(outfit->name, outfit->lookType, offer->addons & 3, 1, offer->offerId);
		}
	}

	std::unordered_map<uint16_t, uint32_t> mountOffers;
	if (catalog) {
		for (const auto& category : catalog->categories()) {
			for (const auto& offer : category.offers) {
				if (offer.type == StoreOfferType::Mount && offer.value > 0 && offer.value <= UINT16_MAX) {
					mountOffers.try_emplace(static_cast<uint16_t>(offer.value), offer.id);
				}
			}
		}
	}
	std::vector<ProtocolOutfit> mounts;
	for (const auto& [id, mount] : g_game.mounts.getMounts()) {
		if (!mount.clientId) {
			continue;
		}
		if (player->hasMount(&mount)) {
			mounts.emplace_back(mount.name, mount.clientId, 0);
		} else if (const auto it = mountOffers.find(id); it != mountOffers.end()) {
			mounts.emplace_back(mount.name, mount.clientId, 0, 1, it->second);
		}
	}
	return sendCustomiseCatalogPart(current, mounts, entries);
}

bool ProtocolGame::acceptCustomiseCatalogRequest()
{
	// The DLL walks the pages one request per response. 512 requests in 10 s
	// cover 65535 mounts plus the outfits on a slow link, and stop a client
	// that loops from rebuilding the catalogue without limit.
	constexpr int64_t window = 10000;
	constexpr uint16_t limit = 512;
	const int64_t now = OTSYS_TIME();
	if (now - customiseRequestWindow >= window) {
		customiseRequestWindow = now;
		customiseRequestCount = 0;
	}
	if (customiseRequestCount >= limit) {
		return false;
	}
	++customiseRequestCount;
	return true;
}

bool ProtocolGame::sendCustomiseCatalogPart(const Outfit_t& current, std::vector<ProtocolOutfit>& mounts,
                                            std::vector<ProtocolOutfit>& entries)
{
	namespace Catalog = CustomiseCatalog;
	// The DLL rejects a catalogue without outfits.
	if (entries.empty()) {
		return false;
	}
	const auto familiar = Familiar::getFamiliarInfo(player.get());
	const auto writeHeader = [&](NetworkMessage& body) {
		body.add<uint32_t>(player->getGUID());
		body.addString(getString(ConfigManager::SERVER_NAME).substr(0, 64));
		body.add<uint16_t>(current.lookType);
		body.addByte(current.lookHead);
		body.addByte(current.lookBody);
		body.addByte(current.lookLegs);
		body.addByte(current.lookFeet);
		body.addByte(current.lookAddons & 3);
		body.add<uint16_t>(current.lookMount);
		body.add<uint16_t>(familiar && current.lookFamiliar == familiar->lookType ? current.lookFamiliar : 0);
		body.addByte((player->isMounted() ? 1 : 0) | (player->randomizeMount ? 2 : 0));
	};
	const auto writeFamiliar = [&](NetworkMessage& body) {
		body.add<uint16_t>(familiar ? familiar->lookType : 0);
		if (familiar) {
			body.addString(std::string_view(familiar->name).substr(0, 64));
		}
	};
	const auto writeEntry = [](NetworkMessage& body, const ProtocolOutfit& entry) {
		body.add<uint16_t>(entry.lookType);
		body.addString(std::string_view(entry.name).substr(0, Catalog::MaxNameLength));
		body.addByte(entry.addons);
		body.add<uint32_t>(entry.storeOfferId);
	};
	const auto wireSizes = [](const std::vector<ProtocolOutfit>& list) {
		std::vector<std::size_t> sizes;
		sizes.reserve(list.size());
		for (const auto& entry : list) {
			sizes.push_back(Catalog::entryWireSize(entry.name.size()));
		}
		return sizes;
	};
	const auto send = [this](uint8_t version, const NetworkMessage& body) {
		if (body.getLength() > Catalog::MaxBodyLength) {
			return false;
		}
		OutputMessage msg;
		msg.addByte(0xC8);
		msg.add<uint32_t>(CUSTOMISE_CHARACTER_MAGIC);
		msg.addByte(version);
		msg.add<uint16_t>(body.getLength());
		// NetworkMessage::addBytes silently skips spans over 8192 bytes.
		if (!msg.append(body)) {
			return false;
		}
		writeToOutputBuffer(msg);
		return true;
	};

	if (customiseRequest.revision != Catalog::PagedRevision) {
		// DLLs up to 1.0.63: one frame, at most 400 entries per list.
		NetworkMessage body;
		writeHeader(body);
		NetworkMessage familiarPart;
		writeFamiliar(familiarPart);
		const std::size_t fixed = body.getLength() + 2 * sizeof(uint16_t) + familiarPart.getLength();
		if (fixed >= Catalog::MaxBodyLength) {
			return false;
		}
		const auto indexOf = [](const std::vector<ProtocolOutfit>& list, uint16_t id) {
			const auto it = std::find_if(list.begin(), list.end(), [id](const auto& entry) { return entry.lookType == id; });
			return it != list.end() ? static_cast<std::size_t>(it - list.begin()) : Catalog::npos;
		};
		const auto owned = [](const std::vector<ProtocolOutfit>& list) {
			std::vector<uint8_t> flags;
			flags.reserve(list.size());
			for (const auto& entry : list) {
				flags.push_back(entry.storeOfferId == 0 ? 1 : 0);
			}
			return flags;
		};
		const auto mountSizes = wireSizes(mounts), outfitSizes = wireSizes(entries);
		const auto mountOwned = owned(mounts), outfitOwned = owned(entries);
		const auto plan = Catalog::planLegacy(mountSizes, mountOwned, indexOf(mounts, current.lookMount), outfitSizes,
		                                      outfitOwned, indexOf(entries, current.lookType),
		                                      Catalog::MaxBodyLength - fixed);
		if (plan.outfits.empty()) {
			return false;
		}
		if (plan.truncated && !customiseTruncationLogged) {
			customiseTruncationLogged = true;
			LOG_WARN("[ProtocolGame::sendCustomiseCharacter] {}: catalogue of {} mounts and {} outfits reduced to {} and {} "
			         "for a client without CHC1 paging",
			         player->getName(), mounts.size(), entries.size(), plan.mounts.size(), plan.outfits.size());
		}
		body.add<uint16_t>(static_cast<uint16_t>(plan.mounts.size()));
		for (std::size_t index : plan.mounts) {
			writeEntry(body, mounts[index]);
		}
		body.add<uint16_t>(static_cast<uint16_t>(plan.outfits.size()));
		for (std::size_t index : plan.outfits) {
			writeEntry(body, entries[index]);
		}
		writeFamiliar(body);
		return send(CUSTOMISE_CHARACTER_VERSION, body);
	}

	// Revision 2: a header with both totals, then pages requested by the DLL.
	// Totals and offsets are U16. Mount IDs are unique in 1..65535, so the
	// mount list always fits; the outfit list is bounded the same way.
	for (auto* list : {&mounts, &entries}) {
		if (list->size() > Catalog::MaxListEntries) {
			list->erase(list->begin() + Catalog::MaxListEntries, list->end());
		}
	}
	Catalog::Revision revision;
	for (const auto* list : {&mounts, &entries}) {
		revision.add(static_cast<uint32_t>(list->size()));
		for (const auto& entry : *list) {
			revision.add(entry.lookType);
			revision.add(entry.addons);
			revision.add(entry.storeOfferId);
			revision.add(entry.name);
		}
	}

	NetworkMessage body;
	body.add<uint32_t>(revision.value());
	if (customiseRequest.part == Catalog::PartHeader) {
		writeHeader(body);
		body.add<uint16_t>(static_cast<uint16_t>(mounts.size()));
		body.add<uint16_t>(static_cast<uint16_t>(entries.size()));
		writeFamiliar(body);
		return send(Catalog::HeaderFrameVersion, body);
	}

	const auto& list = customiseRequest.part == Catalog::PartMounts ? mounts : entries;
	const std::size_t first = std::min<std::size_t>(customiseRequest.first, list.size());
	const std::size_t count = Catalog::pageLength(wireSizes(list), first);
	body.addByte(customiseRequest.part);
	body.add<uint16_t>(static_cast<uint16_t>(list.size()));
	body.add<uint16_t>(static_cast<uint16_t>(first));
	body.add<uint16_t>(static_cast<uint16_t>(count));
	for (std::size_t i = first; i < first + count; ++i) {
		writeEntry(body, list[i]);
	}
	return send(Catalog::PageFrameVersion, body);
}

void ProtocolGame::parseCyclopediaCharacterInfo(NetworkMessage& msg)
{
	const uint32_t characterId = msg.get<uint32_t>();
	const uint8_t infoType = msg.getByte();
	uint16_t entriesPerPage = 23;
	uint16_t page = 1;
	if (infoType == 3 || infoType == 4) {
		entriesPerPage = msg.get<uint16_t>();
		page = msg.get<uint16_t>();
	}
	// Character id 0 means the logged-in character. Item Summary is type 6.
	if (characterId != 0 || !player) {
		return;
	}

	if (infoType == 3 || infoType == 4) {
		const int64_t now = OTSYS_TIME();
		if (now - lastCharacterHistoryRequest < 500) {
			return;
		}
		lastCharacterHistoryRequest = now;
	}

	if (infoType == 3) {
		sendCyclopediaRecentDeaths(entriesPerPage, page);
	} else if (infoType == 4) {
		sendCyclopediaRecentPvPKills(entriesPerPage, page);
	} else if (infoType == 6) {
		const int64_t now = OTSYS_TIME();
		if (now - lastCharacterItemSummaryRequest < 125) {
			return;
		}
		lastCharacterItemSummaryRequest = now;
		sendCyclopediaItemSummary();
	} else if (infoType == 7) {
		sendCyclopediaCharacterAppearances();
	} else if (infoType == 8) {
		sendCyclopediaStoreSummary();
	} else if (infoType >= 13 && infoType <= 15) {
		if (isAstraClient) {
			sendCyclopediaCharacterStats(infoType);
		} else {
			NetworkMessage unavailable;
			unavailable.addByte(218);
			unavailable.addByte(infoType);
			unavailable.addByte(1); // This compact stats format is specific to Astra.
			writeToOutputBuffer(unavailable);
		}
	}
}

void ProtocolGame::sendCyclopediaCharacterStats(uint8_t type)
{
	if (!player) {
		return;
	}
	NetworkMessage msg;
	msg.addByte(218);
	msg.addByte(type);
	msg.addByte(0);
	if (type == 13) {
		msg.add<uint16_t>(player->getSpecialSkill(SPECIALSKILL_CRITICALHITCHANCE));
		msg.add<uint16_t>(player->getSpecialSkill(SPECIALSKILL_CRITICALHITAMOUNT));
		msg.add<uint16_t>(player->getSpecialSkill(SPECIALSKILL_LIFELEECHAMOUNT));
		msg.add<uint16_t>(player->getSpecialSkill(SPECIALSKILL_MANALEECHAMOUNT));
	} else if (type == 14) {
		msg.add<uint16_t>(static_cast<uint16_t>(std::max<int32_t>(0, player->getArmor())));
		msg.add<uint16_t>(static_cast<uint16_t>(std::max<int32_t>(0, player->getDefense())));
		msg.add<uint16_t>(static_cast<uint16_t>(std::clamp<float>(player->getMitigation() * 100, 0, 65535)));
		msg.add<uint16_t>(player->getSkillLevel(SKILL_SHIELD));
	} else {
		uint8_t blessings = 0;
		for (uint8_t id = 1; id <= PLAYER_MAX_BLESSINGS; ++id) {
			if (player->getBlessingCount(id) > 0) {
				++blessings;
			}
		}
		msg.addByte(blessings);
		msg.addByte(PLAYER_MAX_BLESSINGS);
	}
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendCyclopediaRecentDeaths(uint16_t entriesPerPage, uint16_t page)
{
	if (!player) {
		return;
	}

	Database& db = Database::getInstance();
	entriesPerPage = std::clamp<uint16_t>(entriesPerPage, 1, 100);
	page = std::max<uint16_t>(page, 1);
	const auto totalResult = db.storeQuery(fmt::format(
	    "SELECT COUNT(*) AS `total` "
	    "FROM `player_deaths` WHERE `player_id` = {:d}", player->getGUID()));
	if (!totalResult) {
		NetworkMessage error;
		error.addByte(218);
		error.addByte(3);
		error.addByte(1);
		writeToOutputBuffer(error);
		return;
	}
	const uint32_t totalEntries = totalResult->getNumber<uint32_t>("total");
	const uint16_t totalPages = static_cast<uint16_t>(std::min<uint32_t>(
	    (totalEntries + entriesPerPage - 1) / entriesPerPage, std::numeric_limits<uint16_t>::max()));
	const uint32_t offset = static_cast<uint32_t>(page - 1) * entriesPerPage;
	const auto result = db.storeQuery(fmt::format(
	    "SELECT `time`, `level`, `killed_by`, `mostdamage_by` FROM `player_deaths` "
	    "WHERE `player_id` = {:d} ORDER BY `time` DESC LIMIT {:d} OFFSET {:d}",
	    player->getGUID(), entriesPerPage, offset));
	std::vector<std::pair<uint32_t, std::string>> entries;
	if (result) {
		do {
			const uint32_t timestamp = result->getNumber<uint32_t>("time");
			const uint32_t level = result->getNumber<uint32_t>("level");
			const std::string_view killedBy = result->getString("killed_by");
			std::string cause = fmt::format("Died at Level {} by {}", level, killedBy);
			const std::string_view mostDamageBy = result->getString("mostdamage_by");
			if (!mostDamageBy.empty() && mostDamageBy != killedBy) {
				cause += fmt::format(" and {}", mostDamageBy);
			}
			entries.emplace_back(timestamp, std::move(cause));
		} while (result->next());
	}

	NetworkMessage msg;
	msg.addByte(218); // GameServerCyclopediaCharacterInfoData
	msg.addByte(3);   // CYCLOPEDIA_CHARACTERINFO_RECENTDEATHS
	msg.addByte(0);   // no error
	msg.add<uint16_t>(page);
	msg.add<uint16_t>(totalPages);
	msg.add<uint16_t>(static_cast<uint16_t>(entries.size()));
	for (const auto& [timestamp, cause] : entries) {
		msg.add<uint32_t>(timestamp);
		msg.addString(cause);
	}
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendCyclopediaRecentPvPKills(uint16_t entriesPerPage, uint16_t page)
{
	if (!player) {
		return;
	}

	Database& db = Database::getInstance();
	entriesPerPage = std::clamp<uint16_t>(entriesPerPage, 1, 100);
	page = std::max<uint16_t>(page, 1);
	const std::string escapedName = db.escapeString(player->getName());
	const std::string where = fmt::format(
	    "FROM `player_deaths` AS d WHERE d.`killed_by` = {:s} AND d.`is_player` = 1", escapedName);
	const auto totalResult = db.storeQuery(fmt::format(
	    "SELECT COUNT(*) AS `total` {:s}", where));
	if (!totalResult) {
		NetworkMessage error;
		error.addByte(218);
		error.addByte(4);
		error.addByte(1);
		writeToOutputBuffer(error);
		return;
	}
	const uint32_t totalEntries = totalResult->getNumber<uint32_t>("total");
	const uint16_t totalPages = static_cast<uint16_t>(std::min<uint32_t>(
	    (totalEntries + entriesPerPage - 1) / entriesPerPage, std::numeric_limits<uint16_t>::max()));
	const uint32_t offset = static_cast<uint32_t>(page - 1) * entriesPerPage;
	const auto result = db.storeQuery(fmt::format(
	    "SELECT d.`time`, d.`level`, d.`unjustified`, p.`name` AS `victim_name` FROM `player_deaths` AS d "
	    "LEFT JOIN `players` AS p ON p.`id` = d.`player_id` WHERE d.`killed_by` = {:s} AND d.`is_player` = 1 "
	    "ORDER BY d.`time` DESC LIMIT {:d} OFFSET {:d}",
	    escapedName, entriesPerPage, offset));
	struct RecentKill {
		uint32_t timestamp;
		std::string description;
		uint8_t status;
	};
	std::vector<RecentKill> entries;
	if (result) {
		do {
			const uint32_t timestamp = result->getNumber<uint32_t>("time");
			const uint32_t level = result->getNumber<uint32_t>("level");
			const std::string_view victimName = result->getString("victim_name");
			entries.push_back({timestamp, fmt::format("Killed {} at Level {}", victimName, level),
			                   static_cast<uint8_t>(result->getNumber<uint8_t>("unjustified") ? 1 : 0)});
		} while (result->next());
	}

	NetworkMessage msg;
	msg.addByte(218); // GameServerCyclopediaCharacterInfoData
	msg.addByte(4);   // CYCLOPEDIA_CHARACTERINFO_RECENTPVPKILLS
	msg.addByte(0);   // no error
	msg.add<uint16_t>(page);
	msg.add<uint16_t>(totalPages);
	msg.add<uint16_t>(static_cast<uint16_t>(entries.size()));
	for (const auto& entry : entries) {
		msg.add<uint32_t>(entry.timestamp);
		msg.addString(entry.description);
		msg.addByte(entry.status);
	}
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendCyclopediaItemSummary()
{
	if (!player) {
		return;
	}

	using ItemKey = std::pair<uint16_t, uint8_t>;
	using ItemCounts = std::map<ItemKey, uint64_t>;
	std::array<ItemCounts, 5> categories;

	const auto addItem = [](ItemCounts& counts, const Item* item) {
		if (!item || item->getID() == 0) {
			return;
		}
		const uint8_t tier = item->getClassification() > 0 ? item->getTier() : 0;
		counts[{item->getID(), tier}] += getPlayerInventoryItemAmount(item);
	};
	const auto addContainer = [&addItem](ItemCounts& counts, const Container* container) {
		if (!container) {
			return;
		}
		for (const auto& item : container->getItems(true)) {
			addItem(counts, item.get());
		}
	};

	// Inventory: equipment and everything inside carried containers.
	for (const auto& item : player->getEquippedItems()) {
		addItem(categories[0], item.get());
		if (const Container* container = item ? item->getContainer() : nullptr) {
			addContainer(categories[0], container);
		}
	}
	if (const Item* ammo = player->getInventoryItem(CONST_SLOT_AMMO)) {
		addItem(categories[0], ammo);
		if (const Container* container = ammo->getContainer()) {
			addContainer(categories[0], container);
		}
	}

	// Store inbox.
	addContainer(categories[1], player->getStoreInbox());

	// Supply stash rows are persisted separately from normal item containers.
	for (const StashRecord& row : Stash::getRows(player->getGUID())) {
		if (row.itemId != 0 && row.itemId < Item::items.size() && row.amount != 0) {
			categories[2][{row.itemId, row.tier}] += row.amount;
		}
	}

	// Depot chests may contain nested containers.
	for (const auto& [depotId, chest] : player->depotChests) {
		(void)depotId;
		addContainer(categories[3], chest.get());
	}

	// Mail inboxes are attached to depot lockers, one per town.
	for (const auto& [depotId, locker] : player->depotLockerMap) {
		(void)locker;
		addContainer(categories[4], player->getInbox(depotId));
	}

	NetworkMessage msg;
	msg.addByte(218); // GameServerCyclopediaCharacterInfoData
	msg.addByte(6);   // CYCLOPEDIA_CHARACTERINFO_ITEMSUMMARY
	msg.addByte(0);   // no error
	// Keep room for every remaining category header. NetworkMessage silently
	// rejects writes past its fixed buffer, so the count must be chosen first.
	constexpr size_t maxPayload = NetworkMessage::MAX_BODY_LENGTH - NetworkMessage::INITIAL_BUFFER_POSITION - 1;
	for (size_t categoryIndex = 0; categoryIndex < categories.size(); ++categoryIndex) {
		const ItemCounts& counts = categories[categoryIndex];
		size_t available = maxPayload - msg.getLength() -
		                   (categories.size() - categoryIndex) * sizeof(uint16_t);
		uint16_t count = 0;
		for (const auto& [key, amount] : counts) {
			(void)amount;
			if (count == std::numeric_limits<uint16_t>::max()) {
				break;
			}
			const size_t entrySize = sizeof(uint16_t) + sizeof(uint8_t) + sizeof(uint32_t) +
			                         sizeof(uint16_t) + Item::items[key.first].name.size();
			if (entrySize > available) {
				break;
			}
			available -= entrySize;
			++count;
		}
		msg.add<uint16_t>(count);
		uint16_t written = 0;
		for (const auto& [key, amount] : counts) {
			if (written++ >= count) {
				break;
			}
			const auto [itemId, tier] = key;
			msg.add<uint16_t>(itemId);
			// The client consumes a fixed-width tier field for each summary item.
			msg.addByte(tier);
			msg.add<uint32_t>(static_cast<uint32_t>(std::min<uint64_t>(amount, std::numeric_limits<uint32_t>::max())));
			msg.addString(Item::items[itemId].name);
		}
		if (count < counts.size()) {
			LOG_WARN("[Cyclopedia] Item summary for player {} was truncated in category {} ({} of {} items)",
			         player->getGUID(), categoryIndex, count, counts.size());
		}
	}
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendCyclopediaCharacterAppearances()
{
	if (!player) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(218); // GameServerCyclopediaCharacterInfoData
	msg.addByte(7);   // CYCLOPEDIA_CHARACTERINFO_OUTFITSMOUNTS
	msg.addByte(0);   // no error

	const Outfit_t currentOutfit = player->getDefaultOutfit();
	const auto& availableOutfits = Outfits::getInstance().getOutfits(player->getSex());
	const bool monkVocationEnabled = ConfigManager::getBoolean(ConfigManager::MONK_VOCATION_ENABLED);
	std::vector<std::pair<const Outfit*, uint8_t>> outfits;
	for (const Outfit* outfit : availableOutfits) {
		if (!outfit || (!monkVocationEnabled && outfit->name == "Monk")) {
			continue;
		}
		uint8_t addons = 0;
		if (player->getOutfitAddons(*outfit, addons)) {
			outfits.emplace_back(outfit, addons);
		}
	}

	msg.add<uint16_t>(static_cast<uint16_t>(std::min<size_t>(outfits.size(), std::numeric_limits<uint16_t>::max())));
	for (size_t i = 0; i < outfits.size() && i < std::numeric_limits<uint16_t>::max(); ++i) {
		const auto& [outfit, addons] = outfits[i];
		msg.add<uint16_t>(outfit->lookType);
		msg.addString(outfit->name);
		msg.addByte(addons);
		msg.addByte(1); // unlocked outfit
		msg.add<uint32_t>(outfit->lookType == currentOutfit.lookType ? 1000 : 0);
	}

	if (!outfits.empty()) {
		msg.addByte(currentOutfit.lookHead);
		msg.addByte(currentOutfit.lookBody);
		msg.addByte(currentOutfit.lookLegs);
		msg.addByte(currentOutfit.lookFeet);
	}

	std::vector<const Mount*> mounts;
	for (const auto& [id, mount] : g_game.mounts.getMounts()) {
		(void)id;
		if (player->hasMount(&mount)) {
			mounts.push_back(&mount);
		}
	}
	std::sort(mounts.begin(), mounts.end(), [](const Mount* left, const Mount* right) {
		return left->name < right->name;
	});

	msg.add<uint16_t>(static_cast<uint16_t>(std::min<size_t>(mounts.size(), std::numeric_limits<uint16_t>::max())));
	for (size_t i = 0; i < mounts.size() && i < std::numeric_limits<uint16_t>::max(); ++i) {
		const Mount* mount = mounts[i];
		msg.add<uint16_t>(mount->clientId);
		msg.addString(mount->name);
		msg.addByte(1); // unlocked mount
		msg.add<uint32_t>(mount->id == player->getCurrentMount() ? 1000 : 0);
	}

	if (!mounts.empty()) {
		msg.addByte(currentOutfit.lookHead);
		msg.addByte(currentOutfit.lookBody);
		msg.addByte(currentOutfit.lookLegs);
		msg.addByte(currentOutfit.lookFeet);
	}

	const auto familiar = Familiar::getFamiliarInfo(player.get());
	msg.add<uint16_t>(familiar ? 1 : 0);
	if (familiar) {
		msg.add<uint16_t>(familiar->lookType);
		msg.addString(familiar->name);
		msg.addByte(1);
		msg.add<uint32_t>(currentOutfit.lookFamiliar == familiar->lookType ? 1000 : 0);
	}

	writeToOutputBuffer(msg);
}

void ProtocolGame::sendCyclopediaStoreSummary()
{
	if (!player) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(218); // GameServerCyclopediaCharacterInfoData
	msg.addByte(8);   // CYCLOPEDIA_CHARACTERINFO_STORESUMMARY
	msg.addByte(0);   // no error
	msg.add<uint32_t>(player->getXpBoostTime());
	msg.add<uint32_t>(0); // This server has no separate daily-reward XP boost timer.

	static constexpr std::array<std::string_view, PLAYER_MAX_BLESSINGS + 1> blessingNames = {
		"", "Twist of Fate", "The Spiritual Shielding", "The Embrace of Tibia",
		"The Fire of the Suns", "The Wisdom of Solitude", "The Spark of the Phoenix", "Blessing 7", "Blessing 8"
	};
	uint8_t blessingCount = 0;
	for (uint8_t id = 1; id <= PLAYER_MAX_BLESSINGS; ++id) {
		if (player->getBlessingCount(id) > 0) {
			++blessingCount;
		}
	}
	msg.addByte(blessingCount);
	for (uint8_t id = 1; id <= PLAYER_MAX_BLESSINGS; ++id) {
		const uint8_t count = player->getBlessingCount(id);
		if (count == 0) {
			continue;
		}
		msg.addString(blessingNames[id]);
		msg.addByte(count);
	}

	constexpr uint32_t PERMANENT_PREY_SLOT_STORAGE = 780200;
	const auto permanentPreySlot = player->getStorageValue(PERMANENT_PREY_SLOT_STORAGE);
	msg.addByte(permanentPreySlot && permanentPreySlot.value() == 1 ? 1 : 0);
	msg.addByte(static_cast<uint8_t>(std::min<uint64_t>(player->getPreyWildcards(), std::numeric_limits<uint8_t>::max())));
	if (getVersion() >= 1521) {
		msg.addByte(player->hasWeeklyExpansion() ? 1 : 0);
	}

	constexpr uint32_t DAILY_REWARD_INSTANT_TOKENS_STORAGE = 90724;
	const auto instantRewardTokens = player->getStorageValue(DAILY_REWARD_INSTANT_TOKENS_STORAGE);
	msg.addByte(static_cast<uint8_t>(std::clamp<int64_t>(instantRewardTokens.value_or(0), 0, std::numeric_limits<uint8_t>::max())));
	msg.addByte(0); // Charm expansion is not persisted by this server.
	msg.addByte(0); // Hireling ownership is managed outside the player record.
	msg.addByte(0); // Hireling skills
	msg.addByte(0); // Hireling outfits
	std::map<uint16_t, uint32_t> purchasedHouseItems;
	const auto addPurchasedItem = [&purchasedHouseItems](uint16_t itemId, uint32_t count) {
		if (itemId > 0 && itemId < Item::items.size() && !Item::items[itemId].name.empty() && count > 0) {
			purchasedHouseItems[itemId] += count;
		}
	};
	const auto scanStoreItems = [&addPurchasedItem](const ItemVector& items) {
		for (const auto& item : items) {
			if (!item || !item->hasAttribute(ITEM_ATTRIBUTE_WRAPID)) {
				continue;
			}
			const auto wrappedId = static_cast<uint16_t>(item->getIntAttr(ITEM_ATTRIBUTE_WRAPID));
			if (item->getID() == ITEM_DECORATION_KIT) {
				addPurchasedItem(wrappedId, item->getItemCount());
			} else if (wrappedId == ITEM_DECORATION_KIT) {
				addPurchasedItem(item->getID(), item->getItemCount());
			}
		}
	};

	// Unopened decoration kits remain in the Store Inbox; installed decorations
	// retain the kit ID in WRAPID and are found on the player's owned house tiles.
	if (const StoreInbox* inbox = player->getStoreInbox()) {
		scanStoreItems(inbox->getItems(true));
	}
	for (const auto& [depotId, chest] : player->depotChests) {
		(void)depotId;
		if (chest) {
			scanStoreItems(chest->getItems(true));
		}
	}
	if (const auto house = g_game.map.houses.getHouseByPlayerId(player->getGUID())) {
		for (const auto& weakTile : house->getTiles()) {
			const auto tile = weakTile.lock();
			if (!tile) {
				continue;
			}
			if (const TileItemVector* items = tile->getItemList()) {
				ItemVector tileItems(items->begin(), items->end());
				scanStoreItems(tileItems);
				for (const auto& item : tileItems) {
					if (!item) {
						continue;
					}
					if (const auto container = item->getContainer()) {
						scanStoreItems(container->getItems(true));
					}
				}
			}
		}
	}
	msg.add<uint16_t>(static_cast<uint16_t>(std::min<size_t>(purchasedHouseItems.size(), std::numeric_limits<uint16_t>::max())));
	for (const auto& [itemId, count] : purchasedHouseItems) {
		msg.add<uint16_t>(itemId);
		msg.addString(Item::items[itemId].name);
		msg.addByte(static_cast<uint8_t>(std::min<uint32_t>(count, std::numeric_limits<uint8_t>::max())));
	}
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendItemInspection(std::shared_ptr<Item> item, uint16_t itemId, uint8_t itemCount, uint8_t inspectionType, uint32_t cipSerial, bool cipExtended)
{
	if (!cipSerial && !isAstraClient && !isFonticakClient) {
		return;
	}

	if (item) {
		itemId = item->getID();
	}

	if (itemId >= Item::items.size()) {
		return;
	}

	const ItemType& itemType = Item::items[itemId];
	if (itemType.id == 0) {
		return;
	}

	NetworkMessage msg;
	if (!cipSerial) {
		msg.addByte(0x76);
		msg.addByte(0);
		if (inspectionType == INSPECT_CYCLOPEDIA) {
			msg.addByte(1);
		} else if (inspectionType == INSPECT_PROFICIENCY) {
			msg.addByte(2);
		} else {
			msg.addByte(0);
		}
		msg.add<uint32_t>(player->getID());
		msg.addByte(1);
		msg.addString(item ? item->getName() : std::string_view(itemType.name));
		if (item) {
			appendItem(msg, item.get());
		} else {
			appendItem(msg, itemId, itemCount);
		}
		// Imbuement icon data for the UI
		{
			const uint16_t totalSlots = item ? item->getImbuementSlots() : itemType.imbuementSlot;
			msg.addByte(static_cast<uint8_t>(totalSlots));

			if (item && totalSlots > 0) {
				const auto& imbuements = item->getImbuements();
				for (uint16_t slotIndex = 0; slotIndex < totalSlots; ++slotIndex) {
					if (slotIndex < imbuements.size()) {
						const auto& imb = imbuements[slotIndex];
						const ImbuementDefinition* def = nullptr;
						for (const auto& d : Imbuements::getInstance().getDefinitions()) {
							if (d.imbuementType == imb->imbuetype && d.baseId == imb->baseId) {
								def = &d;
								break;
							}
						}
						if (def) {
							msg.add<uint16_t>(def->iconId);
						} else {
							msg.add<uint16_t>(0);
						}
					} else {
						msg.add<uint16_t>(0);
					}
				}
			} else {
				for (uint16_t i = 0; i < totalSlots; ++i) {
					msg.add<uint16_t>(0);
				}
			}
		}
	}

	std::vector<std::pair<std::string, std::string>> descriptions;

	if (!itemType.description.empty()) {
		descriptions.emplace_back("Description", itemType.description);
	}
	if (item) {
		const std::string weight = item->getWeightDescription();
		if (!weight.empty()) {
			descriptions.emplace_back("Weight", weight);
		}
	} else if (itemType.weight > 0) {
		const std::string weight = Item::getWeightDescription(itemType, itemType.weight * itemCount, itemCount);
		if (!weight.empty()) {
			descriptions.emplace_back("Weight", weight);
		}
	}

	const int32_t armor = cipSerial ? item->getArmor() : itemType.armor;
	if (armor > 0) {
		descriptions.emplace_back("Armor", std::to_string(armor));
	}

	static const char* combatNames[] = {
		"physical", "energy", "earth", "fire", "undefined", "lifedrain", "manadrain",
		"healing", "drown", "ice", "holy", "death", "agony"
	};

	if (itemType.abilities) {
		std::string protectionParts;
		for (int i = 0; i < COMBAT_COUNT; ++i) {
			if (itemType.abilities->absorbPercent[i] > 0) {
				if (!protectionParts.empty()) {
					protectionParts += ", ";
				}
				protectionParts += std::string(combatNames[i]) + " +" + std::to_string(itemType.abilities->absorbPercent[i]) + "%";
			}
			if (itemType.abilities->fieldAbsorbPercent[i] > 0) {
				if (!protectionParts.empty()) {
					protectionParts += ", ";
				}
				protectionParts += std::string(combatNames[i]) + " field +" + std::to_string(itemType.abilities->fieldAbsorbPercent[i]) + "%";
			}
		}
		if (!protectionParts.empty()) {
			descriptions.emplace_back("Protection", protectionParts);
		}
	}

	const int32_t defense = cipSerial ? item->getDefense() : itemType.defense;
	if (defense > 0) {
		descriptions.emplace_back("Defense", std::to_string(defense));
	}
	if (itemType.extraDefense != 0) {
		descriptions.emplace_back("Extra Def", std::to_string(itemType.extraDefense));
	}

	static const char* weaponTypeNames[] = {
		"", "sword", "club", "axe", "shield", "distance", "wand", "amunition", "quiver", "fist"
	};
	if (itemType.weaponType != WEAPON_NONE) {
		const char* wname = (itemType.weaponType <= WEAPON_FIST) ? weaponTypeNames[itemType.weaponType] : "";
		if (wname[0] != '\0') {
			descriptions.emplace_back("Weapon Type", wname);
		}
	}

	const int32_t attack = cipSerial ? item->getAttack() : itemType.attack;
	if (attack != 0) {
		std::string attackStr = std::to_string(attack);
		if (itemType.abilities && itemType.abilities->elementType != COMBAT_NONE && itemType.abilities->elementDamage > 0) {
			static const char* elementNames[] = {
				"", "energy", "earth", "fire", "", "lifedrain", "manadrain",
				"", "drown", "ice", "holy", "death", ""
			};
			int idx = 0;
			uint64_t mask = itemType.abilities->elementType;
			while (mask > 0) {
				if ((mask & 1) && elementNames[idx][0] != '\0') {
					attackStr += ", " + std::string(elementNames[idx]) + " +" + std::to_string(itemType.abilities->elementDamage);
				}
				mask >>= 1;
				idx++;
			}
		}
		descriptions.emplace_back("Attack", attackStr);
	}
	if (itemType.hitChance != 0) {
		descriptions.emplace_back("Hit Chance", std::string("+") + std::to_string(static_cast<int>(itemType.hitChance)) + "%");
	}
	if (itemType.shootRange > 1) {
		descriptions.emplace_back("Range", std::to_string(itemType.shootRange));
	}

	static const char* skillNames[] = {
		"Fist", "Club", "Sword", "Axe", "Distance", "Shielding", "Fishing"
	};
	static const char* specialSkillNames[] = {
		"Critical Hit Chance", "Critical Hit Amount",
		"Life Leech Chance", "Life Leech Amount",
		"Mana Leech Chance", "Mana Leech Amount"
	};
	if (itemType.abilities) {
		const auto appendSignedBonus = [&descriptions](const std::string& key, int32_t value) {
			if (value == 0) {
				return;
			}
			const std::string formatted = value > 0 ? "+" + std::to_string(value) : std::to_string(value);
			descriptions.emplace_back(key, formatted);
		};

		const auto appendPercentBonus = [&descriptions](const std::string& key, int32_t value) {
			if (value == 0) {
				return;
			}
			const std::string formatted = value > 0 ? "+" + std::to_string(value) + "%" : std::to_string(value) + "%";
			descriptions.emplace_back(key, formatted);
		};

		if (itemType.abilities->stats[STAT_MAGICPOINTS] != 0) {
			appendSignedBonus("Magic Level", itemType.abilities->stats[STAT_MAGICPOINTS]);
		}

		for (int i = 0; i < COMBAT_COUNT; ++i) {
			const int16_t value = itemType.abilities->specialMagicLevelSkill[i];
			if (value == 0) {
				continue;
			}
			const char* combatName = combatNames[i];
			if (combatName == nullptr || combatName[0] == '\0') {
				continue;
			}
			std::string label = combatName;
			label[0] = static_cast<char>(std::toupper(static_cast<unsigned char>(label[0])));
			label += " Magic Level";
			appendSignedBonus(label, value);
		}

		for (int i = SKILL_FIST; i <= SKILL_FISHING; ++i) {
			appendSignedBonus(skillNames[i], itemType.abilities->skills[i]);
		}

		appendSignedBonus("Speed", itemType.abilities->speed);

		for (int i = SPECIALSKILL_FIRST; i <= SPECIALSKILL_LAST; ++i) {
			appendPercentBonus(specialSkillNames[i], itemType.abilities->specialSkills[i]);
		}
	}

	{
		const std::string augmentDescription = itemType.parseAugmentDescription();
		if (!augmentDescription.empty()) {
			std::string augmentValue = augmentDescription;
			if (!augmentValue.empty() && augmentValue.front() == '\n') {
				augmentValue.erase(0, 1);
			}
			constexpr std::string_view augmentPrefix = "Augments: ";
			if (augmentValue.rfind(augmentPrefix.data(), 0) == 0) {
				augmentValue.erase(0, augmentPrefix.size());
			}
			if (!augmentValue.empty() && augmentValue.back() == '.') {
				augmentValue.pop_back();
			}
			if (!augmentValue.empty()) {
				descriptions.emplace_back("Augments", augmentValue);
			}
		}
	}

	const uint16_t totalSlots = item ? item->getImbuementSlots() : itemType.imbuementSlot;
	if (totalSlots > 0) {
		descriptions.emplace_back("Imbuement Slots", std::to_string(totalSlots));

		if (item) {
			const auto& imbuements = item->getImbuements();
			for (uint16_t slotIndex = 0; slotIndex < totalSlots; ++slotIndex) {
				std::string slotKey = "Imbuement Slot " + std::to_string(slotIndex + 1);
				if (slotIndex < imbuements.size()) {
					const auto& imb = imbuements[slotIndex];
					const ImbuementDefinition* def = nullptr;
					for (const auto& d : Imbuements::getInstance().getDefinitions()) {
						if (d.imbuementType == imb->imbuetype && d.baseId == imb->baseId) {
							def = &d;
							break;
						}
					}
					if (def) {
						descriptions.emplace_back(slotKey, def->name);
					} else {
						descriptions.emplace_back(slotKey, "Imbuement");
					}
				} else {
					descriptions.emplace_back(slotKey, "(Empty Slot)");
				}
			}
		} else {
			for (uint16_t slotIndex = 0; slotIndex < totalSlots; ++slotIndex) {
				descriptions.emplace_back("Imbuement Slot " + std::to_string(slotIndex + 1), "(Empty Slot)");
			}
		}
	}

	const uint8_t itemTier = item ? item->getTier() : static_cast<uint8_t>(itemType.tier);
	if (itemTier > 0) {
		descriptions.emplace_back("Tier", std::to_string(itemTier));
	}
	if (itemType.classification > 0) {
		descriptions.emplace_back("Classification", std::to_string(itemType.classification));
	}

	if (itemType.minReqLevel > 0) {
		descriptions.emplace_back("Required Level", std::to_string(itemType.minReqLevel));
	}
	if (itemType.minReqMagicLevel > 0) {
		descriptions.emplace_back("Required Magic Level", std::to_string(itemType.minReqMagicLevel));
	}

	if (!itemType.vocationString.empty()) {
		descriptions.emplace_back("Professions", itemType.vocationString);
	}

	if (itemType.charges > 0 || itemType.showCharges) {
		uint16_t chargeCount = itemType.charges;
		if (item) {
			chargeCount = item->getCharges();
		}
		descriptions.emplace_back("Charges", std::to_string(chargeCount));
	}

	descriptions.emplace_back("Tradeable", itemType.isPickupable() ? "yes" : "no");

	std::string bodyPosition;
	if (itemType.slotPosition & SLOTP_HEAD) {
		bodyPosition = "head";
	} else if (itemType.slotPosition & SLOTP_NECKLACE) {
		bodyPosition = "necklace";
	} else if (itemType.slotPosition & SLOTP_BACKPACK) {
		bodyPosition = "backpack";
	} else if (itemType.slotPosition & SLOTP_ARMOR) {
		bodyPosition = "body";
	} else if (itemType.slotPosition & SLOTP_RIGHT) {
		bodyPosition = "right hand";
	} else if (itemType.slotPosition & SLOTP_LEFT) {
		bodyPosition = "left hand";
	} else if (itemType.slotPosition & SLOTP_LEGS) {
		bodyPosition = "legs";
	} else if (itemType.slotPosition & SLOTP_FEET) {
		bodyPosition = "feet";
	} else if (itemType.slotPosition & SLOTP_RING) {
		bodyPosition = "ring";
	} else if (itemType.slotPosition & SLOTP_AMMO) {
		bodyPosition = "amunition";
	}
	if (!bodyPosition.empty()) {
		descriptions.emplace_back("Body Position", bodyPosition);
	}

	if (cipSerial) {
		if (!itemType.elementalBond.empty()) {
			descriptions.emplace(descriptions.begin(), "Elemental Bond", itemType.elementalBond);
		}
		auto bounded = [](std::string_view value, std::size_t limit) {
			if (value.size() <= limit) {
				return value;
			}
			while (limit && (static_cast<unsigned char>(value[limit]) & 0xC0) == 0x80) {
				--limit;
			}
			return value.substr(0, limit);
		};
		NetworkMessage body;
		body.add<uint32_t>(cipSerial);
		body.add<uint16_t>(item->getClientID());
		body.addString(bounded(item->getName(), 100));
		const auto count = std::min<std::size_t>(48, descriptions.size());
		body.addByte(static_cast<uint8_t>(count));
		for (std::size_t i = 0; i < count; ++i) {
			body.addString(bounded(descriptions[i].first, 80));
			body.addString(bounded(descriptions[i].second, 200));
		}

		if (cipExtended) {
			const auto slots = static_cast<uint8_t>(std::min<uint16_t>(3, item->getImbuementSlots()));
			uint8_t subtype = 0;
			if (item->isStackable()) {
				subtype = itemCount;
			} else if (itemType.isFluidContainer() || itemType.isSplash()) {
				subtype = serverFluidToClient(static_cast<uint8_t>(item->getSubType()));
			}
			body.addByte(subtype);
			body.addByte(slots);
			const auto& active = item->getImbuements();
			const auto& definitions = Imbuements::getInstance().getDefinitions();
			for (uint8_t index = 0; index < slots; ++index) {
				uint16_t icon = 0;
				if (index < active.size() && active[index]) {
					const auto& imbue = *active[index];
					const auto found = std::find_if(definitions.begin(), definitions.end(), [&](const auto& def) {
						return def.imbuementType == imbue.imbuetype && def.baseId == imbue.baseId;
					});
					if (found != definitions.end()) {
						icon = found->iconId;
					}
				}
				body.add<uint16_t>(icon);
			}
		}
		msg.addByte(0xC8);
		msg.add<uint32_t>(CUSTOMISE_CHARACTER_MAGIC);
		msg.addByte(cipExtended ? 3 : 2);
		msg.add<uint16_t>(body.getLength());
		msg.addBytes(reinterpret_cast<const char*>(body.getBuffer() + NetworkMessage::INITIAL_BUFFER_POSITION),
		             body.getLength());
		writeToOutputBuffer(msg);
		return;
	}

	msg.addByte(static_cast<uint8_t>(descriptions.size()));
	for (const auto& [detail, description] : descriptions) {
		msg.addString(detail);
		msg.addString(description);
	}
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendMonsterPodiumWindow(const Item* podium, const Position& position, uint16_t itemId,
                                            uint8_t stackPos)
{
	if (!isAstraClient || !podium) {
		return;
	}

	auto getAttribute = [podium](std::string_view key, int64_t defaultValue = 0) {
		const auto* attribute = podium->getCustomAttribute(std::string(key));
		if (!attribute) {
			return defaultValue;
		}
		if (const auto* value = std::get_if<int64_t>(&attribute->value)) {
			return *value;
		}
		if (const auto* value = std::get_if<bool>(&attribute->value)) {
			return static_cast<int64_t>(*value);
		}
		return defaultValue;
	};

	Outfit_t currentOutfit;
	currentOutfit.lookType = static_cast<uint16_t>(getAttribute("LookType"));
	currentOutfit.lookTypeEx = static_cast<uint16_t>(getAttribute("LookTypeEx"));
	currentOutfit.lookHead = static_cast<uint8_t>(getAttribute("LookHead"));
	currentOutfit.lookBody = static_cast<uint8_t>(getAttribute("LookBody"));
	currentOutfit.lookLegs = static_cast<uint8_t>(getAttribute("LookLegs"));
	currentOutfit.lookFeet = static_cast<uint8_t>(getAttribute("LookFeet"));
	currentOutfit.lookAddons = static_cast<uint8_t>(getAttribute("LookAddons"));

	const uint16_t currentRaceId = static_cast<uint16_t>(getAttribute("PodiumMonsterRaceId"));
	const bool bossPodium = itemId == 38707;

	std::map<uint16_t, const MonsterType*> availableMonsters;
	for (const auto& [_, monsterType] : g_monsters.monsters) {
		if (monsterType && monsterType->raceId > 0 && monsterType->raceId <= std::numeric_limits<uint16_t>::max()) {
			availableMonsters.insert_or_assign(static_cast<uint16_t>(monsterType->raceId), monsterType.get());
		}
	}

	NetworkMessage msg;
	msg.addByte(0xC2);
	msg.add<uint16_t>(currentOutfit.lookType);
	if (currentOutfit.lookType != 0) {
		msg.addByte(currentOutfit.lookHead);
		msg.addByte(currentOutfit.lookBody);
		msg.addByte(currentOutfit.lookLegs);
		msg.addByte(currentOutfit.lookFeet);
		msg.addByte(currentOutfit.lookAddons);
	} else {
		msg.add<uint16_t>(currentOutfit.lookTypeEx);
	}
	msg.add<uint16_t>(0);
	msg.addByte(bossPodium);
	const size_t monsterCount = std::min<size_t>(availableMonsters.size(), std::numeric_limits<uint16_t>::max());
	msg.add<uint16_t>(static_cast<uint16_t>(monsterCount));
	size_t sentMonsters = 0;
	for (const auto& [raceId, monsterType] : availableMonsters) {
		if (sentMonsters++ >= monsterCount) {
			break;
		}
		msg.add<uint16_t>(raceId);
		if (bossPodium) {
			msg.addString(monsterType->name);
			const Outfit_t& outfit = monsterType->info.outfit;
			msg.add<uint16_t>(outfit.lookType);
			if (outfit.lookType != 0) {
				msg.addByte(outfit.lookHead);
				msg.addByte(outfit.lookBody);
				msg.addByte(outfit.lookLegs);
				msg.addByte(outfit.lookFeet);
				msg.addByte(outfit.lookAddons);
			} else {
				msg.add<uint16_t>(outfit.lookTypeEx);
			}
		}
	}
	msg.addPosition(position);
	msg.add<uint16_t>(itemId);
	msg.addByte(stackPos);
	// Trailing podium flags layout contract (matches AstraClient protocol.lua and parseSetMonsterPodium):
	// U8 direction, U8 podiumVisible, U8 monsterVisible
	msg.addByte(static_cast<uint8_t>(getAttribute("LookDirection", DIRECTION_SOUTH)));
	msg.addByte(static_cast<uint8_t>(getAttribute("PodiumVisible", 1) != 0));
	msg.addByte(static_cast<uint8_t>(getAttribute("MonsterVisible", currentRaceId != 0) != 0));
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendUpdatedVIPStatus(uint32_t guid, VipStatus_t newStatus)
{
	NetworkMessage msg;
	msg.addByte(newStatus == VIPSTATUS_ONLINE ? 0xD3 : 0xD4);
	msg.add<uint32_t>(guid);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendVIP(uint32_t guid, std::string_view name, VipStatus_t status)
{
	NetworkMessage msg;
	msg.addByte(0xD2);
	msg.add<uint32_t>(guid);
	msg.addString(name);
	msg.addByte(status);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendAnimatedText(std::string_view message, const Position& pos, TextColor_t color)
{
	if (!canSee(pos)) {
		return;
	}
	if (message.size() <= 256) {
		SmallNetworkMessage<265> msg;
		msg.addByte(0x84);
		msg.addPosition(pos);
		msg.addByte(color);
		msg.addString(message);
		writeToOutputBuffer(msg.bytes());
		return;
	}

	NetworkMessage msg;
	msg.addByte(0x84);
	msg.addPosition(pos);
	msg.addByte(color);
	msg.addString(message);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendCipItemState(const Item& item)
{
	if (!canSendCipItemIndicators()) {
		return;
	}
	NetworkMessage msg;
	if (item.getParent() == player.get()) {
		const auto index = player->getThingIndex(&item);
		if (index < CONST_SLOT_FIRST || index > CONST_SLOT_LAST) {
			return;
		}
		addCipItemStateHeader(msg, DllItemTierUpdate::Inventory, static_cast<uint8_t>(index), CIP_ITEM_STATE_SIZE);
	} else if (const auto* container = dynamic_cast<const Container*>(item.getParent())) {
		const auto cid = player->getContainerID(container);
		if (cid < 0 || cid >= 16) {
			return;
		}
		const auto index = container->getThingIndex(&item) - player->getContainerIndex(static_cast<uint8_t>(cid));
		if (index < 0 || static_cast<uint32_t>(index) >= DLL_CONTAINER_ITEM_LIMIT) {
			return;
		}
		addCipItemStateHeader(msg, DllItemTierUpdate::ReplaceItem, static_cast<uint8_t>(cid), 1 + CIP_ITEM_STATE_SIZE);
		msg.addByte(static_cast<uint8_t>(index));
	} else {
		return;
	}
	addCipItemStateRecord(msg, &item, supportsDllMagiciansForge);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendCipActionCooldown(uint8_t kind, uint16_t id, uint32_t time)
{
	NetworkMessage msg;
	addCipIndicatorHeader(msg, kind, 0, sizeof(uint16_t) + sizeof(uint32_t));
	msg.add<uint16_t>(id);
	msg.add<uint32_t>(time);
	writeToOutputBuffer(msg);
}

void ProtocolGame::updateCipExhaustion(uint32_t channel)
{
	if ((channel != EXHAUST_OPENCONTAINER && channel != EXHAUST_USEITEM && channel != EXHAUST_POTION &&
	     channel != EXHAUST_RUNE && channel != EXHAUST_MOVEITEM) || !canSendCipItemIndicators()) {
		return;
	}

	const auto now = OTSYS_TIME();
	int64_t remaining = 0;
	for (const auto& condition : player->conditions) {
		if (condition->getType() == CONDITION_EXHAUST_WEAPON && condition->getSubId() == channel) {
			remaining = std::max(remaining, condition->getEndTime() - now);
		}
	}
	sendCipActionCooldown(CIP_USE_COOLDOWN, static_cast<uint16_t>(channel),
	                      static_cast<uint32_t>(std::min<int64_t>(remaining, UINT32_MAX)));
}

void ProtocolGame::sendCipCooldownSnapshot()
{
	if (!canSendCipItemIndicators()) {
		return;
	}
	const auto now = OTSYS_TIME();
	for (const auto& condition : player->conditions) {
		const auto remaining = condition->getEndTime() - now;
		const auto id = condition->getSubId();
		if (remaining <= 0 || remaining > std::numeric_limits<uint32_t>::max() || id > 65535) {
			continue;
		}
		const auto time = static_cast<uint32_t>(remaining);
		switch (condition->getType()) {
			case CONDITION_SPELLCOOLDOWN: sendSpellCooldown(static_cast<uint16_t>(id), time); break;
			case CONDITION_SPELLGROUPCOOLDOWN: sendSpellGroupCooldown(static_cast<SpellGroup_t>(id), time); break;
			default: break;
		}
	}
	for (const auto channel : {EXHAUST_OPENCONTAINER, EXHAUST_USEITEM, EXHAUST_POTION, EXHAUST_RUNE, EXHAUST_MOVEITEM}) {
		if (player->hasCondition(CONDITION_EXHAUST_WEAPON, channel)) {
			updateCipExhaustion(channel);
		}
	}
}

void ProtocolGame::sendSpellCooldown(uint16_t spellId, uint32_t time)
{
	if (canSendCipItemIndicators()) {
		sendCipActionCooldown(CIP_SPELL_COOLDOWN, spellId, time);
		return;
	}
	if (!isOTC) {
		return;
	}

	const bool wideSpellIds = usesExtendedSpellCooldownIds();
	if (!wideSpellIds && spellId > std::numeric_limits<uint8_t>::max()) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0xA4);
	if (wideSpellIds) {
		msg.add<uint16_t>(spellId);
	} else {
		msg.addByte(static_cast<uint8_t>(spellId));
	}
	msg.add<uint32_t>(time);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendSpellGroupCooldown(SpellGroup_t groupId, uint32_t time)
{
	if (canSendCipItemIndicators()) {
		sendCipActionCooldown(CIP_GROUP_COOLDOWN, groupId, time);
		return;
	}
	if (!isOTC) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0xA5);
	msg.addByte(groupId);
	msg.add<uint32_t>(time);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendStanceProtocol(const std::vector<uint16_t>& spellIds)
{
	if (!isAstraClient) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0xC1);
	msg.addByte(0x02);
	msg.addByte(static_cast<uint8_t>(std::min<std::size_t>(spellIds.size(), 255)));
	for (std::size_t i = 0; i < spellIds.size() && i < 255; ++i) {
		msg.add<uint16_t>(spellIds[i]);
	}
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendBannerType(Banner_t bannerType)
{
	if (!isAstraClient || bannerType == BANNER_TYPE_NONE) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0x75);
	msg.addByte(SCREENSHOT_AND_BANNER_TYPE_BANNER_INFO);
	msg.addByte(bannerType);
	writeToOutputBuffer(msg);
}

namespace {
void writeCipProgressionHeader(NetworkMessage& body, uint8_t kind)
{
	body.add<uint32_t>(0x31535042); // BPS1
	body.addByte(1);
	body.addByte(kind);
}

void wrapCipProgression(NetworkMessage& msg, const NetworkMessage& body)
{
	msg.addByte(0x37);
	msg.add<uint16_t>(body.getLength());
	msg.addBytes(reinterpret_cast<const char*>(body.getBuffer() + NetworkMessage::INITIAL_BUFFER_POSITION),
	             body.getLength());
}

void writeCipUnlock(NetworkMessage& msg, uint8_t category, uint32_t value, std::string_view name)
{
	NetworkMessage body;
	writeCipProgressionHeader(body, 7);
	body.addByte(category);
	body.add<uint32_t>(value);
	body.addString(name);
	wrapCipProgression(msg, body);
}
} // namespace

void ProtocolGame::sendScreenshotAndBannerUnlockedCosmetic(std::string_view skinName, uint16_t lookType,
                                                           uint8_t skinType)
{
	if (skinName.empty() || lookType == 0 || skinType > 3) {
		return;
	}
	if (supportsDllProgressionProtocol() && skinName.size() <= 100) {
		NetworkMessage msg;
		const uint8_t category = skinType == 0 ? 4 : skinType == 3 ? 6 : 5;
		writeCipUnlock(msg, category, lookType, skinName);
		writeToOutputBuffer(msg);
		return;
	}
	if (!isAstraClient) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0x75);
	msg.addByte(SCREENSHOT_AND_BANNER_TYPE_COSMETIC);
	msg.add<uint16_t>(lookType);
	msg.addString(skinName);
	msg.addByte(skinType);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendScreenshotAndBannerUpLevel(uint16_t level)
{
	if (!isAstraClient || level == 0) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0x75);
	msg.addByte(SCREENSHOT_AND_BANNER_TYPE_LEVEL);
	msg.add<uint16_t>(level);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendScreenshotAndBannerUpSkill(skills_t skill, uint16_t level)
{
	if (!isAstraClient || level == 0) {
		return;
	}

	uint8_t clientSkill = 0;
	switch (skill) {
		case SKILL_MAGLEVEL: clientSkill = 1; break;
		case SKILL_SWORD: clientSkill = 2; break;
		case SKILL_CLUB: clientSkill = 3; break;
		case SKILL_AXE: clientSkill = 4; break;
		case SKILL_FIST: clientSkill = 5; break;
		case SKILL_DISTANCE: clientSkill = 6; break;
		case SKILL_SHIELD: clientSkill = 7; break;
		case SKILL_FISHING: clientSkill = 8; break;
		default: return;
	}

	NetworkMessage msg;
	msg.addByte(0x75);
	msg.addByte(SCREENSHOT_AND_BANNER_TYPE_SKILL);
	msg.addByte(clientSkill);
	msg.add<uint16_t>(level);
	writeToOutputBuffer(msg);
}

bool BestiaryNotificationProtocol::writeProgress(NetworkMessage& msg, const BestiaryCreatureInfo& info,
                                                 uint8_t progressLevel, bool isBoss, bool includeCreatureData)
{
	if (info.raceId == 0 || progressLevel == 0) {
		return false;
	}

	msg.addByte(0x75);
	msg.addByte(isBoss ? SCREENSHOT_AND_BANNER_TYPE_BOSSTIARY_PROGRESS :
	                       SCREENSHOT_AND_BANNER_TYPE_BESTIARY_PROGRESS);
	msg.add<uint16_t>(info.raceId);
	msg.addByte(progressLevel);
	if (includeCreatureData) {
		msg.addString(info.name);
		msg.add<uint16_t>(info.lookType);
		if (info.lookType != 0) {
			msg.addByte(info.lookHead);
			msg.addByte(info.lookBody);
			msg.addByte(info.lookLegs);
			msg.addByte(info.lookFeet);
			msg.addByte(info.lookAddons);
		} else {
			msg.addItemId(info.lookTypeEx);
		}
	}
	return true;
}

void ProtocolGame::sendScreenshotAndBannerProgressRace(const BestiaryCreatureInfo& info, uint8_t progressLevel,
                                                       bool isBoss)
{
	if (supportsDllProgressionProtocol()) {
		if (info.raceId == 0 || progressLevel == 0 || progressLevel > (isBoss ? 3 : 4) || info.name.size() > 100) {
			return;
		}
		NetworkMessage body;
		writeCipProgressionHeader(body, 5);
		body.addByte(isBoss ? 1 : 0);
		body.add<uint16_t>(info.raceId);
		body.addByte(progressLevel);
		body.add<uint16_t>(info.lookType);
		body.addByte(info.lookHead);
		body.addByte(info.lookBody);
		body.addByte(info.lookLegs);
		body.addByte(info.lookFeet);
		body.addString(info.name);
		NetworkMessage msg;
		wrapCipProgression(msg, body);
		writeToOutputBuffer(msg);
		return;
	}
	if (!isAstraClient) {
		return;
	}

	NetworkMessage msg;
	if (!BestiaryNotificationProtocol::writeProgress(msg, info, progressLevel, isBoss,
	                                                 supportsAstraBestiaryBannerCreatureData)) {
		return;
	}
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendEchoWardenReward(uint16_t raceId, uint32_t charmPoints)
{
	if (raceId == 0 || charmPoints == 0) {
		return;
	}
	if (supportsDllProgressionProtocol()) {
		NetworkMessage msg;
		writeCipUnlock(msg, 8, charmPoints, {});
		writeToOutputBuffer(msg);
		return;
	}
	if (!isAstraClient) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0x75);
	msg.addByte(SCREENSHOT_AND_BANNER_TYPE_ECHO_WARDEN);
	msg.add<uint16_t>(raceId);
	msg.add<uint32_t>(charmPoints);
	writeToOutputBuffer(msg);
}

void ProtocolGame::sendUseItemCooldown(uint32_t time)
{
	if (!isOTC) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0xA6);
	msg.add<uint32_t>(time);
	writeToOutputBuffer(msg);
}

////////////// Add common messages
void ProtocolGame::AddCreature(NetworkMessage& msg, const Creature* creature, bool known, uint32_t remove)
{
	// CIP stores these snapshots by ID. Keep the extended frame outside tile encoding.
	sendCipCreatureVisual(creature, known ? 0 : remove);
	const bool refreshEmblem = pendingCreatureEmblems.contains(creature->getID());
	if (refreshEmblem) {
		known = false;
		remove = creature->getID();
	}
	const Player* otherPlayer = creature->getPlayer();
	if (known) {
		msg.add<uint16_t>(0x62);
		msg.add<uint32_t>(creature->getID());
	} else {
		msg.add<uint16_t>(0x61);
		msg.add<uint32_t>(remove);
		msg.add<uint32_t>(creature->getID());
		if (creature->getMonster() && creature->getMonster()->getLevel() > 0) {
			msg.addString(creature->getName() + " [" + std::to_string(creature->getMonster()->getLevel()) + "]");
		} else {
			msg.addString(creature->getName());
		}
	}

	if (creature->isHealthHidden()) {
		msg.addByte(0x00);
	} else {
		msg.addByte(static_cast<uint8_t>(std::ceil(
		    (static_cast<double>(creature->getHealth()) / std::max<int32_t>(creature->getMaxHealth(), 1)) * 100)));
	}

	uint8_t direction = static_cast<uint8_t>(creature->getDirection());
	if (direction > 3) {
			direction = DIRECTION_SOUTH;
	}
	msg.addByte(direction);

	if (!creature->isInGhostMode() && !creature->isInvisible()) {
		AddOutfit(msg, creature->getCurrentOutfit());
	} else {
		static Outfit_t outfit;
		AddOutfit(msg, outfit);
	}

	LightInfo lightInfo = creature->getCreatureLight();
	if (getBoolean(ConfigManager::DEFAULT_WORLD_LIGHT)) {
		msg.addByte(player->isAccessPlayer() ? 0xFF : lightInfo.level);
	} else {
		msg.addByte(lightInfo.level);
	}
	msg.addByte(lightInfo.color);

	msg.add<uint16_t>(static_cast<uint16_t>(creature->getStepSpeed()));

	if (supportsCreatureIcons()) {
		AddCreatureIcon(msg, creature);
	}

	msg.addByte(getCreatureSkullForClient(creature));
	msg.addByte(player->getPartyShield(otherPlayer));

	if (!known) {
		auto addCreatureEmblem = [this, &msg, creature](GuildEmblems_t emblem) {
			if (!isAstraClient) {
				if (emblem == GUILDEMBLEM_MEMBER) {
					emblem = GUILDEMBLEM_ALLY;
				} else if (emblem == GUILDEMBLEM_OTHER) {
					emblem = GUILDEMBLEM_NEUTRAL;
				}
			} else if (const Monster* monster = creature->getMonster(); monster && monster->isFamiliar()) {
				msg.addByte(GUILDEMBLEM_NONE);
				return;
			}
			msg.addByte(emblem);
		};

		if (otherPlayer) {
			addCreatureEmblem(player->getGuildEmblem(otherPlayer, isAstraClient));
		} else {
			if (creature->isSummon()) {
				auto master = creature->getMaster();
				if (master) {
					Player* masterPlayer = master->getPlayer();
					if (masterPlayer) {
						if (player.get() == masterPlayer) {
							addCreatureEmblem(GUILDEMBLEM_ALLY);
						} else {
							addCreatureEmblem(GUILDEMBLEM_ENEMY);
						}
					} else {
						addCreatureEmblem(creature->getEmblem());
					}
				} else {
					addCreatureEmblem(creature->getEmblem());
				}
			} else {
				addCreatureEmblem(creature->getEmblem());
			}
		}
	}

	if (isOTC) {
		if (const auto npc = creature->getNpc()) {
			msg.addByte(npc->getSpeechBubble());
		} else {
			msg.addByte(SPEECHBUBBLE_NONE);
		}
	}

	msg.addByte(player->canWalkthroughEx(creature) ? 0x00 : 0x01);
	if (refreshEmblem) {
		pendingCreatureEmblems.erase(creature->getID());
	}
}

uint16_t ProtocolGame::getRegenerationTimeSeconds(int32_t ticks)
{
	if (ticks < 0) {
		return (std::numeric_limits<uint16_t>::max)();
	}

	return static_cast<uint16_t>(std::min<uint32_t>(static_cast<uint32_t>(ticks) / 1000,
	                                                (std::numeric_limits<uint16_t>::max)()));
}

void ProtocolGame::addDllSkillsStats(NetworkMessage& msg)
{
	if (!supportsDllSkills || !player) {
		return;
	}

	// Append only changed values to the update already being sent.
	NetworkMessage snapshot;
	snapshot.add<uint64_t>(player->getExperience());
	snapshot.add<uint16_t>(player->getBaseXpGain());
	snapshot.add<uint16_t>(player->getDisplayGrindingXpBoost());
	const uint16_t staminaMinutes = player->getStaminaMinutes();
	snapshot.add<uint16_t>(staminaMinutes > 840 ? player->getDisplayXpBoostPercent() : 0);
	uint16_t staminaRate = player->getStaminaXpBoost();
	if (getBoolean(ConfigManager::STAMINA_SYSTEM)) {
		// Match updateStamina before the first monster grants experience.
		staminaRate = staminaMinutes <= 840 ? 50 : staminaMinutes > 2400 && player->isPremium() ? 150 : 100;
	}
	snapshot.add<uint16_t>(staminaRate);
	snapshot.add<uint16_t>(player->getXpBoostTime());
	snapshot.add<uint16_t>(static_cast<uint16_t>(std::max<int32_t>(0, player->getOfflineTrainingTime()) / 60000));
	const auto speed = [](int64_t value) {
		return static_cast<uint16_t>(std::clamp<int64_t>(value, 0, std::numeric_limits<uint16_t>::max()));
	};
	snapshot.add<uint16_t>(speed(player->getSpeed()));
	snapshot.add<uint16_t>(speed(player->getBaseSpeed()));
	snapshot.add<uint32_t>(player->getWeaponAttackValue(7)); // Unarmed value used by Astra.
	snapshot.add<uint32_t>(std::max<int32_t>(0, player->getDefense()));
	snapshot.add<uint32_t>(std::max<int32_t>(0, player->getArmor()));
	snapshot.add<uint32_t>(std::max<int32_t>(0, player->getMantraTotal()));
	snapshot.add<int16_t>(static_cast<int16_t>(std::clamp<float>(player->getMitigation() * 100,
	    std::numeric_limits<int16_t>::min(), std::numeric_limits<int16_t>::max())));

	if (supportsDllSkillsV2) {
		snapshot.add<uint32_t>(player->getTemporaryXpBoostSeconds());
	}
	std::array<uint8_t, 46> data{};
	const size_t length = supportsDllSkillsV2 ? data.size() : data.size() - sizeof(uint32_t);
	if (snapshot.getLength() != length) {
		return;
	}
	std::copy_n(snapshot.getBuffer() + NetworkMessage::INITIAL_BUFFER_POSITION, length, data.begin());
	if (lastDllSkillsStats == data) {
		return;
	}
	msg.addByte(supportsDllSkillsV2 ? DLL_SKILLS_V2_SERVER_OPCODE : DLL_SKILLS_SERVER_OPCODE);
	msg.addBytes(reinterpret_cast<const char*>(data.data()), length);
	lastDllSkillsStats = data;
}

void ProtocolGame::addDllSkillDetails(NetworkMessage& msg, bool includeCombatSkills)
{
	if (!supportsDllSkillDetails || !player || isSpectator) {
		return;
	}

	// Magic uses two u32s. Fist through Fishing use two u16s each.
	// Both records end with u8 progress. Reuse the combat rows on stats-only updates.
	auto data = lastDllSkillDetails.value_or(std::array<uint8_t, DLL_SKILL_DETAILS_V2_BYTES>{});
	static_assert(2 * sizeof(uint32_t) + sizeof(uint8_t) +
	                  (SKILL_LAST - SKILL_FIRST + 1) * (2 * sizeof(uint16_t) + sizeof(uint8_t)) ==
	              DLL_SKILL_DETAILS_V1_BYTES);
	auto* out = data.data();
	const auto append = [&out](auto value) {
		std::memcpy(out, &value, sizeof(value));
		out += sizeof(value);
	};
	append(player->getBaseMagicLevel());
	append(player->getMagicLevel());
	append(std::min<uint8_t>(player->getMagicLevelPercent(), 100));
	if (includeCombatSkills || !lastDllSkillDetails) {
		for (uint8_t skill = SKILL_FIRST; skill <= SKILL_LAST; ++skill) {
			append(player->getBaseSkill(skill));
			append(player->getSkillLevel(skill));
			append(std::min<uint8_t>(player->getSkillPercent(skill), 100));
		}
	}

	if (supportsDllElementalSkills) {
		out = data.data() + DLL_SKILL_DETAILS_V1_BYTES;
		append(player->getEquipmentMagicLevel());
		append(player->getMagicLevelProgressBasisPoints());
		for (size_t index = 0; index < COMBAT_COUNT; ++index) {
			append(player->getSpecialMagicLevel(indexToCombatType(index)));
		}
	}

	if (lastDllSkillDetails == data) {
		return;
	}
	const uint16_t size = supportsDllElementalSkills ? DLL_SKILL_DETAILS_V2_BYTES : DLL_SKILL_DETAILS_V1_BYTES;
	addCipIndicatorHeader(msg, CIP_SKILL_DETAILS, supportsDllElementalSkills ? CIP_ELEMENTAL_SKILLS_VERSION : CIP_SKILL_DETAILS_VERSION, size);
	msg.addBytes(reinterpret_cast<const char*>(data.data()), size);
	lastDllSkillDetails = data;
}

void ProtocolGame::AddPlayerStats(NetworkMessage& msg)
{
	msg.addByte(0xA0);

	uint32_t health = player->getHealth();
	uint32_t maxHealth = player->getMaxHealth();
	uint32_t mana = player->getMana();
	uint32_t maxMana = player->getMaxMana();

	if (shouldSendPercentStats(player.get())) {
		health = getStatPercent(health, maxHealth);
		maxHealth = 100;
		mana = getStatPercent(mana, maxMana);
		maxMana = 100;
	}

	msg.add<uint32_t>(health);
	msg.add<uint32_t>(maxHealth);

	msg.add<uint32_t>(player->hasFlag(PlayerFlag_HasInfiniteCapacity) ? 1000000 : player->getFreeCapacity());

	msg.add<uint32_t>(std::min<uint32_t>(player->getExperience(), std::numeric_limits<int32_t>::max()));

	msg.add<uint16_t>(static_cast<uint16_t>(player->getLevel()));
	msg.addByte(player->getLevelPercent());

	if (isAstraClient || isFonticakClient) {
		msg.add<uint16_t>(player->getBaseXpGain());
		msg.add<uint16_t>(0); // voucher XP boost
		msg.add<uint16_t>(player->getDisplayGrindingXpBoost());
		msg.add<uint16_t>(player->getDisplayXpBoostPercent());
		msg.add<uint16_t>(player->getStaminaXpBoost());
	}

	msg.add<uint32_t>(mana);
	msg.add<uint32_t>(maxMana);

	msg.addByte(static_cast<uint8_t>(std::min<uint32_t>(player->getMagicLevel(), std::numeric_limits<uint8_t>::max())));
	if (isOTC) {
		msg.addByte(
		    static_cast<uint8_t>(std::min<uint32_t>(player->getBaseMagicLevel(), std::numeric_limits<uint8_t>::max())));
	}
	msg.addByte(player->getMagicLevelPercent());

	msg.addByte(player->getSoul());

	msg.add<uint16_t>(player->getStaminaMinutes());

	if (isOTC) {
		msg.add<uint16_t>(player->getBaseSpeed() / 2);
		if (isAstraClient || isFonticakClient) {
			auto condition = player->getCondition(CONDITION_REGENERATION, CONDITIONID_DEFAULT);
			msg.add<uint16_t>(getRegenerationTimeSeconds(condition ? condition->getTicks() : 0));
		}
		msg.add<uint16_t>(player->getOfflineTrainingTime() / 60 / 1000);
		if (isAstraClient || isFonticakClient) {
			msg.add<uint16_t>(player->getXpBoostTime());
			// 0x00 means boost is active and cannot be bought; 0x01 means the client may buy one.
			msg.addByte(player->getXpBoostTime() > 0 ? 0x00 : 0x01);
		}
	}

	/*msg.add<uint16_t>(player->getBaseSpeed() / 2);

	auto condition = player->getCondition(CONDITION_REGENERATION, CONDITIONID_DEFAULT);
	msg.add<uint16_t>(condition ? condition->getTicks() / 1000 : 0x00);

	msg.add<uint16_t>(player->getOfflineTrainingTime() / 60 / 1000);

	msg.add<uint16_t>(0); // xp boost time (seconds)
	msg.addByte(0); // enables exp boost in the store
	*/
}

void ProtocolGame::AddPlayerSkills(NetworkMessage& msg)
{
	msg.addByte(0xA1);

	if (!isOTC) {
		for (uint8_t i = SKILL_FIRST; i <= SKILL_LAST; ++i) {
			msg.addByte(
			    static_cast<uint8_t>(std::min<uint16_t>(player->getSkillLevel(i), std::numeric_limits<uint8_t>::max())));
			msg.addByte(player->getSkillPercent(i));
		}
	} else {
		for (uint8_t i = SKILL_FIRST; i <= SKILL_LAST; ++i) {
			msg.add<uint16_t>(std::min<uint16_t>(player->getSkillLevel(i), std::numeric_limits<uint16_t>::max()));
			msg.add<uint16_t>(player->getBaseSkill(i));
			msg.addByte(player->getSkillPercent(i));
		}

		for (uint8_t i = SPECIALSKILL_FIRST; i <= SPECIALSKILL_LAST; ++i) {
			msg.add<uint16_t>(std::min<uint16_t>(player->getSpecialSkill(i), 10000));
			msg.add<uint16_t>(0);
		}
	}
}

void ProtocolGame::AddOutfit(NetworkMessage& msg, const Outfit_t& outfit)
{
	msg.add<uint16_t>(outfit.lookType);

	if (outfit.lookType != 0) {
		msg.addByte(outfit.lookHead);
		msg.addByte(outfit.lookBody);
		msg.addByte(outfit.lookLegs);
		msg.addByte(outfit.lookFeet);
		msg.addByte(outfit.lookAddons);
	} else {
		msg.addItemId(outfit.lookTypeEx);
	}

	if (isOTC || getVersion() != 861) {
		msg.add<uint16_t>(outfit.lookMount);
	}
}

void ProtocolGame::AddWorldLight(NetworkMessage& msg, LightInfo lightInfo)
{
	msg.addByte(0x82);
	if (getBoolean(ConfigManager::DEFAULT_WORLD_LIGHT)) {
		msg.addByte(player->isAccessPlayer() ? 0xFF : lightInfo.level);
	} else {
		msg.addByte(lightInfo.level);
	}
	msg.addByte(lightInfo.color);
}

void ProtocolGame::AddCreatureLight(NetworkMessage& msg, const Creature* creature)
{
	LightInfo lightInfo = creature->getCreatureLight();

	msg.addByte(0x8D);
	msg.add<uint32_t>(creature->getID());
	if (getBoolean(ConfigManager::DEFAULT_WORLD_LIGHT)) {
		msg.addByte(player->isAccessPlayer() ? 0xFF : lightInfo.level);
	} else {
		msg.addByte(lightInfo.level);
	}
	msg.addByte(lightInfo.color);
}

// tile
void ProtocolGame::RemoveTileThing(NetworkMessage& msg, const Position& pos, uint32_t stackpos)
{
	if (stackpos >= MAX_STACKPOS_THINGS) {
		return;
	}

	msg.addByte(0x6C);
	msg.addPosition(pos);
	msg.addByte(static_cast<uint8_t>(stackpos));
}

void ProtocolGame::MoveUpCreature(NetworkMessage& msg, const Creature* creature, const Position& newPos,
                                  const Position& oldPos)
{
	if (creature != player.get() && !(spyActive_ && creature->getID() == spyTargetCreatureId_)) {
		return;
	}

	if (!creature || !creature->getTile()) {
		return;
	}

	// floor change up
	msg.addByte(0xBE);

	// going to surface
	if (newPos.z == 7) {
		int32_t skip = -1;

		// floor 7 and 6 already set
		for (int i = 5; i >= 0; --i) {
			GetFloorDescription(msg, oldPos.x - clientViewportX, oldPos.y - clientViewportY, i,
			                    (clientViewportX * 2) + 2, (clientViewportY * 2) + 2, 8 - i, skip);
		}
		if (skip >= 0) {
			msg.addByte(static_cast<uint8_t>(skip));
			msg.addByte(0xFF);
		}
	}
	// underground, going one floor up (still underground)
	else if (newPos.z > 7) {
		int32_t skip = -1;
		GetFloorDescription(msg, oldPos.x - clientViewportX, oldPos.y - clientViewportY,
		                    oldPos.getZ() - 3, (clientViewportX * 2) + 2, (clientViewportY * 2) + 2, 3,
		                    skip);

		if (skip >= 0) {
			msg.addByte(static_cast<uint8_t>(skip));
			msg.addByte(0xFF);
		}
	}

	// moving up a floor up makes us out of sync
	// west
	msg.addByte(0x68);
	GetMapDescription(oldPos.x - clientViewportX, oldPos.y - (clientViewportY - 1), newPos.z, 1,
	                  (clientViewportY * 2) + 2, msg);

	// north
	msg.addByte(0x65);
	GetMapDescription(oldPos.x - clientViewportX, oldPos.y - clientViewportY, newPos.z,
	                  (clientViewportX * 2) + 2, 1, msg);
}

void ProtocolGame::MoveDownCreature(NetworkMessage& msg, const Creature* creature, const Position& newPos,
                                    const Position& oldPos)
{
	if (creature != player.get() && !(spyActive_ && creature->getID() == spyTargetCreatureId_)) {
		return;
	}

	if (!creature || !creature->getTile()) {
		return;
	}

	// floor change down
	msg.addByte(0xBF);

	// going from surface to underground
	if (newPos.z == 8) {
		int32_t skip = -1;

		for (int i = 0; i < 3; ++i) {
			GetFloorDescription(msg, oldPos.x - clientViewportX, oldPos.y - clientViewportY,
			                    newPos.z + i, (clientViewportX * 2) + 2, (clientViewportY * 2) + 2,
			                    -i - 1, skip);
		}
		if (skip >= 0) {
			msg.addByte(static_cast<uint8_t>(skip));
			msg.addByte(0xFF);
		}
	}
	// going further down
	else if (newPos.z > oldPos.z && newPos.z > 8 && newPos.z < 14) {
		int32_t skip = -1;
		GetFloorDescription(msg, oldPos.x - clientViewportX, oldPos.y - clientViewportY, newPos.z + 2,
		                    (clientViewportX * 2) + 2, (clientViewportY * 2) + 2, -3, skip);

		if (skip >= 0) {
			msg.addByte(static_cast<uint8_t>(skip));
			msg.addByte(0xFF);
		}
	}

	// moving down a floor makes us out of sync
	// east
	msg.addByte(0x66);
	GetMapDescription(oldPos.x + (clientViewportX + 1), oldPos.y - (clientViewportY + 1), newPos.z, 1,
	                  (clientViewportY * 2) + 2, msg);

	// south
	msg.addByte(0x67);
	GetMapDescription(oldPos.x - clientViewportX, oldPos.y + (clientViewportY + 1), newPos.z,
	                  (clientViewportX * 2) + 2, 1, msg);
}

void ProtocolGame::AddShopItem(NetworkMessage& msg, const ShopInfo& item)
{
	const ItemType& it = Item::items[item.itemId];
	msg.add<uint16_t>(it.id);

	if (it.isSplash() || it.isFluidContainer()) {
		msg.addByte(serverFluidToClient(static_cast<uint8_t>(item.subType)));
	} else {
		msg.addByte(0x00);
	}

	msg.addString(item.realName);
	msg.add<uint32_t>(it.weight);
	msg.add<uint32_t>(static_cast<uint32_t>(std::max<int64_t>(item.buyPrice, 0)));
	msg.add<uint32_t>(static_cast<uint32_t>(std::max<int64_t>(item.sellPrice, 0)));
}

void ProtocolGame::parseExtendedOpcode(NetworkMessage& msg)
{
	uint8_t opcode = msg.getByte();
	auto buffer = msg.getString();
	// Opt-in viewport; older clients retain the standard wire layout.
	if (opcode == 245 && (buffer == "black-view:1" || buffer == "black-view:0")) {
		if ((isAstraClient || isOTCv8 || isMehah) && !isSpectator && player) {
			setExtendedView(buffer == "black-view:1");
		}
		return;
	}

	if (opcode == HELPER_OPCODE_CAST_ON_FOOT) {
		helperCastOnFootNextSay = buffer.empty() || isEnabledHelperBuffer(buffer);
		return;
	}

	const auto helperStateStorageKey = getHelperStateStorageKey(opcode);

	// process additional opcodes via lua script event
	if (helperStateStorageKey) {
		player->setStorageValue(*helperStateStorageKey,
		                        std::optional<int64_t>{isEnabledHelperBuffer(buffer) ? 1 : 0});
	}
	g_game.parsePlayerExtendedOpcode(player->getID(), opcode, buffer);
}

void ProtocolGame::setExtendedView(bool enabled)
{
	if (extendedView == enabled) return;
	extendedView = enabled;
	if (enabled) extendedViewers.fetch_add(1, std::memory_order_relaxed);
	else extendedViewers.fetch_sub(1, std::memory_order_relaxed);
	clientViewportX = enabled ? 24 : 8;
	clientViewportY = enabled ? 14 : 6;
	NetworkMessage msg;
	msg.addByte(0x42);
	msg.addByte(static_cast<uint8_t>(clientViewportX * 2));
	msg.addByte(static_cast<uint8_t>(clientViewportY * 2));
	writeToOutputBuffer(msg);
	sendMapDescription(player->getPosition());
}

void ProtocolGame::sendNewPing(uint32_t pingId)
{
	// if (!isOTCv8) return;

	SmallNetworkMessage<5> msg;
	msg.addByte(0x40);
	msg.add<uint32_t>(pingId);
	writeToOutputBuffer(msg.bytes());
}

void ProtocolGame::sendExtendedOpcode(uint8_t opcode, std::string_view data)
{
	if (!isOTCv8 && !isOTC && !isAstraClient) {
		return;
	}

	if (data.size() > 65535) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0x32);
	msg.addByte(opcode);
	msg.addString(data);
	writeToOutputBuffer(msg);
}

void ProtocolGame::parseNewPing(NetworkMessage& msg)
{
	uint32_t pingId = msg.get<uint32_t>();
	if (g_game.getGameState() == GAME_STATE_NORMAL && player) {
		sendNewPing(pingId);
	}
}

void ProtocolGame::parseCustomClientPing(NetworkMessage& msg)
{
	const auto pingId = readCustomPingId(msg);
	if (!pingId || g_game.getGameState() != GAME_STATE_NORMAL || !player) {
		return;
	}

	// ProtocolGame packet state is dispatcher-owned. Only the first pong for an
	// ID that this connection actually issued may refresh keepalive or get an ACK.
	if (receiveCustomPong(*pingId, OTSYS_TIME()) == CustomPongResult::Accepted) {
		g_game.playerReceivePing(player->getID());
		sendCustomClientPing(*pingId);
	}
}

std::optional<uint32_t> ProtocolGame::readCustomPingId(NetworkMessage& msg)
{
	if (getReadableBytes(msg) < sizeof(uint32_t)) {
		return std::nullopt;
	}
	return msg.get<uint32_t>();
}

// OTCv8 and Mehah
void ProtocolGame::sendFeatures(bool advertiseAstraItemState)
{
	zoneWeatherFeatureEnabled = false;

	if (isMehah && !isOTCv8) {
		std::unordered_map<GameFeature, bool> features;
		features[GameFeature::ContainerPagination] = true;
		features[GameFeature::BrowseField] = true;
		features[GameFeature::ThingUpgradeClassification] = shouldSendThingUpgradeClassification();

		NetworkMessage msg;
		msg.addByte(0x43);
		msg.add<uint16_t>(features.size());
		for (auto& feature : features) {
			msg.addByte(static_cast<uint8_t>(feature.first));
			msg.addByte(feature.second ? 1 : 0);
		}
		writeToOutputBuffer(msg);
		return;
	}

	if (!isOTCv8 && !isAstraClient && !isFonticakClient) return;

	std::unordered_map<GameFeature, bool> features;
	features[GameFeature::ExtendedOpcode] = true;
	features[GameFeature::SkillsBase] = true;
	features[GameFeature::PlayerMounts] = true;
	features[GameFeature::MagicEffectU16] = true;
	features[GameFeature::OfflineTrainingTime] = true;
	features[GameFeature::DoubleSkills] = true;
	features[GameFeature::BaseSkillU16] = true;
	features[GameFeature::AdditionalSkills] = true;
	features[GameFeature::ExtendedClientPing] = true;
	features[GameFeature::CreatureIcons] = true;
	features[GameFeature::ContainerPagination] = true;
	features[GameFeature::BrowseField] = true;
	if (isAstraClient || isFonticakClient) {
		features[GameFeature::PlayerRegenerationTime] = true;
		features[GameFeature::ExperienceBonus] = true;
	}
	if (isAstraClient) {
		features[GameFeature::PlayerFamiliars] = true;
		features[GameFeature::AstraCreatureIcons] = true;
		features[GameFeature::AstraQuiverCountU16] = true;
		features[GameFeature::AstraOutfitStoreMode] = true;
		features[GameFeature::AstraShopCountU16] = true;
		features[GameFeature::DoubleShopSellAmount] = true;
		if (supportsAstraShopBuyAmountU16) {
			features[GameFeature::AstraShopBuyAmountU16] = true;
		}
		if (supportsAstraStoreBasePrice) {
			features[GameFeature::AstraStoreBasePrice] = true;
		}
		if (supportsAstraBestiaryBannerCreatureData) {
			features[GameFeature::AstraBestiaryBannerCreatureData] = true;
		}
		if (supportsAstraExtendedSpellIds) {
			features[GameFeature::AstraExtendedSpellIds] = true;
		}
		if (supportsAstraSingleCreatureMarks) {
			features[GameFeature::AstraSingleCreatureMarks] = true;
		}
		if (supportsAstraEchoRaidVisuals) {
			features[GameFeature::AstraEchoRaidVisuals] = true;
		}
	}
	// Fonticak outfit familiar extension (feature id 138) and quiver count (feature id 141).
	if (isFonticakClient) {
		features[GameFeature::PlayerFamiliars] = true;
		features[GameFeature::AstraQuiverCountU16] = true;
		features[GameFeature::AstraOutfitStoreMode] = true;
		features[GameFeature::DoubleShopSellAmount] = true;
	}
	// ID 133 means creature icons in Astra. Never overwrite its feature or
	// append Fonticak's source byte to Astra/CIP effect packets.
	if (shouldSendEffectSource()) {
		features[GameFeature::EffectSource] = true;
	}
	// Loot highlight container types (OTC GameContainerTypes) — negotiated per client.
	if (isAstraClient || isFonticakClient) {
		supportsContainerTypes = true;
		if (isAstraClient) {
			// Astra client maps 146 to GameContainerTypes (106 is GameOutfitShaders).
			features[GameFeature::AstraContainerTypes] = true;
		}
		if (isFonticakClient) {
			features[GameFeature::ContainerTypes] = true;
		}
	}
	if (supportsGameStoreHighlights) {
		features[GameFeature::IngameStoreHighlights] = true;
	}
	if (supportsNativeZoneWeather()) {
		features[GameFeature::ZoneWeather] = true;
		zoneWeatherFeatureEnabled = true;
	}
	if (advertiseAstraItemState && (isAstraClient || isFonticakClient) &&
	    getBoolean(ConfigManager::ASTRA_ITEM_STATE_ENABLED)) {
		features[GameFeature::DisplayItemDuration] = true;
		features[GameFeature::DisplayItemCharges] = true;
		if (isAstraClient || isFonticakClient) {
			features[GameFeature::PackedPlayerInventory] = true;
		}
		if (isAstraClient) {
			features[GameFeature::AstraItemMetadata] = true;
		}
	}
	features[GameFeature::QuickLootFlags] = shouldSendQuickLootFlags();
	features[GameFeature::ThingUpgradeClassification] = shouldSendThingUpgradeClassification();
	features[GameFeature::ItemTierByte] = shouldSendItemTierByte();
	if (getBoolean(ConfigManager::WEAPON_PROFICIENCY_SYSTEM_ENABLED)) {
		features[GameFeature::Proficiency] = true;
	}

	if (features.empty()) return;

	NetworkMessage msg;
	msg.addByte(0x43);
	msg.add<uint16_t>(features.size());
	for (auto& feature : features) {
		msg.addByte(static_cast<uint8_t>(feature.first));
		msg.addByte(feature.second ? 1 : 0);
	}
	writeToOutputBuffer(msg);
}

void ProtocolGame::spectatorTurn(uint8_t direction)
{
	std::vector<std::string> candidates;
	candidates.reserve(32);

	for (const auto& player : g_game.getPlayers()) {
		if (player->isRemoved() || !player->client->protocol())
			continue;

		if (!player->client->isBroadcasting())
			continue;

		if (!player->client->password().empty())
			continue;

		if (player->client->isBanned(getIP()))
			continue;

		candidates.push_back(player->getName());
	}

	int index = 0;
	std::ranges::sort(candidates);
	for (int i = 0; i < static_cast<int>(candidates.size()); ++i) {
		if (candidates[i] == player->getName()) {
			index = i;
			break;
		}
	}

	if (candidates.size() < 2) {
		return;
	}

	int dir = 0;
	if (direction == 0 || direction == 1) {
		dir = 1;
	}
	if (direction == 2 || direction == 3) {
		dir = -1;
	}
	if (index == 0 && dir == -1) {
		dir = 0;
	}

	auto _player = g_game.getPlayerByName(candidates[(index + dir) % candidates.size()]);
	if (!_player || player.get() == _player.get()) {
		return;
	}

	const auto& openedContainers = player->getOpenContainers();
	for (const auto& it : openedContainers) {
		sendCloseContainer(it.first);
	}

	player->client->removeSpectator(getThis());
	player = _player;

	knownCreatureSet.clear();
	cipBattleTraits.clear();
	pendingCreatureEmblems.clear();
	sendAddCreature(player.get(), player->getPosition(), 0, CONST_ME_NONE);
	sendCastChannel();
	syncOpenContainers();

	player->client->addSpectator(getThis());
}

void ProtocolGame::parseSpectatorSay(NetworkMessage& msg)
{
	std::string receiver;
	uint16_t channelId;

	SpeakClasses type = static_cast<SpeakClasses>(msg.getByte());
	switch (type) {
		case TALKTYPE_PRIVATE:
		case TALKTYPE_PRIVATE_RED:
			receiver = msg.getString();
			channelId = 0;
			break;

		case TALKTYPE_CHANNEL_Y:
		case TALKTYPE_CHANNEL_R1:
		case TALKTYPE_CHANNEL_R2:
			channelId = msg.get<uint16_t>();
			break;

		default:
			channelId = 0;
			break;
	}

	const std::string text(msg.getString());
	if (text.length() > 255) {
		return;
	}

	spectatorSay(text, channelId);
}

void ProtocolGame::spectatorSay(std::string_view text, uint16_t channelId)
{
	if (channelId != CHANNEL_CAST || !player || !player->client) {
		return;
	}

	player->client->spectatorSay(getThis(), text);
}

void ProtocolGame::sendCastChannel()
{
	sendChannel(CHANNEL_CAST, "Cast Channel");
}

bool ProtocolGame::canProcessCastSwitch()
{
	const int64_t now = OTSYS_TIME();
	if (now < nextCastSwitchTime) {
		if (now >= nextCastSwitchCooldownMessageTime) {
			sendTextMessage(MESSAGE_STATUS_SMALL, "You are switching casts too fast. Please wait before switching again.");
			nextCastSwitchCooldownMessageTime = nextCastSwitchTime;
		}
		return false;
	}

	nextCastSwitchTime = now + CAST_SWITCH_COOLDOWN_MS;
	nextCastSwitchCooldownMessageTime = 0;
	return true;
}

bool ProtocolGame::shouldResyncCastChannelOnSwitch() const
{
	if (isOTC) {
		return false;
	}

	return !isOtclientOperatingSystem(clientOperatingSystem);
}

void ProtocolGame::syncOpenContainers()
{
	const auto& openContainers = player->getOpenContainers();
	for (const auto& it : openContainers) {
		auto openContainer = it.second;
		auto container = openContainer.container.lock();
		if (!container) {
			continue;
		}
		bool hasParent = containerHasParent(container.get(), player.get());
		sendContainer(it.first, container.get(), hasParent, openContainer.index);
	}
}

void ProtocolGame::sendWelcomeMessage()
{
	std::string message = "Welcome to the Live Cast System!\n\n"
		"Do you know you can use CTRL + ARROWS to switch casts?\n\n"
		"Use Ctrl + setas para alternar entre as transmissões.\n\n"
		"Type /commands in the cast channel to see available commands.";
	TextMessage textMessage(MESSAGE_EVENT_ADVANCE, message);
	sendTextMessage(textMessage);
}

void ProtocolGame::parseSwitchCast(uint8_t direction)
{
	if (!player || !player->client) {
		return;
	}

	std::vector<Player*> casters = g_game.getLiveCasters("");
	if (casters.empty()) {
		sendTextMessage(MESSAGE_STATUS_SMALL, "No live casts available.");
		return;
	}

	auto it = std::find(casters.begin(), casters.end(), player.get());
	if (it == casters.end()) {
		if (!casters.empty()) {
			Player* newCaster = casters[0];
			if (newCaster && newCaster != player.get()) {
				player->client->removeSpectator(getThis());
				player->client->sendCastMessage(spectator_name, spectator_name + " has left the cast.", TALKTYPE_CHANNEL_O);
					knownCreatureSet.clear();
					cipBattleTraits.clear();
					pendingCreatureEmblems.clear();
				player = g_game.getCreatureSharedRef<Player>(newCaster);
				player->client->addSpectator(getThis());
				sendAddCreature(player.get(), player->getPosition(), 0, CONST_ME_NONE);
				syncOpenContainers();
				if (shouldResyncCastChannelOnSwitch()) {
					sendCastChannel();
				}
				player->client->sendCastMessage(spectator_name, spectator_name + " has joined the cast.", TALKTYPE_CHANNEL_O);
				sendMagicEffect(player->getPosition(), CONST_ME_TELEPORT);
			}
		}
		return;
	}

	size_t currentIndex = std::distance(casters.begin(), it);
	size_t newIndex;
	if (direction == 1) {
		newIndex = (currentIndex + 1) % casters.size();
	} else {
		newIndex = (currentIndex == 0) ? casters.size() - 1 : currentIndex - 1;
	}

	if (newIndex == currentIndex) {
		sendTextMessage(MESSAGE_STATUS_SMALL, "No other casts available.");
		return;
	}

	Player* newCaster = casters[newIndex];
	if (!newCaster || newCaster == player.get()) {
		return;
	}

	player->client->removeSpectator(getThis());
	player->client->sendCastMessage(spectator_name, spectator_name + " has left the cast.", TALKTYPE_CHANNEL_O);
	knownCreatureSet.clear();
	cipBattleTraits.clear();
	pendingCreatureEmblems.clear();
	player = g_game.getCreatureSharedRef<Player>(newCaster);
	player->client->addSpectator(getThis());
	sendAddCreature(player.get(), player->getPosition(), 0, CONST_ME_NONE);
	syncOpenContainers();
	if (shouldResyncCastChannelOnSwitch()) {
		sendCastChannel();
	}
	player->client->sendCastMessage(spectator_name, spectator_name + " has joined the cast.", TALKTYPE_CHANNEL_O);
	sendMagicEffect(player->getPosition(), CONST_ME_TELEPORT);

	std::stringstream ss;
	ss << "Switched to cast: " << player->getName();
	sendTextMessage(MESSAGE_STATUS_CONSOLE_BLUE, ss.str());
}

void ProtocolGame::parseImbuementDurations(NetworkMessage& msg)
{
	const bool open = msg.getByte() != 0;
	imbuementTrackerOpen = open;
	if (open) {
		sendImbuementDurations();
	}
}

void ProtocolGame::sendImbuementDurations(slots_t updatedSlot, const Item* updatedItem)
{
	if (!player || !imbuementTrackerOpen) {
		return;
	}

	NetworkMessage msg;
	msg.addByte(0x5D); // GameServerImbuementDurations = 93

	const slots_t slots[] = {
		CONST_SLOT_HEAD,
		CONST_SLOT_BACKPACK,
		CONST_SLOT_ARMOR,
		CONST_SLOT_RIGHT,
		CONST_SLOT_LEFT,
		CONST_SLOT_FEET
	};

	std::vector<std::pair<slots_t, const Item*>> trackedItems;
	for (slots_t slot : slots) {
		const Item* item = (slot == updatedSlot) ? updatedItem : player->getInventoryItem(slot);
		if (item && item->getImbuementSlots() > 0) {
			trackedItems.push_back({slot, item});
		}
	}

	msg.addByte(static_cast<uint8_t>(trackedItems.size()));

	for (const auto& p : trackedItems) {
		slots_t slot = p.first;
		const Item* item = p.second;

		msg.addByte(static_cast<uint8_t>(slot));
		appendItem(msg, item);

		uint16_t totalSlots = item->getImbuementSlots();
		msg.addByte(static_cast<uint8_t>(totalSlots));

		const auto& imbuements = const_cast<Item*>(item)->getImbuements();
		for (uint16_t slotIndex = 0; slotIndex < totalSlots; ++slotIndex) {
			if (slotIndex < imbuements.size()) {
				const auto& imb = imbuements[slotIndex];
				msg.addByte(1); // slotImbued = true

				// Find definition
				const ImbuementDefinition* def = nullptr;
				for (const auto& d : Imbuements::getInstance().getDefinitions()) {
					if (d.imbuementType == imb->imbuetype && d.baseId == imb->baseId) {
						def = &d;
						break;
					}
				}

				if (def) {
					msg.addString(def->name);
					msg.add<uint16_t>(def->iconId);
				} else {
					msg.addString("Imbuement");
					msg.add<uint16_t>(0);
				}

				msg.add<uint32_t>(imb->duration);
				msg.addByte(1); // state: decaying
			} else {
				msg.addByte(0); // slotImbued = false
			}
		}
	}

	writeToOutputBuffer(msg);
}
