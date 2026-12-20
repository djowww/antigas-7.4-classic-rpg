-- Guilds: tables and guild levels at startup, weekly upkeep after the Sunday save.
function onStartup()
	Guilds.startup()
	return true
end

function onThink(interval)
	Guilds.checkUpkeep()
	return true
end
