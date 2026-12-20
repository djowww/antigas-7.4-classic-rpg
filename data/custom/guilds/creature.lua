-- Guilds (see data/custom/guilds/lib.lua).
function onExtendedOpcode(player, opcode, buffer)
	return Guilds.onExtendedOpcode(player, opcode, buffer)
end

function onLogout(player)
	Guilds.onLogout(player)
	return true
end
