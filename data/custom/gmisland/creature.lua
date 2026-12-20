-- Sends a player without access who logs in on GM Island to the temple.
function onLogin(player)
	GmIsland.onLogin(player)
	return true
end
