#include "otpch.h"

#include "protocolgame.h"

#include "container.h"
#include "game.h"
#include "magiciansforge.h"
#include "player.h"

extern Game g_game;

namespace {
using namespace MagiciansForge;
constexpr uint8_t Opcode = 0x56;
constexpr uint8_t Version = 2;
constexpr uint32_t Capability = 0x3147464D; // MFG1
constexpr std::size_t PageSize = 24;
constexpr std::size_t MaxEquipment = PageSize * 32;
enum class ForgeRequest : uint8_t { List = 1, Apply, Pick };
enum class ForgePage : uint8_t { Enchant, Summary };

void addEntry(NetworkMessage& msg, const Player& player, const Item& item)
{
	const auto active = read(item);
	msg.add<uint64_t>(item.getUpgradeRuntimeId());
	msg.add<uint16_t>(item.getClientID());
	msg.addByte(static_cast<uint8_t>(classify(item)));
	const auto slot = item.getParent() == &player ? item.getParent()->getThingIndex(&item) : 0;
	msg.addByte(static_cast<uint8_t>(slot >= CONST_SLOT_FIRST && slot <= CONST_SLOT_LAST ? slot : 0));
	msg.addByte(equipped(player, item) && activeCombat(player) ? 1 : 0);
	msg.addByte(active ? static_cast<uint8_t>(active->element) : 0);
	msg.addByte(active ? static_cast<uint8_t>(active->tier) : 0);
	msg.add<uint32_t>(active ? active->milliseconds : 0);
	msg.addString(item.getName().substr(0, 96));
}

std::vector<Item*> equipment(Player& player, ForgePage filter)
{
	std::vector<Item*> items;
	const auto add = [&](Item* item) {
		if (item && items.size() < MaxEquipment && classify(*item) != Kind::Ineligible &&
		    (filter == ForgePage::Enchant || read(*item)) && ownsEligibleItem(player, *item)) {
			items.push_back(item);
		}
	};
	for (int32_t slot = CONST_SLOT_FIRST; slot <= CONST_SLOT_LAST && items.size() < MaxEquipment; ++slot) {
		auto* item = player.getInventoryItem(static_cast<slots_t>(slot));
		add(item);
		if (auto* container = item ? item->getContainer() : nullptr) {
			for (auto it = container->iterator(); it.hasNext() && items.size() < MaxEquipment; it.advance()) {
				add((*it).get());
			}
		}
	}
	return items;
}

// Login item states carry the element only after MFG1. When the marker did not
// fit in the RSA login block the DLL negotiates it in game; the states it already
// shows (equipment and open containers) are sent again, once, for enchanted items.
void resendEnchantedItemStates(ProtocolGame& protocol, const Player& player)
{
	for (int32_t slot = CONST_SLOT_FIRST; slot <= CONST_SLOT_LAST; ++slot) {
		if (const auto* item = player.getInventoryItem(static_cast<slots_t>(slot)); item && read(*item)) {
			protocol.sendCipItemState(*item);
		}
	}
	for (const auto& [cid, open] : player.getOpenContainers()) {
		const auto container = open.container.lock();
		if (!container) {
			continue;
		}
		for (const auto& item : container->getItemList()) {
			if (item && read(*item)) {
				protocol.sendCipItemState(*item);
			}
		}
	}
}
} // namespace

