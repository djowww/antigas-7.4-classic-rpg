-- Commands of the race war mode (the client module game_racewar has buttons for them).
--   !raca [nome]  lists the races or picks one (in the lobby, out of the queue)
--   !play         queue for a 3v3 match (bots fill the empty slots)
--   !sair         leaves the queue or the match (a bot takes your slot)
--   !auto         in a match, your character walks with the wave and fights alone
--   !lobby        back to the cave of your race
--   /racewar bots|status   staff: a match of bots only, to watch; state of the arenas
function onSay(player, words, param)
	if not RaceWar.isEnabled() then
		return true
	end
	words = words:lower()
	if words == "/racewar" then
		if not player:getGroup():getAccess() then
			return true
		end
		param = param:lower():gsub("^%s+", ""):gsub("%s+$", "")
		if param == "bots" then
			local match = RaceWar.startMatch({}, true)
			if match then
				player:teleportTo(RaceWar.arenaPos(match.arena, math.floor(RaceWar.config.arena.width / 2), RaceWar.config.arena.lanes[2]))
				player:sendTextMessage(MESSAGE_INFO_DESCR, "Race war: match " .. match.id .. " of bots started.")
			else
				player:sendTextMessage(MESSAGE_INFO_DESCR, "Race war: every arena is busy.")
			end
		else
			local busy = 0
			for _, arena in ipairs(RaceWar.arenas) do
				if arena.busy then busy = busy + 1 end
			end
			player:sendTextMessage(MESSAGE_INFO_DESCR, string.format("Race war: %d of %d arenas in use, %d in the queue.", busy, #RaceWar.arenas, #RaceWar.queue))
		end
		return false
	end
	if player:getGroup():getAccess() then
		player:sendTextMessage(MESSAGE_INFO_DESCR, "Race war: staff only watches (/racewar bots). Use a player character to play.")
		return false
	end
	if words == "!raca" or words == "!race" then
		if param == "" then
			RaceWar.sendRaceList(player)
		else
			RaceWar.pickRace(player, param)
		end
	elseif words == "!play" or words == "!jogar" then
		RaceWar.joinQueue(player)
	elseif words == "!sair" or words == "!leave" then
		RaceWar.leave(player)
	elseif words == "!auto" then
		RaceWar.toggleAuto(player)
	elseif words == "!lobby" then
		if RaceWar.byPlayer[player:getId()] then
			player:sendTextMessage(MESSAGE_INFO_DESCR, "Use !sair para sair da partida.")
		else
			RaceWar.sendToLobby(player)
		end
	end
	return false
end
