-- /gmisland [hunts|quests]: staff only, goes to GM Island or straight to one of its halls.
function onSay(player, words, param)
	if not GmIsland.isStaff(player) then
		return true
	end
	param = param:lower():gsub("^%s+", ""):gsub("%s+$", "")
	if param == "hunts" or param == "hunt" then
		GmIsland.send(player, GmIsland.HUNT_HALL, "the Hunting hall")
	elseif param == "quests" or param == "quest" then
		GmIsland.send(player, GmIsland.QUEST_HALL, "the Quest hall")
	else
		GmIsland.send(player, GmIsland.ARRIVAL, "welcome to GM Island")
	end
	return false
end
