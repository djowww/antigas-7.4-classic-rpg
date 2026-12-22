-- Antigas updater: runs before the other modules (init.lua) and keeps the client
-- on the published version without a launcher.
--
-- 1. Reads the signed file list of the latest client (Services.updater .. 'client.files.json').
-- 2. If it is newer than APP_VERSION, downloads only the files whose SHA-256 differs from
--    the list that came with this client (plus the ones missing from the game folder and the
--    ones the helper found damaged, STAGE/repair.txt) and stores them in the player's data folder
--    (the client cannot write to its own folder).
-- 3. Starts Antigas_update.exe and closes the game. The helper checks the signature of the
--    new list and the SHA-256 of every file, copies them into the game folder and opens
--    the game again. Nothing that fails the check is ever copied.
--
-- Any failure here (site down, no internet) lets the game open normally.
Updater = {}

local STAGE = '/antigas-update'
local HELPER = 'Antigas_update.exe'
local HELPER_COPY = 'Antigas_update_v1.exe' -- the copy that runs from the data folder
local MAX_RETRIES = 3
local HELPER_TIMEOUT = 20000 -- ms; an antivirus may hold a new .exe for some seconds

local window
local loadModulesFunction
local scheduledEvent
local timeoutEvent
local operationId
local finished = false

local function loadModules()
  if loadModulesFunction then
    local f = loadModulesFunction
    loadModulesFunction = nil
    f()
  end
end

local function initAppWindow()
  g_window.setMinimumSize({ width = 800, height = 640 })
  local size = g_settings.getSize('window-size', { width = 1024, height = 600 })
  g_window.resize(size)
  local displaySize = g_window.getDisplaySize()
  local pos = g_settings.getPoint('window-pos', { x = (displaySize.width - size.width) / 2,
                                                  y = (displaySize.height - size.height) / 2 })
  pos.x = math.max(pos.x, 0)
  pos.y = math.max(pos.y, 0)
  g_window.move(pos)
  if g_settings.getBoolean('window-maximized', false) then g_window.maximize() end
  g_window.setTitle(g_app.getName())
  g_window.setIcon('/images/clienticon')
end

local function setStatus(text, percent)
  if not window then return end
  window.status:setText(text)
  if percent then window.mainProgress:setPercent(percent) end
end

-- Closes the updater window and opens the game as usual.
function Updater.abort()
  if operationId then HTTP.cancel(operationId) operationId = nil end
  removeEvent(scheduledEvent)
  removeEvent(timeoutEvent)
  scheduledEvent = nil
  timeoutEvent = nil
  if window then window:destroy() window = nil end
  loadModules()
end

local function giveUp(message)
  g_logger.warning('Updater: ' .. message)
  Updater.abort()
end

-- Shown when the update itself went wrong; the player can still play.
local function failBox(message)
  removeEvent(scheduledEvent)
  if not window then return end
  window:hide()
  local box = displayErrorBox('Update', message ..
    '\n\nYou can keep playing; the update will be tried again next time.\nOr download the client again from tibia74.tech.')
  box.onOk = Updater.abort
end

local function readJson(path)
  local ok, data = pcall(function() return json.decode(g_resources.readFileContents(path)) end)
  if ok and type(data) == 'table' then return data end
  return nil
end

local function validList(list)
  return type(list) == 'table' and type(list.version) == 'number' and type(list.files) == 'table'
    and #list.files > 0 and type(list.signature) == 'string'
end

-- Paths come from the signed list; still refuse anything that could leave the folder.
local function safePath(path)
  return type(path) == 'string' and #path > 0 and #path < 260 and not path:find('^/')
    and not path:find('[\\:%c]') and not path:find('%.%.') and not path:find('//')
end

local function urlPath(path)
  return (path:gsub('[^%w%-%._~/]', function(c) return string.format('%%%02X', c:byte()) end))
end

-- Files the helper refused in the last attempt at this version (path in lower case -> true).
local function readRepair(version)
  local files = {}
  if not g_resources.fileExists(STAGE .. '/repair.txt') then return files end
  local ok, text = pcall(function() return g_resources.readFileContents(STAGE .. '/repair.txt') end)
  if not ok or type(text) ~= 'string' or text:match('^version=(%d+)\n') ~= tostring(version) then return files end
  for path in text:gmatch('[^\n]+') do files[path:lower()] = true end
  return files
end

local function writeStaged(path, data)
  local dir = (STAGE .. '/files/' .. path):match('^(.*)/[^/]+$')
  if dir and not g_resources.directoryExists(dir) then g_resources.makeDir(dir) end
  return g_resources.writeFileContents(STAGE .. '/files/' .. path, data)
end

-- getWriteDir comes in ANSI (e.g. "Usuário" with byte 225) and openDir expects UTF-8.
local function utf8WriteDir()
  return (g_resources.getWriteDir():gsub('[\128-\255]', function(c)
    local b = c:byte()
    return string.char(0xC0 + math.floor(b / 64), 0x80 + b % 64)
  end))
end

