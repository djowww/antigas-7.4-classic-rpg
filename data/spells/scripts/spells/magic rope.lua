local ropeSpots = {
	386, 421
}

function onCastSpell(creature, variant)
	local position = creature:getPosition()
	local tile = Tile(position)
	local ground = tile and tile:getGround()
	if not ground or not isInArray(ropeSpots, ground:getId()) then
		creature:sendCancelMessage(RETURNVALUE_NOTPOSSIBLE)
		position:sendMagicEffect(CONST_ME_POFF)
		return false
	end

	-- Same landing rule as the rope: never on top of a barrel or a rock.
	local landing = creature:getLandingPosition(Position(position.x, position.y + 1, position.z - 1))
	if not landing then
		creature:sendCancelMessage(RETURNVALUE_NOTENOUGHROOM)
		position:sendMagicEffect(CONST_ME_POFF)
		return false
	end

	position:sendMagicEffect(CONST_ME_TELEPORT)
	creature:teleportTo(landing)
	return true
end
