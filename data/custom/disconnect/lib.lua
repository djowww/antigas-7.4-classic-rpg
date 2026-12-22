-- Disconnect protection: a player whose connection failed during a hunt and
-- who was killed by monsters while silent loses nothing (experience, skills,
-- magic level, items and the Amulet of Loss are kept).
--
-- The server cannot tell a pulled cable from a failed connection, so the rules
-- make the trick not worth it:
--   * the client was silent for a few seconds and the game was not closed;
--   * enough health when the silence began, and no strong fall before it;
--   * the fight had already begun when the connection failed;
--   * only monsters: no player damage in the last minute, no PZ lock, no skull;
--   * one use a week per account, and not more than 3 lost connections a week;
--   * accounts with 7 days and 20 hours of play;
--   * the character rests in the temple for 30 minutes (src/game.cpp keeps it
--     inside the protection zone).
-- When many players lose the connection together it was the server or the
-- route: those do not count against anybody.
-- The C++ side (player:getConnectionInfo()) measures the silence and the fight.

DisconnectGuard = DisconnectGuard or {}

DisconnectGuard.config = {
	enabled = true,
	silentMs = 5000,             -- time without any packet (the server pings every 2 s)
	minHealthPercent = 40,       -- when the silence began
	maxFallPercent = 25,         -- of the maximum, lost in the 10 s before the silence
	useDays = 7,
	maxDropsPerWeek = 3,
	massPlayers = 5,             -- accounts lost within massSeconds: a general failure
	massSeconds = 60,
	accountDays = 7,
	accountHours = 20,
	restSeconds = 30 * 60,       -- counted from the moment the connection failed
	keepDays = 90,
	logFile = "data/reports/disconnect.log",
}

local STORAGE_REST = 17930       -- os.time() until which the character rests (same id in src/player.h)
local STORAGE_NOTICE = 17931     -- 1: tell the player about it at the next login
local WEEK = 7 * 24 * 3600

local cfg = DisconnectGuard.config
local dropped = {}               -- by creature id: true while the current silence is already recorded
DisconnectGuard.protected = DisconnectGuard.protected or {} -- by creature id, read by playerdeath.lua

local function log(text)
	print("[Disconnect] " .. text)
	local file = io.open(cfg.logFile, "a")
	if file then
		file:write(os.date("%Y-%m-%d %H:%M:%S") .. " " .. text .. "\n")
		file:close()
	end
end

-- Created here too: production has no automatic migration (local/schema.sql).
function DisconnectGuard.createTables()
	db.query([[CREATE TABLE IF NOT EXISTS `disconnect_drops` (
		`id` int(11) NOT NULL AUTO_INCREMENT,
		`account_id` int(11) NOT NULL,
		`time` int(11) NOT NULL,
		`mass` tinyint(1) NOT NULL DEFAULT 0,
		PRIMARY KEY (`id`), KEY `account_time` (`account_id`, `time`), KEY `time` (`time`)
	) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3]])
	db.query([[CREATE TABLE IF NOT EXISTS `disconnect_deaths` (
		`id` int(11) NOT NULL AUTO_INCREMENT,
		`account_id` int(11) NOT NULL,
		`player_name` varchar(255) NOT NULL,
		`time` int(11) NOT NULL,
		`dropped_at` int(11) NOT NULL,
		`protected` tinyint(1) NOT NULL DEFAULT 0,
		`mass` tinyint(1) NOT NULL DEFAULT 0,
		`reason` varchar(255) NOT NULL DEFAULT '',
		`details` varchar(255) NOT NULL DEFAULT '',
		PRIMARY KEY (`id`), KEY `account_time` (`account_id`, `time`), KEY `dropped_at` (`dropped_at`)
	) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3]])
	local oldest = os.time() - cfg.keepDays * 24 * 3600
	db.query("DELETE FROM `disconnect_drops` WHERE `time` < " .. oldest)
	db.query("DELETE FROM `disconnect_deaths` WHERE `time` < " .. oldest)
end

