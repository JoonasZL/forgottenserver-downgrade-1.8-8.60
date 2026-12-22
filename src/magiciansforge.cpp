#include "otpch.h"

#include "magiciansforge.h"

#include "container.h"
#include "game.h"
#include "house.h"
#include "item.h"
#include "player.h"
#include "save_manager.h"

extern Game g_game;
extern SaveManager g_saveManager;

namespace MagiciansForge {
namespace {
const std::string Attribute = "magiciansforge";
constexpr auto Slots = std::to_array<std::pair<slots_t, int32_t>>({
	{CONST_SLOT_HEAD, SLOTP_HEAD}, {CONST_SLOT_ARMOR, SLOTP_ARMOR}, {CONST_SLOT_LEGS, SLOTP_LEGS},
	{CONST_SLOT_FEET, SLOTP_FEET}, {CONST_SLOT_LEFT, SLOTP_LEFT}, {CONST_SLOT_RIGHT, SLOTP_RIGHT},
	{CONST_SLOT_AMMO, SLOTP_AMMO},
});
constexpr auto Types = std::to_array<CombatType_t>({
	COMBAT_FIREDAMAGE, COMBAT_ICEDAMAGE, COMBAT_ENERGYDAMAGE,
	COMBAT_EARTHDAMAGE, COMBAT_HOLYDAMAGE, COMBAT_DEATHDAMAGE,
});
} // namespace

bool removeReagent(Player& player, HouseItemMoves& moves, uint16_t itemId, uint32_t count)
{
	if (!count) {
		return true;
	}
	const auto remove = [&](Item& item) {
		if (item.getID() != itemId) {
			return true;
		}
		const auto take = std::min<uint32_t>(count, item.getItemCount());
		if (moves.remove(&item, take) != RETURNVALUE_NOERROR) {
			return false;
		}
		count -= take;
		return true;
	};

	std::vector<std::shared_ptr<Item>> stacks;
	for (int32_t slot = CONST_SLOT_FIRST; slot <= CONST_SLOT_LAST; ++slot) {
		auto* item = player.getInventoryItem(static_cast<slots_t>(slot));
		if (!item) {
			continue;
		}
		if (item->getID() == itemId) {
			stacks.push_back(item->shared_from_this());
		}
		if (auto* container = item->getContainer()) {
			for (auto it = container->iterator(); it.hasNext(); it.advance()) {
				if ((*it)->getID() == itemId) {
					stacks.push_back(*it);
				}
			}
		}
	}
	for (const auto& stack : stacks) {
		if (!remove(*stack)) {
			return false;
		}
		if (!count) {
			return true;
		}
	}
	return false;
}

Kind classify(const Item& item)
{
	if (item.isStackable() || !item.isPickupable()) {
		return Kind::Ineligible;
	}
	const auto slots = item.getSlotPosition();
	const auto& type = Item::items[item.getID()];
	if (type.primaryType == "relics" || type.primaryType == "chalices" || type.primaryType == "seals") {
		return Kind::Ineligible;
	}
	if (type.primaryType == "spellbooks" && (slots & (SLOTP_RIGHT | SLOTP_LEFT))) {
		return Kind::Armor;
	}
	if ((slots & (SLOTP_NECKLACE | SLOTP_RING | SLOTP_BACKPACK)) != 0 &&
	    item.getWeaponType() != WEAPON_QUIVER) {
		return Kind::Ineligible;
	}
	switch (item.getWeaponType()) {
		case WEAPON_SWORD:
		case WEAPON_AXE:
		case WEAPON_CLUB:
		case WEAPON_DISTANCE:
		case WEAPON_WAND:
		case WEAPON_FIST:
			return Kind::Weapon;
		case WEAPON_SHIELD:
		case WEAPON_QUIVER:
			return Kind::Armor;
		case WEAPON_NONE:
			return slots & (SLOTP_HEAD | SLOTP_ARMOR | SLOTP_LEGS | SLOTP_FEET) ?
			           Kind::Armor : Kind::Ineligible;
		default:
			return Kind::Ineligible;
	}
}

std::optional<Enchantment> read(const Item& item)
{
	const auto* attribute = item.getCustomAttribute(Attribute);
	const auto* value = attribute ? std::get_if<int64_t>(&attribute->value) : nullptr;
	return value ? decode(*value) : std::nullopt;
}

bool ownsEligibleItem(const Player& player, const Item& item)
{
	if (classify(item) == Kind::Ineligible || item.isRemoved()) {
		return false;
	}
	const Item* held = &item;
	for (const Cylinder* parent = item.getParent(); parent; parent = parent->getParent()) {
		if (parent == &player) {
			const auto slot = parent->getThingIndex(held);
			return slot >= CONST_SLOT_FIRST && slot <= CONST_SLOT_LAST &&
			       player.getInventoryItem(static_cast<slots_t>(slot)) == held;
		}
		const auto* container = dynamic_cast<const Container*>(parent);
		if (!container || Item::items[container->getID()].isDepot() ||
		    Item::items[container->getID()].isRewardChest()) {
			return false;
		}
		held = container;
	}
	return false;
}

bool equipped(const Player& player, const Item& item)
{
	if (item.getParent() != &player || classify(item) == Kind::Ineligible) {
		return false;
	}
	for (const auto& [slot, mask] : Slots) {
		if (player.getInventoryItem(slot) != &item) {
			continue;
		}
		const auto& type = Item::items[item.getID()];
		if (type.wieldInfo && !player.isItemAbilityEnabled(slot)) {
			return false;
		}
		const bool quiver = item.getWeaponType() == WEAPON_QUIVER;
		return (slot != CONST_SLOT_AMMO || quiver) &&
		       ((item.getSlotPosition() & mask) || (quiver && slot == CONST_SLOT_AMMO));
	}
	return false;
}

bool activeCombat(const Player& player)
{
	return !player.isRemoved() && player.getHealth() > 0 && player.getTile() &&
	       player.getZone() != ZONE_PROTECTION && player.hasCondition(CONDITION_INFIGHT);
}

const char* name(Element element)
{
	constexpr const char* Names[]{"Fire", "Ice", "Energy", "Earth", "Holy", "Death"};
	return valid(element) ? Names[static_cast<unsigned>(element) - 1] : "";
}

const char* name(Tier tier)
{
	constexpr const char* Names[]{"Lesser", "Strong", "Mythic"};
	return valid(tier) ? Names[static_cast<unsigned>(tier) - 1] : "";
}

std::string describe(const Item& item)
{
	const auto enchant = read(item);
	if (!enchant) {
		return {};
	}
	const auto& stats = cost(enchant->tier);
	const auto minutes = (enchant->milliseconds + 59999u) / 60000u;
	const bool weapon = classify(item) == Kind::Weapon;
	return fmt::format("Elemental Enchantment: {} - {}.\n{}: +{}%.\nRemaining Combat Time: {}h {}m.",
	                   name(enchant->element), name(enchant->tier),
	                   weapon ? "Additional elemental damage" : "Elemental protection",
	                   weapon ? stats.damage : stats.protection, minutes / 60, minutes % 60);
}

uint8_t protection(const Player& player, uint16_t combatType)
{
	const auto type = std::find(Types.begin(), Types.end(), combatType);
	if (type == Types.end()) {
		return 0;
	}
	const auto element = static_cast<Element>(std::distance(Types.begin(), type) + 1);
	unsigned total = 0;
	for (const auto& [slot, mask] : Slots) {
		const auto* item = player.getInventoryItem(slot);
		if (!item || classify(*item) != Kind::Armor || !equipped(player, *item)) {
			continue;
		}
		if (const auto enchant = read(*item); enchant && enchant->element == element) {
			total += cost(enchant->tier).protection;
			if (total >= MaxProtection) {
				return MaxProtection;
			}
		}
	}
	return static_cast<uint8_t>(total);
}

WeaponHit attack(const Player& player, const Item* used)
{
	auto* item = used;
	if (item && item->getWeaponType() == WEAPON_AMMO) {
		item = player.getWeapon(true);
	}
	if (!item || classify(*item) != Kind::Weapon || !equipped(player, *item)) {
		return {};
	}
	return {read(*item), item->getWeaponType() == WEAPON_WAND};
}

uint16_t elementType(Element element)
{
	return valid(element) ? Types[static_cast<unsigned>(element) - 1] : COMBAT_NONE;
}

void addWeaponDamage(const WeaponHit& hit, CombatDamage& damage)
{
	if (!hit.enchantment || damage.primary.type == COMBAT_HEALING || damage.primary.type == COMBAT_MANADRAIN ||
	    damage.primary.value > 0 || damage.secondary.value > 0) {
		return;
	}
	const auto type = static_cast<CombatType_t>(elementType(hit.enchantment->element));
	const auto& tier = cost(hit.enchantment->tier);
	const auto bonus = addDamage(extraDamage(damage.primary.value, damage.secondary.value, tier),
	                             extraDamage(damage.perfectShotDamage, 0, tier));
	const auto elemental = [](CombatType_t value) {
		return std::find(Types.begin(), Types.end(), value) != Types.end();
	};
	if (!hit.wand) {
		if (elemental(damage.primary.type)) {
			damage.primary.type = type;
		}
		if (elemental(damage.secondary.type)) {
			damage.secondary.type = type;
		}
	}
	if (!bonus) {
		return;
	}
	if (damage.primary.type == type) {
		damage.primary.value = addDamage(damage.primary.value, bonus);
	} else if (!damage.secondary.value || damage.secondary.type == type) {
		damage.secondary.type = type;
		damage.secondary.value = addDamage(damage.secondary.value, bonus);
	} else if (damage.secondary.type == damage.primary.type) {
		damage.primary.value = addDamage(damage.primary.value, damage.secondary.value);
		damage.secondary = {type, bonus};
	}
}

thread_local WeaponScope* WeaponScope::currentScope = nullptr;

WeaponScope::WeaponScope(const Creature* owner, WeaponHit hit) : previous(currentScope), owner(owner), hit(hit)
{
	currentScope = this;
}

WeaponScope::~WeaponScope()
{
	currentScope = previous;
}

WeaponHit WeaponScope::current(const Creature* owner, const void* combat)
{
	auto* scope = currentScope;
	if (!scope || scope->owner != owner || !scope->hit.enchantment ||
	    (scope->boundCombat && scope->boundCombat != combat)) {
		return {};
	}
	scope->boundCombat = combat;
	return scope->hit;
}

Result apply(Player& player, Item& item, Element element, Tier tier, Mode confirmed)
{
	if (!ownsEligibleItem(player, item) || player.getHealth() <= 0) {
		return Result::InvalidItem;
	}
	if (player.getTradeState() != TRADE_NONE) {
		return Result::TradeInProgress;
	}
	player.updateMagiciansForge();
	const auto active = read(item);
	const std::vector<Player*> affected{&player};
	if (!g_saveManager.canSavePlayersSync(affected)) {
		return Result::PersistenceUnavailable;
	}
	const auto save = [&] {
		return g_saveManager.savePlayersAtomic(affected, [] { return true; },
		                                      "Unable to settle the elemental enchantment.");
	};
	if (confirmed == Mode::Remove) {
		if (!active) {
			return Result::QuoteChanged;
		}
		item.removeCustomAttribute(Attribute);
		const auto result = save();
		if (result == SaveManager::AtomicSaveResult::Failed) {
			item.setCustomAttribute(Attribute, encode(*active));
			return Result::PersistenceUnavailable;
		}
		if (result == SaveManager::AtomicSaveResult::Indeterminate) {
			return Result::PersistenceUnavailable;
		}
		player.updateMagiciansForge();
		g_game.refreshItem(&item);
		return Result::Success;
	}
	if (!valid(element) || !valid(tier) || quoteMode(active, element, tier) != confirmed) {
		return Result::QuoteChanged;
	}
	if (confirmed == Mode::Extend && active->milliseconds == MaxDuration) {
		return Result::AlreadyFull;
	}
	const auto& price = cost(tier);
	HouseItemMoves moves;
	if (!removeReagent(player, moves, ReagentIds[0], price.silver) ||
	    !removeReagent(player, moves, ReagentIds[1], price.goldTokens) ||
	    !removeReagent(player, moves, ReagentIds[2], price.orbital)) {
		return Result::InsufficientReagents;
	}
	uint64_t balance;
	if (!g_game.stageTotalMoney(player, price.gold, moves, balance)) {
		return Result::InsufficientFunds;
	}
	if (!ownsEligibleItem(player, item) || player.getTradeState() != TRADE_NONE) {
		return Result::InvalidItem;
	}
	const auto oldBalance = player.getBankBalance();
	item.setCustomAttribute(Attribute, encode({element, tier, newDuration(confirmed, active)}));
	player.setBankBalance(balance);
	const auto result = save();
	if (result == SaveManager::AtomicSaveResult::Failed) {
		player.setBankBalance(oldBalance);
		if (active) {
			item.setCustomAttribute(Attribute, encode(*active));
		} else {
			item.removeCustomAttribute(Attribute);
		}
		return Result::PersistenceUnavailable;
	}
	moves.commit();
	if (result == SaveManager::AtomicSaveResult::Indeterminate) {
		return Result::PersistenceUnavailable;
	}
	player.updateMagiciansForge();
	g_game.refreshItem(&item);
	return Result::Success;
}

void CombatClock::update(Player& player, bool stop)
{
	const auto now = Clock::now();
	const auto elapsed = std::chrono::duration_cast<std::chrono::milliseconds>(now - sampled).count();
	// Save the previous interval before rebuilding the list. This closes the
	// interval at equip, movement between zones and combat state transitions.
	for (std::size_t index = 0; index < count; ++index) {
		const auto item = ticking[index].lock();
		ticking[index].reset();
		const auto current = item ? read(*item) : std::nullopt;
		if (!current || elapsed <= 0) {
			continue;
		}
		auto enchant = *current;
		if (elapsed >= enchant.milliseconds) {
			item->removeCustomAttribute(Attribute);
			g_game.refreshItem(item.get());
			player.sendTextMessage(TextMessage(
			    MESSAGE_STATUS_SMALL, fmt::format("{}'s elemental enchantment expired.", item->getName())));
		} else {
			enchant.milliseconds -= static_cast<uint32_t>(elapsed);
			item->setCustomAttribute(Attribute, encode(enchant));
		}
	}
	count = 0;
	sampled = now;
	if (stop || !activeCombat(player)) {
		return;
	}
	for (const auto& [slot, mask] : Slots) {
		auto* item = player.getInventoryItem(slot);
		if (item && read(*item) && equipped(player, *item)) {
			ticking[count++] = item->weak_from_this();
		}
	}
}
} // namespace MagiciansForge
