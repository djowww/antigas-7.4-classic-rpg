-- Rename and delete a character from the character list of the client
-- (Rename and Delete buttons). The login server checks the account password and
-- calls onLoginCharacterAction (src/protocollogin.cpp); the character has to be
-- logged out. The client then gets the new character list.
--   rename: the first change of each account is free ("freerename_<account id>"
--           in server_config); after that it uses up one name change scroll
--           (5140, sold in the Store) kept by that character, in its
--           inventory or in a depot.
--   delete: the row stays (deletion = time and deleted = 1, so the login list
--           and the site skip it and staff can bring it back), but the name
--           becomes "#<id> <name>" and is free again.
CharManage = CharManage or {}
local C = CharManage

C.SCROLL = 5140

-- Same rules as the site (security.php webName): 3 to 25 letters and single
-- spaces, no staff titles.
C.BANNED_WORDS = {gm = true, cm = true, god = true, adm = true, admin = true, administrator = true, tutor = true,
	senior = true, gamemaster = true, staff = true, support = true, owner = true, server = true, system = true,
	moderator = true, mod = true, community = true, manager = true, antigas = true, tibia = true, cipsoft = true}
C.BANNED_PARTS = {"gamemaster", "admin", "cipsoft"}

local function trim(text)
	return (text or ""):match("^%s*(.-)%s*$")
end

local function configKey(accountId)
	return "freerename_" .. accountId
end

local function count(query)
	local resultId = db.storeQuery(query)
	if resultId == false then
		return 0
	end
	local n = result.getDataInt(resultId, "n")
	result.free(resultId)
	return n
end

function C.hasFreeRename(accountId)
	return count("SELECT COUNT(*) AS `n` FROM `server_config` WHERE `config` = " .. db.escapeString(configKey(accountId))) == 0
end

-- Returns the name as it will be saved, or nil and the reason.
function C.cleanName(text)
	local name = trim(text)
	if #name < 3 or #name > 25 or not name:match("^[A-Za-z][A-Za-z ]*$") or name:find("  ", 1, true) then
		return nil, "A name has 3 to 25 letters (A-Z) and single spaces."
	end
	name = name:gsub("(%a)(%a*)", function(first, rest) return first:upper() .. rest end)
	local lower = name:lower()
	for word in lower:gmatch("%a+") do
		if C.BANNED_WORDS[word] then
			return nil, "Names with staff titles or the name of the server are not allowed."
		end
	end
	local joined = lower:gsub(" ", "")
	for _, part in ipairs(C.BANNED_PARTS) do
		if joined:find(part, 1, true) then
			return nil, "Names with staff titles or the name of the server are not allowed."
		end
	end
	if MonsterType(name) then
		return nil, "That is the name of a creature."
	end
	return name
end

-- The character of this account, or nil and the reason.
local function findCharacter(accountId, name)
	name = trim(name)
	if name == "" or #name > 40 then
		return nil, "Choose a character first."
	end
	local resultId = db.storeQuery("SELECT `id`, `name` FROM `players` WHERE `name` = " .. db.escapeString(name) ..
		" AND `account_id` = " .. accountId .. " AND `deletion` = 0")
	if resultId == false then
		return nil, "This character is not on your account."
	end
	local character = {id = result.getDataInt(resultId, "id"), name = result.getDataString(resultId, "name")}
	result.free(resultId)
	if Player(character.name) or Player(character.id) then
		return nil, character.name .. " is still in the game. Log out first (a character in a fight stays a minute)."
	end
	return character
end

local function setName(id, name)
	return Economy.changed("UPDATE `players` SET `name` = " .. db.escapeString(name) .. " WHERE `id` = " .. id)
end

-- One scroll of the character, offline: in its inventory or in a depot.
local function useScroll(id)
	for _, tableName in ipairs({"player_items", "player_depotitems"}) do
		if Economy.changed("DELETE FROM `" .. tableName .. "` WHERE `player_id` = " .. id .. " AND `itemtype` = " .. C.SCROLL .. " LIMIT 1") then
			return true
		end
	end
	return false
end

local function hasScroll(id)
	return count("SELECT COUNT(*) AS `n` FROM `player_items` WHERE `player_id` = " .. id .. " AND `itemtype` = " .. C.SCROLL) +
		count("SELECT COUNT(*) AS `n` FROM `player_depotitems` WHERE `player_id` = " .. id .. " AND `itemtype` = " .. C.SCROLL) > 0
end

