-- Guilds (client module game_guilds, extended opcode 144).
--
-- A guild has a crest, four ranks (Leader, Officer, Soldier, Recruit), a fund
-- and a level from 1 to 40. Every Sunday at the server save the weekly upkeep
-- runs: dues come in, salaries go out and a share of the fund chosen by the
-- Leader turns into guild experience (1 gp = 1 XP). Each level opens 2 member
-- slots and every 4th level turns on one small passive bonus for all members.
-- Members of the same guild get no skull and no unjustified kill from each
-- other (src/player.cpp). The bonuses of capacity, speed, death loss and gold
-- in the loot are applied by the engine from the level of the guild object.
--
-- Client -> server: JSON {a = "open" | "list" | "found" | "apply" | ...}
-- Server -> client: JSON {a = "state" | "list" | "msg", ...}

Guilds = Guilds or {}
local G = Guilds

G.OPCODE = 144
G.MAX_LEVEL = 40
G.XP_PER_LEVEL = 100000 -- level N to N + 1 costs N x this
G.BASE_SLOTS = 10
G.SLOTS_PER_LEVEL = 2
G.FOUND_LEVEL = 20
G.FOUND_COST = 10000
G.MAX_DUES = 5000
G.MAX_SALARY = {[3] = 5000, [2] = 2000}
G.MIN_SHARE, G.MAX_SHARE = 10, 50
G.MISSED_DUES_LIMIT = 3
G.MAX_DONATION = 10000000
G.LIST_LIMIT = 60
G.LOG_LIMIT = 12
G.REGEN_SUBID = 17920
G.RANK = {RECRUIT = 1, SOLDIER = 2, OFFICER = 3, LEADER = 4}
G.RANK_NAMES = {"Recruit", "Soldier", "Officer", "Leader"}
G.KINDS = {"Guild", "Family", "Order", "Clan"}
-- Crest: shield, background, emblem, main colour, background colour, emblem colour.
G.CREST_MAX = {4, 7, 8, 8, 8, 8}
G.DEFAULT_CREST = {1, 2, 1, 1, 5, 4}
G.BONUSES = {
	{4, "Hearth", "+5% health and mana regeneration"},
	{8, "Pack mules", "+5% carrying capacity"},
	{12, "Veterans", "+2% experience from monsters"},
	{16, "Well fed", "Food lasts 10% longer"},
	{20, "Second wind", "5% less experience and skill lost on death"},
	{24, "Drill yard", "+3% skill and magic level training"},
	{28, "Quartermaster", "+3% gold in monster loot"},
	{32, "War stories", "Experience bonus grows to +4%"},
	{36, "Forced march", "+5 walking speed"},
	{40, "Legend", "Golden frame on the crest and regeneration grows to +10%"},
}
G.requests = G.requests or {}
G.remainder = G.remainder or {}
-- Last time the members heard of an application, by "guild:player".
G.notified = G.notified or {}

local RESERVED = {"gm", "god", "admin", "tutor", "antigas", "gamemaster", "staff", "cipsoft", "tibia"}

-- Database helpers -----------------------------------------------------------