-- One number of the database, or nil when the query failed.
local function number(query)
	local resultId = db.storeQuery(query)
	if resultId == false then
		return nil
	end
	local value = tonumber(result.getDataString(resultId, "n"))
	result.free(resultId)
	return value
end

local function percent(part, whole)
	return part * 100 / math.max(1, whole)
end

-- Many accounts lost in the same minute: marks these drops and uses as a
-- general failure, which count against nobody.
local function markMass(at)
	local from, to = at - cfg.massSeconds, at + cfg.massSeconds
	local range = " BETWEEN " .. from .. " AND " .. to
	local count = number("SELECT CAST(COUNT(DISTINCT `account_id`) AS CHAR) AS `n` FROM `disconnect_drops` WHERE `time`" .. " BETWEEN " .. from .. " AND " .. at)
	if (count or 0) < cfg.massPlayers then
		return
	end
	db.query("UPDATE `disconnect_drops` SET `mass` = 1 WHERE `time`" .. range)
	db.query("UPDATE `disconnect_deaths` SET `mass` = 1 WHERE `dropped_at`" .. range)
end

local function recordDrop(player, info)
	local cid = player:getId()
	if dropped[cid] then
		return
	end
	dropped[cid] = true
	local at = os.time() - math.floor(info.silentMs / 1000)
	db.query("INSERT INTO `disconnect_drops` (`account_id`, `time`) VALUES (" .. player:getAccountId() .. ", " .. at .. ")")
	markMass(at)
end

-- Why this death is a normal one, or nil when it is protected.
function DisconnectGuard.refusal(player, info)
	if info.closed then
		return "the game was closed"
	elseif info.playerDamage then
		return "a player took part in the kill"
	elseif info.pzLocked then
		return "PZ locked"
	elseif player:getSkull() ~= SKULL_NONE then
		return "skull"
	elseif percent(info.pool, info.maxPool) < cfg.minHealthPercent then
		return "low health when the connection failed"
	elseif percent(info.netDamage, info.maxPool) > cfg.maxFallPercent then
		return "already losing the fight"
	elseif not info.wasHit then
		return "the fight began after the connection failed"
	end

	-- A failed query is a refusal: the limits could not be checked.
	local accountId, now = player:getAccountId(), os.time()
	local created = number("SELECT CAST(`created` AS CHAR) AS `n` FROM `accounts` WHERE `id` = " .. accountId)
	local played = number("SELECT CAST(COALESCE(SUM(`onlinetime`), 0) AS CHAR) AS `n` FROM `players` WHERE `account_id` = " .. accountId)
	local uses = number("SELECT CAST(COUNT(*) AS CHAR) AS `n` FROM `disconnect_deaths` WHERE `protected` = 1 AND `mass` = 0 AND `account_id` = " .. accountId .. " AND `time` > " .. (now - cfg.useDays * 24 * 3600))
	local drops = number("SELECT CAST(COUNT(*) AS CHAR) AS `n` FROM `disconnect_drops` WHERE `mass` = 0 AND `account_id` = " .. accountId .. " AND `time` > " .. (now - WEEK))
	if not (created and played and uses and drops) then
		return "database error"
	elseif now - created < cfg.accountDays * 24 * 3600 then
		return "new account"
	elseif played < cfg.accountHours * 3600 then
		return string.format("only %.1f hours of play", played / 3600)
	elseif uses > 0 then
		return "already used this week"
	elseif drops > cfg.maxDropsPerWeek then
		return string.format("%d lost connections this week", drops)
	end
	return nil
end

