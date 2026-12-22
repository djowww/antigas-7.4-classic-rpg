-- Titles: every completed achievement of the Trophy Hall gives one, and the
-- player may wear one of them. It shows to whoever looks at the character:
-- "You see Bob, Dragon Slayer (Level 50). He is an elite knight."
--
-- The chosen title is a number in the storage A.STORAGE.TITLE of the character.
-- The numbers are saved data: 1-60 are the milestones of room I in the order
-- below and 1000 + deed index * 10 + tier the deeds, so new ones go at the end.
AntigasTitles = {}
local T = AntigasTitles
local A = AntigasAchievements
local D = AntigasDeeds

local REQUEST_SECONDS = 1
local lastRequest = {}

local SKILL_RANKS = {'Skilled', 'Expert', 'Master', 'Grandmaster', 'Legendary'}
local ROOM_I = {
	{group = 'steps', titles = {'Walker', 'Wanderer', 'Traveller', 'Pathfinder', 'World Walker'}},
	{group = 'monsterKills', titles = {'Monster Hunter', 'Monster Slayer', 'Monster Bane', 'Scourge of Monsters', 'Nightmare of Monsters'}},
	{group = 'deaths', titles = {'Once Fallen', 'Often Fallen', 'Friend of Death', 'Companion of Death', 'Immortal Soul'}},
	{group = 'pvpKills', titles = {'Duelist', 'Gladiator', 'Warlord', 'Conqueror', 'Lord of War'}},
	{group = SKILL_LEVEL, prefix = 'level', titles = {'Rising Hero', 'Proven Hero', 'Champion', 'Grand Champion', 'Living Legend'}},
	{group = SKILL_FIST, fighter = 'Brawler'},
	{group = SKILL_CLUB, fighter = 'Mace Fighter'},
	{group = SKILL_SWORD, fighter = 'Swordfighter'},
	{group = SKILL_AXE, fighter = 'Axe Fighter'},
	{group = SKILL_DISTANCE, fighter = 'Sharpshooter'},
	{group = SKILL_SHIELD, fighter = 'Shield Bearer'},
	{group = SKILL_MAGLEVEL, fighter = 'Spellcaster'},
}

local byNumber, byEntry = {}, {}

local function add(number, entryId, text, isEarned)
	local title = {number = number, entryId = entryId, text = text, isEarned = isEarned}
	byNumber[number], byEntry[entryId] = title, title
end

for position, row in ipairs(ROOM_I) do
	for tier = 1, 5 do
		local prefix = row.prefix or (row.fighter and 'skill_' .. row.group or row.group)
		add((position - 1) * 5 + tier, prefix .. '_' .. tier, row.titles and row.titles[tier] or SKILL_RANKS[tier] .. ' ' .. row.fighter,
			function(player) return A.isMilestoneDone(player, row.group, tier) end)
	end
end
for index, deed in ipairs(D.list) do
	for tier = 1, #deed.targets do
		local text = type(deed.title) == 'table' and deed.title[tier] or deed.title or deed.name
		add(1000 + index * 10 + tier, 'deed_' .. deed.key .. '_' .. tier, text,
			function(player) return D.isDone(D.record(player, deed.book), deed, tier) end)
	end
end

-- The title the character wears, or nil. Checked again on every look.
local function chosen(player)
	local title = byNumber[player:getStorageValue(A.STORAGE.TITLE)]
	return title and title.isEarned(player) and title or nil
end

-- Entry id of the worn title for the client, '' when there is none.
function T.chosenId(player)
	local title = chosen(player)
	return title and title.entryId or ''
end

-- Writes the title of each achievement in the catalog sent to the client.
function T.addToEntries(entries)
	for _, entry in ipairs(entries) do
		local title = byEntry[entry.id]
		if title then entry.wear = title.text end
	end
end

-- End of the "Achievement completed" message.
function T.earnedText(entryId)
	local title = byEntry[entryId]
	return title and string.format(' New title: %s.', title.text) or ''
end

-- Adds the title to the description of a player (distance is -1 for oneself).
function T.describe(player, description, distance)
	local title = chosen(player)
	if not title then return description end
	if distance == -1 then
		return string.format('%s Your title is %s.', description, title.text)
	end
	local name = player:getName()
	if description:sub(1, #name) ~= name then return description end
	return name .. ', ' .. title.text .. description:sub(#name + 1)
end

-- The client picked a title ('' takes it off).
function T.onRequest(player, entryId)
	local guid, now = player:getGuid(), os.time()
	if now - (lastRequest[guid] or 0) < REQUEST_SECONDS then
		-- Too soon: the answer below puts the client back on the saved title.
	elseif entryId == '' then
		lastRequest[guid] = now
		player:setStorageValue(A.STORAGE.TITLE, 0)
	else
		local title = byEntry[entryId]
		if title and title.isEarned(player) then
			lastRequest[guid] = now
			player:setStorageValue(A.STORAGE.TITLE, title.number)
		end
	end
	player:sendExtendedOpcode(A.OPCODE, json.encode({action = 'title', id = T.chosenId(player)}))
end

function T.onLogout(player)
	lastRequest[player:getGuid()] = nil
end
