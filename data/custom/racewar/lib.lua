-- Race war mode (prototype). The player picks a race of creature, lives in the
-- cave of that race (the lobby) with the other players of the race, and plays
-- 3v3 matches in an arena: each player has a hall on their lane that sends a
-- wave of creatures of the race every few seconds, and the player walks and
-- fights with them against the halls of the other team (Direct Strike style,
-- with the races of War of Races).
--
-- Rules and how to run it: docs/racewar.md. Values: config.lua.
-- The creatures do not use the monster AI of the engine: monsters ignore the
-- players of this mode (group flag), so every creature of a match stays idle
-- and this file walks it one tile at a time and deals its hits.

RaceWar = RaceWar or {}
RaceWar.config = dofile('data/custom/racewar/config.lua')

local C = RaceWar.config
local S = C.storage
local M = C.match
local A = C.arena

-- State that must survive a script reload.
RaceWar.matches = RaceWar.matches or {}      -- [matchId] = match
RaceWar.byPlayer = RaceWar.byPlayer or {}    -- [playerId] = {match = id, slot = slot}
RaceWar.queue = RaceWar.queue or {}          -- {{pid = id, since = ms}, ...}
RaceWar.arenas = RaceWar.arenas or {}        -- built on startup
RaceWar.speedDelta = RaceWar.speedDelta or {}
RaceWar.clients = RaceWar.clients or {}      -- players whose client has the module
RaceWar.autoPlay = RaceWar.autoPlay or {}    -- [playerId] = true
RaceWar.nextMatchId = RaceWar.nextMatchId or 1

