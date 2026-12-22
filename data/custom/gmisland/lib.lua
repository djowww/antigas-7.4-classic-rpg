-- GM Island: a copy of the Isle of Solitude (the island of the gamemasters of
-- the original game) far to the east of the map, out of reach of the players.
-- Under it, a Hunting hall (floor 9) with one teleport for each hunting place
-- of the Hunting Guide and a Quest hall (floor 10) with one teleport for each
-- quest chest. Each teleport has a sign: the monster and the place in the
-- Hunting hall, the reward and the place in the Quest hall. The client module
-- game_gmisland writes labels.lua over the signs (opcode 147), so nobody has to
-- look at them one by one. The island and its forcefields are in data/world/map.otbm; the
-- forcefields carry movement id 9100 and teleports.lua says where each goes.
-- Only staff (group with access) can use them; /gmisland takes staff there.

GmIsland = {
	MOVEMENT_ID = 9100,
	OPCODE = 147,
	LABELS_PER_MESSAGE = 60,
	ARRIVAL = Position(33617, 31315, 7),
	HUNT_HALL = Position(33582, 31281, 9),
	QUEST_HALL = Position(33582, 31281, 10),
	-- island and halls; nobody without access may stay here
	AREA = {fromX = 33570, fromY = 31270, toX = 33660, toY = 31375, fromZ = 5, toZ = 10},
}

GmIsland.teleports = dofile('data/custom/gmisland/teleports.lua')
GmIsland.labels = dofile('data/custom/gmisland/labels.lua')

function GmIsland.isStaff(player)
	return player:getGroup():getAccess()
end

function GmIsland.inArea(position)
	local a = GmIsland.AREA
	return position.x >= a.fromX and position.x <= a.toX and position.y >= a.fromY and position.y <= a.toY
		and position.z >= a.fromZ and position.z <= a.toZ
end

-- Moves a staff member, with the teleport effect only where nobody can be
-- given away (an invisible gamemaster arriving at a hunt stays unseen).
function GmIsland.send(player, destination, name)
	local from = player:getPosition()
	if not player:teleportTo(destination) then
		player:sendTextMessage(MESSAGE_INFO_DESCR, "GM Island: the destination is blocked.")
		return false
	end
	if not player:isInGhostMode() then
		from:sendMagicEffect(CONST_ME_TELEPORT)
		destination:sendMagicEffect(CONST_ME_TELEPORT)
	end
	if name then
		player:sendTextMessage(MESSAGE_INFO_DESCR, "GM Island: " .. name .. ".")
	end
	return true
end

function GmIsland.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if not player then
		return
	end
	local rule = GmIsland.teleports[position.x .. "," .. position.y .. "," .. position.z]
	if not rule then
		return
	end
	if not GmIsland.isStaff(player) then
		player:sendTextMessage(MESSAGE_INFO_DESCR, "Only gamemasters can use this teleport.")
		return
	end
	GmIsland.send(player, Position(rule.to.x, rule.to.y, rule.to.z), rule.name)
end

-- The client asks for the texts of the signs once after the login ("sync").
-- Only staff gets them.
function GmIsland.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= GmIsland.OPCODE or buffer ~= 'sync' or not GmIsland.isStaff(player) then
		return
	end
	local labels, size = GmIsland.labels, GmIsland.LABELS_PER_MESSAGE
	for first = 1, #labels, size do
		local part = {}
		for index = first, math.min(first + size - 1, #labels) do
			part[#part + 1] = labels[index]
		end
		player:sendExtendedOpcode(GmIsland.OPCODE, json.encode(part))
	end
end

-- Staff always logs in on GM Island. A player without access never stays on
-- the island (summoned by staff, saved there, a position changed in the
-- database...).
function GmIsland.onLogin(player)
	if GmIsland.isStaff(player) then
		player:registerEvent("GmIslandLabels")
		if not GmIsland.inArea(player:getPosition()) then
			player:teleportTo(GmIsland.ARRIVAL, true)
		end
		return
	end
	if not GmIsland.inArea(player:getPosition()) then
		return
	end
	local temple = player:getTown():getTemplePosition()
	player:teleportTo(temple)
	temple:sendMagicEffect(CONST_ME_TELEPORT)
end
