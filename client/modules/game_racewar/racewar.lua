-- Race war mode (prototype), client side. The server (data/custom/racewar)
-- answers on extended opcode 160 with JSON; this module only shows what it
-- gets and sends the buttons back as plain words ("pick:troll", "play",
-- "leave", "auto", "lobby", "sync"). Every button has a chat command too
-- (!raca, !play, !sair, !auto, !lobby), so the mode also works without it.
local OPCODE = 160

local raceWindow
local bar, hud
local races = {}
local state = {}

local function send(text)
  local protocol = g_game.getProtocolGame()
  if protocol and g_game.isOnline() and g_game.getFeature(GameExtendedOpcode) then
    protocol:sendExtendedOpcode(OPCODE, text)
  end
end

local function label(parent, id, text, color)
  local widget = g_ui.createWidget('Label', parent)
  widget:setId(id)
  widget:setText(text or '')
  widget:setColor(color or '#e8e8e8')
  widget:setTextAutoResize(true)
  return widget
end

local function button(parent, id, text, callback)
  local widget = g_ui.createWidget('RaceBarButton', parent)
  widget:setId(id)
  widget:setText(text)
  widget.onClick = callback
  return widget
end

-- Top bar on the game screen: race, phase and the buttons of the lobby.
local function createBar()
  if bar then return end
  local mapPanel = modules.game_interface.getMapPanel()
  bar = g_ui.createWidget('UIWidget', mapPanel)
  bar:setId('raceWarBar')
  bar:setHeight(26)
  bar:setWidth(470)
  bar:addAnchor(AnchorTop, 'parent', AnchorTop)
  bar:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
  bar:setMarginTop(4)
  bar:setBackgroundColor('#000000aa')
  bar:setPhantom(false)
  local layout = UIHorizontalLayout.create(bar)
  layout:setSpacing(2)
  bar:setLayout(layout)

  bar.status = label(bar, 'status', '', '#f0c860')
  bar.status:setTextAutoResize(false)
  bar.status:setWidth(150)
  bar.status:setMarginLeft(6)
  bar.status:setMarginTop(6)
  bar.play = button(bar, 'play', 'Play (3v3)', function() send('play') end)
  bar.leave = button(bar, 'leave', 'Sair', function() send('leave') end)
  bar.auto = button(bar, 'auto', 'Auto', function() send('auto') end)
  bar.race = button(bar, 'race', 'Raca', function() showRaces() end)
  bar:hide()
end

-- Match panel under the bar: time, halls of both teams, kills, respawn.
local function createHud()
  if hud then return end
  local mapPanel = modules.game_interface.getMapPanel()
  hud = g_ui.createWidget('UIWidget', mapPanel)
  hud:setId('raceWarHud')
  hud:setWidth(470)
  hud:setHeight(64)
  hud:addAnchor(AnchorTop, 'parent', AnchorTop)
  hud:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
  hud:setMarginTop(32)
  hud:setBackgroundColor('#00000088')
  hud:setPhantom(true)
  local layout = UIVerticalLayout.create(hud)
  layout:setFitChildren(false)
  hud:setLayout(layout)
  hud.top = label(hud, 'top', '', '#f0c860')
  hud.team1 = label(hud, 'team1', '')
  hud.team2 = label(hud, 'team2', '')
  hud.me = label(hud, 'me', '', '#b0b0b0')
  for _, child in ipairs(hud:getChildren()) do child:setMarginLeft(6) child:setPhantom(true) end
  hud:hide()
end

local function phaseText(data)
  if data.phase == 'choose' then return 'Escolha uma raca' end
  if data.phase == 'queue' then
    return string.format('Fila %d/%d (%ds)', data.queue or 0, data.needed or 6, data.waited or 0)
  end
  if data.phase == 'match' then return (data.raceName or '') .. ' - partida' end
  return string.format('%s - lobby  %dV %dD', data.raceName or '', data.wins or 0, data.losses or 0)
end

