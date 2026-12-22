-- "How to get there" of the Hunting Guide: a trail from the nearest temple to
-- the hunting place. Only this client draws it, so only this player sees it:
-- gold steps on the game screen, dots on the minimap and a ring around every
-- stair, ladder, rope spot or boat NPC on the way (gamelib/ui/uiminimap.lua).
-- The routes come from data/routes.lua, built from the server map by
-- tools/generate/generate-hunt-routes.py.

local STEP_IMAGE = '/images/ui/route_step'
local MARK_IMAGE = '/images/ui/route_mark'
local VIEW_X, VIEW_Y = 10, 8 -- tiles around the player that get a step
local REFRESH_MS = 250
local ANIM_MS = 40
-- Steps swell and shrink one after the other, as a wave that runs toward the
-- hunt; the ring of a stair or boat NPC breathes like a balloon and sends a
-- fading ripple out around the spot.
local STEP_PERIOD, STEP_WAVE = 1100, 0.55
local MARK_PERIOD, RIPPLE_PERIOD = 1300, 1300
local ARRIVE_DISTANCE = 3
local HINT_DISTANCE = 2
local STEPS = {n = {0, -1}, e = {1, 0}, s = {0, 1}, w = {-1, 0}, a = {1, -1}, b = {1, 1}, c = {-1, 1}, d = {-1, -1}}
local MARK_TEXT = {
	up = 'Go up the stairs here.',
	down = 'Go down here.',
	ladder = 'Use the ladder to climb up.',
	grate = 'Use the sewer grate to go down.',
	rope = 'Use a rope on this spot to climb up.',
	shovel = 'Use a shovel here, then go down the hole.',
	pick = 'Use a pick here, then go down the hole.',
	teleport = 'Step into the teleport.',
	lever = 'Pull this lever to open the way.',
}

local routes
local active
local tileWidgets = {}
local refreshEvent
local animEvent
local hinted = {}

local function key(x, y, z)
	return x .. ',' .. y .. ',' .. z
end

local function loadRoutes()
	if not routes then
		local ok, data = pcall(dofile, '/modules/game_wiki/data/routes.lua')
		routes = ok and type(data) == 'table' and data or {}
	end
	return routes
end

local function markText(mark)
	if mark.k == 'boat' then
		local price = (mark.price or 0) > 0 and string.format(' (%d gp)', mark.price) or ''
		return string.format('Travel with %s: say hi, %s, yes%s.', mark.npc, mark.say, price)
	end
	return MARK_TEXT[mark.k] or 'Go on from here.'
end

local function groundScale()
	local interface = modules.game_interface
	local panel = interface and interface.getMapPanel and interface.getMapPanel()
	if not panel or not panel.getVisibleDimension then return 1 end
	local dimension = panel:getVisibleDimension()
	if not dimension or dimension.width < 1 or dimension.height < 1 then return 1 end
	local scale = math.min(panel:getWidth() / (dimension.width * 32), panel:getHeight() / (dimension.height * 32))
	if scale ~= scale or scale < 0.25 then return 1 end
	return math.min(scale, 4)
end

local function place(widget, scale, factor)
	local size = math.max(2, math.floor(32 * scale * (factor or 1) + 0.5))
	if widget.routeSize == size then return end
	widget.routeSize = size
	widget:setSize({width = size, height = size})
	-- A tile widget is centered 32 pixels right and below the tile origin.
	local margin = math.floor(size * 0.5 - 32 + 0.5)
	widget:setMarginLeft(margin)
	widget:setMarginTop(margin)
end

local function wave(now, period, shift)
	return 0.5 + 0.5 * math.sin((now / period - (shift or 0)) * 2 * math.pi)
end


-- One frame of the animation: only the widgets already on the screen.
local function animate()
	animEvent = nil
	if not active then return end
	local now = g_clock.millis()
	local scale = groundScale()
	for _, entry in pairs(tileWidgets) do
		local widget = entry.widget
		if not widget:isDestroyed() then
			if entry.image == MARK_IMAGE then
				local breath = wave(now, MARK_PERIOD)
				place(widget, scale, 0.8 + 0.35 * breath)
				widget:setOpacity(0.75 + 0.25 * breath)
				local ripple = entry.ripple
				if ripple and not ripple:isDestroyed() then
					local grow = (now % RIPPLE_PERIOD) / RIPPLE_PERIOD
					local size = math.max(2, math.floor(widget:getWidth() * (1 + 0.9 * grow) + 0.5))
					ripple:setSize({width = size, height = size})
					ripple:setOpacity(0.7 * (1 - grow))
				end
			else
				local swell = wave(now, STEP_PERIOD, (entry.n or 0) * STEP_WAVE / 6)
				place(widget, scale, 0.55 + 0.55 * swell)
				widget:setOpacity(0.6 + 0.4 * swell)
			end
		end
	end
	local minimap = modules.game_minimap and modules.game_minimap.minimapWidget
	if minimap and minimap.routeFlags then
		local breath = wave(now, MARK_PERIOD)
		for _, flag in pairs(minimap.routeFlags) do
			if flag.routeRing and not flag:isDestroyed() then flag:setOpacity(0.45 + 0.55 * breath) end
		end
	end
	animEvent = scheduleEvent(animate, ANIM_MS)
