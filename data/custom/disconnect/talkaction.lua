-- /drops [name]: deaths without connection; see data/custom/disconnect/lib.lua.
function onSay(player, words, param)
	if not player:getGroup():getAccess() or player:getAccountType() < ACCOUNT_TYPE_GAMEMASTER then
		return true
	end
	local name = param and param:match("^%s*(.-)%s*$") or ""
	player:showTextDialog(1998, DisconnectGuard.report(name), false)
	return false
end
