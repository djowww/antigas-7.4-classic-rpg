-- Tables at startup and failed connections every 2 s; see data/custom/disconnect/lib.lua.
function onStartup()
	DisconnectGuard.createTables()
	return true
end

function onThink(interval)
	DisconnectGuard.check()
	return true
end
