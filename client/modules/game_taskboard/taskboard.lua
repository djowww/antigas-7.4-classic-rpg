-- Task board of the depots. The server draws 3 hunting tasks for the level
-- range of the character and sends them when the board is used (opcode 140);
-- the second tab lists the bounties on player killers.
local OPCODE = 140
local GOLD_COIN, CHEST = 3031, 2472
local COIN_PILE = 100 -- drawn as the big pile
-- Pictures of the hunting places, one per monster: 398x176 in colour and, to the
-- right of it, the middle of the same picture in grey (104 wide) for idle tasks.
local SCENES = '/images/taskboard/scenes/'
local SCENE_WIDTH, SCENE_HEIGHT = 398, 176
local OFFER_WIDTH, IDLE_WIDTH, GAP = 202, 104, 7
local WANTED_WIDTH, WANTED_PER_PAGE = 103, 6
local ONLINE_COLOR, OFFLINE_COLOR = '#8FD07A', '#E4E0D2'

local window
local state
local wanted
local tab = 'tasks'
local wantedPage = 1
local timerEvent
local syncEvent
local resetAt = 0
local tracker

local function formatNumber(value)
  local text = tostring(math.floor(tonumber(value) or 0))
  local formatted = text:reverse():gsub('(%d%d%d)', '%1,'):reverse()
  if formatted:sub(1, 1) == ',' then formatted = formatted:sub(2) end
  return formatted
end

local function send(data)
  local protocol = g_game.getProtocolGame()
  if protocol and g_game.isOnline() then
    protocol:sendExtendedOpcode(OPCODE, json.encode(data))
  end
end

local function outfitOf(look)
  look = type(look) == 'table' and look or {}
  return {type = tonumber(look[1]) or 0, head = tonumber(look[2]) or 0, body = tonumber(look[3]) or 0,
    legs = tonumber(look[4]) or 0, feet = tonumber(look[5]) or 0}
end

local function timeText(seconds)
  seconds = math.max(0, seconds)
  return string.format('%02d:%02d:%02d', math.floor(seconds / 3600), math.floor(seconds % 3600 / 60), seconds % 60)
end

-- Active task counter on the game screen, under the signal plaque: the
-- kills left without opening the board again.
local function refreshTracker()
  local active = state and tonumber(state.active) or 0
  local offer = active > 0 and type(state.offers) == 'table' and state.offers[active] or nil
  if not offer then
    if tracker then tracker:hide() end
    return
  end
  local root = modules.game_interface and modules.game_interface.getRootPanel and modules.game_interface.getRootPanel()
  if not root then return end
  if not tracker or tracker:isDestroyed() then
    tracker = g_ui.createWidget('TaskTracker', root)
    if not tracker then return end
    if root:getChildById('netPlaque') then
      tracker:addAnchor(AnchorTop, 'netPlaque', AnchorBottom)
      tracker:addAnchor(AnchorLeft, 'netPlaque', AnchorLeft)
    else
      tracker:addAnchor(AnchorTop, 'parent', AnchorTop)
      tracker:addAnchor(AnchorLeft, 'gameLeftPanels', AnchorRight)
      tracker:setMarginLeft(4)
    end
  end
  local total, kills = tonumber(offer.kills) or 0, tonumber(state.kills) or 0
  tracker:setText(string.format('Task: %s %d / %d  (%d left)', tostring(offer.name), kills, total, math.max(0, total - kills)))
  tracker:show()
end

local function refreshTimer()
  if not window or not state then return end
  local left = timeText(resetAt - os.time())
  window.timer:setText(left)
  if tab == 'tasks' then
    window.board.empty.text:setText('New tasks in ' .. left)
  end
end

local function setCoins(widget)
  widget:setItemId(GOLD_COIN)
  widget:setItemCount(COIN_PILE)
  widget:setShowCount(false)
end

-- Shortens a text that does not fit in its label; the tooltip has it whole.
local function fitText(label, text, width)
  label:setText(text)
  while label:getTextSize().width > width and #text > 1 do
    text = text:sub(1, -2)
    label:setText(text .. '...')
  end
end

-- The hunting place of the monster. A monster without a picture (a server with
-- other tasks) stands on a plain floor.
local function setScene(widget, offer, idle)
  local file = SCENES .. tostring(offer.name):lower():gsub('[^a-z]', '')
  if g_resources.fileExists(file .. '.png') then
    local width = widget:getWidth()
    local x = idle and SCENE_WIDTH or math.floor((SCENE_WIDTH - width) / 2)
    widget.picture:setImageSource(file)
    widget.picture:setImageClip({x = x, y = 0, width = width, height = SCENE_HEIGHT})
  else
    widget.creature:setOutfit(outfitOf(offer.look))
    widget.creature:setVisible(true)
    if idle then widget.creature:setOpacity(0.4) end
  end