local function rows(query, read)
	local list = {}
	local id = db.storeQuery(query)
	if id ~= false then
		repeat
			list[#list + 1] = read(id)
		until not result.next(id)
		result.free(id)
	end
	return list
end

local function int(id, column)
	return tonumber(result.getDataLong(id, column)) or 0
end

local function str(id, column)
	return result.getDataString(id, column)
end

-- Whole number sent by a client, or `default`. The JSON may bring a text such as
-- "nan" or "inf": tonumber() accepts both, nan passes every "a < b" check, and
-- the query that receives it fails.
local function integer(value, default)
	value = tonumber(value)
	if not value or value ~= value or value < -2147483648 or value > 2147483647 then
		return default
	end
	return math.floor(value)
end

-- Text typed by a player, in the Latin-1 of the client. As a plain string an
-- accented letter is not valid UTF-8 and the whole query fails: same solution as
-- houseListLiteral() in src/iomapserialize.cpp.
local function latin1(text)
	return "CONVERT(UNHEX('" .. text:gsub(".", function(c) return string.format("%02X", c:byte()) end) .. "') USING latin1)"
end

function G.createTables()
	db.query([[CREATE TABLE IF NOT EXISTS `guild_antigas` (
		`guild_id` int(11) NOT NULL, `kind` tinyint NOT NULL DEFAULT 1,
		`crest` varchar(24) NOT NULL DEFAULT '1,2,1,1,5,4', `motto` varchar(60) NOT NULL DEFAULT '',
		`level` tinyint unsigned NOT NULL DEFAULT 1, `xp` bigint unsigned NOT NULL DEFAULT 0,
		`fund` bigint unsigned NOT NULL DEFAULT 0, `dues` int unsigned NOT NULL DEFAULT 0,
		`share` tinyint unsigned NOT NULL DEFAULT 30, `salary_officer` int unsigned NOT NULL DEFAULT 0,
		`salary_soldier` int unsigned NOT NULL DEFAULT 0, `recruiting` tinyint NOT NULL DEFAULT 1,
		`last_week` int unsigned NOT NULL DEFAULT 0,
		PRIMARY KEY (`guild_id`),
		CONSTRAINT `guild_antigas_fk` FOREIGN KEY (`guild_id`) REFERENCES `guilds` (`id`) ON DELETE CASCADE
	) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3]])
	db.query([[CREATE TABLE IF NOT EXISTS `guild_member_antigas` (
		`player_id` int(11) NOT NULL, `guild_id` int(11) NOT NULL,
		`donated` bigint unsigned NOT NULL DEFAULT 0, `missed` tinyint unsigned NOT NULL DEFAULT 0,
		`dues_week` int unsigned NOT NULL DEFAULT 0, `salary_pending` bigint unsigned NOT NULL DEFAULT 0,
		`joined` int unsigned NOT NULL DEFAULT 0,
		PRIMARY KEY (`player_id`), KEY `guild_id` (`guild_id`),
		CONSTRAINT `guild_member_antigas_fk1` FOREIGN KEY (`player_id`) REFERENCES `players` (`id`) ON DELETE CASCADE,
		CONSTRAINT `guild_member_antigas_fk2` FOREIGN KEY (`guild_id`) REFERENCES `guilds` (`id`) ON DELETE CASCADE
	) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3]])
	db.query([[CREATE TABLE IF NOT EXISTS `guild_requests` (
		`guild_id` int(11) NOT NULL, `player_id` int(11) NOT NULL,
		`invite` tinyint NOT NULL DEFAULT 0, `created` int unsigned NOT NULL DEFAULT 0,
		PRIMARY KEY (`guild_id`, `player_id`), KEY `player_id` (`player_id`),
		CONSTRAINT `guild_requests_fk1` FOREIGN KEY (`player_id`) REFERENCES `players` (`id`) ON DELETE CASCADE,
		CONSTRAINT `guild_requests_fk2` FOREIGN KEY (`guild_id`) REFERENCES `guilds` (`id`) ON DELETE CASCADE
	) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3]])
	db.query([[CREATE TABLE IF NOT EXISTS `guild_log` (
		`id` int(11) NOT NULL AUTO_INCREMENT, `guild_id` int(11) NOT NULL,
		`at` int unsigned NOT NULL DEFAULT 0, `text` varchar(160) NOT NULL DEFAULT '',
		PRIMARY KEY (`id`), KEY `guild_id` (`guild_id`),
		CONSTRAINT `guild_log_fk` FOREIGN KEY (`guild_id`) REFERENCES `guilds` (`id`) ON DELETE CASCADE
	) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3]])
	-- Salary already paid by a guild to someone who left it before receiving: paid at the next login.
	db.query([[CREATE TABLE IF NOT EXISTS `guild_owed` (
		`player_id` int(11) NOT NULL, `amount` bigint unsigned NOT NULL DEFAULT 0,
		PRIMARY KEY (`player_id`),
		CONSTRAINT `guild_owed_fk` FOREIGN KEY (`player_id`) REFERENCES `players` (`id`) ON DELETE CASCADE
	) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3]])
end

-- Rules ----------------------------------------------------------------------

function G.slots(level)
	return G.BASE_SLOTS + G.SLOTS_PER_LEVEL * (level - 1)
end

function G.xpForLevel(level)
	return level * G.XP_PER_LEVEL
end

-- Level and the experience inside it, from the total experience of the guild.
function G.levelOf(xp)
	local level = 1
	while level < G.MAX_LEVEL and xp >= G.xpForLevel(level) do
		xp = xp - G.xpForLevel(level)
		level = level + 1
	end
	return level, level < G.MAX_LEVEL and xp or 0
end

-- Start (Sunday 06:00, server time) of the week that holds `now`.
function G.week(now)
	now = now or os.time()
	local d = os.date("*t", now)
	local start = os.time({year = d.year, month = d.month, day = d.day - (d.wday - 1), hour = 6, min = 0, sec = 0})
	if start > now then
		start = start - 7 * 86400
	end
	return start
end

local function parseCrest(text)
	local crest = {}
	for value in tostring(text):gmatch("%d+") do
		crest[#crest + 1] = tonumber(value)
	end
	for i = 1, 6 do
		local value = crest[i]
		if not value or value < 1 or value > G.CREST_MAX[i] then
			crest[i] = G.DEFAULT_CREST[i]
		end
	end
	crest[7] = nil
	return crest
end

local function gold(amount)
	local text = tostring(math.floor(amount))
	local formatted = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (formatted:gsub("^,", ""))
end

function G.log(guildId, text)
	db.query(string.format("INSERT INTO `guild_log` (`guild_id`, `at`, `text`) VALUES (%d, %d, %s)",
		guildId, os.time(), db.escapeString(text:sub(1, 160))))
	db.query(string.format("DELETE FROM `guild_log` WHERE `guild_id` = %d AND `id` <= (SELECT `id` FROM (SELECT `id` FROM `guild_log` WHERE `guild_id` = %d ORDER BY `id` DESC LIMIT 1 OFFSET 40) AS `old`)",
		guildId, guildId))
end

-- Reading --------------------------------------------------------------------

local GUILD_COLUMNS = "g.`id`, g.`name`, g.`ownerid`, g.`creationdata`, a.`kind`, a.`crest`, CAST(CONVERT(a.`motto` USING latin1) AS BINARY) AS `motto`, a.`level`, a.`xp`, a.`fund`, a.`dues`, a.`share`, a.`salary_officer`, a.`salary_soldier`, a.`recruiting`, a.`last_week`, (SELECT COUNT(*) FROM `guild_membership` m WHERE m.`guild_id` = g.`id`) AS `members`, (SELECT p.`name` FROM `players` p WHERE p.`id` = g.`ownerid`) AS `leader`"

local function readGuild(id)
	local level, inLevel = G.levelOf(int(id, "xp"))
	return {
		id = int(id, "id"), name = str(id, "name"), owner = int(id, "ownerid"), founded = int(id, "creationdata"),
		kind = int(id, "kind"), crest = parseCrest(str(id, "crest")), motto = str(id, "motto"),
		level = level, xp = inLevel, next = level < G.MAX_LEVEL and G.xpForLevel(level) or 0,
		fund = int(id, "fund"), dues = int(id, "dues"), share = int(id, "share"),
		so = int(id, "salary_officer"), ss = int(id, "salary_soldier"), rec = int(id, "recruiting") == 1,
		lastWeek = int(id, "last_week"), members = int(id, "members"), leader = str(id, "leader"),
		cap = G.slots(level), bonuses = math.floor(level / 4),
	}
end

function G.get(guildId)
	return rows("SELECT " .. GUILD_COLUMNS .. " FROM `guilds` g JOIN `guild_antigas` a ON a.`guild_id` = g.`id` WHERE g.`id` = " .. guildId, readGuild)[1]
end

-- Guild id and rank level (1 to 4) of a character, online or not.
function G.membership(guid)
	local row = rows("SELECT m.`guild_id`, r.`level` FROM `guild_membership` m JOIN `guild_ranks` r ON r.`id` = m.`rank_id` JOIN `guild_antigas` a ON a.`guild_id` = m.`guild_id` WHERE m.`player_id` = " .. guid,
		function(id) return {guild = int(id, "guild_id"), rank = int(id, "level")} end)[1]
	if row then
		return row.guild, row.rank
	end
	return nil, 0
end

local function onlineByGuid(guid)
	for _, player in ipairs(Game.getPlayers()) do
		if player:getGuid() == guid then
			return player
		end
	end
	return nil
end

local COMPASS = {"East", "South-east", "South", "South-west", "West", "North-west", "North", "North-east"}

-- City or surrounding area of a position, never the exact spot.
function G.region(position)
	local best, bestDistance
	for _, town in ipairs(Game.getTowns()) do
		local temple = town:getTemplePosition()
		local distance = math.max(math.abs(temple.x - position.x), math.abs(temple.y - position.y))
		if not bestDistance or distance < bestDistance then
			best, bestDistance = town, distance
		end
	end
	if not best then
		return "Unknown"
	end
	if bestDistance <= 60 or best:getName() == "Rookgaard" then
		return best:getName()
	end
	local temple = best:getTemplePosition()
	local angle = math.atan2(position.y - temple.y, position.x - temple.x)
	local index = math.floor(angle / (math.pi / 4) + 0.5) % 8 + 1
	return COMPASS[index] .. " of " .. best:getName()
end

local function ago(seconds)
	if seconds < 3600 then
		return math.max(1, math.floor(seconds / 60)) .. " min ago"
	elseif seconds < 86400 then
		return math.floor(seconds / 3600) .. " h ago"
	end
	local days = math.floor(seconds / 86400)
	return days .. (days == 1 and " day ago" or " days ago")
end

function G.members(guildId)
	local now = os.time()
	local list = rows("SELECT p.`id`, p.`name`, p.`level`, p.`vocation`, p.`lastlogin`, r.`level` AS `rank`, COALESCE(x.`donated`, 0) AS `donated`, COALESCE(x.`missed`, 0) AS `missed` FROM `guild_membership` m JOIN `players` p ON p.`id` = m.`player_id` JOIN `guild_ranks` r ON r.`id` = m.`rank_id` LEFT JOIN `guild_member_antigas` x ON x.`player_id` = m.`player_id` WHERE m.`guild_id` = " .. guildId .. " ORDER BY r.`level` DESC, p.`level` DESC, p.`name` ASC LIMIT 120",
		function(id)
			local vocation = Vocation(int(id, "vocation"))
			return {id = int(id, "id"), name = str(id, "name"), level = int(id, "level"),
				voc = vocation and vocation:getName() or "", rank = int(id, "rank"),
				donated = int(id, "donated"), missed = int(id, "missed"), seen = int(id, "lastlogin")}
		end)
	-- One pass over the players online, not one per member: a full guild with
	-- hundreds of players online took milliseconds for every open of the window.
	local online = {}
	for _, player in ipairs(Game.getPlayers()) do
		online[player:getGuid()] = player
	end
	for _, member in ipairs(list) do
		local player = online[member.id]
		if player and not player:isInGhostMode() then
			member.on = true
			member.level = player:getLevel()
			member.region = G.region(player:getPosition())
		else
			member.region = member.seen > 0 and ("offline, " .. ago(now - member.seen)) or "offline"
		end
		member.seen = nil
	end
	return list
end

local function send(player, data)
	player:sendExtendedOpcode(G.OPCODE, json.encode(data))
end

local function message(player, ok, text)
	send(player, {a = "msg", ok = ok, text = text})
end

function G.sendState(player)
	local guildId, rank = G.membership(player:getGuid())
	local state = {a = "state", rank = rank, kinds = G.KINDS, bonuses = G.BONUSES,
		found = {level = G.FOUND_LEVEL, cost = G.FOUND_COST}, maxLevel = G.MAX_LEVEL}
	if guildId then
		local guild = G.get(guildId)
		state.guild = guild
		state.members = G.members(guildId)
		state.week = G.week() + 7 * 86400 - os.time()
		state.log = rows("SELECT `at`, `text` FROM `guild_log` WHERE `guild_id` = " .. guildId .. " ORDER BY `id` DESC LIMIT " .. G.LOG_LIMIT,
			function(id) return {os.date("%a", int(id, "at")), str(id, "text")} end)
		if rank >= G.RANK.OFFICER then
			state.applications = rows("SELECT p.`id`, p.`name`, p.`level`, p.`vocation` FROM `guild_requests` q JOIN `players` p ON p.`id` = q.`player_id` WHERE q.`guild_id` = " .. guildId .. " AND q.`invite` = 0 ORDER BY q.`created` LIMIT 30",
				function(id)
					local vocation = Vocation(int(id, "vocation"))
					return {id = int(id, "id"), name = str(id, "name"), level = int(id, "level"), voc = vocation and vocation:getName() or ""}
				end)
		end
	end
	send(player, state)
end

function G.sendList(player, query)
	local where = ""
	query = type(query) == "string" and query:gsub("[^%a%s']", ""):sub(1, 24) or ""
	if query ~= "" then
		local like = db.escapeString("%" .. query .. "%")
		where = " WHERE g.`name` LIKE " .. like .. " OR g.`ownerid` IN (SELECT `id` FROM `players` WHERE `name` LIKE " .. like .. ")"
	end
	local guilds = rows("SELECT " .. GUILD_COLUMNS .. " FROM `guilds` g JOIN `guild_antigas` a ON a.`guild_id` = g.`id`" .. where .. " ORDER BY a.`xp` DESC, g.`id` ASC LIMIT " .. G.LIST_LIMIT, readGuild)
	local mine = {}
	for _, row in ipairs(rows("SELECT `guild_id`, `invite` FROM `guild_requests` WHERE `player_id` = " .. player:getGuid(),
		function(id) return {int(id, "guild_id"), int(id, "invite")} end)) do
		mine[row[1]] = row[2] == 1 and "invited" or "applied"
	end
	local list = {}
	for _, guild in ipairs(guilds) do
		list[#list + 1] = {id = guild.id, name = guild.name, kind = guild.kind, crest = guild.crest, motto = guild.motto,
			level = guild.level, members = guild.members, cap = guild.cap, leader = guild.leader, rec = guild.rec,
			dues = guild.dues, founded = os.date("%d %b", guild.founded), bonuses = guild.bonuses, mine = mine[guild.id]}
	end
	send(player, {a = "list", guilds = list})
end

-- Engine objects ---------------------------------------------------------------

local function guildObject(guildId, level)
	local guild = Game.loadGuild(guildId)
	if guild and level then
		guild:setLevel(level)
	end
	return guild
end

-- Regeneration bonus: one point every few seconds, worth 5% (10% at level 40)
-- of what the vocation regenerates with food.
function G.applyBonuses(player)
	player:removeCondition(CONDITION_REGENERATION, CONDITIONID_COMBAT, G.REGEN_SUBID)
	local guild = player:getGuild()
	local level = guild and guild:getLevel() or 0
	if level < 4 then
		return
	end
	local percent = level >= G.MAX_LEVEL and 10 or 5
	local vocation = player:getVocation()
	local function ticks(amount, seconds)
		if not amount or amount <= 0 or not seconds or seconds <= 0 then
			return 86400000, 0
		end
		return math.max(1000, math.floor(seconds * 1000 * 100 / (amount * percent))), 1
	end
	local healthTicks, healthGain = ticks(vocation:getHealthGainAmount(), vocation:getHealthGainTicks())
	local manaTicks, manaGain = ticks(vocation:getManaGainAmount(), vocation:getManaGainTicks())
	local regen = Condition(CONDITION_REGENERATION, CONDITIONID_COMBAT)
	regen:setParameter(CONDITION_PARAM_SUBID, G.REGEN_SUBID)
	regen:setParameter(CONDITION_PARAM_TICKS, -1)
	regen:setParameter(CONDITION_PARAM_HEALTHGAIN, healthGain)
	regen:setParameter(CONDITION_PARAM_HEALTHTICKS, healthTicks)
	regen:setParameter(CONDITION_PARAM_MANAGAIN, manaGain)
	regen:setParameter(CONDITION_PARAM_MANATICKS, manaTicks)
	player:addCondition(regen)
end

local function guildLevel(player)
	local guild = player:getGuild()
	return guild and guild:getLevel() or 0
end

-- Extra share of a gain, with the fraction carried to the next gain.
local function extra(player, key, value, perMille)
	local store = G.remainder[player:getGuid()]
	if not store then
		store = {}
		G.remainder[player:getGuid()] = store
	end
	local total = value * perMille + (store[key] or 0)
	store[key] = total % 1000
	return math.floor(total / 1000)
end

function G.experienceBonus(player, exp)
	local level = guildLevel(player)
	if level < 12 or exp <= 0 then
		return 0
	end
	return extra(player, "exp", exp, level >= 32 and 40 or 20)
end

function G.skillBonus(player, skill, tries)
	if guildLevel(player) < 24 or tries <= 0 then
		return 0
	end
	return extra(player, "skill" .. skill, tries, 30)
end

function G.foodSeconds(player, seconds)
	if guildLevel(player) >= 16 then
		return math.floor(seconds * 1.1)
	end
	return seconds
end

local function refreshOnline(guildId, level)
	local guild = guildObject(guildId, level)
	if not guild then
		return
	end
	for _, member in ipairs(guild:getMembersOnline()) do
		G.applyBonuses(member)
	end
end

local function tellGuild(guildId, text)
	local guild = Game.loadGuild(guildId)
	if not guild then
		return
	end
	for _, member in ipairs(guild:getMembersOnline()) do
		member:sendTextMessage(MESSAGE_EVENT_ADVANCE, text)
	end
end

-- Gold ---------------------------------------------------------------------------

local COINS = {[3031] = 1, [3035] = 100, [3043] = 10000}

local function depotCoins(player)
	local town = Economy.depotTown(player)
	local depot = town and player:getDepotChest(town:getId(), true)
	local list, total = {}, 0
	if not depot then
		return list, total, nil
	end
	local todo, index = {depot}, 1
	while todo[index] and index <= 300 do
		local container = todo[index]
		index = index + 1
		for i = 0, container:getSize() - 1 do
			local item = container:getItem(i)
			if item then
				local worth = COINS[item:getId()]
				if worth then
					list[#list + 1] = item
					total = total + worth * item:getCount()
				elseif item:isContainer() then
					todo[#todo + 1] = item
				end
			end
		end
	end
	return list, total, town
end

-- Takes `amount` gold from the coins carried, then from the depot of the home
-- town. All or nothing.
local function charge(player, amount)
	if amount <= 0 then
		return true
	end
	local carried = player:getMoney()
	if carried >= amount then
		return player:removeMoney(amount)
	end
	local coins, inDepot, town = depotCoins(player)
	if carried + inDepot < amount then
		return false
	end
	if carried > 0 and not player:removeMoney(carried) then
		return false
	end
	local left = amount - carried
	table.sort(coins, function(a, b) return COINS[a:getId()] < COINS[b:getId()] end)
	local removed = 0
	for _, item in ipairs(coins) do
		if removed >= left then
			break
		end
		local worth = COINS[item:getId()]
		local need = math.min(item:getCount(), math.ceil((left - removed) / worth))
		removed = removed + need * worth
		item:remove(need)
	end
	if removed > left then
		Economy.goldToDepot(player, removed - left, town:getId())
	end
	return true
end

-- Dues of the running week and salary waiting for a member that is online.
function G.settleMember(player, guild)
	local guid = player:getGuid()
	local row = rows("SELECT `dues_week`, `missed`, `salary_pending` FROM `guild_member_antigas` WHERE `player_id` = " .. guid,
		function(id) return {week = int(id, "dues_week"), missed = int(id, "missed"), pending = int(id, "salary_pending")} end)[1]
	if not row then
		return
	end
	local week = guild.lastWeek
	if row.week < week then
		if guild.dues <= 0 then
			db.query("UPDATE `guild_member_antigas` SET `dues_week` = " .. week .. " WHERE `player_id` = " .. guid)
		elseif charge(player, guild.dues) then
			db.query(string.format("UPDATE `guild_member_antigas` SET `dues_week` = %d, `missed` = 0, `donated` = `donated` + %d WHERE `player_id` = %d", week, guild.dues, guid))
			db.query(string.format("UPDATE `guild_antigas` SET `fund` = `fund` + %d WHERE `guild_id` = %d", guild.dues, guild.id))
			player:save()
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("You paid %s gold of weekly dues to %s.", gold(guild.dues), guild.name))
		else
			local missed = row.missed + 1
			db.query(string.format("UPDATE `guild_member_antigas` SET `dues_week` = %d, `missed` = %d WHERE `player_id` = %d", week, missed, guid))
			local _, rank = G.membership(guid)
			if missed >= G.MISSED_DUES_LIMIT and rank > G.RANK.RECRUIT and rank < G.RANK.LEADER then
				G.setRank(guild.id, guid, G.RANK.RECRUIT)
				db.query("UPDATE `guild_member_antigas` SET `missed` = 0 WHERE `player_id` = " .. guid)
				G.log(guild.id, player:getName() .. " missed the dues three times and is a Recruit again")
				player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("You missed the dues of %s three times and are a Recruit again.", guild.name))
			else
				player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("You could not pay the %s gold of weekly dues of %s (%d of %d misses).", gold(guild.dues), guild.name, missed, G.MISSED_DUES_LIMIT))
			end
		end
	end
	if row.pending > 0 then
		local town = Economy.depotTown(player)
		local placed = town and Economy.goldToDepot(player, row.pending, town:getId()) or 0
		if placed > 0 then
			db.query(string.format("UPDATE `guild_member_antigas` SET `salary_pending` = `salary_pending` - %d WHERE `player_id` = %d", placed, guid))
			player:save()
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Your guild salary of %s gold is in your depot in %s.", gold(placed), town:getName()))
		end
	end
end

-- Weekly upkeep --------------------------------------------------------------------

function G.upkeep(guild, week)
	db.query(string.format("UPDATE `guild_antigas` SET `last_week` = %d WHERE `guild_id` = %d", week, guild.id))
	guild.lastWeek = week
	-- Members online pay now; the others when they next log in.
	local object = Game.loadGuild(guild.id)
	local online = object and object:getMembersOnline() or {}
	for _, member in ipairs(online) do
		G.settleMember(member, guild)
	end
	guild = G.get(guild.id)
	local counts = {0, 0, 0, 0}
	for _, row in ipairs(rows("SELECT r.`level`, COUNT(*) AS `n` FROM `guild_membership` m JOIN `guild_ranks` r ON r.`id` = m.`rank_id` WHERE m.`guild_id` = " .. guild.id .. " GROUP BY r.`level`",
		function(id) return {int(id, "level"), int(id, "n")} end)) do
		counts[row[1]] = row[2]
	end
	local salaries = guild.so * counts[3] + guild.ss * counts[2]
	local paid, officer, soldier = 0, guild.so, guild.ss
	if salaries > 0 then
		if guild.fund < salaries then
			-- Not enough for everyone: the same cut for all and no experience this week.
			officer = math.floor(guild.so * guild.fund / salaries)
			soldier = math.floor(guild.ss * guild.fund / salaries)
		end
		paid = officer * counts[3] + soldier * counts[2]
		for rank, amount in pairs({[3] = officer, [2] = soldier}) do
			if amount > 0 then
				db.query(string.format("UPDATE `guild_member_antigas` x JOIN `guild_membership` m ON m.`player_id` = x.`player_id` JOIN `guild_ranks` r ON r.`id` = m.`rank_id` SET x.`salary_pending` = x.`salary_pending` + %d WHERE m.`guild_id` = %d AND r.`level` = %d", amount, guild.id, rank))
			end
		end
	end
	local fund = guild.fund - paid
	local bought = 0
	if guild.fund >= salaries and guild.level < G.MAX_LEVEL then
		bought = math.floor(fund * guild.share / 100)
	end
	fund = fund - bought
	local total = rows("SELECT `xp` FROM `guild_antigas` WHERE `guild_id` = " .. guild.id, function(id) return int(id, "xp") end)[1] or 0
	local newLevel = G.levelOf(total + bought)
	db.query(string.format("UPDATE `guild_antigas` SET `fund` = %d, `xp` = `xp` + %d, `level` = %d WHERE `guild_id` = %d", fund, bought, newLevel, guild.id))
	G.log(guild.id, string.format("Upkeep: %s gp in salaries, %s gp turned into XP", gold(paid), gold(bought)))
	if newLevel > guild.level then
		G.log(guild.id, string.format("The guild reached level %d, %d new member slots", newLevel, (newLevel - guild.level) * G.SLOTS_PER_LEVEL))
		tellGuild(guild.id, string.format("%s reached guild level %d!", guild.name, newLevel))
		for _, bonus in ipairs(G.BONUSES) do
			if bonus[1] > guild.level and bonus[1] <= newLevel then
				tellGuild(guild.id, string.format("New guild bonus, %s: %s.", bonus[2], bonus[3]:lower()))
			end
		end
	end
	refreshOnline(guild.id, newLevel)
	guild = G.get(guild.id)
	for _, member in ipairs(online) do
		G.settleMember(member, guild)
	end
end

function G.checkUpkeep()
	local week = G.week()
	for _, guildId in ipairs(rows("SELECT `guild_id` FROM `guild_antigas` WHERE `last_week` < " .. (week - 3 * 86400),
		function(id) return int(id, "guild_id") end)) do
		local guild = G.get(guildId)
		if guild then
			G.upkeep(guild, week)
		end
	end
end

function G.startup()
	G.createTables()
	db.query("DELETE x FROM `guild_member_antigas` x LEFT JOIN `guild_membership` m ON m.`player_id` = x.`player_id` AND m.`guild_id` = x.`guild_id` WHERE m.`player_id` IS NULL")
	local count = 0
	for _, row in ipairs(rows("SELECT `guild_id`, `xp` FROM `guild_antigas`", function(id) return {int(id, "guild_id"), int(id, "xp")} end)) do
		if guildObject(row[1], (G.levelOf(row[2]))) then
			count = count + 1
		end
	end
	print(string.format(">> Guilds loaded: %d", count))
	G.checkUpkeep()
end

-- Membership changes ---------------------------------------------------------------

local function rankId(guildId, level)
	return rows(string.format("SELECT `id` FROM `guild_ranks` WHERE `guild_id` = %d AND `level` = %d", guildId, level),
		function(id) return int(id, "id") end)[1]
end

function G.setRank(guildId, guid, level)
	local id = rankId(guildId, level)
	if not id then
		return false
	end
	db.query(string.format("UPDATE `guild_membership` SET `rank_id` = %d WHERE `player_id` = %d AND `guild_id` = %d", id, guid, guildId))
	local player = onlineByGuid(guid)
	if player and player:getGuild() then
		player:setGuildLevel(level)
	end
	return true
end

local function addMember(guild, guid, level)
	local id = rankId(guild.id, level)
	if not id then
		return false
	end
	db.query(string.format("INSERT INTO `guild_membership` (`player_id`, `guild_id`, `rank_id`) VALUES (%d, %d, %d)", guid, guild.id, id))
	db.query(string.format("INSERT INTO `guild_member_antigas` (`player_id`, `guild_id`, `dues_week`, `joined`) VALUES (%d, %d, %d, %d) ON DUPLICATE KEY UPDATE `guild_id` = VALUES(`guild_id`), `donated` = 0, `missed` = 0, `dues_week` = VALUES(`dues_week`), `salary_pending` = 0, `joined` = VALUES(`joined`)",
		guid, guild.id, math.max(guild.lastWeek, G.week()), os.time()))
	db.query("DELETE FROM `guild_requests` WHERE `player_id` = " .. guid)
	local player = onlineByGuid(guid)
	if player then
		local object = guildObject(guild.id, guild.level)
		if object then
			player:setGuild(object)
			player:setGuildLevel(level)
			G.applyBonuses(player)
		end
	end
	return true
end

-- A salary that already left the fund stays with the member who leaves the guild:
-- it goes to the depot now, or waits in `guild_owed` for the next login.
local function releasePending(guid)
	local pending = rows("SELECT `salary_pending` FROM `guild_member_antigas` WHERE `player_id` = " .. guid,
		function(id) return int(id, "salary_pending") end)[1] or 0
	if pending <= 0 then
		return
	end
	db.query("UPDATE `guild_member_antigas` SET `salary_pending` = 0 WHERE `player_id` = " .. guid)
	local player = onlineByGuid(guid)
	local town = player and Economy.depotTown(player)
	local placed = town and Economy.goldToDepot(player, pending, town:getId()) or 0
	if placed > 0 then
		player:save()
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Your guild salary of %s gold is in your depot in %s.", gold(placed), town:getName()))
	end
	if pending > placed then
		db.query(string.format("INSERT INTO `guild_owed` (`player_id`, `amount`) VALUES (%d, %d) ON DUPLICATE KEY UPDATE `amount` = `amount` + VALUES(`amount`)", guid, pending - placed))
	end
end

-- Pays at login what `releasePending` could not deliver.
local function payOwed(player)
	local guid = player:getGuid()
	local owed = rows("SELECT `amount` FROM `guild_owed` WHERE `player_id` = " .. guid, function(id) return int(id, "amount") end)[1] or 0
	if owed <= 0 then
		return
	end
	local town = Economy.depotTown(player)
	local placed = town and Economy.goldToDepot(player, owed, town:getId()) or 0
	if placed <= 0 then
		return
	end
	if placed >= owed then
		db.query("DELETE FROM `guild_owed` WHERE `player_id` = " .. guid)
	else
		db.query(string.format("UPDATE `guild_owed` SET `amount` = `amount` - %d WHERE `player_id` = %d", placed, guid))
	end
	player:save()
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("The %s gold of salary your former guild owed you is in your depot in %s.", gold(placed), town:getName()))
end