local function applyState(data)
  state = data
  createBar()
  bar:show()
  bar.status:setText(phaseText(data))
  bar.play:setVisible(data.phase == 'lobby')
  bar.leave:setVisible(data.phase == 'queue' or data.phase == 'match')
  bar.leave:setText(data.phase == 'match' and 'Desistir' or 'Sair da fila')
  bar.auto:setVisible(data.phase == 'match')
  bar.auto:setText(data.auto and 'Auto: on' or 'Auto: off')
  bar.race:setVisible(data.phase == 'lobby' or data.phase == 'choose')
  if data.phase ~= 'match' and hud then hud:hide() end
  if data.phase == 'choose' then showRaces() end
end

local function hallsText(team)
  local parts = {}
  for _, hall in ipairs(team.halls or {}) do
    local hp = tonumber(hall.hp) or 0
    local text = hp > 0 and string.format('%s %d%%', hall.race, math.floor(hp * 100 / math.max(1, hall.max or 1))) or (hall.race .. ' X')
    parts[#parts + 1] = text
  end
  return team.name .. ': ' .. table.concat(parts, '  |  ')
end

local function applyHud(data)
  createHud()
  hud:show()
  local left = tonumber(data.left) or 0
  hud.top:setText(string.format('%02d:%02d   Voce: time %s, linha %d', math.floor(left / 60), left % 60,
    data.teams and data.teams[data.team] and data.teams[data.team].name or '?', data.lane or 0))
  if data.teams then
    for i = 1, 2 do
      local widget = hud['team' .. i]
      widget:setText(hallsText(data.teams[i]))
      widget:setColor(data.teams[i].color or '#e8e8e8')
    end
  end
  local me = string.format('Abates %d   Quedas %d', data.kills or 0, data.deaths or 0)
  if (data.respawn or 0) > 0 then me = me .. string.format('   Voltando em %ds', data.respawn) end
  hud.me:setText(me)
  if bar then bar.auto:setText(data.auto and 'Auto: on' or 'Auto: off') end
end

local function fillRaces(data)
  races = data.races or {}
  if not raceWindow then return end
  local grid = raceWindow:getChildById('grid')
  grid:destroyChildren()
  for _, race in ipairs(races) do
    local card = g_ui.createWidget('RaceCard', grid)
    card.creature:setOutfit({type = race.lookType})
    card.name:setText(race.name)
    card.stats:setText(string.format('Vida %d  Vel %d\nDano %s  Alc. %d', race.health, race.speed, race.damage, race.range))
    card:setOn(race.key == data.current)
    card.onHoverChange = function(widget, hovered)
      if hovered then raceWindow:getChildById('description'):setText(race.name .. ': ' .. (race.description or '')) end
    end
    card.onClick = function()
      send('pick:' .. race.key)
      hideRaces()
    end
  end
end

function showRaces()
  if not raceWindow then return end
  if #races == 0 then send('sync') end
  raceWindow:show()
  raceWindow:raise()
  raceWindow:focus()
end

function hideRaces()
  if raceWindow then raceWindow:hide() end
end

local function onOpcode(protocol, opcode, buffer)
  if type(buffer) ~= 'string' then return end
  local ok, data = pcall(json.decode, buffer)
  if not ok or type(data) ~= 'table' then return end
  if data.t == 'races' then
    fillRaces(data)
  elseif data.t == 'state' then
    applyState(data)
  elseif data.t == 'hud' then
    applyHud(data)
  elseif data.t == 'end' then
    if hud then
      hud.top:setText((data.text or '') .. string.format('   (%d abates, %d quedas)', data.kills or 0, data.deaths or 0))
    end
  end
end

local function onGameStart()
  races = {}
  send('sync')
end

local function onGameEnd()
  hideRaces()
  if bar then bar:hide() end
  if hud then hud:hide() end
end

function init()
  raceWindow = g_ui.displayUI('racewar')
  raceWindow:hide()
  ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode, true)
  connect(g_game, {onGameStart = onGameStart, onGameEnd = onGameEnd})
  if g_game.isOnline() then onGameStart() end
end

function terminate()
  disconnect(g_game, {onGameStart = onGameStart, onGameEnd = onGameEnd})
  ProtocolGame.unregisterExtendedOpcode(OPCODE)
  if bar then bar:destroy() bar = nil end
  if hud then hud:destroy() hud = nil end
  if raceWindow then raceWindow:destroy() raceWindow = nil end
end
