#include "otpch.h"

#include "protocolgame.h"

#include "ascension.h"
#include "player.h"

namespace Ascension::Wire {
namespace {
constexpr uint8_t Opcode = 0x56;
constexpr uint8_t Version = 4; // 1 Upgrade Forge, 2 Magicians Forge, 3 Roulette
constexpr uint32_t Capability = 0x31435341; // ASC1
constexpr uint32_t ExtendedCapability = 0x32435341; // ASC2
constexpr auto RequestInterval = std::chrono::milliseconds(200);

enum class Request : uint8_t { View = 1, Contribute, Reroll, Switch, Stash, History, Contributors };
enum class Reply : uint8_t { State = 1, History, Contributors, Changed };

uint32_t seconds(int64_t value)
{
	return static_cast<uint32_t>(std::clamp<int64_t>(value, 0, std::numeric_limits<uint32_t>::max()));
}

void addAmount(NetworkMessage& body, const Amount& amount)
{
	body.add<uint64_t>(amount.gold);
	body.add<uint64_t>(amount.items);
}

std::string frame(const NetworkMessage& body)
{
	std::string bytes;
	bytes.reserve(body.getLength() + 3);
	bytes.push_back(static_cast<char>(Opcode));
	bytes.push_back(static_cast<char>(body.getLength() & 0xFF));
	bytes.push_back(static_cast<char>(body.getLength() >> 8));
	bytes.append(reinterpret_cast<const char*>(body.getBuffer() + NetworkMessage::INITIAL_BUFFER_POSITION),
	             body.getLength());
	return bytes;
}

NetworkMessage start(Reply kind, uint32_t request)
{
	NetworkMessage body;
	body.addByte(Version);
	body.addByte(static_cast<uint8_t>(kind));
	body.add<uint32_t>(request);
	return body;
}
} // namespace

std::string encodeState(Player& player, uint32_t request, uint8_t result, bool includeSelection)
{
	auto body = start(Reply::State, request);
	body.addByte(result);
	if (result == static_cast<uint8_t>(Result::Busy)) {
		body.addByte(0); // no state follows
	} else {
		const auto view = g_ascension.view(player);
		const auto guild = player.getGuild();
		body.addByte(1);
		body.add<uint32_t>(view.season);
		body.add<uint32_t>(seconds(view.secondsLeft));
		body.add<uint32_t>(view.minLevel);
		body.add<uint32_t>(view.guildMinMembers);
		body.addByte(static_cast<uint8_t>(view.profile.mode));
		body.add<uint32_t>(view.profile.revision);
		body.addString(guild ? guild->getName() : std::string{});
		body.add<uint32_t>(view.members);
		body.add<uint32_t>(seconds(view.guildWait));
		body.add<uint64_t>(view.switchGold);
		body.add<uint32_t>(seconds(view.switchWait));
		body.addByte(view.switchErasesSolo ? 1 : 0);
		body.addByte(view.canReroll ? 1 : 0);
		body.add<uint64_t>(view.reroll.gold);
		body.add<uint32_t>(seconds(view.reroll.cooldown));
		body.add<uint32_t>(view.reroll.limit);
		body.add<uint64_t>(player.getMoney());
		body.add<uint64_t>(player.getBankBalance());
		body.addByte(static_cast<uint8_t>(view.slots.size()));
		for (const auto& slot : view.slots) {
			const auto& type = Item::items[slot.itemId];
			body.addByte(slot.row.slot.bonus);
			body.addByte(slot.row.slot.unlocked);
			body.addByte(slot.current);
			body.add<uint32_t>(slot.row.revision);
			body.add<uint32_t>(slot.row.rerolls);
			body.add<uint32_t>(seconds(slot.rerollWait));
			body.add<uint16_t>(slot.itemId);
			body.addString(type.name.substr(0, 64));
			body.add<uint64_t>(slot.carried);
			body.add<uint64_t>(slot.stashed);
			body.add<uint32_t>(slot.total);
			for (uint8_t perk = 0; perk < PerkCount; ++perk) {
				addAmount(body, slot.required[perk]);
				addAmount(body, slot.row.slot.given[perk]);
				body.add<uint32_t>(slot.values[perk]);
			}
		}
		if (includeSelection && view.season) {
			const auto selection = g_ascension.selectionView(player);
			body.addByte(2);
			body.addByte(static_cast<uint8_t>(selection.solo));
			body.addByte(static_cast<uint8_t>(selection.guild));
			body.add<uint64_t>(selection.switchGold);
			body.add<uint32_t>(seconds(selection.switchCooldown));
			for (const auto rules : {selection.soloReroll, selection.guildReroll}) {
				body.add<uint64_t>(rules.gold);
				body.add<uint32_t>(seconds(rules.cooldown));
				body.add<uint32_t>(rules.limit);
			}
			body.addString(player.getName().substr(0, 64));
			body.add<uint32_t>(player.getLevel());
		}
	}
	return frame(body);
}

std::string encodeHistory(Player& player, uint32_t request, uint16_t page)
{
	auto body = start(Reply::History, request);
	body.add<uint16_t>(page);
	const auto entries = g_ascension.history(player, page);
	body.addByte(static_cast<uint8_t>(entries.size()));
	for (const auto& entry : entries) {
		body.add<uint64_t>(static_cast<uint64_t>(entry.when));
		body.addByte(entry.action);
		body.addByte(entry.slot);
		body.addByte(entry.perk);
		body.addByte(entry.bonus);
		addAmount(body, entry.amount);
		body.addString(entry.player);
	}
	return frame(body);
}

std::string encodeContributors(Player& player, uint32_t request, uint16_t page)
{
	auto body = start(Reply::Contributors, request);
	body.add<uint16_t>(page);
	const auto entries = g_ascension.contributors(player, page);
	body.addByte(static_cast<uint8_t>(entries.size()));
	for (const auto& entry : entries) {
		body.addString(entry.player);
		addAmount(body, entry.amount);
	}
	return frame(body);
}

std::string encodeChanged() { return frame(start(Reply::Changed, 0)); }
} // namespace Ascension::Wire