local function removeMember(guildId, guid)
	releasePending(guid)
	db.query(string.format("DELETE FROM `guild_membership` WHERE `player_id` = %d AND `guild_id` = %d", guid, guildId))
	db.query("DELETE FROM `guild_member_antigas` WHERE `player_id` = " .. guid)
	local player = onlineByGuid(guid)
	if player then
		player:setGuild(nil)
		G.applyBonuses(player)
	end
	return player
end

local function inProtectionZone(player)
	local tile = Tile(player:getPosition())
	return tile ~= nil and tile:hasFlag(TILESTATE_PROTECTIONZONE)
end

local function validName(name)
	if type(name) ~= "string" then
		return nil
	end
	name = name:gsub("^%s+", ""):gsub("%s+$", "")
	if #name < 3 or #name > 24 or name:find("[^%a ']") or name:find("  ") or not name:find("^%a") then
		return nil
	end
	local lower = " " .. name:lower() .. " "
	for _, word in ipairs(RESERVED) do
		if lower:find("%f[%a]" .. word .. "%f[%A]") then
			return nil, "This name is reserved. Pick another one."
		end
	end
	return name
end

local function nameTaken(name, exceptId)
	return #rows("SELECT `id` FROM `guilds` WHERE `name` = " .. db.escapeString(name) .. " AND `id` <> " .. (exceptId or 0),
		function(id) return int(id, "id") end) > 0
