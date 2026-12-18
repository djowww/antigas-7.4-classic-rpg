function Creature.getClosestFreePosition(self, position, extended)
	local usePosition = Position(position)
	local tiles = { Tile(usePosition) }
	local length = extended and 2 or 1

	local tile
	for y = -length, length do
		for x = -length, length do
			if x ~= 0 or y ~= 0 then
				usePosition.x = position.x + x
				usePosition.y = position.y + y

				tile = Tile(usePosition)
				if tile then
					tiles[#tiles + 1] = tile
				end
			end
		end
	end

	for i = 1, #tiles do
		tile = tiles[i]
		if tile:getCreatureCount() == 0 and not tile:hasProperty(CONST_PROP_IMMOVABLEBLOCKSOLID) then
			return tile:getPosition()
		end
	end
	return Position()
end

-- Where a ladder or rope may put the creature: the position itself when it has a
-- floor and nothing solid, otherwise the first free floor around it. A few ladders
-- and rope spots of the base map end on a barrel, crop or rock (32528,31965,6,
-- 32697,31684,7...), and teleportTo ignores blocking, so the player got stuck.
function Creature.getLandingPosition(self, position)
	local tile = Tile(position)
	if tile and tile:getGround() and not tile:hasFlag(TILESTATE_BLOCKSOLID) then
		return position
	end
	for y = -1, 1 do
		for x = -1, 1 do
			if x ~= 0 or y ~= 0 then
				local around = Position(position.x + x, position.y + y, position.z)
				tile = Tile(around)
				if tile and tile:getGround() and not tile:hasFlag(TILESTATE_BLOCKSOLID)
						and tile:getCreatureCount() == 0 and not tile:getHouse() then
					return around
				end
			end
		end
	end
	return nil
end

function Creature.getPlayer(self)
	return self:isPlayer() and self or nil
end

function Creature.isItem(self)
	return false
end

function Creature.isMonster(self)
	return false
end

function Creature.isNpc(self)
	return false
end

function Creature.isPlayer(self)
	return false
end

function Creature.isTile(self)
	return false
end

function Creature.isContainer(self)
	return false
end

--[[
    CLIENTOS_NONE = 0,

    CLIENTOS_LINUX = 1,
    CLIENTOS_WINDOWS = 2,
    CLIENTOS_FLASH = 3,

    CLIENTOS_OTCLIENT_LINUX = 10,
    CLIENTOS_OTCLIENT_WINDOWS = 11,
    CLIENTOS_OTCLIENT_MAC = 12,
]]

local function sendColorText(message, color, pos, send, cid)
    local player = Player(cid)
    if not player then
        return
    end
    -- this could also be handled inside of the calling function instead
    local clientid = player:getClient()['os']
    -- if the player is using otclient
    if clientid > 3 then
        local msg = NetworkMessage()
        msg:addByte(0x84)
        msg:addPosition(pos)
        msg:addByte(color)
        msg:addString(message)
        if send and next(send) then
            for i = 1, #send do
                local target = Player(send[i])
                if target and pos:getDistance(target:getPosition()) <= 7 then
                    msg:sendToPlayer(target)
                end
            end
        end
    end
end

function Creature:sendColorText(message, pos, color, interval, canSee)
    -- Creature:sendColorText(message, position, color[, interval[, canSee]])
    if not self then
        return
    end
   
    local specs = Game.getSpectators(pos, false, true, 0, 8, 0, 6)
    local send = {}
    for i = 1, #specs do
        -- send to specific names
        if (canSee and next(canSee)) and isInArray(canSee, specs[i]:getName()) then
            send[#send+1] = specs[i]:getId()
        else
            -- or send it to everyone
            send[#send+1] = specs[i]:getId()
        end
    end
    send = (next(send) and send) or specs
    interval = type(color) == 'table' and #color or interval
    for x = 1, interval do
        if type(color) == 'table' then
            addEvent(sendColorText, 1000 * x, message, color[x], pos, send, self:getId())
        else
            addEvent(sendColorText, 1000 * x, message, color, pos, send, self:getId())
        end
    end
    return true
end