-- House guest, subowner and door lists keep names, not characters: the
-- engine turns each name into a character when it reads the list (also at
-- every start). A renamed or deleted character is swapped for its new name or
-- taken out, so whoever takes the old name later gets no key to the house.
-- Guild lines ("@Guild name") work the same way (data/custom/guilds).
local DOOR_LISTS = 255
local function rewriteList(text, old, new)
	if type(text) ~= "string" or text == "" then
		return nil
	end
	local lines, changed = {}, false
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		if line:match("^%s*(.-)%s*$"):lower() == old then
			changed = true
			if new then
				lines[#lines + 1] = new
			end
		else
			lines[#lines + 1] = line
		end
	end
	return changed and table.concat(lines, "\n") or nil
end

function C.replaceInHouseLists(oldName, newName)
	local old = trim(oldName):lower()
	if old == "" then
		return 0
	end
	local count = 0
	for _, house in ipairs(Game.getHouses()) do
		local ids = {GUEST_LIST, SUBOWNER_LIST}
		if house:getDoorCount() > 0 then
			for door = 1, DOOR_LISTS do
				ids[#ids + 1] = door
			end
		end
		for _, listId in ipairs(ids) do
			local text = rewriteList(house:getAccessList(listId), old, newName)
			if text then
				house:setAccessList(listId, text)
				count = count + 1
			end
		end
	end
	return count
end

function C.rename(accountId, oldName, newName)
	local character, err = findCharacter(accountId, oldName)
	if not character then
		return err
	end
	local name, reason = C.cleanName(newName)
	if not name then
		return reason
	end
	if name:lower() == character.name:lower() then
		return "That is already the name of this character."
	end
	if count("SELECT COUNT(*) AS `n` FROM `players` WHERE `name` = " .. db.escapeString(name)) > 0 then
		return "The name " .. name .. " is already in use."
	end
	local free = C.hasFreeRename(accountId)
	if not free and not hasScroll(character.id) then
		return "Your account already used its free name change. The next one needs a Name Change Scroll (Store, Utilities) kept by " ..
			character.name .. ", in the backpack or in a depot."
	end
	-- The name first: the column is unique, so a name taken a moment ago fails
	-- here and nothing is used. Then the free change or the scroll; if that
	-- fails, the old name comes back.
	if not setName(character.id, name) then
		return "The name " .. name .. " is already in use."
	end
	local paid
	if free then
		paid = db.query("INSERT INTO `server_config` (`config`, `value`) VALUES (" .. db.escapeString(configKey(accountId)) ..
			", " .. db.escapeString(tostring(os.time())) .. ")")
	else
		paid = useScroll(character.id)
	end
	if not paid then
		setName(character.id, character.name)
		return "The name was not changed and nothing was used. Please try again."
	end
	if HouseMenu and HouseMenu.ownerNames and HouseMenu.ownerNames[character.id] then
		HouseMenu.ownerNames[character.id] = name
	end
	C.replaceInHouseLists(character.name, name)
	-- The doors of its house say who owns it: same owner, the new name.
	for _, house in ipairs(Game.getHouses()) do
		if house:getOwnerGuid() == character.id then
			house:setOwnerGuid(character.id, false)
		end
	end
	print(string.format("[CharManage] %s (guid %d, account %d) renamed to %s (%s).", character.name, character.id, accountId, name, free and "free" or "scroll"))
	return ""
end

function C.delete(accountId, name)
	local character, err = findCharacter(accountId, name)
	if not character then
		return err
	end
	local id = character.id
	if count("SELECT COUNT(*) AS `n` FROM `houses` WHERE `owner` = " .. id) > 0 then
		return character.name .. " owns a house. Leave it first (Leave house on the door menu); its items go to the depot."
	end
	if count("SELECT COUNT(*) AS `n` FROM `guilds` WHERE `ownerid` = " .. id) > 0 then
		return character.name .. " leads a guild. Pass the leadership on or disband the guild first."
	end
	if count("SELECT COUNT(*) AS `n` FROM `market_offers` WHERE `owner_guid` = " .. id .. " AND `status` = 1") > 0 then
		return character.name .. " has open Market offers. Cancel them first."
	end
	-- "#" never appears in a valid name, so the old name is free again.
	local freed = string.format("#%d %s", id, character.name):sub(1, 255)
	if not Economy.changed("UPDATE `players` SET `deletion` = " .. os.time() .. ", `deleted` = 1, `name` = " .. db.escapeString(freed) ..
			" WHERE `id` = " .. id .. " AND `account_id` = " .. accountId .. " AND `deletion` = 0") then
		return "The character was not deleted. Please try again."
	end
	db.query("DELETE FROM `guild_membership` WHERE `player_id` = " .. id)
	if Guilds then
		-- A salary the deleted character never collected goes back to the guild fund.
		db.query("UPDATE `guild_antigas` a JOIN `guild_member_antigas` x ON x.`guild_id` = a.`guild_id` SET a.`fund` = a.`fund` + x.`salary_pending` WHERE x.`player_id` = " .. id)
		db.query("DELETE FROM `guild_member_antigas` WHERE `player_id` = " .. id)
		db.query("DELETE FROM `guild_owed` WHERE `player_id` = " .. id)
		db.query("DELETE FROM `guild_requests` WHERE `player_id` = " .. id)
	end
	db.query("DELETE FROM `account_viplist` WHERE `player_id` = " .. id)
	C.replaceInHouseLists(character.name, nil)
	print(string.format("[CharManage] %s (guid %d, account %d) deleted.", character.name, id, accountId))
	return ""
end

-- Called by the login server (src/protocollogin.cpp) after the password check.
-- "" = done; anything else is shown to the player.
function onLoginCharacterAction(accountId, action, name, newName)
	if action == "rename" then
		return C.rename(accountId, name, newName)
	elseif action == "delete" then
		return C.delete(accountId, name)
	end
	return "Unknown request."
end

function C.useScroll(player, item)
	player:sendTextMessage(MESSAGE_INFO_DESCR, "Log out and choose Rename on the character list to give " .. player:getName() ..
		" a new name. " .. (C.hasFreeRename(player:getAccountId()) and "Your account still has its free name change, so this scroll stays for a later one."
		or "The change uses up this scroll."))
	return true
end
