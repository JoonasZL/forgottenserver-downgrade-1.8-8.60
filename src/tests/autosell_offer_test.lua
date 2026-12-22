-- Covers the command only. Native purchase and loot tests use a disposable database.
MESSAGE_STATUS_CONSOLE_BLUE = 1
local action
function TalkAction()
	action = { separator = function() end, register = function() end }
	return action
end

local items = {
	{id = 100, name = "amber", price = 20},
	{id = 101, name = "coin", price = 20, worth = 1},
	{id = 102, name = "crate", price = 50, container = true},
	{id = 103, name = "ruby", price = 30},
	{id = 104, name = "urn", price = 20, movable = false},
}
function ItemType(id)
	for _, item in ipairs(items) do
		if id == item.id or id == item.name then
			return {
				getId = function() return item.id end,
				getName = function() return item.name end,
				getSellPrice = function() return item.price end,
				getWorth = function() return item.worth or 0 end,
				isContainer = function() return item.container == true end,
				isFluidContainer = function() return false end,
				isMovable = function() return item.movable ~= false end,
				isPickupable = function() return true end,
			}
		end
	end
end
AutoLootMonsterCatalog = {
	beast = {name = "Beast", loot = {
		{id = 101}, {name = "crate", childLoot = {{id = 103}}}, {id = 104},
		{id = 100}, {id = 100}, {},
	}},
}

dofile("data/scripts/talkactions/player/misc/autosell.lua")

local player = {storages = {}, entries = {}, text = "", limit = 1}
function player:getStorageValue(key) return self.storages[key] or -1 end
function player:setStorageValue(key, value) self.storages[key] = value; return true end
function player:sendTextMessage(_, message) self.message = message end
function player:popupFYI(message) self.popup = message end
function player:getAutoLootItemLimit() return self.limit end
function player:getAutoLootItemCount() return #self.entries end
function player:getAutoLootItems() return self.entries end
function player:getAutoLootText() return self.text end
function player:setAutoLootText(text)
	self.text = text
	self.entries = {}
	for line in text:gmatch("[^\n]+") do
		local item = ItemType(line)
		if item then self.entries[#self.entries + 1] = {id = item:getId(), enabled = true} end
	end
end
local function say(words)
	return action.onSay(player, "!autosell", words)
end

say("beast")
assert(player.popup:find("Nao esta ativo", 1, true) and player.text == "")
player.storages[2999997] = os.time() - 1
say("on")
assert(player.storages[2999995] == nil and player.popup:find("Nao esta ativo", 1, true))
player.storages[2999999] = 1
say("off")
assert(player.storages[2999995] == 1)
say("list")
assert(player.popup:find("(pausado)", 1, true))
say("on")
assert(player.storages[2999995] == nil and player.storages[2999999] == 1)
say("  BeAsT ")
assert(player.text == "amber" and player.message:find("1 itens", 1, true))
say("beast")
assert(player.text == "amber" and player.message:find("0 itens", 1, true))
player.limit = 2
say("beast")
assert(player.text == "amber\nruby")
player:setAutoLootText("amber\n *")
say("beast")
assert(player.text == "amber\n *" and player.message:find("Desative Loot All", 1, true))
player:setAutoLootText(string.rep("x", 4095))
say("beast")
assert(#player.text == 4095)
print("Auto Sell commands: pause, resume, expiry, list, filtering, slot and text limits passed.")
