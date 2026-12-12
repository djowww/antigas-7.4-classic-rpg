-- /globalboost: stored in server_config, read back after a restart, expires on time.
local now = 1000
os.time = function() return now end
local rows, queries = {}, 0
db = {
  escapeString = function(s) return "'" .. s .. "'" end,
  storeQuery = function(query)
    queries = queries + 1
    local key = query:match("`config` = '([%w_]+)'")
    return rows[key] and {value = rows[key]} or false
  end,
  query = function(query)
    local key, value = query:match("VALUES %('([%w_]+)', '([%d:]+)'%)")
    assert(key and value, query)
    rows[key] = value
    return true
  end,
}
result = {getDataString = function(r, column) assert(column == 'value'); return r.value end, free = function() end}

dofile('data/custom/globalboost/lib.lua')
assert(GlobalBoost.percent('exp') == 0 and GlobalBoost.extra('exp', 100) == 0, 'no boost by default')
assert(GlobalBoost.set('exp', 50, now + 3600))
assert(GlobalBoost.extra('exp', 100) == 50 and GlobalBoost.extra('exp', 3) == 2, '50% of 3 rounds to 2')
assert(GlobalBoost.extra('skill', 100) == 0, 'kinds are independent')
assert(not GlobalBoost.set('loot', 50, now + 3600), 'unknown kind refused')

-- Restart: a fresh Lua state reads the row back.
GlobalBoost = nil
dofile('data/custom/globalboost/lib.lua')
assert(GlobalBoost.percent('exp') == 50, 'boost survives a restart')
local before = queries
GlobalBoost.percent('exp')
assert(queries == before, 'loaded once, then cached')

-- Skill tries come one at a time: the fraction is carried per character and
-- skill instead of being rounded on every hit (30% gave 0, 50% gave double).
local trainee = {getGuid = function() return 7 end}
local other = {getGuid = function() return 8 end}
for _, case in ipairs({{30, 300}, {50, 500}, {125, 1250}, {1, 10}}) do
  assert(GlobalBoost.set('skill', case[1], now + 3600))
  local total = 0
  for _ = 1, 1000 do total = total + GlobalBoost.extra('skill', 1, trainee, 2) end
  assert(total == case[2], case[1] .. '% of 1000 single tries gave ' .. total)
end
assert(GlobalBoost.set('skill', 30, now + 3600))
assert(GlobalBoost.extra('skill', 3, trainee, 2) == 0 and GlobalBoost.extra('skill', 3, other, 2) == 0, 'carried per character')
assert(GlobalBoost.extra('skill', 3, trainee, 4) == 0 and GlobalBoost.extra('skill', 1, trainee, 2) == 1, 'carried per skill')

now = now + 3600
assert(GlobalBoost.percent('exp') == 0, 'boost ends on time')
assert(rawget(_G, 'carry') == nil, 'the carried fractions are not a global')
assert(GlobalBoost.set('skill', 30, now + 3600) and GlobalBoost.extra('skill', 3, trainee, 2) == 0, 'an ended boost drops the carried fractions')
print('global-boost-tests: ok')