end

-- Requests of the client -------------------------------------------------------------

local actions = {}
local NOT_SAVED = "The guild could not be saved. Please try again later."

function actions.open(player)
	G.sendState(player)
end

function actions.list(player, request)
	G.sendList(player, request.q)
end

function actions.found(player, request)
	if G.membership(player:getGuid()) then
		return false, "Leave your guild first."
	end
	local name, reserved = validName(request.name)
	if not name then
		return false, reserved or "Use 3 to 24 letters and single spaces for the name."
	end
	if nameTaken(name) then
		return false, "There is already a guild with this name."
	end
	if player:getLevel() < G.FOUND_LEVEL then
		return false, string.format("You need level %d to found a guild.", G.FOUND_LEVEL)
	end
	if not inProtectionZone(player) then
		return false, "Found a guild inside a protection zone."
	end
	if player:getMoney() < G.FOUND_COST or not player:removeMoney(G.FOUND_COST) then
		return false, string.format("Founding a guild costs %s gold, carried in coins.", gold(G.FOUND_COST))
	end
	local guid = player:getGuid()
	local kind = integer(request.kind, 1)
	if kind < 1 or kind > #G.KINDS then
		kind = 1
	end
	local function refund()
		player:addMoney(G.FOUND_COST)
		return false, "The guild could not be created. Your gold was returned."
	end
	if not db.query(string.format("INSERT INTO `guilds` (`name`, `ownerid`, `creationdata`, `description`) VALUES (%s, %d, %d, '')", db.escapeString(name), guid, os.time())) then
		return refund()
	end
	local guildId = rows("SELECT `id` FROM `guilds` WHERE `ownerid` = " .. guid, function(id) return int(id, "id") end)[1]
	db.query("DELETE FROM `guild_ranks` WHERE `guild_id` = " .. guildId)
	for level, rankName in ipairs(G.RANK_NAMES) do
		db.query(string.format("INSERT INTO `guild_ranks` (`guild_id`, `name`, `level`) VALUES (%d, %s, %d)", guildId, db.escapeString(rankName), level))
	end
	db.query(string.format("INSERT INTO `guild_antigas` (`guild_id`, `kind`, `last_week`) VALUES (%d, %d, %d)", guildId, kind, G.week()))
	local guild = G.get(guildId)
	if not guild or not addMember(guild, guid, G.RANK.LEADER) then
		-- Half a guild would keep the name and stop this character from founding another.
		db.query("DELETE FROM `guilds` WHERE `id` = " .. guildId)
		return refund()
	end
	player:save()
	G.log(guildId, player:getName() .. " founded the guild")
	return true, name .. " was founded."
