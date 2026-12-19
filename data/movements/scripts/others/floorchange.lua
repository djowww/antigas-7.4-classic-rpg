local list = {
	[293] = {x = 0, y = 0, z = 1},
	[294] = {x = 0, y = 0, z = 1},
	[369] = {x = 0, y = 0, z = 1},
	[370] = {x = 0, y = 0, z = 1},
	[385] = {x = 0, y = 0, z = 1},
	[394] = {x = 0, y = 0, z = 1},
	[411] = {x = 0, y = 0, z = 1},
	[412] = {x = 0, y = 0, z = 1},
	[413] = {x = 0, y = 1, z = 1},
	[414] = {x = 0, y = 1, z = 1},
	[428] = {x = 0, y = 1, z = 1},
	[4823] = {x = 0, y = 1, z = 1},
	[4824] = {x = 0, y = 1, z = 1},
	[4825] = {x = 0, y = 1, z = 1},
	[4826] = {x = 0, y = 1, z = 1},
	[432] = {x = 0, y = 0, z = 1},
	[433] = {x = 0, y = 0, z = 1},
	[434] = {x = 0, y = 1, z = 1},
	[437] = {x = 0, y = 1, z = 1},
	[438] = {x = 0, y = 1, z = 1},
	[451] = {x = 0, y = 1, z = 1},
	[465] = {x = 0, y = -1, z = 1},
	[466] = {x = -1, y = 0, z = 1},
	[467] = {x = 1, y = 0, z = 1},
	[471] = {x = -1, y = -1, z = 1},
	[472] = {x = 1, y = -1, z = 1},
	[473] = {x = -1, y = 1, z = 1},
	[474] = {x = 1, y = 1, z = 1},
	[475] = {x = 0, y = 0, z = 1},
	[476] = {x = 0, y = 0, z = 1},
	[482] = {x = 0, y = 0, z = 1},
	[5081] = {x = 0, y = 0, z = 1},
	[483] = {x = 0, y = 0, z = 1},
	[484] = {x = 0, y = 1, z = 1},
	[485] = {x = 0, y = 1, z = 1},
	[566] = {x = 0, y = 1, z = 1},
	[567] = {x = 1, y = 0, z = 1},
	[594] = {x = 0, y = 0, z = 1},
	[595] = {x = 0, y = 0, z = 1},
	[600] = {x = -1, y = 0, z = 1},
	[601] = {x = 1, y = 0, z = 1},
	[604] = {x = -1, y = 0, z = 1},
	[605] = {x = 1, y = 0, z = 1},
	[607] = {x = 0, y = 0, z = 1},
	[609] = {x = 0, y = 0, z = 1},
	[610] = {x = 0, y = 0, z = 1},
	[615] = {x = 0, y = 0, z = 1},
	[1066] = {x = 0, y = 0, z = 1},
	[1067] = {x = 0, y = 0, z = 1},
	[1080] = {x = 0, y = 0, z = 1},
	[1156] = {x = 0, y = 1, z = 1},
	[1947] = {x = 0, y = -1, z = -1},
	[1950] = {x = 1, y = 0, z = -1},
	[1952] = {x = -1, y = 0, z = -1},
	[1954] = {x = 0, y = 1, z = -1},
	[1956] = {x = 0, y = -1, z = -1},
	[1958] = {x = 0, y = -1, z = -1},
	[1960] = {x = 1, y = 0, z = -1},
	[1962] = {x = -1, y = 0, z = -1},
	[1964] = {x = 0, y = 1, z = -1},
	[1966] = {x = 0, y = -1, z = -1},
	[1969] = {x = 1, y = 0, z = -1},
	[1971] = {x = -1, y = 0, z = -1},
	[1973] = {x = 0, y = 1, z = -1},
	[1975] = {x = 0, y = -1, z = -1},
	[1977] = {x = 0, y = -1, z = -1},
	[1978] = {x = -1, y = 0, z = -1},
	[2192] = {x = -1, y = -1, z = -1},
	[2194] = {x = 1, y = -1, z = -1},
	[2196] = {x = 1, y = 1, z = -1},
	[2198] = {x = -1, y = 1, z = -1},
}

