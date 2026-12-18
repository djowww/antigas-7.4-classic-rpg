-- Tournament Camp: a camp north of Thais with training dummies and straw mats,
-- and a training ground with the same straw mats in every other city.
--
-- Online, the dummies only measure damage: they give no skill, never die and
-- report every hit to the attacker ("Damage test" in the client).
-- Skills are trained offline: use a straw mat, pick a skill and log out there.
-- While the character is away the picked skill and shielding advance at half
-- the normal pace, paid from the rest reserve. The reserve fills while playing
-- (1 hour for every 2 hours online, up to 12 hours).
--
-- Extended opcode 141, plain text. Client module game_camptraining.
-- Client -> server: "train|sword" (axe, club, distance, magic)
-- Server -> client:
--   "W|reserve|max|gainPercent|sword|axe|club|distance|magic|shielding"  open the window
--   "R|trained|reserve|key|oldLevel|newLevel|oldPercent|newPercent|shOld|shNew|shOldPercent|shNewPercent"
--   "D|damage|reserve|max"  one hit on a dummy
--   "X"  close the window

CampTraining = CampTraining or {}
local C = CampTraining

C.OPCODE = 141
C.ACTION_ID = 47130 -- straw mats of the camp
C.PROP_ACTION_ID = 47131 -- other pieces of the camp: nobody moves or breaks them
C.MAX_RESERVE = 12 * 60 * 60
C.START_RESERVE = 2 * 60 * 60 -- a character that never rested starts with this
C.ONLINE_PER_RESERVE = 2 -- seconds online for 1 second of reserve
C.GAIN_PERCENT = 50 -- offline pace against hitting a monster every turn
C.ATTACK_INTERVAL = 2 -- seconds per attack turn
C.MIN_REPORT = 60 -- shorter rests are not reported
C.MAT_REACH = 1
C.STORAGE = {RESERVE = 17910, SKILL = 17911, START = 17912, SESSION = 17913}

C.ORIGIN = {x = 32347, y = 32159, z = 7} -- north west corner, west of the road to the north gate of Thais
C.DUMMY_NAMES = {["target dummy"] = true, ["sparring dummy"] = true, ["archery target"] = true}
C.SKILLS = {
	{key = "sword", name = "Sword Fighting", skill = SKILL_SWORD},
	{key = "axe", name = "Axe Fighting", skill = SKILL_AXE},
	{key = "club", name = "Club Fighting", skill = SKILL_CLUB},
	{key = "distance", name = "Distance Fighting", skill = SKILL_DISTANCE},
	{key = "magic", name = "Magic Level", magic = true},
}

-- Offsets from ORIGIN. `clear` lists the bushes and trees of the original map that stood in the way.
C.layout = {
	clear = {
		{2, 0, 3681}, {2, 1, 3681}, {6, 0, 3681}, {11, 0, 3681}, {4, 1, 3682}, {8, 1, 3617}, {9, 1, 3681},
		{7, 2, 3614}, {6, 3, 3681}, {9, 7, 3617}, {10, 7, 3681},
	},
	-- Three archery lanes, each two tiles of sand wide. The grass border of the map covers half
	-- a tile, so what shows is a lane one tile wide with the same edge every road has.
	sand = {
		x = {0, 2, 4}, fromY = 1, toY = 7, id = 104,
		border = {north = 4531, east = 4532, south = 4533, west = 4534,
			northWest = 4539, northEast = 4540, southWest = 4541, southEast = 4542},
	},
	items = {
		-- Four straw mats around the fire. A mat is two pieces: 2515 + 2516 side by side, 2517 above 2518.
		{9, 4, 2515, mat = true}, {10, 4, 2516, mat = true}, {12, 4, 2517, mat = true}, {12, 5, 2518, mat = true},
		{10, 6, 2515, mat = true}, {11, 6, 2516, mat = true}, {8, 5, 2517, mat = true}, {8, 6, 2518, mat = true},
		{10, 5, 2110}, -- coal basin, the one the streets of Thais use
		{7, 1, 2018}, {14, 3, 2020}, -- flags
		{13, 7, 2520}, {12, 7, 2524}, -- barrel, trough
	},
}

