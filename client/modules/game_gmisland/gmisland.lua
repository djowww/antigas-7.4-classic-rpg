-- Text over the signs of GM Island. The server sends the list to staff only
-- (opcode 147, {{x, y, z, text}, ...} in a few messages, answering "sync"); the
-- texts of the signs in view stay on the screen as static texts of the map.
local OPCODE = 147
local LABEL_COLOR, TOWN_COLOR = '#ffffff', '#f5c542'

local labels = {} -- {pos, text, color, widget = StaticText while on the map}
local syncEvent, updateEvent, redraw

local function hide(label)
  if label.widget then
    g_map.removeThing(label.widget)
    label.widget = nil
  end
end

local function show(label)
  local text = StaticText.create()
  text:setText(label.text)
  text:setColor(label.color)
  g_map.addThing(text, label.pos, -1)
  label.widget = text
end

local function update()
  updateEvent = nil
  if redraw then
    redraw = false
    for _, label in ipairs(labels) do hide(label) end
  end
  local player = g_game.getLocalPlayer()
  local pos = player and player:getPosition()
  if not pos or #labels == 0 then return end
  -- Only what is well inside the view: the client pushes a text of the edge
  -- inwards, over the next one, and drops those of tiles it no longer knows.
  local view = modules.game_interface.getMapPanel():getVisibleDimension()
  local rangeX, rangeY = math.floor(view.width / 2) - 1, math.floor(view.height / 2)
  for _, label in ipairs(labels) do
    local near = label.pos.z == pos.z and math.abs(label.pos.x - pos.x) <= rangeX
      and label.pos.y > pos.y - rangeY and label.pos.y <= pos.y + rangeY
    if near and not label.widget then show(label)
    elseif not near then hide(label) end
  end
end

-- The position changes in the middle of the map message, and the client drops
-- the texts of each tile it reads after that: draw when the message is over.
local function schedule()
  if not updateEvent then updateEvent = scheduleEvent(update, 1) end
end

-- After a teleport every tile was read again.
local function onPositionChange(player, newPos, oldPos)
  if not oldPos or oldPos.z ~= newPos.z or math.abs(oldPos.x - newPos.x) > 1 or math.abs(oldPos.y - newPos.y) > 1 then
    redraw = true
  end
  schedule()
end

local function clear()
  for _, label in ipairs(labels) do hide(label) end
  labels = {}
end

local function onOpcode(protocol, opcode, buffer)
  local ok, list = pcall(json.decode, buffer)
  if not ok or type(list) ~= 'table' then return end
  for _, entry in ipairs(list) do
    local x, y, z, text = unpack(entry)
    if type(text) == 'string' then
      local town = text:sub(1, 1) == '#'
      labels[#labels + 1] = {pos = {x = x, y = y, z = z}, text = town and text:sub(2) or text,
        color = town and TOWN_COLOR or LABEL_COLOR}
    end
  end
  schedule()
end

local function sync()
  clear()
  if syncEvent then removeEvent(syncEvent) end
  syncEvent = scheduleEvent(function()
    syncEvent = nil
    local protocol = g_game.getProtocolGame()
    if protocol and g_game.isOnline() and g_game.getFeature(GameExtendedOpcode) then
      protocol:sendExtendedOpcode(OPCODE, 'sync')
    end
  end, 500)
end

function init()
  ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode, true)
  connect(g_game, {onGameStart = sync, onGameEnd = clear})
  connect(LocalPlayer, {onPositionChange = onPositionChange})
  connect(modules.game_interface.getMapPanel(), {onVisibleDimensionChange = schedule})
  if g_game.isOnline() then sync() end
end

function terminate()
  if syncEvent then removeEvent(syncEvent) syncEvent = nil end
  if updateEvent then removeEvent(updateEvent) updateEvent = nil end
  disconnect(LocalPlayer, {onPositionChange = onPositionChange})
  disconnect(modules.game_interface.getMapPanel(), {onVisibleDimensionChange = schedule})
  disconnect(g_game, {onGameStart = sync, onGameEnd = clear})
  ProtocolGame.unregisterExtendedOpcode(OPCODE)
  clear()
end
