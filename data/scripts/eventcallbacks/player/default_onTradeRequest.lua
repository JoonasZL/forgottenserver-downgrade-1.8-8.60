local event = Event()

local function containsDailyReward(item)
	if item:getCustomAttribute("dailyRewardOwner") then return true end
	local container = item:getContainer()
	if not container then return false end
	for _, child in ipairs(container:getItems()) do
		if containsDailyReward(child) then return true end
	end
	return false
end

local function isInsideStoreInbox(player, item)
	local inbox = player:getStoreInbox()
	local parent = item:getParent()
	while parent do
		if parent == inbox then
			return true
		end
		parent = parent.getParent and parent:getParent() or nil
	end
	return false
end

event.onTradeRequest = function(self, target, item)
	-- Lua fallback for servers running scripts before the native trade guard.
	if isInsideStoreInbox(self, item) then
		self:sendCancelMessage("Itens dentro da Store Inbox não podem ser negociados.")
		return false
	end

	if containsDailyReward(item) then
		self:sendCancelMessage("Recompensas diárias não podem ser negociadas, inclusive dentro de containers.")
		return false
	end
	return true
end
event:register()