end

local function showEmpty(title, text)
  local empty = window.board.empty
  empty:setVisible(title ~= nil)
  empty.title:setText(title or '')
  empty.text:setText(text or '')
end

local function addPanel(style, parent, x)
  local widget = g_ui.createWidget(style, parent)
  widget:addAnchor(AnchorTop, 'parent', AnchorTop)
  widget:addAnchor(AnchorLeft, 'parent', AnchorLeft)
  widget:setMarginLeft(x)
  return widget
end

local function addOffer(parent, offer, slot, x, width)
  local panel = addPanel('TaskOffer', parent, x)
  panel:setWidth(width)
  setScene(panel, offer)
  panel.kills:setText('x' .. tostring(offer.kills))
  panel.name:setText(tostring(offer.name))
  panel.xp:setText(formatNumber(offer.xp) .. ' xp')
  setCoins(panel.coin)
  panel.gold:setText(formatNumber(offer.gold))
  panel.coin:setPhantom(false)
  panel.coin:setTooltip('Paid on the last kill.')
  panel.action.onClick = function() send({a = 'take', slot = slot}) end
  return panel
end

local function refreshTasks()
  local board = window.board
  board.tasks:destroyChildren()
  local offers = type(state.offers) == 'table' and state.offers or {}
  local active = tonumber(state.active) or 0
  if offers[active] then
    -- The task in progress opens wide, the others wait in grey beside it.
    local offer = offers[active]
    local kills, total = tonumber(state.kills) or 0, math.max(1, tonumber(offer.kills) or 1)
    local panel = addOffer(board.tasks, offer, active, 0, SCENE_WIDTH)
    panel.kills:setText(tostring(kills))
    panel.total:setText('/ ' .. total)
    panel.bar:setVisible(true)
    local fill = math.floor((SCENE_WIDTH - 20) * math.min(1, kills / total))
    panel.bar.fill:setVisible(fill > 0)
    panel.bar.fill:setWidth(math.max(1, fill))
    panel.action:setText('Drop')
    panel.action:setTooltip('Gives up this task. The progress is lost.')
    panel.action.onClick = function() send({a = 'drop'}) end
    local x = SCENE_WIDTH + GAP
    for slot, other in ipairs(offers) do
      if slot ~= active then
        local idle = addPanel('TaskIdle', board.tasks, x)
        setScene(idle, other, true)
        idle.kills:setText('x' .. tostring(other.kills))
        fitText(idle.name, tostring(other.name), IDLE_WIDTH - 4)
        idle:setTooltip(tostring(other.name))
        x = x + IDLE_WIDTH + GAP
      end
    end
  else
    for slot, offer in ipairs(offers) do
      addOffer(board.tasks, offer, slot, (slot - 1) * (OFFER_WIDTH + GAP), OFFER_WIDTH)
    end
  end

  local done, limit = tonumber(state.done) or 0, tonumber(state.limit) or 3
  if #offers == 0 then
    showEmpty(done .. ' / ' .. limit)
  else
    showEmpty()
  end
  window.status:setVisible(false)
  for index = 1, 3 do
    local pip = window['pip' .. index]
    pip:setVisible(index <= limit)
    pip:setOn(index <= done)
    pip:setTooltip(string.format('Tasks today: %d of %d', done, limit))
  end
  window.chest:setVisible(true)
  window.chest:setItemId(CHEST)
  window.chest:setTooltip(string.format('Daily bonus: finish %d tasks in one day\nand receive a random ring or amulet.', limit))
  window.timer:setVisible(true)
  window.timer:setTooltip('Time left until the new day.')
  for _, id in ipairs({'previousButton', 'page', 'nextButton'}) do window[id]:setVisible(false) end
  local maxLevel = tonumber(state.max) or 0
  window.range:setText(string.format('%s %s', tostring(state.range or ''),
    maxLevel > 0 and (tostring(state.min) .. '-' .. maxLevel) or (tostring(state.min) .. '+')))
  refreshTimer()
end