local function startHelper(version)
  if not g_resources.fileExists('/' .. HELPER) then
    return failBox('The updater (' .. HELPER .. ') is missing from the game folder.')
  end
  local request = 'pid=' .. g_platform.getProcessId() .. '\nversion=' .. version .. '\n'
  if not g_resources.writeFileContents(STAGE .. '/request.txt', request) then
    return failBox('Could not write to the game data folder.')
  end
  -- Fails when an old copy is still running; that copy is the same program.
  pcall(function() g_resources.writeFileContents('/' .. HELPER_COPY, g_resources.readFileContents('/' .. HELPER)) end)
  setStatus('Restarting the game...', 100)
  -- openDir opens it through the shell, which runs the .exe (the same way the window helper starts).
  g_platform.openDir(utf8WriteDir() .. HELPER_COPY)
  -- The helper finds the game folder through this process and then deletes request.txt.
  -- Closing before that would leave it without the folder, so wait for it.
  local waited = 0
  local function waitHelper()
    scheduledEvent = nil
    if not window then return end
    if not g_resources.fileExists(STAGE .. '/request.txt') then
      finished = true
      return g_app.exit()
    end
    waited = waited + 100
    if waited >= HELPER_TIMEOUT then
      g_resources.deleteFile(STAGE .. '/request.txt') -- a late helper finds nothing to do
      return failBox('The updater (' .. HELPER .. ') did not start.')
    end
    scheduledEvent = scheduleEvent(waitHelper, 100)
  end
  scheduledEvent = scheduleEvent(waitHelper, 100)
end

local function download(base, list, index, retries)
  if not window then return end
  local entry = list[index]
  if not entry then return startHelper(base.version) end
  window.downloadStatus:setText(entry.path .. (retries > 0 and (' (retry ' .. retries .. ')') or ''))
  window.downloadProgress:setPercent(0)
  setStatus(string.format('Updating to v%d: file %d of %d', base.version, index, #list),
    math.floor(100 * (index - 1) / #list))
  local name = 'antigas-update-' .. index
  operationId = HTTP.download(base.url .. urlPath(entry.path), name, function(_, _, err)
    operationId = nil
    local data
    if not err then
      local ok, content = pcall(function() return g_resources.readFileContents('/downloads/' .. name) end)
      if not ok then err = 'read failed'
      elseif #content ~= entry.size then err = 'wrong size'
      else data = content end
    end
    if not err and not writeStaged(entry.path, data) then err = 'could not save' end
    if err then
      if retries >= MAX_RETRIES then
        return failBox('Could not download ' .. entry.path .. ' (' .. tostring(err) .. ').')
      end
      scheduledEvent = scheduleEvent(function() download(base, list, index, retries + 1) end, 500)
      return
    end
    download(base, list, index + 1, 0)
  end, function(progress, speed)
    if window then
      window.downloadProgress:setPercent(progress)
      window.downloadProgress:setText(speed .. ' kB/s')
    end
  end)
end

local function onList(text, err)
  operationId = nil
  removeEvent(timeoutEvent)
  timeoutEvent = nil
  if not window then return end
  if err then return giveUp('no update list (' .. tostring(err) .. ')') end
  local ok, remote = pcall(json.decode, text)
  if not ok or not validList(remote) then return giveUp('invalid update list') end
  if remote.version <= APP_VERSION then return Updater.abort() end

  local current = {}
  local localList = readJson('/client.files.json')
  if localList and type(localList.files) == 'table' then
    for _, file in ipairs(localList.files) do
      if type(file) == 'table' and type(file.path) == 'string' then current[file.path:lower()] = file end
    end
  end

  local repair = readRepair(remote.version)
  local toGet = {}
  for _, file in ipairs(remote.files) do
    if type(file) ~= 'table' or not safePath(file.path) or type(file.size) ~= 'number' or type(file.sha256) ~= 'string' then
      return giveUp('invalid entry in the update list')
    end
    local have = current[file.path:lower()]
    if not have or have.sha256 ~= file.sha256 or have.size ~= file.size or
       repair[file.path:lower()] or not g_resources.fileExists('/' .. file.path) then
      table.insert(toGet, file)
    end
  end

  -- Old files from an attempt that did not finish are replaced, never mixed.
  g_resources.makeDir(STAGE)
  g_resources.makeDir(STAGE .. '/files')
  if not g_resources.writeFileContents(STAGE .. '/client.files.json', text) then
    return failBox('Could not write to the game data folder.')
  end
  window.downloadStatus:show()
  window.downloadProgress:show()
  local base = { version = remote.version, url = Services.updater .. 'v' .. remote.version .. '/' }
  download(base, toGet, 1, 0)
end

function Updater.init(loadModulesFunc)
  loadModulesFunction = loadModulesFunc
  if type(Services.updater) ~= 'string' or not Services.updater:find('^https?://') or
     not g_resources.fileExists('/client.files.json') or (g_app.getOs and g_app.getOs() ~= 'windows') then
    return loadModules()
  end
  -- The helper just refused an update: open normally once, try again next time.
  if g_resources.fileExists(STAGE .. '/skip.txt') then
    g_resources.deleteFile(STAGE .. '/skip.txt')
    return loadModules()
  end
  initAppWindow()
  window = g_ui.displayUI('updater')
  window:show()
  window:raise()
  window:focus()
  setStatus('Checking for updates...', 0)
  operationId = HTTP.get(Services.updater .. 'client.files.json?v=' .. APP_VERSION .. '&t=' .. os.time(), onList)
  -- A slow site never holds the game: after 8 s without an answer it opens normally.
  timeoutEvent = scheduleEvent(function()
    timeoutEvent = nil
    giveUp('no answer from the update site')
  end, 8000)
end

function Updater.terminate()
  loadModulesFunction = nil
  if not finished then Updater.abort() end
end