bool ProtocolGame::parseMagiciansForge(NetworkMessage& msg)
{
	if (!supportsDllZoneWeather || isSpectator || !player || player->isAccountManager() || !msg.getReadableBytes()) {
		return false;
	}
	const auto offset = msg.getBufferPosition();
	const auto available = msg.getReadableBytes();
	if (msg.getByte() != Version) {
		msg.skipBytes(-static_cast<int16_t>(msg.getBufferPosition() - offset));
		return false;
	}
	if (available < 6) {
		return true;
	}
	const auto action = static_cast<ForgeRequest>(msg.getByte());
	const auto request = msg.get<uint32_t>();
	if (!request || request <= magiciansForgeLastRequest) {
		return true;
	}
	if (action == ForgeRequest::List && (available == 9 || available == 9 + sizeof(Capability))) {
		const uint16_t page = msg.get<uint16_t>();
		const uint8_t view = msg.getByte();
		const bool tagged = available != 9 && msg.get<uint32_t>() == Capability;
		if ((available != 9 && !tagged) || (!supportsDllMagiciansForge && !tagged) ||
		    view > static_cast<uint8_t>(ForgePage::Summary)) {
			return true;
		}
		// Long credentials can fill the fixed RSA login block before MFG1.
		// A valid, tagged List can negotiate it after the CIP session logs in.
		const bool lateNegotiation = !supportsDllMagiciansForge;
		supportsDllMagiciansForge = true;
		magiciansForgeLastRequest = request;
		sendMagiciansForge(request, page, view, static_cast<uint8_t>(Result::Success), 0);
		if (lateNegotiation) {
			resendEnchantedItemStates(*this, *player);
		}
		return true;
	}
	if (!supportsDllMagiciansForge) {
		return true;
	}
	if (action == ForgeRequest::Apply && available == 21) {
		const uint64_t selection = msg.get<uint64_t>();
		const uint32_t revision = msg.get<uint32_t>();
		const auto element = static_cast<Element>(msg.getByte());
		const auto tier = static_cast<Tier>(msg.getByte());
		const auto mode = static_cast<Mode>(msg.getByte());
		if (!selection || mode < Mode::Enchant || mode > Mode::Remove) {
			return true;
		}
		magiciansForgeLastRequest = request;
		Result result = Result::QuoteChanged;
		if (revision == player->getMagiciansForgeRevision() && selection == magiciansForgePickId) {
			if (const auto item = magiciansForgePick.lock(); item && item->getUpgradeRuntimeId() == selection) {
				result = apply(*player, *item, element, tier, mode);
			}
		}
		sendMagiciansForge(request, magiciansForgePage, static_cast<uint8_t>(ForgePage::Enchant),
		                   static_cast<uint8_t>(result), selection);
	} else if (action == ForgeRequest::Pick && available == 14) {
		const Position position = msg.getPosition();
		const uint16_t sprite = msg.get<uint16_t>();
		const uint8_t stack = msg.getByte();
		magiciansForgeLastRequest = request;
		uint64_t selection = 0;
		if (position.x == 0xFFFF && sprite) {
			auto* thing = g_game.internalGetThing(player.get(), position, stack, sprite, STACKPOS_LOOK);
			auto* item = thing ? thing->getItem() : nullptr;
			if (item && item->getClientID() == sprite && ownsEligibleItem(*player, *item)) {
				selection = item->getUpgradeRuntimeId();
			}
		}
		sendMagiciansForge(request, 0, static_cast<uint8_t>(ForgePage::Enchant),
		                   static_cast<uint8_t>(selection ? Result::Success : Result::InvalidItem), selection);
	} else if (action == ForgeRequest::Pick && available == 14 + sizeof(uint16_t)) {
		const uint64_t selection = msg.get<uint64_t>();
		const uint16_t page = msg.get<uint16_t>();
		magiciansForgeLastRequest = request;
		sendMagiciansForge(request, page, static_cast<uint8_t>(ForgePage::Enchant),
		                   static_cast<uint8_t>(Result::Success), selection);
	}
	return true;
}

void ProtocolGame::sendMagiciansForge(uint32_t request, uint16_t page, uint8_t view,
                                      uint8_t result, uint64_t selection)
{
	if (!player || !supportsDllMagiciansForge || isSpectator) {
		return;
	}
	auto items = equipment(*player, static_cast<ForgePage>(view));
	const auto pages = static_cast<uint16_t>(std::max<std::size_t>(1, (items.size() + PageSize - 1) / PageSize));
	page = std::min<uint16_t>(page, pages - 1);
	if (selection) {
		const auto item = std::find_if(items.begin(), items.end(), [selection](const Item* candidate) {
			return candidate->getUpgradeRuntimeId() == selection;
		});
		if (item == items.end()) {
			selection = 0;
		} else {
			magiciansForgePick = (*item)->weak_from_this();
			page = static_cast<uint16_t>(static_cast<std::size_t>(std::distance(items.begin(), item)) / PageSize);
		}
	}
	if (!selection) {
		magiciansForgePick.reset();
	}
	magiciansForgePickId = selection;
	magiciansForgePage = page;

	NetworkMessage body;
	body.addByte(Version);
	body.addByte(view);
	body.add<uint32_t>(request);
	body.add<uint32_t>(player->getMagiciansForgeRevision());
	body.add<uint64_t>(selection);
	body.addByte(result);
	body.add<uint16_t>(page);
	body.add<uint16_t>(pages);
	body.add<uint64_t>(player->getMoney());
	body.add<uint64_t>(player->getBankBalance());
	for (auto id : ReagentIds) {
		body.add<uint16_t>(Item::items[id].id);
		body.add<uint32_t>(player->getItemTypeCount(id));
	}
	for (const auto& price : Costs) {
		body.addByte(static_cast<uint8_t>(price.silver));
		body.addByte(static_cast<uint8_t>(price.goldTokens));
		body.addByte(static_cast<uint8_t>(price.orbital));
		body.add<uint64_t>(price.gold);
		body.addByte(price.damage);
		body.addByte(price.protection);
	}
	const std::size_t first = page * PageSize;
	const auto size = std::min(PageSize, items.size() - std::min(first, items.size()));
	body.addByte(static_cast<uint8_t>(size));
	for (std::size_t i = first; i < first + size; ++i) {
		addEntry(body, *player, *items[i]);
	}
	NetworkMessage msg;
	msg.addByte(Opcode);
	msg.add<uint16_t>(body.getLength());
	msg.addBytes(reinterpret_cast<const char*>(body.getBuffer() + NetworkMessage::INITIAL_BUFFER_POSITION),
	             body.getLength());
	writeToOutputBuffer(msg);
}
