local crystalSoul = MoveEvent()

local wrong_blue_crystal = 33790
local blue_crystal = 15320
local vortex = 33791

local crystals_pos = {
	Position(33743, 31662, 14),
	Position(33749, 31661, 14),
	Position(33751, 31663, 14),
	Position(33754, 31665, 14),
	Position(33739, 31666, 14),
	Position(33747, 31666, 14),
	Position(33745, 31671, 14),
	Position(33751, 31670, 14)
}

local function transformBack(pos)
	local tile = Tile(pos)
	if tile then
		local item = tile:getItemById(blue_crystal)
		if item then
			item:transform(vortex)
			
		end
	end
end

function crystalSoul.onStepIn(creature, item, position, fromPosition)
	if not creature:isMonster() then
		return true
	end
	local name = creature:getName()
	
	if not (name == "Weak Soul" or name == "Strong Soul" or name == "Powerful Soul") then
		return false
	end
	
	local tile = Tile(position)
	local target_item = tile:getItemById(vortex)
	if target_item then
		creature:getPosition():sendMagicEffect(2)
		creature:remove()
		target_item:transform(blue_crystal)
		addEvent(transformBack, 9000, position)
	end
	
	return true
end

crystalSoul:type("stepin")
for _, pos in pairs(crystals_pos) do
	crystalSoul:position(pos)
end

crystalSoul:register()