-- Training grounds of the other cities: the ring of straw mats of the camp around a coal
-- basin, a flag and a sign, in a spot the city already has. No dummies there: the city
-- guards attack every monster inside a city. `origin` is the north west corner of the
-- 5 x 3 ring; `clear` lists the plants of the original map that stood in the way.
C.GROUND_SIGN = "Training ground. Use a straw mat, pick a skill and log out here to train while you are away."
C.groundItems = {
	{1, 0, 2515, mat = true}, {2, 0, 2516, mat = true}, {4, 0, 2517, mat = true}, {4, 1, 2518, mat = true},
	{2, 2, 2515, mat = true}, {3, 2, 2516, mat = true}, {0, 1, 2517, mat = true}, {0, 2, 2518, mat = true},
	{2, 1, 2110}, -- coal basin
	{0, 0, 2020}, -- flag
	{4, 2, 2015, sign = true},
}
C.grounds = {
	{town = "Carlin", origin = Position(32346, 31755, 7)}, -- the walled yard north of the depot, between the four coal basins
	{town = "Kazordoon", origin = Position(32634, 31920, 8)}, -- the hall in front of the depot
	{town = "Ab'Dendriel", origin = Position(32682, 31666, 7), clear = {{3, 3, 3621}, {-1, 2, 3618}}}, -- the meadow north of the depot
	{town = "Venore", origin = Position(32954, 32073, 6)}, -- the pillared hall above the temple
	{town = "Edron", origin = Position(33176, 31788, 7)}, -- the sand yard of the castle, between its coal basins
	{town = "Darashia", origin = Position(33191, 32445, 7)}, -- the square north west of the temple
	{town = "Ankrahmun", origin = Position(33108, 32855, 7), clear = {{2, 2, 3648}, {-1, 0, 3639}}}, -- the oasis south west of the depot
	{town = "Port Hope", origin = Position(32602, 32743, 7), clear = {{2, 2, 3747}, {3, 2, 3894}}}, -- the lawn between the temple and the depot
}

C.matUse = C.matUse or {} -- player id -> {position, time}
C.dummyDamage = C.dummyDamage or {} -- dummy id -> {attacker id -> total already reported}

local function campPosition(dx, dy)
	return Position(C.ORIGIN.x + dx, C.ORIGIN.y + dy, C.ORIGIN.z)
end

-- Places the items of `list` (offsets from `origin`) that are not there yet.
local function placeItems(origin, list)
	local placed = 0
	for _, entry in ipairs(list) do
		local position = Position(origin.x + entry[1], origin.y + entry[2], origin.z)
		local tile = Tile(position)
		if tile and not tile:getItemById(entry[3]) then
			local item = Game.createItem(entry[3], 1, position)
			if item then
				placed = placed + 1
				item:setActionId(entry.mat and C.ACTION_ID or C.PROP_ACTION_ID)
				if entry.sign then
					item:setAttribute(ITEM_ATTRIBUTE_TEXT, C.GROUND_SIGN) -- a look reads it
				end
			end
		end
	end
	return placed
end

local function clearItems(origin, list)
	for _, entry in ipairs(list or {}) do
		local tile = Tile(Position(origin.x + entry[1], origin.y + entry[2], origin.z))
		local item = tile and tile:getItemById(entry[3])
		if item then
			item:remove()
		end
	end
end

-- Clears the spots and places the lanes, mats and props of the camp and of the
-- training ground of every city. Runs at startup.
function C.build()
	local L = C.layout
	clearItems(C.ORIGIN, L.clear)
	for _, laneX in ipairs(L.sand.x) do
		for dy = L.sand.fromY, L.sand.toY do
			for side = 0, 1 do
				local position = campPosition(laneX + side, dy)
				local tile = Tile(position)
				local ground = tile and tile:getGround()
				if ground and ground:getId() ~= L.sand.id then
					ground:transform(L.sand.id)
				end
				local edge = (dy == L.sand.fromY and "north" or dy == L.sand.toY and "south" or "")
					.. (side == 0 and "West" or "East")
				local border = L.sand.border[edge:sub(1, 1):lower() .. edge:sub(2)]
				if ground and not tile:getItemById(border) then
					Game.createItem(border, 1, position)
				end
			end
		end
	end
	local placed = placeItems(C.ORIGIN, L.items)
	for _, ground in ipairs(C.grounds) do
		clearItems(ground.origin, ground.clear)
		placed = placed + placeItems(ground.origin, C.groundItems)
	end
	return placed
