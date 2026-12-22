-- The server sends the guild emblem together with each new creature. When it
-- changes afterwards (joining or leaving a guild, a new Leader), it sends
-- "<creature id> <emblem id>" here. The images are in gamelib/creature.lua.
local OPCODE = 145

local function onOpcode(protocol, opcode, buffer)
  local id, emblem = buffer:match('^(%d+) (%d+)$')
  local creature = id and g_map.getCreatureById(tonumber(id))
  if creature then
    creature:setEmblem(tonumber(emblem))
  end
end

function init()
  ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode, true)
end

function terminate()
  ProtocolGame.unregisterExtendedOpcode(OPCODE)
end