end

local function dropWidget(entry)
	local widget, tile = entry.widget, entry.tile
	if widget:isDestroyed() then return end
	if tile and tile:getWidget() == widget then tile:removeWidget() else widget:destroy() end
end

local function clearTiles()
	for _, entry in pairs(tileWidgets) do dropWidget(entry) end
	tileWidgets = {}
end

-- Tile widgets are drawn above the whole map, so a step or ring must follow the
-- floors the client actually shows: never through a roof or an upper floor
-- the player cannot see past (the same rule as game_groundrarity's halo).
-- OTClient binds isDontHide and blockProjectile on ThingType, not on Thing.
local function typeFlag(thing, name)
  local method = thing[name]
  if method then return method(thing) end
  if not thing:isItem() then return false end
  local thingType = g_things.getThingType(thing:getId(), ThingCategoryItem)
  method = thingType and thingType[name]
  return method and method(thingType) or false
end

local function limitsView(tile, freeView)
  local first = tile and tile:getThing(0)
  if not first or typeFlag(first, 'isDontHide') then return false end
  if first:isGround() then return true end
  return first:isOnBottom() and (freeView or typeFlag(first, 'blockProjectile'))
end

-- Also used by game_npcballoon.
function firstVisibleFloor(camera)
  local first = camera.z > 7 and math.max(camera.z - 2, 8) or 0
  for ix = -1, 1 do
    for iy = -1, 1 do
      if first >= camera.z then return first end
      local pos = {x=camera.x + ix, y=camera.y + iy, z=camera.z}
      local free = g_map.isLookPossible(pos)
      if (ix == 0 and iy == 0) or (math.abs(ix) ~= math.abs(iy) and free) then
        local upper = {x=pos.x, y=pos.y, z=pos.z}
        local covered = {x=pos.x, y=pos.y, z=pos.z}
        while upper.z > 0 and upper.z - 1 >= first do
          upper.z = upper.z - 1
          covered = {x=covered.x + 1, y=covered.y + 1, z=covered.z - 1}
          if limitsView(g_map.getTile(upper), not free) then first = upper.z + 1; break end
          if limitsView(g_map.getTile(covered), free) then first = covered.z + 1; break end
        end
      end
    end
  end
  return first
end

function spotVisible(position, firstFloor)
	-- Whatever is drawn on a shown floor above, at the spot drawn over this
	-- tile (a ground, a roof edge or a wall), hides the step.
	local pos = {x = position.x, y = position.y, z = position.z}
	while pos.z > firstFloor do
		pos = {x = pos.x + 1, y = pos.y + 1, z = pos.z - 1}
		local tile = g_map.getTile(pos)
		if tile and tile:getGround() then return false end
		local first = tile and tile:getThing(0)
		if first and not typeFlag(first, 'isDontHide') and (typeFlag(first, 'isGroundBorder') or first:isOnBottom()) then return false end
	end
	return true
end

-- Steps and rings on the game screen, only around the player.
local function refreshTiles()
	refreshEvent = nil
	if not active then return end
	local player = g_game.isOnline() and g_game.getLocalPlayer()
	local pos = player and player:getPosition()
	if not pos then
		refreshEvent = scheduleEvent(refreshTiles, REFRESH_MS)
		return
	end
	local scale = groundScale()
	local wanted = {}
	local firstFloor = firstVisibleFloor(pos)
	local function want(x, y, z, image, n)
		if z ~= pos.z or math.abs(x - pos.x) > VIEW_X or math.abs(y - pos.y) > VIEW_Y then return end
		if not spotVisible({x = x, y = y, z = z}, firstFloor) then return end
		local k = key(x, y, z)
		if not wanted[k] or image == MARK_IMAGE then wanted[k] = {x = x, y = y, z = z, image = image, n = n} end
	end
	for _, point in ipairs(active.points[pos.z] or {}) do want(point.x, point.y, point.z, STEP_IMAGE, point.n) end
	for _, mark in ipairs(active.marks) do want(mark.pos.x, mark.pos.y, mark.pos.z, MARK_IMAGE) end

	for k, entry in pairs(tileWidgets) do
		local spot = wanted[k]
		local tile = spot and g_map.getTile(spot)
		if not spot or entry.widget:isDestroyed() or tile ~= entry.tile or tile:getWidget() ~= entry.widget or entry.image ~= spot.image then
			dropWidget(entry)
			tileWidgets[k] = nil
		end
	end
	for k, spot in pairs(wanted) do
		local entry = tileWidgets[k]
		if not entry then
			local tile = g_map.getTile(spot)
			-- A tile holds one widget: a rare item's glint keeps its place.
			if tile and not tile:getWidget() then
				local widget = g_ui.createWidget('UIWidget')
				widget:setPhantom(true)
				widget:setFocusable(false)
				widget:setImageSource(spot.image)
				place(widget, scale, 0.8)
				tile:setWidget(widget)
				entry = {widget = widget, tile = tile, image = spot.image, n = spot.n}
				if spot.image == MARK_IMAGE then
					local ripple = g_ui.createWidget('UIWidget', widget)
					ripple:setPhantom(true)
					ripple:setFocusable(false)
					ripple:setImageSource(MARK_IMAGE)
					ripple:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
					ripple:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
					entry.ripple = ripple
				end
				tileWidgets[k] = entry
			end
		end
	end

	-- What to do at a stair, ladder or boat, once, when the player gets there.
	for _, mark in ipairs(active.marks) do
		local mpos = mark.pos
		if mpos.z == pos.z and not hinted[mark] and math.max(math.abs(mpos.x - pos.x), math.abs(mpos.y - pos.y)) <= HINT_DISTANCE then
			hinted[mark] = true
			if modules.game_textmessage then modules.game_textmessage.displayGameMessage(mark.text) end
		end
	end
	local last = active.last
	if last.z == pos.z and math.max(math.abs(last.x - pos.x), math.abs(last.y - pos.y)) <= ARRIVE_DISTANCE then
		local name = active.name
		HuntRoute.stop()
		if modules.game_textmessage then
			modules.game_textmessage.displayGameMessage(string.format('You reached the %s hunt. Good hunting!', name))
		end
		return
	end
	refreshEvent = scheduleEvent(refreshTiles, REFRESH_MS)
end

local function refreshMinimap()
	local minimap = modules.game_minimap and modules.game_minimap.minimapWidget
	if minimap and minimap.updateRouteFlags then minimap:updateRouteFlags() end
end

HuntRoute = {}
_G.HuntRoute = HuntRoute

function HuntRoute.get()
	return active
end

-- The route data of a Hunting Guide place, or nil when no road leads there.
function HuntRoute.find(hunt)
	return loadRoutes()[key(hunt.x, hunt.y, hunt.z)]
end

function HuntRoute.isActive(hunt)
	return active ~= nil and hunt ~= nil and active.key == key(hunt.x, hunt.y, hunt.z)
end

function HuntRoute.start(hunt)
	local data = HuntRoute.find(hunt)
	if not data then return nil end
	HuntRoute.stop()
	local route = {key = key(hunt.x, hunt.y, hunt.z), name = hunt.name, from = data.from, partial = data.partial, points = {}, marks = {}}
	local n = 0
	for _, walk in ipairs(data.path) do
		local x, y, z = walk[1], walk[2], walk[3]
		local floor = route.points[z]
		if not floor then floor = {} route.points[z] = floor end
		local function add()
			n = n + 1
			floor[#floor + 1] = {x = x, y = y, z = z, n = n}
		end
		add()
		for step in walk[4]:gmatch('.') do
			local dir = STEPS[step]
			if dir then
				x, y = x + dir[1], y + dir[2]
				add()
			end
		end
		route.last = {x = x, y = y, z = z}
	end
	route.first = {x = data.path[1][1], y = data.path[1][2], z = data.path[1][3]}
	for _, mark in ipairs(data.marks or {}) do
		local entry = {pos = {x = mark.x, y = mark.y, z = mark.z}, k = mark.k, npc = mark.npc, say = mark.say, price = mark.price}
		entry.text = markText(entry)
		route.marks[#route.marks + 1] = entry
	end
	active, hinted = route, {}
	refreshMinimap()
	refreshTiles()
	if not animEvent then animate() end
	return route
end

function HuntRoute.stop()
	if refreshEvent then removeEvent(refreshEvent) refreshEvent = nil end
	if animEvent then removeEvent(animEvent) animEvent = nil end
	local wasActive = active ~= nil
	active, hinted = nil, {}
	clearTiles()
	refreshMinimap()
	if wasActive and HuntRoute.onStop then HuntRoute.onStop() end
end
