-- Discord Rich Presence: o perfil do jogador no Discord mostra "Jogando Antigas" com o
-- personagem, o level e o tempo de jogo. O cliente (OTCv8) nao fala com o Discord: este
-- modulo so escreve antigas_discord.txt na pasta de dados do jogador, e o
-- Antigas_window.exe (client/window/DiscordPresence.cs), que fica na mesma pasta, manda
-- para o app do Discord. Sem o Discord aberto nada acontece.
DiscordPresence = {}

-- Application ID do app "Antigas" no Discord Developer Portal (publico, nao e segredo).
-- O init.lua pode trocar com DISCORD_APP_ID.
local APP_ID = '1583482227919159432'
local FILE = '/antigas_discord.txt'
local WEBSITE = 'https://tibia74.tech'

local sessionStart = 0
local lastWritten
local refreshEvent

local function appId()
  if type(DISCORD_APP_ID) == 'string' and DISCORD_APP_ID ~= '' then return DISCORD_APP_ID end
  return APP_ID
end

local function clean(text)
  return (tostring(text or ''):gsub('[%c=]', ' '))
end

local function write(details, state, start)
  local lines = {
    'client_id=' .. appId(),
    'details=' .. clean(details),
    'state=' .. clean(state),
    'start=' .. tostring(start or 0),
    'button_label=Play Antigas',
    'button_url=' .. WEBSITE,
  }
  local text = table.concat(lines, '\n') .. '\n'
  if text == lastWritten then return end
  if pcall(function() g_resources.writeFileContents(FILE, text) end) then
    lastWritten = text
  end
end

function DiscordPresence.update()
  local player = g_game.isOnline() and g_game.getLocalPlayer()
  if not player then
    write('In the main menu', 'Antigas - 7.4 classic rpg', 0)
    return
  end
  local state = 'Exploring the world'
  if PlayerStates and PlayerStates.Swords and player:hasState(PlayerStates.Swords) then
    state = 'In battle'
  end
  write(player:getName() .. ' - Level ' .. player:getLevel(), state, sessionStart)
end

local function onGameStart()
  sessionStart = os.time()
  scheduleEvent(DiscordPresence.update, 500)
end

local function onGameEnd()
  sessionStart = 0
  DiscordPresence.update()
end

local function onPlayerChange()
  DiscordPresence.update()
end

function DiscordPresence.init()
  if g_app.getOs and g_app.getOs() ~= 'windows' then return end
  connect(g_game, { onGameStart = onGameStart, onGameEnd = onGameEnd })
  connect(LocalPlayer, { onLevelChange = onPlayerChange, onStatesChange = onPlayerChange })
  if g_game.isOnline() then sessionStart = os.time() end
  refreshEvent = cycleEvent(DiscordPresence.update, 5000)
  DiscordPresence.update()
end

function DiscordPresence.terminate()
  disconnect(g_game, { onGameStart = onGameStart, onGameEnd = onGameEnd })
  disconnect(LocalPlayer, { onLevelChange = onPlayerChange, onStatesChange = onPlayerChange })
  if refreshEvent then removeEvent(refreshEvent) refreshEvent = nil end
  lastWritten = nil
end
