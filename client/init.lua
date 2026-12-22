-- CONFIG
APP_NAME = "Tibia 7.4 Local"
g_app.setName("Tibia 7.4 Local")
APP_VERSION = 160        -- Antigas 7.4 client release
SERVER_VERSION = 772
-- Keep mount fields enabled for protocol compatibility, but hide mount UI/actions.
MOUNTS_ENABLED = false
-- Keep addon fields enabled for protocol compatibility, but hide addon UI/actions.
ADDONS_ENABLED = false
STICK_MODULES = true
OLD_SCHOOL = true
-- This distribution uses English UI text, including previously saved locales.
allowedLocales = { en = true }
PRODUCTION_MODE = false
REGISTRATION_KEY = "AbcDeFgH"
-- Public compatibility marker, never an authentication secret.
CLIENT_LOGIN_TAG = "Antigas-26"
-- Only the public half is distributed. The private key stays on the game host.
ANTIGAS_RSA_PUBLIC_KEY = "LOCAL_KEY_CONFIGURED_BY_START_SCRIPT"
AUTO_RECONNECT = false

-- If you don't use updater or other service, set it to updater = ""
Services = {
	website = "",
	createAccountWebsite = "",
	accessAccountWebsite = "",
	loginInfo = "",
	updater = "",
	releaseInfo = "",
	-- stats = "",
	-- crash reporting and feedback are not configured
}

-- Servers accept http login url, websocket login url or ip:port:version
Servers = {
--  OTClientV8 = "http://otclient.ovh/api/login.php",
--  OTClientV8Websocket = "wss://otclient.ovh:3000/",
--  OTClientV8proxy = "http://otclient.ovh/api/login.php?proxy=1",
--  OTClientV8ClassicWithFeatures = "otclient.ovh:7171:1099:25:30:80:90",
 OTClientV8Classic = "127.0.0.1:7171:772"
}

USE_NEW_ENERGAME = false -- uses entergamev2 based on websockets instead of entergame
ALLOW_CUSTOM_SERVERS = false -- if true it shows option ANOTHER on server list
-- CONFIG END

-- print first terminal message
-- g_logger.info(os.date("== application started at %b %d %Y %X"))
-- g_logger.info(g_app.getName() .. ' ' .. g_app.getVersion() .. ' rev ' .. g_app.getBuildRevision() .. ' (' .. g_app.getBuildCommit() .. ') made by ' .. g_app.getAuthor() .. ' built on ' .. g_app.getBuildDate() .. ' for arch ' .. g_app.getBuildArch())

if not g_resources.directoryExists("/data") then
  g_logger.fatal("Data dir doesn't exist.")
end

if not g_resources.directoryExists("/modules") then
  g_logger.fatal("Modules dir doesn't exist.")
end

-- settings
g_configs.loadSettings("/config.otml")

-- set layout
local settings = g_configs.getSettings()
local layout = DEFAULT_LAYOUT
if g_app.isMobile() then
  layout = "mobile"
elseif settings:exists('layout') then
  layout = settings:getValue('layout')
end
g_resources.setLayout(layout)

-- Only scripts that came with the client may run. OTClient also reads /modules
-- and /mods from the player's data folder (%APPDATA%), and a bot dropped there
-- would start together with the game, so the client refuses to open until it
-- is removed. The launcher checks the install folder itself (client.files.json).
local function foreignScripts()
  -- This engine has no g_resources.getRealDir, so each file is looked up directly in
  -- the player's data folder. Files with the same name as an official one never
  -- replace it (the install folder is searched first), but are reported as well.
  local writeDir = g_resources.getWriteDir()
  local found = {}
  local function inWriteDir(path)
    local file = io.open(writeDir .. path:sub(2), 'rb')
    if file then file:close() end
    return file ~= nil
  end
  local function walk(path)
    for _, name in ipairs(g_resources.listDirectoryFiles(path)) do
      if #found >= 5 then return end
      local child = path .. '/' .. name
      -- Official names are plain ASCII; io.open would not find other ones.
      if path == '/mods' or name:find('[\128-\255]') or inWriteDir(child) then
        table.insert(found, writeDir .. child:sub(2))
      elseif g_resources.directoryExists(child) then
        walk(child)
      end
    end
  end
  -- Styles, layouts and particles can carry Lua too, and /data is also read without
  -- its prefix (/styles is /data/styles), so all of them are checked.
  for _, root in ipairs({ '/modules', '/mods', '/data', '/styles', '/layouts', '/particles', '/locales' }) do
    if g_resources.directoryExists(root) then walk(root) end
  end
  return found
end

local foreign = foreignScripts()
if #foreign > 0 then
  g_logger.fatal('Antigas found scripts that did not come with the client:\n\n' ..
    table.concat(foreign, '\n') ..
    '\n\nBots and changed clients are not allowed. Delete these files (or install the client again from https://tibia74.tech) and open the game again.')
end

-- load mods
g_modules.discoverModules()
g_modules.ensureModuleLoaded("corelib")

local function loadModules()
  -- libraries modules 0-99
  g_modules.autoLoadModules(99)
  g_modules.ensureModuleLoaded("gamelib")

  -- client modules 100-499
  g_modules.autoLoadModules(499)
  g_modules.ensureModuleLoaded("client")

  -- game modules 500-999
  g_modules.autoLoadModules(999)
  g_modules.ensureModuleLoaded("game_interface")

  -- mods 1000-9999
  g_modules.autoLoadModules(9999)
end

-- report crash
--if type(Services.crash) == 'string' and Services.crash:len() > 4 and g_modules.getModule("crash_reporter") then
  --g_modules.ensureModuleLoaded("crash_reporter")
--end

-- run updater (modules/updater): brings the client to the published version, then loads the game
if type(Services.updater) == 'string' and Services.updater:len() > 4 and g_modules.getModule("updater") then
  g_modules.ensureModuleLoaded("updater")
  return Updater.init(loadModules)
end
loadModules()
