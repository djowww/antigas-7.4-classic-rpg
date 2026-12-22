-- Guardian: the session that tells the server this is the official client.
-- The client DLL (client/window/capguard, dbghelp.dll) opens a session on the
-- server and writes its token to guardian-<pid>.session; the launcher, when it
-- is used, writes its own to guardian.session. After login the token goes to
-- the server (opcode 136, data/custom/guardian/lib.lua), which links this
-- character to the session and drops characters that never send one.
local OPCODE = 136
local LAUNCHER_FILE = '/guardian.session'
local CHECK_MS = 2000       -- while no token was sent
local RECHECK_MS = 20000   -- the DLL renews the token if the server forgot it

local checkEvent
local sentToken
local launcherRefused -- the launcher file was left behind by a launcher that is gone

local function readToken(file)
  if not g_resources.fileExists(file) then return nil end
  local ok, content = pcall(g_resources.readFileContents, file)
  if not ok or type(content) ~= 'string' then return nil end
  local token = content:match('^%s*(%x+)%s*$')
  if token and #token == 32 then return token:lower() end
  return nil
end

local function clientFile()
  local ok, pid = pcall(g_platform.getProcessId)
  if ok and tonumber(pid) then return '/guardian-' .. tostring(pid) .. '.session' end
  return nil
end

local function check()
  checkEvent = nil
  local protocol = g_game.getProtocolGame()
  if not protocol or not g_game.isOnline() or not g_game.getFeature(GameExtendedOpcode) then return end
  -- The launcher session carries what the launcher checked (files, bots), so it goes first.
  local file = clientFile()
  local token = (not launcherRefused and readToken(LAUNCHER_FILE)) or (file and readToken(file))
  if token and token ~= sentToken then
    protocol:sendExtendedOpcode(OPCODE, token)
    sentToken = token
  end
  checkEvent = scheduleEvent(check, sentToken and RECHECK_MS or CHECK_MS)
end

local function onGameStart()
  removeEvent(checkEvent)
  sentToken = nil
  launcherRefused = false
  checkEvent = scheduleEvent(check, 1000)
end

local function onGameEnd()
  removeEvent(checkEvent)
  checkEvent = nil
  sentToken = nil
end

-- The server answers "ok" when it linked this character to the session.
local function onAnswer(protocol, opcode, buffer)
  g_logger.info('Guardian session: ' .. tostring(buffer))
  if buffer ~= 'ok' and sentToken and sentToken == readToken(LAUNCHER_FILE) then
    launcherRefused = true
    sentToken = nil
    removeEvent(checkEvent)
    checkEvent = scheduleEvent(check, CHECK_MS)
  end
end

function init()
  ProtocolGame.registerExtendedOpcode(OPCODE, onAnswer, true)
  connect(g_game, { onGameStart = onGameStart, onGameEnd = onGameEnd })
  if g_game.isOnline() then onGameStart() end
end

function terminate()
  disconnect(g_game, { onGameStart = onGameStart, onGameEnd = onGameEnd })
  ProtocolGame.unregisterExtendedOpcode(OPCODE)
  removeEvent(checkEvent)
  checkEvent = nil
end