-- Holes that were grass-rimmed ramps (600/601/604/605) in the middle of rock or
-- cave floor now use the plain cave hole (385) or a trapdoor (369) on wooden
-- floor. These items go straight down, but the stairs below these spots expect
-- the player one tile to the side, so keep the old landing tile here.
local positionOverride = {
	["33074,32169,3"] = {x = -1, y = 0, z = 1},
	["33076,32169,3"] = {x = 1, y = 0, z = 1},
	["33216,31756,6"] = {x = -1, y = 0, z = 1},
	["33241,31767,6"] = {x = 1, y = 0, z = 1},
	["32536,31772,6"] = {x = -1, y = 0, z = 1},
	["32251,32138,6"] = {x = -1, y = 0, z = 1},
	["31980,32194,6"] = {x = 1, y = 0, z = 1},
	["31992,32226,6"] = {x = 1, y = 0, z = 1},
	["32026,32246,6"] = {x = 1, y = 0, z = 1},
	["31998,31570,7"] = {x = -1, y = 0, z = 1},
	["33099,31699,7"] = {x = -1, y = 0, z = 1},
	["32695,31846,7"] = {x = -1, y = 0, z = 1},
	["32831,31876,7"] = {x = 1, y = 0, z = 1},
	["33173,31900,7"] = {x = 1, y = 0, z = 1},
	["32544,31907,7"] = {x = -1, y = 0, z = 1},
	["32532,31912,7"] = {x = -1, y = 0, z = 1},
	["32540,31941,7"] = {x = -1, y = 0, z = 1},
	["32519,31965,7"] = {x = -1, y = 0, z = 1},
	["32764,31972,7"] = {x = 1, y = 0, z = 1},
	["32495,31974,7"] = {x = -1, y = 0, z = 1},
	["32549,31987,7"] = {x = -1, y = 0, z = 1},
	["32865,32006,7"] = {x = -1, y = 0, z = 1},
	["32779,32147,7"] = {x = -1, y = 0, z = 1},
	["32804,32148,7"] = {x = 1, y = 0, z = 1},
	["32146,32207,7"] = {x = -1, y = 0, z = 1},
	["32597,32066,8"] = {x = 1, y = 0, z = 1},
}

local function getEntry(item)
	local pos = item:getPosition()
	return positionOverride[pos.x .. "," .. pos.y .. "," .. pos.z] or list[item:getId()]
end

-- A few stairs/holes of the base map lead into solid rock or to no tile at all
-- (e.g. 33297,32279,11 and 33297,32285,11). teleportTo ignores blocking, so the
-- player ended up stuck inside the rock. Only use the stairs when the other side
-- is a real floor.
local function canLand(pos)
	local tile = Tile(pos)
	return tile ~= nil and tile:getGround() ~= nil and not tile:hasFlag(TILESTATE_BLOCKSOLID)
end

function onStepIn(creature, item, position, fromPosition)
	local entry = getEntry(item)
	local relPos = item:getPosition():moveRel(entry.x, entry.y, entry.z)
	if not canLand(relPos) then
		-- Global (this script is loaded once per item id): two broken stairs side by
		-- side would send the creature back and forth until the stack overflows.
		FloorChangeBouncing = FloorChangeBouncing or {}
		local cid = creature:getId()
		if not FloorChangeBouncing[cid] and fromPosition and fromPosition ~= position and Tile(fromPosition) then
			FloorChangeBouncing[cid] = true
			creature:teleportTo(fromPosition, true)
			FloorChangeBouncing[cid] = nil
		end
		local player = creature:getPlayer()
		if player then
			player:sendCancelMessage(RETURNVALUE_NOTPOSSIBLE)
		end
		return true
	end
	doRelocate(position, relPos)
	if item:getId() == 293 then
		item:transform(294)
		item:decay()
	elseif item:getId() == 475 then
		item:transform(476)
		item:decay()
	elseif item:getId() == 1066 then
		item:transform(1067)
		item:decay()	
	end
	return true
end

function onAddItem(item, tileitem, position)
	if tileitem:getId() ~= 293 and tileitem:getId() ~= 475 and tileitem:getId() ~= 476 and tileitem:getId() ~= 1066 then
		local entry = getEntry(tileitem)
		local relPos = tileitem:getPosition():moveRel(entry.x, entry.y, entry.z)
		if canLand(relPos) then
			item:moveTo(relPos)
		end
	end
	return true
end