local function refreshWanted()
  local board = window.board
  board.wanted.list:destroyChildren()
  local list = wanted and type(wanted.list) == 'table' and wanted.list or {}
  local pages = math.max(1, math.ceil(#list / WANTED_PER_PAGE))
  wantedPage = math.max(1, math.min(wantedPage, pages))
  for column = 1, WANTED_PER_PAGE do
    local entry = list[(wantedPage - 1) * WANTED_PER_PAGE + column]
    if not entry then break end
    local card = addPanel('WantedPlayer', board.wanted.list, (column - 1) * WANTED_WIDTH)
    local online = tonumber(entry.online) == 1
    card.creature:setOutfit(outfitOf(entry.look))
    fitText(card.name, tostring(entry.name), WANTED_WIDTH - 6)
    card.name:setColor(online and ONLINE_COLOR or OFFLINE_COLOR)
    card.level:setText('Level ' .. tostring(entry.level))
    setCoins(card.coin)
    card.gold:setText(formatNumber(entry.gold))
    card.divider:setVisible(column < WANTED_PER_PAGE)
    card:setTooltip(string.format('%s (%s)\nBounty: %s gold\nKill this player to receive it in your backpack.',
      tostring(entry.name), online and 'online' or 'offline', formatNumber(entry.gold)))
  end
  if wanted and #list == 0 then
    showEmpty('0', 'Nobody is wanted right now.')
  else
    showEmpty()
  end
  local mine = wanted and tonumber(wanted.mine) or 0
  window.status:setVisible(true)
  window.status:setText(mine > 0 and ('Bounty on your head: ' .. formatNumber(mine) .. ' gold')
    or string.format('Unjustified kill: %s gold x level on your head', formatNumber(wanted and wanted.perLevel or 100)))
  for index = 1, 3 do window['pip' .. index]:setVisible(false) end
  window.chest:setVisible(false)
  window.timer:setVisible(false)
  window.range:setText('')
  for _, id in ipairs({'previousButton', 'page', 'nextButton'}) do window[id]:setVisible(pages > 1) end
  window.page:setText(wantedPage .. ' / ' .. pages)
  window.previousButton:setEnabled(wantedPage > 1)
  window.nextButton:setEnabled(wantedPage < pages)
end

function turnPage(step)
  wantedPage = wantedPage + step
  if window and tab == 'wanted' then refreshWanted() end
end

local function refresh()
  if not window then return end
  window.tasksTab:setOn(tab == 'tasks')
  window.wantedTab:setOn(tab == 'wanted')
  window.board.tasks:setVisible(tab == 'tasks')
  window.board.wanted:setVisible(tab == 'wanted')
  if tab == 'tasks' then
    if state then refreshTasks() end
  else
    refreshWanted()
  end
end

function setTab(name)
  tab = name
  wantedPage = 1
  if name == 'wanted' then send({a = 'wanted'}) end
  refresh()
end

function hide()
  if timerEvent then
    removeEvent(timerEvent)
    timerEvent = nil
  end
  if window then window:hide() end
end

local function show()
  tab = 'tasks'
  refresh()
  window:show()
  window:raise()
  window:focus()
  if not timerEvent then
    timerEvent = cycleEvent(refreshTimer, 1000)
  end
end

local function onOpcode(protocol, opcode, buffer)
  if not window or type(buffer) ~= 'string' then return end
  local ok, data = pcall(json.decode, buffer)
  if not ok or type(data) ~= 'table' then return end
  if data.a == 'state' then
    state = data
    resetAt = os.time() + (tonumber(data.reset) or 0)
    refreshTracker()
    if tonumber(data.open) == 1 then
      if data.town and data.town ~= '' then
        window:setText('Task board of ' .. tostring(data.town))
      end
      show()
    elseif window:isVisible() then
      refresh()
    end
  elseif data.a == 'kill' then
    if state then
      state.kills = tonumber(data.kills) or state.kills
      refreshTracker()
      if window:isVisible() and tab == 'tasks' then refreshTasks() end
    end
  elseif data.a == 'wanted' then
    wanted = data
    if window:isVisible() and tab == 'wanted' then refreshWanted() end
  end
end

local function reset()
  hide()
  state, wanted = nil, nil
  if syncEvent then removeEvent(syncEvent); syncEvent = nil end
  if tracker then tracker:destroy(); tracker = nil end
end

-- After login the server sends the active task (if any) for the counter.
local function online()
  if syncEvent then removeEvent(syncEvent) end
  syncEvent = scheduleEvent(function()
    syncEvent = nil
    send({a = 'sync'})
  end, 1500)
end

function init()
  window = g_ui.displayUI('taskboard')
  window:hide()
  connect(g_game, {onGameStart = online, onGameEnd = reset})
  ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode, true)
  if g_game.isOnline() then online() end
end

function terminate()
  disconnect(g_game, {onGameStart = online, onGameEnd = reset})
  ProtocolGame.unregisterExtendedOpcode(OPCODE)
  reset()
  if window then window:destroy() end
  window = nil
end
