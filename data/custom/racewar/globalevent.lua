-- Race war mode: builds the arenas on startup and runs the queue every second.
function onStartup()
	if not RaceWar.isEnabled() then
		return true
	end
	RaceWar.buildArenas()
	-- RACEWAR_SELFTEST=1: a match of bots only right after the start, logged in the console.
	if os.getenv and os.getenv("RACEWAR_SELFTEST") == "1" then
		addEvent(function()
			RaceWar.startMatch({}, true)
		end, 2000)
	end
	return true
end

function onThink(interval)
	RaceWar.onSecond()
	return true
end
