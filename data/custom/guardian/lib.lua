-- Guardian: the session that shows a player uses the official client.
--
-- The client DLL (client/window/capguard) and the launcher, when it is used,
-- ask the server for a session token (src/guardian.cpp, answered on the status
-- port) and keep it alive with a heartbeat every 60 seconds. The client sends
-- the token right after login (module game_guardian, opcode 136).
--
-- What the launcher reports only adds to the staff alert: it runs on the
-- player's computer and can be faked. With requireLauncher the server also
-- drops players that never send a valid token (another client, or the
-- official one without its DLL); staff is never dropped.

Guardian = Guardian or {}

Guardian.OPCODE = 136

Guardian.config = {
	enabled = true,
	graceSeconds = 45,       -- time the client has to present its token after login
	staleSeconds = 150,      -- heartbeats come every 60 s
	requireLauncher = false, -- players without a valid session (client DLL or launcher) are disconnected after the grace time

	scoreMissing = 2,        -- no token, unknown token or token from another IP
	scoreStale = 2,          -- launcher closed while playing
	scoreBotTool = 3,        -- a known bot is running
	scoreInjected = 3,       -- a known bot library inside the client
	scoreModified = 3,       -- client files changed or scripts added
	scoreMacro = 1,          -- generic macro tool (AutoHotkey and similar)
	scoreNoManifest = 1,     -- install without the signed file list
}

local FLAG_FILES_MODIFIED = 2
local FLAG_BOT_TOOL = 4
local FLAG_MACRO_TOOL = 8
local FLAG_INJECTED = 16
local FLAG_NO_MANIFEST = 32

Guardian.logins = Guardian.logins or {} -- by player id: { at = os.time(), status = result of guardianBind }

local function has(flags, flag)
	return math.floor(flags / flag) % 2 == 1
end

function Guardian.onLogin(player)
	Guardian.logins[player:getId()] = { at = os.time() }
end

-- A client that takes over a character still in the game does not run the login
-- event: without this it would inherit the session of the client before it.
local function checkReconnect(player)
	local cid = player:getId()
	local login = Guardian.logins[cid]
	local info = player:getConnectionInfo()
	if login and info and info.reconnects ~= (login.reconnects or 0) then
		guardianUnbind(cid)
		Guardian.logins[cid] = { at = info.reconnectedAt, reconnects = info.reconnects }
	end
end

function Guardian.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= Guardian.OPCODE then
		return false
	end
	checkReconnect(player)
	local cid = player:getId()
	local login = Guardian.logins[cid]
	if not login then
		login = { at = os.time() }
		Guardian.logins[cid] = login
	end
	-- The launcher answers once per login: a client repeating the token in a
	-- loop only gets the last answer again (each bind walks every session).
	local now = os.time()
	if login.status and login.answeredAt == now then
		return true
	end
	login.answeredAt = now
	if type(buffer) ~= "string" or #buffer ~= 32 or buffer:find("[^0-9a-f]") then
		login.status = "unknown"
	else
		login.status = guardianBind(cid, player:getIp(), buffer)
	end
	-- The client writes the answer to its log, which helps support.
	player:sendExtendedOpcode(Guardian.OPCODE, login.status)
	return true
end

-- Returns the launcher session of the player, or nil and the reason.
function Guardian.session(player)
	checkReconnect(player)
	local cid = player:getId()
	local login = Guardian.logins[cid]
	if not login then
		return nil, "untracked"
	end
	if login.status == "ok" then
		local session = getGuardianSession(cid)
		if session then
			return session
		end
		return nil, "expired"
	end
	if os.time() - login.at < Guardian.config.graceSeconds then
		return nil, "waiting"
	end
	return nil, login.status or "missing"
end

local MISSING_TEXT = {
	missing = "the client sent no Guardian token (not the official client, or its dbghelp.dll is missing)",
	unknown = "invalid or expired Guardian token",
	expired = "Guardian session expired (no heartbeat for more than 10 min)",
	ip = "Guardian token requested from another IP",
}

-- Called by BotDetector.evaluate. Adds to reasons and returns the new score.
function Guardian.evaluate(player, score, reasons)
	local cfg = Guardian.config
	if not cfg.enabled then
		return score
	end
	local session, why = Guardian.session(player)
	if not session then
		if MISSING_TEXT[why] then
			score = score + cfg.scoreMissing
			reasons[#reasons + 1] = MISSING_TEXT[why]
		end
		return score
	end

	if session.beatAge > cfg.staleSeconds * 1000 then
		score = score + cfg.scoreStale
		reasons[#reasons + 1] = string.format("launcher closed or silent for %d s", math.floor(session.beatAge / 1000))
	end

	local found = {}
	if has(session.worst, FLAG_BOT_TOOL) then
		score = score + cfg.scoreBotTool
		found[#found + 1] = "known bot open on the PC"
	end
	if has(session.worst, FLAG_INJECTED) then
		score = score + cfg.scoreInjected
		found[#found + 1] = "bot library inside the client"
	end
	if has(session.worst, FLAG_FILES_MODIFIED) then
		score = score + cfg.scoreModified
		found[#found + 1] = "client files changed"
	end
	if has(session.worst, FLAG_MACRO_TOOL) then
		score = score + cfg.scoreMacro
		found[#found + 1] = "macro tool open"
	end
	if has(session.worst, FLAG_NO_MANIFEST) then
		score = score + cfg.scoreNoManifest
		found[#found + 1] = "installation without the signed file list"
	end
	if #found > 0 then
		local text = "Guardian: " .. table.concat(found, ", ")
		if session.detail ~= "" then
			text = text .. " (" .. session.detail .. ")"
		end
		reasons[#reasons + 1] = text
	end
	return score
end

-- Called by BotDetector.check for every player that is not staff.
function Guardian.enforce(player)
	local cfg = Guardian.config
	if not cfg.enabled or not cfg.requireLauncher then
		return
	end
	local session, why = Guardian.session(player)
	if not session and MISSING_TEXT[why] then
		player:sendTextMessage(MESSAGE_STATUS_WARNING, "This game client is not the official one or is missing files. Install it again from https://tibia74.tech.")
		local cid = player:getId()
		addEvent(function()
			local target = Player(cid)
			if target then
				target:remove()
			end
		end, 3000)
	end
end
