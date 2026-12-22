-- Runs right before a player dies; see data/custom/disconnect/lib.lua.
function onPrepareDeath(creature, killer)
	local player = creature:getPlayer()
	if player then
		DisconnectGuard.onPrepareDeath(player, killer)
	end
	return true
end