end

local function myGuild(player, minimumRank)
	local guildId, rank = G.membership(player:getGuid())
	if not guildId then
		return nil, 0, "You are not in a guild."
	end
	if rank < (minimumRank or 1) then
		return nil, rank, "Your rank cannot do this."
	end
	return G.get(guildId), rank
end

function actions.apply(player, request)
	if G.membership(player:getGuid()) then
		return false, "Leave your guild first."
	end
	local guild = G.get(integer(request.id, 0))
	if not guild then
		return false, "This guild no longer exists."
	end
	local guid = player:getGuid()
	local pending = rows(string.format("SELECT `invite` FROM `guild_requests` WHERE `guild_id` = %d AND `player_id` = %d", guild.id, guid),
		function(id) return int(id, "invite") end)[1]
	if pending == 1 then
		-- Invited: applying accepts the invitation.
		if guild.members >= guild.cap then
			return false, "This guild has no free slot."
		end
		addMember(guild, guid, G.RANK.RECRUIT)
		G.log(guild.id, player:getName() .. " joined as Recruit")
		tellGuild(guild.id, player:getName() .. " joined the guild.")
		return true, "You joined " .. guild.name .. "."
	elseif pending == 0 then
		db.query(string.format("DELETE FROM `guild_requests` WHERE `guild_id` = %d AND `player_id` = %d", guild.id, guid))
		return true, "Application withdrawn."
	end
	if not guild.rec then
		return false, "This guild is not recruiting."
	end
	if #rows("SELECT `guild_id` FROM `guild_requests` WHERE `invite` = 0 AND `player_id` = " .. guid, function(id) return 1 end) >= 5 then
		return false, "You have too many applications open."
	end
	db.query(string.format("INSERT INTO `guild_requests` (`guild_id`, `player_id`, `invite`, `created`) VALUES (%d, %d, 0, %d)", guild.id, guid, os.time()))
	-- Applying and withdrawing over and over must not flood the members.
	local key = guild.id .. ":" .. guid
	if (G.notified[key] or 0) + 300 <= os.time() then
		G.notified[key] = os.time()
		tellGuild(guild.id, player:getName() .. " applied to join the guild.")
	end
	return true, "Application sent to " .. guild.name .. "."