end

-- ---------------------------------------------------------------- reserve

function C.getReserve(player)
	local value = player:getStorageValue(C.STORAGE.RESERVE)
	-- Stored as seconds + 1: this engine answers 0 for a storage that was never set.
	if value <= 0 then
		return C.START_RESERVE
	end
	return math.min(C.MAX_RESERVE, value - 1)
end

local function setReserve(player, seconds)
	player:setStorageValue(C.STORAGE.RESERVE, math.max(0, math.min(C.MAX_RESERVE, math.floor(seconds))) + 1)
end

-- Turns the time played since the last call into reserve.
function C.accrue(player)
	local now, since = os.time(), player:getStorageValue(C.STORAGE.SESSION)
	player:setStorageValue(C.STORAGE.SESSION, now)
	if since <= 0 or now <= since then
		return C.getReserve(player)
	end
	-- A session never lasts longer than the time between two server saves.
	local played = math.min(now - since, 24 * 60 * 60)
	setReserve(player, C.getReserve(player) + played / C.ONLINE_PER_RESERVE)
	return C.getReserve(player)
end

-- ---------------------------------------------------------------- skills

local function skillState(player, entry)
	if entry.magic then
		local level = player:getBaseMagicLevel()
		local required = player:getVocation():getRequiredManaSpent(level + 1)
		local percent = required > 0 and math.floor(player:getManaSpent() * 100 / required) or 0
		return level, math.max(0, math.min(100, percent))
	end
	return player:getSkillLevel(entry.skill), player:getSkillPercent(entry.skill)
end

local SHIELD = {name = "Shielding", skill = SKILL_SHIELD}

-- "5 hours", "1 hour and 30 minutes", "45 minutes".
function C.formatDuration(seconds)
	local hours, minutes = math.floor(seconds / 3600), math.floor(seconds % 3600 / 60)
	local function unit(value, name)
		return value .. " " .. name .. (value == 1 and "" or "s")
	end
	if hours == 0 then
		return unit(math.max(1, minutes), "minute")
	elseif minutes == 0 then
		return unit(hours, "hour")
	end
	return unit(hours, "hour") .. " and " .. unit(minutes, "minute")
end

-- One Server Log line about a skill after an offline rest.
function C.progressLine(name, oldLevel, newLevel, oldPercent, newPercent, seconds)
	local during = " during " .. C.formatDuration(seconds) .. " of offline training."
	if newLevel > oldLevel then
		return string.format("You have advanced from %s %d to %s %d%s", name, oldLevel, name, newLevel, during)
	end
	return string.format("Your %s stayed at level %d (%d%% to %d%%)%s", name, newLevel, oldPercent, newPercent, during)
end

-- Tries one attack turn every ATTACK_INTERVAL seconds would give, at GAIN_PERCENT.
function C.triesFor(seconds)
	return math.floor(seconds / C.ATTACK_INTERVAL * C.GAIN_PERCENT / 100)
end

-- Mana the character would regenerate in that time, at GAIN_PERCENT.
function C.manaFor(player, seconds)
	local vocation = player:getVocation()
	local ticks, amount = vocation:getManaGainTicks(), vocation:getManaGainAmount()
	if ticks <= 0 then
		return 0
	end
	return math.floor(seconds / ticks * amount * C.GAIN_PERCENT / 100)
end

-- ---------------------------------------------------------------- mat and logout

