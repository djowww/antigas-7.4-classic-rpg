-- Events of the race war mode; rules in data/custom/racewar/lib.lua.
function onLogin(player)
	RaceWar.onLogin(player)
	return true
end

function onLogout(player)
	return RaceWar.onLogout(player)
end

function onPrepareDeath(creature, killer)
	local player = creature:getPlayer()
	if not player then
		return true
	end
	return RaceWar.onPrepareDeath(player, killer)
end

-- Creatures and halls of a match (registered when they are spawned).
function onDeath(creature, corpse, killer, mostDamageKiller, lastHitUnjustified, mostDamageUnjustified)
	RaceWar.onUnitDeath(creature, killer)
	return true
end

function onExtendedOpcode(player, opcode, buffer)
	RaceWar.onExtendedOpcode(player, opcode, buffer)
end