-- Called right before a player dies (creature.lua).
function DisconnectGuard.onPrepareDeath(player, killer)
	if not cfg.enabled or player:getGroup():getAccess() then
		return
	end
	local info = player:getConnectionInfo()
	if not info or info.silentMs < cfg.silentMs then
		return
	end
	if not info.closed then
		recordDrop(player, info)
	end

	local now = os.time()
	local droppedAt = now - math.floor(info.silentMs / 1000)
	local details = string.format("health %d%% when the connection failed, %d%% 10 s before, silent for %.1f s, killed by %s",
		percent(info.pool, info.maxPool), math.min(100, percent(info.pool + info.netDamage, info.maxPool)), info.silentMs / 1000,
		killer and killer:getName() or "field damage")
	local why = DisconnectGuard.refusal(player, info)
	local accountId = player:getAccountId()
	local saved = db.query("INSERT INTO `disconnect_deaths` (`account_id`, `player_name`, `time`, `dropped_at`, `protected`, `reason`, `details`) VALUES ("
		.. table.concat({ accountId, db.escapeString(player:getName()), now, droppedAt, why and 0 or 1, db.escapeString(why or ""), db.escapeString(details) }, ", ") .. ")")
	-- Without the record the weekly limit would not work.
	if not why and not saved then
		why = "database error"
	end
	local text = string.format("%s (account %d) died disconnected, %s; %s", player:getName(), accountId,
		why and ("NOT protected: " .. why) or "protected", details)
	log(text)
	if why then
		return
	end
	markMass(droppedAt)

	player:setDeathProtected(true)
	DisconnectGuard.protected[player:getId()] = true
	player:setStorageValue(STORAGE_REST, droppedAt + cfg.restSeconds)
	player:setStorageValue(STORAGE_NOTICE, 1)
	BotDetector.notifyStaff(text .. ". Use /drops " .. player:getName() .. ".")
end

function DisconnectGuard.onLogin(player)
	if player:getStorageValue(STORAGE_NOTICE) ~= 1 then
		return
	end
	player:setStorageValue(STORAGE_NOTICE, -1)
	local text = "Your connection failed and your character died, but nothing was lost."
	local left = player:getStorageValue(STORAGE_REST) - os.time()
	if left > 0 then
		text = text .. string.format(" Rest in the temple for %d more minute(s) before you leave.", math.ceil(left / 60))
	end
	text = text .. string.format(" This protection works once every %d days per account.", cfg.useDays)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, text)
end

-- Every 2 s: remembers connections that failed, also when nobody died.
function DisconnectGuard.check()
	if not cfg.enabled then
		return
	end
	local online = {}
	for _, player in ipairs(Game.getPlayers()) do
		local cid = player:getId()
		online[cid] = true
		local info = player:getConnectionInfo()
		if info and not player:getGroup():getAccess() then
			if info.silentMs < cfg.silentMs then
				dropped[cid] = nil
			elseif not info.closed then
				recordDrop(player, info)
			end
		end
	end
	for _, list in ipairs({ dropped, DisconnectGuard.protected }) do
		for cid in pairs(list) do
			if not online[cid] then
				list[cid] = nil
			end
		end
	end
end

-- Staff command: the last deaths without connection, of everybody or of one account.
function DisconnectGuard.report(name)
	local where = ""
	if name ~= "" then
		where = " WHERE `account_id` = (SELECT `account_id` FROM `players` WHERE `name` = " .. db.escapeString(name) .. ")"
	end
	local lines = { "Deaths without connection" .. (name ~= "" and (" (account of " .. name .. ")") or "") .. ":" }
	local resultId = db.storeQuery("SELECT * FROM `disconnect_deaths`" .. where .. " ORDER BY `id` DESC LIMIT 15")
	if resultId == false then
		lines[#lines + 1] = "none."
	else
		repeat
			local reason = result.getDataString(resultId, "reason")
			lines[#lines + 1] = string.format("%s %s: %s%s; %s",
				os.date("%d/%m %H:%M", result.getNumber(resultId, "time")), result.getDataString(resultId, "player_name"),
				reason == "" and "PROTECTED" or ("normal death, " .. reason),
				result.getNumber(resultId, "mass") == 1 and " (general failure)" or "",
				result.getDataString(resultId, "details"))
		until not result.next(resultId)
		result.free(resultId)
	end
	if name ~= "" then
		local drops = number("SELECT CAST(COUNT(*) AS CHAR) AS `n` FROM `disconnect_drops`" .. where .. " AND `mass` = 0 AND `time` > " .. (os.time() - WEEK))
		lines[#lines + 1] = string.format("Lost connections in the last 7 days: %d", drops or 0)
	end
	return table.concat(lines, "\n")
end