function C.sendWindow(player)
	local parts = {"W", C.accrue(player), C.MAX_RESERVE, C.GAIN_PERCENT}
	for _, entry in ipairs(C.SKILLS) do
		parts[#parts + 1] = (skillState(player, entry))
	end
	parts[#parts + 1] = (skillState(player, SHIELD))
	player:sendExtendedOpcode(C.OPCODE, table.concat(parts, "|"))
end

function C.onUseMat(player, item)
	local position, own = item:getPosition(), player:getPosition()
	if own.z ~= position.z or math.max(math.abs(own.x - position.x), math.abs(own.y - position.y)) > C.MAT_REACH then
		player:sendCancelMessage("Stand next to the straw mat first.")
		return true
	end
	C.matUse[player:getId()] = {position = position, time = os.time()}
	C.sendWindow(player)
	return true
end

local function nearMat(player)
	local use = C.matUse[player:getId()]
	if not use then
		return false
	end
	local own = player:getPosition()
	return own.z == use.position.z and math.max(math.abs(own.x - use.position.x), math.abs(own.y - use.position.y)) <= C.MAT_REACH
end

-- Pieces of the camp that must stay where the camp put them (the trough is movable).
function C.isFixed(item)
	local actionId = item:getActionId()
	return actionId == C.ACTION_ID or actionId == C.PROP_ACTION_ID
end

local function playerOf(creature)
	if not creature then
		return nil
	end
	if creature:isPlayer() then
		return creature
	end
	local master = creature:getMaster()
	return master and master:isPlayer() and master or nil
end

-- Hitting a dummy leaves the fight mark; only real enemies should hold the logout.
-- Enemies: wild monsters around, a player (or a player's summon) attacking this
-- character, or player damage taken in the last minute. Without the player
-- checks a character under attack by a player killer could rest to escape.
local function enemyNearby(player)
	for _, creature in ipairs(Game.getSpectators(player:getPosition(), false, false, 7, 7, 5, 5)) do
		if creature ~= player then
			if creature:isMonster() and not creature:getMaster() and not C.DUMMY_NAMES[creature:getName():lower()] then
				return true
			end
			local target = creature:getTarget()
			if target and target == player and playerOf(creature) then
				return true
			end
		end
	end
	local now = os.time() * 1000
	for attackerId, entry in pairs(player:getDamageMap() or {}) do
		local attacker = Creature(attackerId)
		if attacker and attacker ~= player and playerOf(attacker) and now - (entry.ticks or 0) < 60000 then
			return true
		end
	end
	return false
end

function C.startTraining(player, key)
	local index
	for i, entry in ipairs(C.SKILLS) do
		if entry.key == key then
			index = i
		end
	end
	if not index then
		return false
	end
	if not nearMat(player) then
		player:sendCancelMessage("Stand next to a straw mat first.")
		player:sendExtendedOpcode(C.OPCODE, "X")
		return false
	end
	if player:isPzLocked() then
		player:sendCancelMessage("You can not rest right after attacking a player.")
		return false
	end
	if player:getCondition(CONDITION_INFIGHT, CONDITIONID_DEFAULT) then
		if enemyNearby(player) then
			player:sendCancelMessage("You can not rest with enemies around.")
			return false
		end
		player:removeCondition(CONDITION_INFIGHT, CONDITIONID_DEFAULT)
	end
	if C.accrue(player) < C.MIN_REPORT then
		player:sendCancelMessage("Your rest reserve is empty. It fills while you play.")
		return false
	end
	C.matUse[player:getId()] = nil
	player:setStorageValue(C.STORAGE.SKILL, index)
	player:setStorageValue(C.STORAGE.START, os.time())
	-- The logout event must not count this session twice.
	player:setStorageValue(C.STORAGE.SESSION, 0)
	player:getPosition():sendMagicEffect(CONST_ME_POFF)
	player:remove()
	return true
end

function C.onLogout(player)
	C.matUse[player:getId()] = nil
	if player:getStorageValue(C.STORAGE.SESSION) > 0 then
		C.accrue(player)
		player:setStorageValue(C.STORAGE.SESSION, 0)
	end
	return true
end

-- ---------------------------------------------------------------- login

-- Pays the rest that ended with this login. Returns the report line and the
-- Server Log lines, or nil.
function C.finishTraining(player)
	local index = player:getStorageValue(C.STORAGE.SKILL)
	local start = player:getStorageValue(C.STORAGE.START)
	player:setStorageValue(C.STORAGE.SKILL, 0)
	player:setStorageValue(C.STORAGE.START, 0)
	local entry = C.SKILLS[index]
	if not entry or start <= 0 then
		return nil
	end
	local reserve = C.getReserve(player)
	local trained = math.max(0, math.min(os.time() - start, reserve))
	if trained < C.MIN_REPORT then
		return nil
	end
	setReserve(player, reserve - trained)
	if AntigasDeeds then
		AntigasDeeds.add(player, 'ironWill', trained)
		if trained >= 3600 then AntigasDeeds.add(player, 'disciplined') end
	end

	local oldLevel, oldPercent = skillState(player, entry)
	local shieldOldLevel, shieldOldPercent = skillState(player, SHIELD)
	if entry.magic then
		local mana = C.manaFor(player, trained)
		if mana > 0 then
			player:addManaSpent(mana)
		end
	else
		local tries = C.triesFor(trained)
		if tries > 0 then
			player:addSkillTries(entry.skill, tries)
			player:addSkillTries(SKILL_SHIELD, tries)
		end
	end
	local newLevel, newPercent = skillState(player, entry)
	local shieldNewLevel, shieldNewPercent = skillState(player, SHIELD)
	local logLines = {C.progressLine(entry.name, oldLevel, newLevel, oldPercent, newPercent, trained)}
	if not entry.magic then
		logLines[2] = C.progressLine(SHIELD.name, shieldOldLevel, shieldNewLevel, shieldOldPercent, shieldNewPercent, trained)
	end
	return table.concat({"R", trained, C.getReserve(player), entry.key, oldLevel, newLevel, oldPercent, newPercent,
		shieldOldLevel, shieldNewLevel, shieldOldPercent, shieldNewPercent}, "|"), logLines
end

function C.onLogin(player)
	local report, logLines = C.finishTraining(player)
	player:setStorageValue(C.STORAGE.SESSION, os.time())
	if report then
		local playerId = player:getId()
		-- The client registers its opcodes a moment after the game starts.
		addEvent(function()
			local online = Player(playerId)
			if online then
				online:sendExtendedOpcode(C.OPCODE, report)
				-- Also in the Server Log, so the progress stays there after the window closes.
				for _, line in ipairs(logLines) do
					online:sendTextMessage(MESSAGE_STATUS_DEFAULT, line)
				end
			end
		end, 1500)
	end
	return true
end

function C.onExtendedOpcode(player, opcode, buffer)
	-- "train|distance" is the longest request. A long buffer made the pattern
	-- below backtrack for seconds and froze the whole server (60 KB: 14 s).
	if opcode ~= C.OPCODE or type(buffer) ~= "string" or #buffer > 32 then
		return
	end
	local action, key = buffer:match("^(%a+)|?(%a*)$")
	if action == "train" then
		C.startTraining(player, key)
	end
end

-- ---------------------------------------------------------------- dummies

function C.isDummy(creature)
	return creature ~= nil and creature:isMonster() and C.DUMMY_NAMES[creature:getName():lower()] == true
end

-- Skill tries earned while the target is a dummy are dropped (magic level comes from mana, not from the target).
function C.blocksSkillGain(player, skill)
	return skill ~= SKILL_MAGLEVEL and C.isDummy(player:getTarget())
end

-- Every think of a dummy: report the new damage to each attacker and heal back.
function C.onDummyThink(dummy)
	local seen = C.dummyDamage[dummy:getId()]
	if not seen then
		seen = {}
		C.dummyDamage[dummy:getId()] = seen
	end
	local damageMap = dummy:getDamageMap()
	-- The engine clears the damage list when the dummy goes idle (and drops the
	-- oldest of 20 attackers): a total below the one seen means it started over.
	for attackerId in pairs(seen) do
		if not damageMap[attackerId] then
			seen[attackerId] = nil
		end
	end
	for attackerId, entry in pairs(damageMap) do
		local previous = seen[attackerId] or 0
		if entry.total < previous then
			previous = 0
		end
		local hit = entry.total - previous
		if hit > 0 then
			seen[attackerId] = entry.total
			local attacker = Creature(attackerId)
			local player = attacker and (attacker:isPlayer() and attacker or attacker:getMaster())
			if player and player:isPlayer() then
				player:sendExtendedOpcode(C.OPCODE, "D|" .. hit .. "|" .. C.getReserve(player) .. "|" .. C.MAX_RESERVE)
			end
		end
	end
	local missing = dummy:getMaxHealth() - dummy:getHealth()
	if missing > 0 then
		dummy:addHealth(missing)
	end
	return true
end