end

function actions.answer(player, request)
	local guild, _, problem = myGuild(player, G.RANK.OFFICER)
	if not guild then
		return false, problem
	end
	local guid = integer(request.id, 0)
	local name = rows(string.format("SELECT p.`name` FROM `guild_requests` q JOIN `players` p ON p.`id` = q.`player_id` WHERE q.`guild_id` = %d AND q.`player_id` = %d AND q.`invite` = 0", guild.id, guid),
		function(id) return str(id, "name") end)[1]
	if not name then
		return false, "This application is gone."
	end
	if request.ok ~= true then
		db.query(string.format("DELETE FROM `guild_requests` WHERE `guild_id` = %d AND `player_id` = %d", guild.id, guid))
		return true, "Application of " .. name .. " refused."
	end
	if guild.members >= guild.cap then
		return false, "The guild has no free slot."
	end
	if G.membership(guid) then
		db.query(string.format("DELETE FROM `guild_requests` WHERE `guild_id` = %d AND `player_id` = %d", guild.id, guid))
		return false, name .. " already joined another guild."
	end
	addMember(guild, guid, G.RANK.RECRUIT)
	G.log(guild.id, name .. " joined as Recruit")
	tellGuild(guild.id, name .. " joined the guild.")
	return true, name .. " is now a Recruit."
