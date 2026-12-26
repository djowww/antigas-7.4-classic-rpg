Position.directionOffset = {
	[DIRECTION_NORTH] = {x = 0, y = -1},
	[DIRECTION_EAST] = {x = 1, y = 0},
	[DIRECTION_SOUTH] = {x = 0, y = 1},
	[DIRECTION_WEST] = {x = -1, y = 0},
	[DIRECTION_SOUTHWEST] = {x = -1, y = 1},
	[DIRECTION_SOUTHEAST] = {x = 1, y = 1},
	[DIRECTION_NORTHWEST] = {x = -1, y = -1},
	[DIRECTION_NORTHEAST] = {x = 1, y = -1}
}

function Position:getNextPosition(direction, steps)
	local offset = Position.directionOffset[direction]
	if offset then
		steps = steps or 1
		self.x = self.x + offset.x * steps
		self.y = self.y + offset.y * steps
	end
end

function Position:moveRel(x, y, z)
	self.x = self.x + x
	self.y = self.y + y
	self.z = self.z + z
	return self
end

function Position.getTile(self)
    return Tile(self)
end

function Position:sendAnimatedText(text, color, player)
    local spectators = player and {player} or Game.getSpectators(self, false, true)
    if #spectators == 0 then
        return
    end

    local newtworkMessage = NetworkMessage()
    newtworkMessage:addByte(0x84)
    newtworkMessage:addPosition(self)
    newtworkMessage:addByte(color or TEXTCOLOR_NONE)
    newtworkMessage:addString(text)
    for _, spectator in pairs(spectators) do
        if spectator:getClient().os > CLIENTOS_FLASH then
            newtworkMessage:sendToPlayer(spectator)
        else
            spectator:say(text, TALKTYPE_MONSTER_SAY, false, 0, self)
        end
    end
    newtworkMessage:delete()
    return true
end