-- Races by key and by the number kept in the storage.
RaceWar.raceList = {}
for key, race in pairs(C.races) do
	race.key = key
	RaceWar.raceList[#RaceWar.raceList + 1] = race
end
table.sort(RaceWar.raceList, function(a, b) return a.order < b.order end)
RaceWar.raceByOrder = {}
for _, race in ipairs(RaceWar.raceList) do
	RaceWar.raceByOrder[race.order] = race
end

local function now()
	return os.mtime()
end

local function dist(a, b)
	return math.max(math.abs(a.x - b.x), math.abs(a.y - b.y))
end

local function sign(v)
	return v > 0 and 1 or (v < 0 and -1 or 0)
end

local function toPosition(t)
	return Position(t.x, t.y, t.z)
end

local function isStaff(player)
	return player:getGroup():getAccess()
end

function RaceWar.isEnabled()
	return C.enabled == true
end

-- Words like "troll", "trolls", "Troll" or "2" pick the same race.
function RaceWar.findRace(text)
	text = (text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	if text == "" then
		return nil
	end
	local number = tonumber(text)
	if number then
		return RaceWar.raceByOrder[number]
	end
	for _, race in ipairs(RaceWar.raceList) do
		if race.key == text or race.name:lower() == text or race.key .. "s" == text then
			return race
		end
	end
	return nil
end

function RaceWar.getRace(player)
	return RaceWar.raceByOrder[player:getStorageValue(S.race)]
end

-- The client shows Latin-1; the texts of this file are UTF-8.
function RaceWar.latin1(text)
	return (text:gsub("([\194\195])([\128-\191])", function(lead, byte)
		return string.char(byte:byte() + (lead == "\195" and 64 or 0))
	end))
end

local function message(player, text, kind)
	player:sendTextMessage(kind or MESSAGE_INFO_DESCR, RaceWar.latin1(text))
end

-- Client module (game_racewar). Nothing is sent to a client that did not ask
-- first, so a client without the module never gets an unknown opcode.
function RaceWar.send(player, data)
	if not RaceWar.clients[player:getId()] then
		return
	end
	player:sendExtendedOpcode(C.opcode, RaceWar.latin1(json.encode(data)))
end

local function cancelTarget(player)
	player:setTarget(nil)
	local msg = NetworkMessage()
	msg:addByte(0xA3)
	msg:sendToPlayer(player)
	msg:delete()
end

-- A free tile near a position for a creature (nil when there is none).
function RaceWar.freeTileNear(center, creature, radius)
	for r = 0, radius or 3 do
		for dx = -r, r do
			for dy = -r, r do
				if math.max(math.abs(dx), math.abs(dy)) == r then
					local pos = Position(center.x + dx, center.y + dy, center.z)
					local tile = Tile(pos)
					if tile and tile:getGround() and tile:getCreatureCount() == 0
							and (not creature or tile:queryAdd(creature) == RETURNVALUE_NOERROR) then
						return pos
					end
				end
			end
		end
	end
	return nil
end

local function moveTo(creature, pos, effect)
	local free = RaceWar.freeTileNear(pos, creature, 4) or pos
	local from = creature:getPosition()
	creature:teleportTo(free)
	if effect then
		from:sendMagicEffect(CONST_ME_POFF)
		free:sendMagicEffect(CONST_ME_TELEPORT)
	end
	return free
end

------------------------------------------------------------------------
-- Race of the player
------------------------------------------------------------------------

local function saveOriginalLook(player)
	if player:getStorageValue(S.lookType) > 0 then
		return
	end
	local outfit = player:getOutfit()
	player:setStorageValue(S.lookType, outfit.lookType)
	player:setStorageValue(S.lookHead, outfit.lookHead)
	player:setStorageValue(S.lookBody, outfit.lookBody)
	player:setStorageValue(S.lookLegs, outfit.lookLegs)
	player:setStorageValue(S.lookFeet, outfit.lookFeet)
	player:setStorageValue(S.healthMax, player:getMaxHealth())
end

-- The race speed replaces the speed of the level; haste and paralyze still add to it.
local function setSpeed(player, wanted)
	local pid = player:getId()
	local old = RaceWar.speedDelta[pid] or 0
	local delta = wanted - player:getBaseSpeed()
	if delta == old then
		return
	end
	player:changeSpeed(delta - old)
	RaceWar.speedDelta[pid] = delta ~= 0 and delta or nil
end

-- Look, health and speed of the race.
function RaceWar.applyRace(player, heal)
	local race = RaceWar.getRace(player)
	if not race then
		return
	end
	saveOriginalLook(player)
	if player:getOutfit().lookType ~= race.player.lookType then
		player:setOutfit({lookType = race.player.lookType, lookHead = 0, lookBody = 0, lookLegs = 0, lookFeet = 0, lookAddons = 0, lookTypeEx = 0})
	end
	if player:getMaxHealth() ~= race.player.health then
		player:setMaxHealth(race.player.health)
	end
	if heal then
		player:addHealth(player:getMaxHealth())
	end
	setSpeed(player, race.player.speed)
end

-- Back to the character of the normal game (the mode was turned off).
function RaceWar.restoreHuman(player)
	if player:getGroup():getId() == C.group then
		player:setGroup(Group(C.normalGroup))
	end
	local lookType = player:getStorageValue(S.lookType)
	if lookType > 0 then
		player:setOutfit({lookType = lookType, lookHead = math.max(0, player:getStorageValue(S.lookHead)),
			lookBody = math.max(0, player:getStorageValue(S.lookBody)), lookLegs = math.max(0, player:getStorageValue(S.lookLegs)),
			lookFeet = math.max(0, player:getStorageValue(S.lookFeet)), lookAddons = 0, lookTypeEx = 0})
		local healthMax = player:getStorageValue(S.healthMax)
		if healthMax > 0 then
			player:setMaxHealth(healthMax)
		end
		player:setStorageValue(S.lookType, -1)
	end
	player:setSkull(SKULL_NONE)
end

------------------------------------------------------------------------
-- Lobbies
------------------------------------------------------------------------

local function playersNear(pos, radius)
	local count = 0
	for _, other in ipairs(Game.getPlayers()) do
		local p = other:getPosition()
		if p.z == pos.z and dist(p, pos) <= radius then
			count = count + 1
		end
	end
	return count
end

-- The first cave of the race with room; the last one when all are full.
function RaceWar.lobbyFor(race)
	for _, lobby in ipairs(race.lobbies) do
		if playersNear(lobby.pos, 15) < (lobby.capacity or 25) then
			return lobby
		end
	end
	return race.lobbies[#race.lobbies]
end

function RaceWar.inLobby(player)
	local race = RaceWar.getRace(player)
	if not race then
		return false
	end
	local pos = player:getPosition()
	for _, lobby in ipairs(race.lobbies) do
		if lobby.pos.z == pos.z and dist(lobby.pos, pos) <= 20 then
			return true
		end
	end
	return false
end

function RaceWar.sendToLobby(player)
	local race = RaceWar.getRace(player)
	if not race then
		return
	end
	local lobby = RaceWar.lobbyFor(race)
	moveTo(player, toPosition(lobby.pos), true)
	message(player, string.format("Lobby dos %s: %s. Diga !play para entrar na fila de uma partida 3v3.", race.name, lobby.name))
end

function RaceWar.pickRace(player, text)
	if RaceWar.byPlayer[player:getId()] then
		message(player, "Você não pode trocar de raça durante uma partida.")
		return false
	end
	local race = RaceWar.findRace(text)
	if not race then
		RaceWar.sendRaceList(player)
		return false
	end
	RaceWar.leaveQueue(player, true)
	player:setStorageValue(S.race, race.order)
	RaceWar.applyRace(player, true)
	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
	message(player, string.format("Você agora é da raça %s.", race.name), MESSAGE_EVENT_ADVANCE)
	RaceWar.sendToLobby(player)
	RaceWar.sendState(player)
	return true
end

function RaceWar.sendRaceList(player)
	local names = {}
	for _, race in ipairs(RaceWar.raceList) do
		names[#names + 1] = string.format("%d %s", race.order, race.key)
	end
	message(player, "Escolha sua raça com !raca <nome>: " .. table.concat(names, ", ") .. ".")
	local races = {}
	for _, race in ipairs(RaceWar.raceList) do
		local attack = race.player.attack
		races[#races + 1] = {key = race.key, name = race.name, description = race.description,
			lookType = race.player.lookType, health = race.player.health, speed = race.player.speed,
			damage = attack.min .. "-" .. attack.max, range = attack.range}
	end
	local current = RaceWar.getRace(player)
	RaceWar.send(player, {t = "races", races = races, current = current and current.key or ""})
end

------------------------------------------------------------------------
-- Queue
------------------------------------------------------------------------

local function queueIndex(pid)
	for index, entry in ipairs(RaceWar.queue) do
		if entry.pid == pid then
			return index
		end
	end
	return nil
end

function RaceWar.joinQueue(player)
	local pid = player:getId()
	if not RaceWar.getRace(player) then
		RaceWar.sendRaceList(player)
		return false
	end
	if RaceWar.byPlayer[pid] then
		message(player, "Você já está numa partida.")
		return false
	end
	if queueIndex(pid) then
		message(player, string.format("Você já está na fila (%d de %d).", #RaceWar.queue, M.teamSize * 2))
		return false
	end
	RaceWar.queue[#RaceWar.queue + 1] = {pid = pid, since = now()}
	message(player, string.format("Na fila do 3v3 (%d de %d). Se faltar gente, bots completam em %d segundos. !sair sai da fila.",
		#RaceWar.queue, M.teamSize * 2, M.botFillAfter))
	RaceWar.sendState(player)
	return true
end

function RaceWar.leaveQueue(player, quiet)
	local index = queueIndex(player:getId())
	if not index then
		return false
	end
	table.remove(RaceWar.queue, index)
	if not quiet then
		message(player, "Você saiu da fila.")
	end
	RaceWar.sendState(player)
	return true
end

function RaceWar.sendState(player)
	local pid = player:getId()
	local race = RaceWar.getRace(player)
	local phase = "choose"
	if RaceWar.byPlayer[pid] then
		phase = "match"
	elseif queueIndex(pid) then
		phase = "queue"
	elseif race then
		phase = "lobby"
	end
	local waited = 0
	local index = queueIndex(pid)
	if index then
		waited = math.floor((now() - RaceWar.queue[index].since) / 1000)
	end
	RaceWar.send(player, {t = "state", phase = phase, race = race and race.key or "", raceName = race and race.name or "",
		queue = #RaceWar.queue, needed = M.teamSize * 2, waited = waited, botFill = M.botFillAfter,
		auto = RaceWar.autoPlay[pid] == true,
		wins = math.max(0, player:getStorageValue(S.wins)), losses = math.max(0, player:getStorageValue(S.losses))})
end

------------------------------------------------------------------------
-- Arenas (built on startup, out of the map)
------------------------------------------------------------------------

local function isBorder(x, y)
	return x == 0 or y == 0 or x == A.width - 1 or y == A.height - 1
end

function RaceWar.buildArenas()
	if #RaceWar.arenas > 0 then
		return true
	end
	for index = 1, A.count do
		local base = {x = A.origin.x, y = A.origin.y + (index - 1) * (A.height + A.gap), z = A.origin.z}
		for x = 0, A.width - 1 do
			for y = 0, A.height - 1 do
				if Tile(Position(base.x + x, base.y + y, base.z)) then
					print(string.format(">> Race war: the arena %d would cover an existing tile at %d, %d, %d. Change arena.origin in data/custom/racewar/config.lua.",
						index, base.x + x, base.y + y, base.z))
					return false
				end
			end
		end
		for x = 0, A.width - 1 do
			for y = 0, A.height - 1 do
				local pos = Position(base.x + x, base.y + y, base.z)
				Game.createTile(pos)
				Game.createItem(A.ground, 1, pos)
				if isBorder(x, y) then
					Game.createItem(A.border, 1, pos)
				end
			end
		end
		local arena = {index = index, base = base, busy = false}
		RaceWar.arenas[index] = arena
		-- decor behind every hall
		for team = 1, 2 do
			local back = team == 1 and -1 or 1
			for _, laneY in ipairs(A.lanes) do
				for _, itemId in ipairs(A.decor) do
					for _, dy in ipairs({-1, 1}) do
						Game.createItem(itemId, 1, RaceWar.arenaPos(arena, A.hallX[team] + back, laneY + dy))
					end
				end
			end
		end
	end
	print(string.format(">> Race war: %d arenas of %dx%d built at %d, %d, %d.", A.count, A.width, A.height, A.origin.x, A.origin.y, A.origin.z))
	return true
end

function RaceWar.arenaPos(arena, x, y)
	return Position(arena.base.x + x, arena.base.y + y, arena.base.z)
end

function RaceWar.inArena(pos)
	for _, arena in ipairs(RaceWar.arenas) do
		local b = arena.base
		if pos.z == b.z and pos.x >= b.x and pos.x < b.x + A.width and pos.y >= b.y and pos.y < b.y + A.height then
			return arena
		end
	end
	return nil
end

-- Corpses and anything else left on the field go away between matches.
local keep = {[A.ground] = true, [A.border] = true}
for _, itemId in ipairs(A.decor) do
	keep[itemId] = true
end

function RaceWar.cleanArena(arena)
	for x = 0, A.width - 1 do
		for y = 0, A.height - 1 do
			local tile = Tile(RaceWar.arenaPos(arena, x, y))
			if tile then
				for _, item in ipairs(tile:getItems() or {}) do
					if not keep[item:getId()] then
						item:remove()
					end
				end
			end
		end
	end
end

------------------------------------------------------------------------
-- Matches
------------------------------------------------------------------------

local function direction(team)
	return team == 1 and 1 or -1
end

local function hallPos(match, slot)
	return RaceWar.arenaPos(match.arena, A.hallX[slot.team], A.lanes[slot.lane])
end

-- Where a player of the slot starts and comes back after falling.
local function respawnPos(match, slot)
	local x = slot.team == 1 and 2 or A.width - 3
	return RaceWar.arenaPos(match.arena, x, A.lanes[slot.lane])
end

local function spawnPos(match, slot)
	return RaceWar.arenaPos(match.arena, A.hallX[slot.team] + 2 * direction(slot.team), A.lanes[slot.lane])
end

local function forEachPlayer(match, callback)
	for pid, info in pairs(match.players) do
		local player = Player(pid)
		if player then
			callback(player, info)
		end
	end
end

function RaceWar.broadcast(match, text, kind)
	forEachPlayer(match, function(player)
		message(player, text, kind or MESSAGE_EVENT_ADVANCE)
	end)
	if match.log then
		print(">> Race war [match " .. match.id .. "]: " .. text)
	end
end

local function spawn(match, slot, def, pos, kind)
	local monster = Game.createMonster(def.monster, pos, true, false)
	if not monster then
		return nil
	end
	monster:setMaxHealth(def.health)
	monster:addHealth(def.health)
	local delta = (def.speed or 0) - monster:getSpeed()
	if delta ~= 0 then
		monster:changeSpeed(delta)
	end
	monster:setSkull(C.teams[slot.team].skull)
	monster:registerEvent("RaceWarUnitDeath")
	monster:setDirection(slot.team == 1 and DIRECTION_EAST or DIRECTION_WEST)
	local t = now()
	local unit = {cid = monster:getId(), kind = kind, def = def, team = slot.team, slot = slot,
		nextStep = t + 300, nextAttack = t + math.floor((def.interval or 1500) / 2)}
	match.units[unit.cid] = unit
	return unit
end

local function spawnHero(match, slot)
	local race = C.races[slot.race]
	local def = C.units[race.hero]
	local unit = spawn(match, slot, def, respawnPos(match, slot), "hero")
	if unit then
		slot.heroId = unit.cid
	end
end

local function spawnWave(match, slot)
	local race = C.races[slot.race]
	slot.waves = slot.waves + 1
	local alive = 0
	for _, unit in pairs(match.units) do
		if unit.slot == slot and unit.kind == "unit" then
			alive = alive + 1
		end
	end
	local pos = spawnPos(match, slot)
	for _, entry in ipairs(race.wave) do
		if slot.waves % (entry.every or 1) == 0 then
			for _ = 1, entry.count do
				if alive >= M.maxUnitsPerHall then
					return
				end
				if spawn(match, slot, C.units[entry.unit], pos, "unit") then
					alive = alive + 1
				end
			end
		end
	end
	pos:sendMagicEffect(CONST_ME_TELEPORT)
end

local function freeArena()
	for _, arena in ipairs(RaceWar.arenas) do
		if not arena.busy then
			return arena
		end
	end
	return nil
end

local function shuffle(list)
	for i = #list, 2, -1 do
		local j = math.random(i)
		list[i], list[j] = list[j], list[i]
	end
	return list
end

-- pids: players that go in (may be empty: a match of bots only).
function RaceWar.startMatch(pids, log)
	local arena = freeArena()
	if not arena then
		return nil
	end
	arena.busy = true
	local t = now()
	local match = {id = RaceWar.nextMatchId, arena = arena, state = "running", started = t,
		endsAt = t + M.duration * 1000, slots = {}, units = {}, players = {}, nextHud = t, log = log}
	RaceWar.nextMatchId = RaceWar.nextMatchId + 1
	RaceWar.matches[match.id] = match

	local seats = {}
	for lane = 1, #A.lanes do
		for team = 1, 2 do
			if lane <= M.teamSize then
				seats[#seats + 1] = {team = team, lane = lane}
			end
		end
	end
	shuffle(pids)
	local takenRaces = {}
	for index, seat in ipairs(seats) do
		local slot = {team = seat.team, lane = seat.lane, waves = 0, hallAlive = true,
			nextWave = t + M.firstWave * 1000, heroRespawnAt = t}
		local pid = pids[index]
		local player = pid and Player(pid)
		if player and RaceWar.getRace(player) then
			slot.pid = pid
			slot.race = RaceWar.getRace(player).key
		else
			-- bot: a race nobody of the match has yet, when there is one
			local options = {}
			for _, race in ipairs(RaceWar.raceList) do
				if not takenRaces[race.key] then
					options[#options + 1] = race.key
				end
			end
			if #options == 0 then
				options = {RaceWar.raceList[math.random(#RaceWar.raceList)].key}
			end
			slot.race = options[math.random(#options)]
			slot.bot = true
		end
		takenRaces[slot.race] = true
		match.slots[#match.slots + 1] = slot
	end

	for _, slot in ipairs(match.slots) do
		local race = C.races[slot.race]
		local hall = spawn(match, slot, {monster = race.hall, health = M.hallHealth, speed = 0}, hallPos(match, slot), "hall")
		if hall then
			slot.hallId = hall.cid
		else
			slot.hallAlive = false
			print(">> Race war: could not place the hall " .. race.hall .. ".")
		end
		local player = slot.pid and Player(slot.pid)
		if player then
			RaceWar.leaveQueue(player, true)
			match.players[slot.pid] = {slot = slot, kills = 0, deaths = 0, nextAttack = t, nextStep = t}
			RaceWar.byPlayer[slot.pid] = {match = match.id, slot = slot}
			RaceWar.applyRace(player, true)
			player:setSkull(C.teams[slot.team].skull)
			moveTo(player, respawnPos(match, slot), true)
		else
			spawnHero(match, slot)
		end
	end

	local lines = {}
	for team = 1, 2 do
		local names = {}
		for _, slot in ipairs(match.slots) do
			if slot.team == team then
				local who = slot.pid and Player(slot.pid) and Player(slot.pid):getName() or "bot"
				names[#names + 1] = string.format("%s (%s)", C.races[slot.race].name, who)
			end
		end
		lines[#lines + 1] = C.teams[team].name .. ": " .. table.concat(names, ", ")
	end
	RaceWar.broadcast(match, "Partida 3v3! " .. table.concat(lines, "  x  ") .. ". Destrua os halls do outro time.")
	forEachPlayer(match, function(player, info)
		message(player, string.format("Você é do time %s, na linha %d. Seu hall manda uma onda a cada %d segundos. !auto joga sozinho.",
			C.teams[info.slot.team].name, info.slot.lane, M.waveInterval), MESSAGE_INFO_DESCR)
		RaceWar.sendState(player)
	end)
	addEvent(RaceWar.tick, M.tick, match.id)
	return match
end

local function teamHallHealth(match, team)
	local health, max = 0, 0
	for _, slot in ipairs(match.slots) do
		if slot.team == team then
			max = max + M.hallHealth
			local hall = slot.hallAlive and slot.hallId and Creature(slot.hallId)
			if hall then
				health = health + hall:getHealth()
			end
		end
	end
	return health, max
end

function RaceWar.finish(match, winner, reason)
	if match.state ~= "running" then
		return
	end
	match.state = "ending"
	local result
	if winner == 0 then
		result = "Empate"
	else
		result = "Vitória do time " .. C.teams[winner].name
	end
	RaceWar.broadcast(match, string.format("%s! %s", result, reason or ""))
	match.winner = winner

	for cid in pairs(match.units) do
		local creature = Creature(cid)
		if creature then
			creature:getPosition():sendMagicEffect(CONST_ME_POFF)
			creature:remove()
		end
	end
	match.units = {}

	forEachPlayer(match, function(player, info)
		local team = info.slot.team
		local outcome = winner == 0 and "draw" or (winner == team and "win" or "lose")
		if outcome == "win" then
			player:setStorageValue(S.wins, math.max(0, player:getStorageValue(S.wins)) + 1)
		elseif outcome == "lose" then
			player:setStorageValue(S.losses, math.max(0, player:getStorageValue(S.losses)) + 1)
		end
		player:setStorageValue(S.kills, math.max(0, player:getStorageValue(S.kills)) + info.kills)
		message(player, string.format("Você matou %d criaturas e caiu %d vezes. Voltando ao lobby em %d segundos.",
			info.kills, info.deaths, M.backToLobby), MESSAGE_INFO_DESCR)
		RaceWar.send(player, {t = "end", result = outcome, kills = info.kills, deaths = info.deaths, text = result})
	end)
	addEvent(RaceWar.close, M.backToLobby * 1000, match.id)
end

function RaceWar.close(matchId)
	local match = RaceWar.matches[matchId]
	if not match then
		return
	end
	for pid in pairs(match.players) do
		RaceWar.byPlayer[pid] = nil
		RaceWar.autoPlay[pid] = nil
		local player = Player(pid)
		if player then
			player:setSkull(SKULL_NONE)
			RaceWar.applyRace(player, true)
			RaceWar.sendToLobby(player)
			RaceWar.sendState(player)
		end
	end
	RaceWar.cleanArena(match.arena)
	match.arena.busy = false
	match.state = "done"
	RaceWar.matches[matchId] = nil
	if match.log then
		print(string.format(">> Race war [match %d]: closed, winner %s.", match.id, tostring(match.winner)))
	end
end

-- The player leaves the match (logout or !sair): a bot takes the slot.
function RaceWar.leaveMatch(player, toLobby)
	local pid = player:getId()
	local entry = RaceWar.byPlayer[pid]
	if not entry then
		return false
	end
	local match = RaceWar.matches[entry.match]
	RaceWar.byPlayer[pid] = nil
	RaceWar.autoPlay[pid] = nil
	player:setSkull(SKULL_NONE)
	if match then
		match.players[pid] = nil
		local slot = entry.slot
		slot.pid = nil
		slot.bot = true
		slot.heroRespawnAt = now()
		if match.state == "running" then
			RaceWar.broadcast(match, player:getName() .. " saiu; um bot joga no lugar.", MESSAGE_INFO_DESCR)
		end
	end
	if toLobby then
		RaceWar.applyRace(player, true)
		RaceWar.sendToLobby(player)
	end
	RaceWar.sendState(player)
	return true
end

------------------------------------------------------------------------
-- What the creatures do (one tile or one hit at a time)
------------------------------------------------------------------------

local function canStand(creature, pos)
	local tile = Tile(pos)
	return tile and tile:getGround() and tile:getCreatureCount() == 0 and tile:queryAdd(creature) == RETURNVALUE_NOERROR
end

-- Steps of the walk toward a place: straight first, then around whoever is in the way.
local function stepCandidates(dx, dy, preferX)
	if dx ~= 0 and dy ~= 0 then
		if preferX then
			return {{dx, 0}, {0, dy}, {dx, dy}}
		end
		return {{0, dy}, {dx, 0}, {dx, dy}}
	elseif dx ~= 0 then
		return {{dx, 0}, {dx, 1}, {dx, -1}, {0, 1}, {0, -1}}
	elseif dy ~= 0 then
		return {{0, dy}, {1, dy}, {-1, dy}, {1, 0}, {-1, 0}}
	end
	return {}
end

local function stepTime(creature, diagonal)
	local speed = math.max(1, creature:getSpeed())
	local ms = math.ceil(M.groundSpeed * 1000 / speed)
	return diagonal and ms * 2 or ms
end

function RaceWar.stepToward(creature, actor, target, t)
	local pos = creature:getPosition()
	local dx, dy = sign(target.x - pos.x), sign(target.y - pos.y)
	local preferX = math.abs(target.x - pos.x) >= math.abs(target.y - pos.y)
	for _, step in ipairs(stepCandidates(dx, dy, preferX)) do
		local next = Position(pos.x + step[1], pos.y + step[2], pos.z)
		if canStand(creature, next) then
			creature:teleportTo(next, true)
			actor.nextStep = t + stepTime(creature, step[1] ~= 0 and step[2] ~= 0)
			return true
		end
	end
	actor.nextStep = t + 300
	return false
end

local function face(creature, from, to)
	local dx, dy = to.x - from.x, to.y - from.y
	if math.abs(dx) >= math.abs(dy) then
		creature:setDirection(dx >= 0 and DIRECTION_EAST or DIRECTION_WEST)
	else
		creature:setDirection(dy >= 0 and DIRECTION_SOUTH or DIRECTION_NORTH)
	end
end

local DAMAGE_COLOR = {
	[COMBAT_PHYSICALDAMAGE] = TEXTCOLOR_RED, [COMBAT_FIREDAMAGE] = TEXTCOLOR_ORANGE,
	[COMBAT_EARTHDAMAGE] = TEXTCOLOR_LIGHTGREEN, [COMBAT_ENERGYDAMAGE] = TEXTCOLOR_LIGHTBLUE,
}

local function hit(attacker, from, target, attack)
	face(attacker, from, target.pos)
	if attack.shoot then
		from:sendDistanceEffect(target.pos, attack.shoot)
	end
	local combat = attack.combat or COMBAT_PHYSICALDAMAGE
	local effect = attack.effect or CONST_ME_DRAWBLOOD
	if target.kind == "player" then
		-- Hits on players ignore the armor and shield of the character: in this
		-- mode the race decides how tough a player is (config.lua, player.health).
		local player = Player(target.cid)
		if player then
			local damage = math.random(attack.min, attack.max)
			target.pos:sendMagicEffect(effect)
			Game.sendAnimatedText(tostring(damage), target.pos, DAMAGE_COLOR[combat] or TEXTCOLOR_RED)
			player:addHealth(-damage)
		end
		return
	end
	doTargetCombatHealth(attacker:getId(), target.cid, combat, -attack.max, -attack.min, effect)
end

-- Everything of a team that the other team can hit this tick.
local function targets(match)
	local lists = {{}, {}}
	for cid, unit in pairs(match.units) do
		local creature = Creature(cid)
		if creature then
			local list = lists[unit.team]
			list[#list + 1] = {cid = cid, pos = creature:getPosition(), kind = unit.kind, slot = unit.slot}
		end
	end
	for pid, info in pairs(match.players) do
		local player = Player(pid)
		if player and not info.respawnAt then
			local list = lists[info.slot.team]
			list[#list + 1] = {cid = pid, pos = player:getPosition(), kind = "player", slot = info.slot}
		end
	end
	return lists
end

-- Nearest enemy within reach; creatures and players before halls at the same distance.
local function nearestEnemy(pos, enemies, range)
	local best, bestDistance
	for _, enemy in ipairs(enemies) do
		if enemy.pos.z == pos.z then
			local d = dist(pos, enemy.pos)
			if d <= range and (not best or d < bestDistance or (d == bestDistance and best.kind == "hall" and enemy.kind ~= "hall")) then
				best, bestDistance = enemy, d
			end
		end
	end
	return best, bestDistance
end

-- Hall the lane walks to: the one in front, or the nearest that still stands.
local function laneGoal(match, slot, pos)
	local best, bestDistance
	for _, other in ipairs(match.slots) do
		if other.team ~= slot.team and other.hallAlive then
			local goal = hallPos(match, other)
			local d = other.lane == slot.lane and -1 or dist(pos, goal)
			if not best or d < bestDistance then
				best, bestDistance = goal, d
			end
		end
	end
	return best
end

-- Heroes and players on auto walk with the front of their wave.
local function waveFront(match, slot, pos)
	local front
	for cid, unit in pairs(match.units) do
		if unit.slot == slot and unit.kind == "unit" then
			local creature = Creature(cid)
			if creature then
				local p = creature:getPosition()
				if not front or (p.x - front.x) * direction(slot.team) > 0 then
					front = p
				end
			end
		end
	end
	if front then
		return Position(front.x - direction(slot.team), front.y, front.z)
	end
	return spawnPos(match, slot)
end

-- One decision of a fighter: hit what is in range, walk to what is near,
-- otherwise follow the lane (or the wave, for heroes and players on auto).
local function fight(match, creature, actor, attack, slot, enemies, t, followWave)
	local pos = creature:getPosition()
	local enemy, d = nearestEnemy(pos, enemies, M.aggroRange)
	if enemy then
		if d <= attack.range and (attack.range <= 1 or pos:isSightClear(enemy.pos, true)) then
			if t >= actor.nextAttack then
				hit(creature, pos, enemy, attack)
				actor.nextAttack = t + attack.interval
			end
			return
		end
		if t >= actor.nextStep then
			RaceWar.stepToward(creature, actor, enemy.pos, t)
		end
		return
	end
	if t < actor.nextStep then
		return
	end
	local goal = followWave and waveFront(match, slot, pos) or laneGoal(match, slot, pos)
	if goal and dist(pos, goal) > 0 then
		RaceWar.stepToward(creature, actor, goal, t)
	end
end

local function thinkPlayer(match, player, info, lists, t)
	local race = C.races[info.slot.race]
	if info.respawnAt then
		if t >= info.respawnAt then
			info.respawnAt = nil
			RaceWar.applyRace(player, true)
			moveTo(player, respawnPos(match, info.slot), true)
		end
		return
	end
	local enemies = lists[3 - info.slot.team]
	if RaceWar.autoPlay[player:getId()] then
		fight(match, player, info, race.player.attack, info.slot, enemies, t, true)
		return
	end
	-- the race attack goes on the creature the player attacks
	local target = player:getTarget()
	if not target then
		return
	end
	local unit = match.units[target:getId()]
	if not unit then
		return
	end
	if unit.team == info.slot.team then
		cancelTarget(player)
		message(player, "Essa criatura é do seu time.", MESSAGE_STATUS_SMALL)
		return
	end
	local attack = race.player.attack
	local pos, targetPos = player:getPosition(), target:getPosition()
	if t >= info.nextAttack and targetPos.z == pos.z and dist(pos, targetPos) <= attack.range
			and (attack.range <= 1 or pos:isSightClear(targetPos, true)) then
		hit(player, pos, {cid = target:getId(), pos = targetPos}, attack)
		info.nextAttack = t + attack.interval
	end
end

function RaceWar.tick(matchId)
	local match = RaceWar.matches[matchId]
	if not match or match.state ~= "running" then
		return
	end
	local t = now()

	-- who fell since the last tick
	for cid, unit in pairs(match.units) do
		local creature = Creature(cid)
		if not creature or creature:getHealth() <= 0 then
			match.units[cid] = nil
			RaceWar.onUnitGone(match, unit, t)
			if match.state ~= "running" then
				return
			end
		end
	end

	if t >= match.endsAt then
		local west = teamHallHealth(match, 1)
		local east = teamHallHealth(match, 2)
		RaceWar.finish(match, west > east and 1 or (east > west and 2 or 0), "Fim do tempo: ganha quem tem mais vida nos halls.")
		return
	end

	for _, slot in ipairs(match.slots) do
		if slot.hallAlive and t >= slot.nextWave then
			spawnWave(match, slot)
			slot.nextWave = t + M.waveInterval * 1000
		end
		if slot.bot and slot.hallAlive and not slot.heroId and t >= slot.heroRespawnAt then
			spawnHero(match, slot)
		end
	end

	local lists = targets(match)
	for cid, unit in pairs(match.units) do
		if unit.kind ~= "hall" then
			local monster = Monster(cid)
			if monster then
				-- the engine AI stays off (a burning creature would wake up)
				if not monster:isIdle() then
					monster:setIdle(true)
				end
				fight(match, monster, unit, unit.def, unit.slot, lists[3 - unit.team], t, unit.kind == "hero")
			end
		end
	end

	for pid, info in pairs(match.players) do
		local player = Player(pid)
		if player then
			thinkPlayer(match, player, info, lists, t)
		end
	end

	if t >= match.nextHud then
		match.nextHud = t + 1000
		RaceWar.sendHud(match, t)
	end
	addEvent(RaceWar.tick, M.tick, matchId)
end

function RaceWar.onUnitGone(match, unit, t)
	local slot = unit.slot
	if unit.kind == "hall" then
		slot.hallAlive = false
		RaceWar.broadcast(match, string.format("O hall dos %s (%s) caiu!", C.races[slot.race].name, C.teams[slot.team].name))
		for _, other in ipairs(match.slots) do
			if other.team == slot.team and other.hallAlive then
				return
			end
		end
		RaceWar.finish(match, 3 - slot.team, "Todos os halls do time " .. C.teams[slot.team].name .. " caíram.")
	elseif unit.kind == "hero" then
		slot.heroId = nil
		slot.heroRespawnAt = t + M.botRespawnSeconds * 1000
	end
end

-- Death event of the creatures of a match: counts the kill of the player.
function RaceWar.onUnitDeath(creature, killer)
	if not killer then
		return
	end
	local entry = RaceWar.byPlayer[killer:getId()]
	if not entry then
		return
	end
	local match = RaceWar.matches[entry.match]
	local info = match and match.players[killer:getId()]
	if info then
		info.kills = info.kills + 1
	end
end

-- A player of the mode never dies: in a match they wait behind the hall, out
-- of it they go back to the lobby.
function RaceWar.onPrepareDeath(player, killer)
	if not RaceWar.isEnabled() or isStaff(player) then
		return true
	end
	local pid = player:getId()
	local entry = RaceWar.byPlayer[pid]
	local match = entry and RaceWar.matches[entry.match]
	local info = match and match.players[pid]
	addEvent(function()
		local p = Player(pid)
		if not p then
			return
		end
		p:removeCondition(CONDITION_POISON)
		p:removeCondition(CONDITION_FIRE)
		p:removeCondition(CONDITION_ENERGY)
		cancelTarget(p)
		if info and match.state == "running" then
			info.deaths = info.deaths + 1
			info.respawnAt = now() + M.respawnSeconds * 1000
			p:addHealth(p:getMaxHealth())
			-- waits on the respawn tile, out of the fight (enemies ignore it until it is back)
			moveTo(p, respawnPos(match, info.slot), true)
			message(p, string.format("Você caiu! Volta em %d segundos.", M.respawnSeconds), MESSAGE_EVENT_ADVANCE)
		else
			p:addHealth(p:getMaxHealth())
			RaceWar.sendToLobby(p)
		end
	end, 0)
	return false
end

function RaceWar.sendHud(match, t)
	local teams = {}
	for team = 1, 2 do
		local halls = {}
		for _, slot in ipairs(match.slots) do
			if slot.team == team then
				local hall = slot.hallAlive and slot.hallId and Creature(slot.hallId)
				local owner = slot.pid and Player(slot.pid)
				halls[#halls + 1] = {race = C.races[slot.race].name, lane = slot.lane, hp = hall and hall:getHealth() or 0,
					max = M.hallHealth, owner = owner and owner:getName() or "bot"}
			end
		end
		teams[team] = {name = C.teams[team].name, color = C.teams[team].color, halls = halls}
	end
	local left = math.max(0, math.floor((match.endsAt - t) / 1000))
	forEachPlayer(match, function(player, info)
		RaceWar.send(player, {t = "hud", left = left, team = info.slot.team, lane = info.slot.lane, teams = teams,
			kills = info.kills, deaths = info.deaths, auto = RaceWar.autoPlay[player:getId()] == true,
			respawn = info.respawnAt and math.max(0, math.ceil((info.respawnAt - t) / 1000)) or 0})
	end)
	if match.log and (match.lastLog or 0) + 30000 <= t then
		match.lastLog = t
		local count = {0, 0}
		for _, unit in pairs(match.units) do
			count[unit.team] = count[unit.team] + 1
		end
		local west, westMax = teamHallHealth(match, 1)
		local east, eastMax = teamHallHealth(match, 2)
		print(string.format(">> Race war [match %d]: %ds left, west %d creatures, halls %d/%d; east %d creatures, halls %d/%d.",
			match.id, left, count[1], west, westMax, count[2], east, eastMax))
	end
end

------------------------------------------------------------------------
-- Every second: matchmaking and keeping the look of the race
------------------------------------------------------------------------

function RaceWar.onSecond()
	if not RaceWar.isEnabled() then
		return
	end
	local t = now()
	for index = #RaceWar.queue, 1, -1 do
		local entry = RaceWar.queue[index]
		if not Player(entry.pid) or RaceWar.byPlayer[entry.pid] then
			table.remove(RaceWar.queue, index)
		end
	end
	local full = M.teamSize * 2
	local queued = #RaceWar.queue
	if queued >= M.minPlayers and (queued >= full or t - RaceWar.queue[1].since >= M.botFillAfter * 1000) then
		local pids = {}
		for index = 1, math.min(full, queued) do
			pids[#pids + 1] = RaceWar.queue[index].pid
		end
		if not RaceWar.startMatch(pids) then
			if not RaceWar.warnedFull or RaceWar.warnedFull + 30000 < t then
				RaceWar.warnedFull = t
				for _, pid in ipairs(pids) do
					local player = Player(pid)
					if player then
						message(player, "Todas as arenas estão ocupadas; você continua na fila.")
					end
				end
			end
		end
	end
	for _, player in ipairs(Game.getPlayers()) do
		if not isStaff(player) and RaceWar.getRace(player) then
			RaceWar.applyRace(player, false)
			if queueIndex(player:getId()) then
				RaceWar.sendState(player)
			end
		end
	end
end

------------------------------------------------------------------------
-- Login, logout, commands of the client module
------------------------------------------------------------------------

function RaceWar.onLogin(player)
	if isStaff(player) then
		return
	end
	if not RaceWar.isEnabled() then
		RaceWar.restoreHuman(player)
		return
	end
	if player:getGroup():getId() ~= C.group then
		player:setGroup(Group(C.group))
	end
	player:registerEvent("RaceWarDeath")
	player:registerEvent("RaceWarOpcode")
	player:registerEvent("RaceWarLogout")
	player:setSkull(SKULL_NONE)
	if not RaceWar.getRace(player) then
		addEvent(function(pid)
			local p = Player(pid)
			if p then
				message(p, "Bem-vindo à Guerra das Raças!", MESSAGE_EVENT_ADVANCE)
				RaceWar.sendRaceList(p)
			end
		end, 1000, player:getId())
		return
	end
	RaceWar.applyRace(player, false)
	if not RaceWar.inLobby(player) then
		RaceWar.sendToLobby(player)
	end
end

function RaceWar.onLogout(player)
	local pid = player:getId()
	RaceWar.leaveQueue(player, true)
	RaceWar.leaveMatch(player, false)
	RaceWar.clients[pid] = nil
	RaceWar.speedDelta[pid] = nil
	RaceWar.autoPlay[pid] = nil
	return true
end

function RaceWar.toggleAuto(player)
	local pid = player:getId()
	if not RaceWar.byPlayer[pid] then
		message(player, "O !auto funciona dentro da partida.")
		return
	end
	RaceWar.autoPlay[pid] = not RaceWar.autoPlay[pid] or nil
	message(player, RaceWar.autoPlay[pid] and "Auto ligado: seu personagem anda com a onda e ataca sozinho. !auto desliga."
		or "Auto desligado: você joga na mão.")
	RaceWar.sendState(player)
end

function RaceWar.leave(player)
	if RaceWar.byPlayer[player:getId()] then
		RaceWar.leaveMatch(player, true)
	elseif not RaceWar.leaveQueue(player) then
		message(player, "Você não está na fila nem numa partida.")
	end
end

function RaceWar.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= C.opcode or not RaceWar.isEnabled() then
		return
	end
	local command, argument = buffer:match("^(%a+):?(.*)$")
	if command == "sync" then
		RaceWar.clients[player:getId()] = true
		RaceWar.sendRaceList(player)
		RaceWar.sendState(player)
	elseif command == "pick" then
		RaceWar.pickRace(player, argument)
	elseif command == "play" then
		RaceWar.joinQueue(player)
	elseif command == "leave" then
		RaceWar.leave(player)
	elseif command == "auto" then
		RaceWar.toggleAuto(player)
	elseif command == "lobby" then
		if not RaceWar.byPlayer[player:getId()] then
			RaceWar.sendToLobby(player)
		end
	end
end