end

function actions.invite(player, request)
	local guild, _, problem = myGuild(player, G.RANK.OFFICER)
	if not guild then
		return false, problem
	end
	if type(request.name) ~= "string" or #request.name > 30 then
		return false, "Type the name of the character."
	end
	local target = rows("SELECT `id`, `name` FROM `players` WHERE `deleted` = 0 AND `name` = " .. db.escapeString(request.name),
		function(id) return {id = int(id, "id"), name = str(id, "name")} end)[1]
	if not target then
		return false, "There is no character with this name."
	end
	if G.membership(target.id) then
		return false, target.name .. " is already in a guild."
	end
	if #rows(string.format("SELECT `player_id` FROM `guild_requests` WHERE `guild_id` = %d AND `player_id` = %d AND `invite` = 1", guild.id, target.id),
		function(id) return 1 end) > 0 then
		return false, target.name .. " was already invited."
	end
	db.query(string.format("INSERT INTO `guild_requests` (`guild_id`, `player_id`, `invite`, `created`) VALUES (%d, %d, 1, %d) ON DUPLICATE KEY UPDATE `invite` = 1", guild.id, target.id, os.time()))
	local online = onlineByGuid(target.id)
	if online then
		online:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("%s invited you to %s. Open the Guilds window to accept.", player:getName(), guild.name))
	end
	return true, target.name .. " was invited."
end

local function targetMember(guild, request)
	local guid = integer(request.id, 0)
	local row = rows(string.format("SELECT p.`name`, r.`level` FROM `guild_membership` m JOIN `players` p ON p.`id` = m.`player_id` JOIN `guild_ranks` r ON r.`id` = m.`rank_id` WHERE m.`guild_id` = %d AND m.`player_id` = %d", guild.id, guid),
		function(id) return {name = str(id, "name"), rank = int(id, "level")} end)[1]
	if not row then
		return nil
	end
	return guid, row.name, row.rank
end

function actions.rank(player, request)
	local guild, rank, problem = myGuild(player, G.RANK.OFFICER)
	if not guild then
		return false, problem
	end
	local guid, name, current = targetMember(guild, request)
	local to = integer(request.to, 0)
	if not guid or guid == player:getGuid() or to < G.RANK.RECRUIT or to > G.RANK.OFFICER or to == current then
		return false, "This change is not possible."
	end
	-- Officers only move members between Recruit and Soldier.
	if current >= rank or to >= rank then
		return false, "Your rank cannot do this."
	end
	G.setRank(guild.id, guid, to)
	G.log(guild.id, string.format("%s was %s to %s", name, to > current and "promoted" or "demoted", G.RANK_NAMES[to]))
	local online = onlineByGuid(guid)
	if online then
		online:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("You are now %s of %s.", G.RANK_NAMES[to], guild.name))
	end
	return true, name .. " is now " .. G.RANK_NAMES[to] .. "."
end

function actions.kick(player, request)
	local guild, rank, problem = myGuild(player, G.RANK.OFFICER)
	if not guild then
		return false, problem
	end
	local guid, name, current = targetMember(guild, request)
	if not guid or guid == player:getGuid() or current >= rank then
		return false, "Your rank cannot do this."
	end
	local online = removeMember(guild.id, guid)
	G.log(guild.id, name .. " was removed from the guild")
	if online then
		online:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You were removed from " .. guild.name .. ".")
	end
	return true, name .. " was removed."
end

function actions.leave(player)
	local guild, rank, problem = myGuild(player)
	if not guild then
		return false, problem
	end
	if rank == G.RANK.LEADER then
		if guild.members > 1 then
			return false, "Pass the leadership to an Officer before leaving."
		end
		-- The last member leaves: the guild ends and the fund goes to the Leader's depot.
		local town = Economy.depotTown(player)
		if guild.fund > 0 and not town then
			return false, "You need a home town with a depot to receive the guild fund."
		end
		releasePending(player:getGuid())
		if not db.query("DELETE FROM `guilds` WHERE `id` = " .. guild.id) then
			return false, NOT_SAVED
		end
		if guild.fund > 0 then
			Economy.goldToDepot(player, guild.fund, town:getId())
			player:save()
		end
		player:setGuild(nil)
		G.applyBonuses(player)
		if CharManage and CharManage.replaceInHouseLists then
			CharManage.replaceInHouseLists("@" .. guild.name, nil)
		end
		return true, guild.fund > 0 and string.format("%s was disbanded. The %s gold of the fund is in your depot in %s.", guild.name, gold(guild.fund), town:getName())
			or guild.name .. " was disbanded."
	end
	removeMember(guild.id, player:getGuid())
	G.log(guild.id, player:getName() .. " left the guild")
	return true, "You left " .. guild.name .. "."