// Request: version, action, request id, action fields. The exact size of every
// action is checked before anything is read; the client never sends a result.
bool ProtocolGame::parseAscension(NetworkMessage& msg)
{
	using Ascension::Mode, Ascension::Result;
	using Ascension::Wire::Request;
	if (!supportsDllZoneWeather || isSpectator || !player || player->isAccountManager() || !msg.getReadableBytes()) {
		return false;
	}
	const auto offset = msg.getBufferPosition();
	const auto size = msg.getReadableBytes();
	if (msg.getByte() != Ascension::Wire::Version) {
		msg.skipBytes(-static_cast<int16_t>(msg.getBufferPosition() - offset));
		return false;
	}
	if (size < 6) {
		return true;
	}
	const auto action = static_cast<Request>(msg.getByte());
	const auto request = msg.get<uint32_t>();
	const auto fields = size - 6;
	if (!g_ascension.running() || request <= ascensionLastRequest) {
		return true;
	}
	if (action == Request::View && fields == sizeof(Ascension::Wire::Capability)) {
		const auto capability = msg.get<uint32_t>();
		if (capability != Ascension::Wire::Capability && capability != Ascension::Wire::ExtendedCapability) {
			return true;
		}
		supportsDllAscension = true;
		supportsDllAscensionSelection = capability == Ascension::Wire::ExtendedCapability;
	} else if (!supportsDllAscension) {
		return true;
	}

	const auto now = std::chrono::steady_clock::now();
	if (now - ascensionLastTime < Ascension::Wire::RequestInterval) {
		sendAscension(request, static_cast<uint8_t>(Result::Busy));
		return true;
	}
	ascensionLastTime = now;
	ascensionLastRequest = request;

	auto result = Result::InvalidRequest;
	switch (action) {
		case Request::View:
			if (fields == sizeof(Ascension::Wire::Capability)) {
				result = Result::Success;
			}
			break;
		case Request::Contribute:
			if (fields == 19) {
				const auto slot = msg.getByte();
				const auto perk = msg.getByte();
				const auto bonus = msg.getByte();
				const auto gold = msg.get<uint64_t>();
				const auto items = msg.get<uint64_t>();
				result = g_ascension.contribute(*player, slot, perk, bonus, {gold, items});
			}
			break;
		case Request::Reroll:
			if (fields == 5) {
				const auto slot = msg.getByte();
				result = g_ascension.reroll(*player, slot, msg.get<uint32_t>());
			}
			break;
		case Request::Switch:
			if (fields == 5) {
				const auto mode = static_cast<Mode>(msg.getByte());
				result = g_ascension.switchMode(*player, mode, msg.get<uint32_t>());
			}
			break;
		case Request::Stash:
			if (fields == 7) {
				const auto itemId = msg.get<uint16_t>();
				const auto amount = msg.get<uint32_t>();
				const auto deposit = msg.getByte();
				if (deposit <= 1) {
					result = g_ascension.moveStash(*player, itemId, amount, deposit == 1);
				}
			}
			break;
		case Request::History:
			if (fields == 2) {
				writeAscension(Ascension::Wire::encodeHistory(*player, request, msg.get<uint16_t>()));
				return true;
			}
			break;
		case Request::Contributors:
			if (fields == 2) {
				writeAscension(Ascension::Wire::encodeContributors(*player, request, msg.get<uint16_t>()));
				return true;
			}
			break;
	}
	sendAscension(request, static_cast<uint8_t>(result));
	return true;
}

void ProtocolGame::writeAscension(const std::string& bytes)
{
	writeToOutputBuffer(std::span{reinterpret_cast<const uint8_t*>(bytes.data()), bytes.size()});
}

void ProtocolGame::sendAscension(uint32_t request, uint8_t result)
{
	if (player && supportsDllAscension && !isSpectator) {
		writeAscension(Ascension::Wire::encodeState(*player, request, result, supportsDllAscensionSelection));
	}
}

// Tells an open window that the guild progress moved; it asks again if it cares.
void ProtocolGame::sendAscensionChanged()
{
	if (player && supportsDllAscension && !isSpectator) {
		writeAscension(Ascension::Wire::encodeChanged());
	}
}
