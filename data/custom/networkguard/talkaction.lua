-- /netguard: connections of the server and what the flood protection refused
-- since the server started (src/networkguard.cpp).
function onSay(player, words, param)
	if not player:getGroup():getAccess() or player:getAccountType() < ACCOUNT_TYPE_GAMEMASTER then
		return true
	end

	local s = getNetworkGuardStats()
	local lines = {
		s.attackSeconds > 0 and string.format("Under attack for %d min.", math.floor(s.attackSeconds / 60)) or "No attack now.",
		string.format("Attacks since the server started: %d", s.attacks),
		"",
		string.format("Open connections: %d of %d", s.connections, s.maxConnections),
		string.format("Silent connections: %d", s.waiting),
		string.format("Addresses of players: %d", s.knownAddresses),
		string.format("Blocked addresses: %d", s.blockedAddresses),
		"",
		string.format("Accepted: %d", s.accepted),
		string.format("Refused, too many from one address: %d", s.throttled),
		string.format("Refused, address blocked: %d", s.blocked),
		string.format("Refused, too many unknown addresses: %d", s.requests),
		string.format("Refused, server full: %d", s.crowded),
		string.format("Closed for staying silent: %d", s.silent),
	}
	player:showTextDialog(1998, table.concat(lines, "\n"), false)
	return false
end