end

function actions.leader(player, request)
	local guild, _, problem = myGuild(player, G.RANK.LEADER)
	if not guild then
		return false, problem
	end
	local guid, name, current = targetMember(guild, request)
	if not guid or current ~= G.RANK.OFFICER then
		return false, "The leadership can only go to an Officer."
	end
	db.query(string.format("UPDATE `guilds` SET `ownerid` = %d WHERE `id` = %d", guid, guild.id))
	G.setRank(guild.id, guid, G.RANK.LEADER)
	G.setRank(guild.id, player:getGuid(), G.RANK.OFFICER)
	G.log(guild.id, name .. " is the new Leader")
	tellGuild(guild.id, name .. " is the new Leader of " .. guild.name .. ".")
	return true, name .. " is the new Leader."
end

function actions.crest(player, request)
	local guild, _, problem = myGuild(player, G.RANK.LEADER)
	if not guild then
		return false, problem
	end
	local crest = {}
	for i = 1, 6 do
		local value = type(request.c) == "table" and integer(request.c[i], 0) or 0
		crest[i] = (value >= 1 and value <= G.CREST_MAX[i]) and value or guild.crest[i]
	end
	local kind = integer(request.kind, guild.kind)
	if kind < 1 or kind > #G.KINDS then
		kind = guild.kind
	end
	local motto = type(request.motto) == "string" and request.motto:gsub("[%c\"\\]", ""):sub(1, 60) or guild.motto
	local name = guild.name
	if type(request.name) == "string" and request.name ~= guild.name then
		local reserved
		name, reserved = validName(request.name)
		if not name then
			return false, reserved or "Use 3 to 24 letters and single spaces for the name."
		end
		if nameTaken(name, guild.id) then
			return false, "There is already a guild with this name."
		end
	end
	if not db.query(string.format("UPDATE `guild_antigas` SET `crest` = '%s', `kind` = %d, `motto` = %s, `recruiting` = %d WHERE `guild_id` = %d",
			table.concat(crest, ","), kind, latin1(motto), request.rec == false and 0 or 1, guild.id)) then
		return false, NOT_SAVED
	end
	if name ~= guild.name then
		db.query(string.format("UPDATE `guilds` SET `name` = %s WHERE `id` = %d", db.escapeString(name), guild.id))
		if CharManage and CharManage.replaceInHouseLists then
			CharManage.replaceInHouseLists("@" .. guild.name, "@" .. name)
		end
		G.log(guild.id, "The guild is now called " .. name)
	end
	return true, name ~= guild.name and "Saved. The new name shows on characters after the next server save." or "Saved."
end

function actions.settings(player, request)
	local guild, _, problem = myGuild(player, G.RANK.LEADER)
	if not guild then
		return false, problem
	end
	local function clamp(value, low, high, step, current)
		value = integer(value)
		if not value then
			return current
		end
		value = math.floor(value / step + 0.5) * step
		return math.max(low, math.min(high, value))
	end
	local dues = clamp(request.dues, 0, G.MAX_DUES, 50, guild.dues)
	local share = clamp(request.share, G.MIN_SHARE, G.MAX_SHARE, 5, guild.share)
	local officer = clamp(request.so, 0, G.MAX_SALARY[3], 50, guild.so)
	local soldier = clamp(request.ss, 0, G.MAX_SALARY[2], 50, guild.ss)
	if not db.query(string.format("UPDATE `guild_antigas` SET `dues` = %d, `share` = %d, `salary_officer` = %d, `salary_soldier` = %d WHERE `guild_id` = %d",
			dues, share, officer, soldier, guild.id)) then
		return false, NOT_SAVED
	end
	if dues ~= guild.dues or share ~= guild.share or officer ~= guild.so or soldier ~= guild.ss then
		G.log(guild.id, string.format("New rules: dues %s gp, %d%% to XP, Officer %s gp, Soldier %s gp", gold(dues), share, gold(officer), gold(soldier)))
	end
	return true, "Saved. The new values count from the next Sunday save."
end

function actions.donate(player, request)
	local guild, _, problem = myGuild(player)
	if not guild then
		return false, problem
	end
	local amount = integer(request.gold, 0)
	if amount < 1 or amount > G.MAX_DONATION then
		return false, "Type how much gold to donate."
	end
	if not inProtectionZone(player) then
		return false, "Donate inside a protection zone."
	end
	if player:getMoney() < amount or not player:removeMoney(amount) then
		return false, "You do not carry that much gold."
	end
	if not db.query(string.format("UPDATE `guild_antigas` SET `fund` = `fund` + %d WHERE `guild_id` = %d", amount, guild.id)) then
		player:addMoney(amount)
		return false, "The donation could not be saved. Your gold was returned."
	end
	player:save()
	db.query(string.format("UPDATE `guild_member_antigas` SET `donated` = `donated` + %d WHERE `player_id` = %d", amount, player:getGuid()))
	G.log(guild.id, string.format("%s donated %s gp to the fund", player:getName(), gold(amount)))
	return true, string.format("You donated %s gold to the fund.", gold(amount))
end

function G.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= G.OPCODE or type(buffer) ~= "string" or #buffer > 400 then
		return false
	end
	local guid, now = player:getGuid(), os.time()
	local last = G.requests[guid]
	if last and last.at == now then
		if last.count >= 4 then
			return true
		end
		last.count = last.count + 1
	else
		G.requests[guid] = {at = now, count = 1}
	end
	local ok, request = pcall(json.decode, buffer)
	if not ok or type(request) ~= "table" or type(request.a) ~= "string" then
		return false
	end
	local action = actions[request.a]
	if not action then
		return false
	end
	local done, text = action(player, request)
	if text then
		message(player, done, text)
		G.sendState(player)
		if request.a == "apply" or request.a == "found" or request.a == "leave" then
			G.sendList(player)
		end
	end
	return true
end

function G.onLogin(player)
	local guildId = G.membership(player:getGuid())
	if guildId then
		local guild = G.get(guildId)
		if guild then
			guildObject(guild.id, guild.level)
			G.settleMember(player, guild)
		end
	end
	G.applyBonuses(player)
	payOwed(player)
	local invites = #rows("SELECT `guild_id` FROM `guild_requests` WHERE `invite` = 1 AND `player_id` = " .. player:getGuid(), function(id) return 1 end)
	if invites > 0 then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You have a guild invitation. Open the Guilds window to answer.")
	end
end

function G.onLogout(player)
	G.requests[player:getGuid()] = nil
	G.remainder[player:getGuid()] = nil
end
