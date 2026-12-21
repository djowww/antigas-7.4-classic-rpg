-- Staff always logs in on GM Island; a player without access found there goes to the temple.
function onLogin(player)
	GmIsland.onLogin(player)
	return true
end
