-- Guilds window: find guilds, my guild, members, crest and name, fund and
-- salaries, levels and bonuses. Extended opcode 144, JSON both ways
-- (data/custom/guilds/lib.lua on the server).
local OPCODE = 144
local IMG = '/images/guilds/'
local COLORS = {'#A32626', '#24479C', '#2F6B35', '#D4AD2C', '#1C1C1C', '#E8E4D8', '#5E2D82', '#C26A1E'}
local COLOR_NAMES = {'Crimson', 'Royal blue', 'Forest', 'Gold', 'Black', 'Bone white', 'Purple', 'Orange'}
local SHAPES = {'Heater', 'Round', 'Banner', 'Kite'}
local PATTERNS = {'Plain', 'Halved', 'Split', 'Bend', 'Chief', 'Stripe', 'Quartered'}
local EMBLEMS = {'Sword', 'Crown', 'Tower', 'Star', 'Skull', 'Axe', 'Tree', 'Cross'}
local RANKS = {'Recruit', 'Soldier', 'Officer', 'Leader'}
local RANK_COLORS = {'#9A9A9A', '#E8E8E8', '#9CC3F0', '#F0D98A'}
local KINDS = {'Guild', 'Family', 'Order', 'Clan'}
local GREEN, RED, DIM, GOLD, WHITE = '#8FD98F', '#F0A090', '#9A9A9A', '#F0D98A', '#E8E8E8'
local XP_PER_LEVEL, BASE_SLOTS, MAX_LEVEL = 100000, 10, 40
local TABS = {'find', 'guild', 'members', 'crest', 'fund', 'levels', 'fief'}
local NEEDS_GUILD = {guild = true, members = true, crest = true, fund = true}
local BONUSES = {
  {4, 'Hearth', '+5% health and mana regeneration'},
  {8, 'Pack mules', '+5% carrying capacity'},
  {12, 'Veterans', '+2% experience from monsters'},
  {16, 'Well fed', 'Food lasts 10% longer'},
  {20, 'Second wind', '5% less experience and skill lost on death'},
  {24, 'Drill yard', '+3% skill and magic level training'},
  {28, 'Quartermaster', '+3% gold in monster loot'},
  {32, 'War stories', 'Experience bonus grows to +4%'},
  {36, 'Forced march', '+5 walking speed'},
  {40, 'Legend', 'Golden frame on the crest and regeneration grows to +10%'},
}

local window, foundWindow

local function vocation(name)
  return (name and name ~= '' and name ~= 'None') and (' ' .. name) or ''
end

local function syncToolbar()
  local playerBars = modules.game_playerbars
  if playerBars and playerBars.setActionSelected then
    playerBars.setActionSelected('guilds', window ~= nil and window:isVisible())
  end
end
local tab = 'find'
local state, guilds = nil, {}
local selected
local draft
local viewLevel
local showApplications = false
local searchEvent
local filling = false

local function send(data)
  local protocol = g_game.getProtocolGame()
  if protocol and g_game.isOnline() and g_game.getFeature(GameExtendedOpcode) then
    protocol:sendExtendedOpcode(OPCODE, json.encode(data))
  end
end

local function gold(value)
  local text = tostring(math.floor(tonumber(value) or 0))
  local formatted = text:reverse():gsub('(%d%d%d)', '%1,'):reverse()
  if formatted:sub(1, 1) == ',' then formatted = formatted:sub(2) end
  return formatted
end

local function panel(name)
  return window.content[name .. 'Panel']
end

local function setStatus(text, color)
  window.status:setText(text or '')
  window.status:setColor(color or DIM)
end

function setCrest(widget, crest, golden)
  crest = crest or {1, 2, 1, 1, 5, 4}
  local shape = crest[1] or 1
  widget.base:setImageSource(IMG .. 'shield_' .. shape)
  widget.base:setImageColor(COLORS[crest[4]] or COLORS[1])
  if (crest[2] or 1) > 1 then
    widget.bg:setImageSource(IMG .. 'bg_' .. shape .. '_' .. crest[2])
    widget.bg:setImageColor(COLORS[crest[5]] or COLORS[5])
    widget.bg:setVisible(true)
  else
    widget.bg:setVisible(false)
  end
  widget.emblem:setImageSource(IMG .. 'emblem_' .. (crest[3] or 1))
  widget.emblem:setImageColor(COLORS[crest[6]] or COLORS[4])
  widget.frame:setImageSource(IMG .. (golden and 'gold_' or 'frame_') .. shape)
end

local function addLine(parent, text, color)
  local line = g_ui.createWidget('GuildLine', parent)
  line:setText(text)
  line:setColor(color or WHITE)
  return line
end

local function addSum(parent, left, right, color)
  local sum = g_ui.createWidget('GuildSum', parent)
  sum.left:setText(left)
  sum.right:setText(right)
  sum.right:setColor(color or WHITE)
  return sum
end

local function myRank()
  return state and state.guild and tonumber(state.rank) or 0
end

-- Find guilds ------------------------------------------------------------------

local function selectedGuild()
  for _, guild in ipairs(guilds) do
    if guild.id == selected then return guild end
  end
  return nil
end

local function fillCard()
  local card = panel('find').card
  local guild = selectedGuild()
  card.facts:destroyChildren()
  card.found:setVisible(not (state and state.guild))
  if not guild then
    card.crest:setVisible(false)
    card.name:setText('')
    card.sub:setText(#guilds == 0 and 'No guild yet' or '')
    card.motto:setText(#guilds == 0 and 'Be the first to found one.' or '')
    card.apply:setVisible(false)
    return
  end
  card.crest:setVisible(true)
  setCrest(card.crest, guild.crest, guild.level >= MAX_LEVEL)
  card.name:setText(guild.name)
  card.sub:setText((KINDS[guild.kind] or 'Guild') .. ', founded ' .. (guild.founded or ''))
  card.motto:setText(guild.motto ~= '' and ('"' .. guild.motto .. '"') or '')
  addSum(card.facts, 'Level', guild.level .. ' of ' .. MAX_LEVEL, GOLD)
  addSum(card.facts, 'Members', guild.members .. ' of ' .. guild.cap)
  addSum(card.facts, 'Leader', guild.leader or '')
  addSum(card.facts, 'Weekly dues', gold(guild.dues) .. ' gp')
  addSum(card.facts, 'Bonuses active', guild.bonuses .. ' of 10')
  addSum(card.facts, 'Fief', 'none yet', DIM)
  local mine = state and state.guild
  card.apply:setVisible(not mine)
  if guild.mine == 'invited' then
    card.apply:setText('Accept invitation')
    card.apply:setEnabled(true)
  elseif guild.mine == 'applied' then
    card.apply:setText('Withdraw application')
    card.apply:setEnabled(true)
  else
    card.apply:setText(guild.rec and 'Apply to join' or 'Not recruiting')
    card.apply:setEnabled(guild.rec == true)
  end
end

function refreshList()
  if not window then return end
  local find = panel('find')
  local onlyRecruiting = find.recruiting:isChecked()
  find.list:destroyChildren()
  local first, found
  for _, guild in ipairs(guilds) do
    if not onlyRecruiting or guild.rec then
      local row = g_ui.createWidget('GuildRow', find.list)
      setCrest(row.crest, guild.crest, guild.level >= MAX_LEVEL)
      row.name:setText(guild.name)
      row.sub:setText((KINDS[guild.kind] or 'Guild') .. ', led by ' .. (guild.leader or ''))
      row.level:setText('Lv ' .. guild.level)
      row.members:setText(guild.members .. '/' .. guild.cap)
      if guild.mine == 'invited' then
        row.status:setText('Invited you')
        row.status:setColor(GOLD)
      elseif guild.mine == 'applied' then
        row.status:setText('Applied')
        row.status:setColor(GOLD)
      else
        row.status:setText(guild.rec and 'Recruiting' or 'Closed')
        row.status:setColor(guild.rec and GREEN or DIM)
      end
      local id = guild.id
      row.onFocusChange = function(widget, focused)
        if focused and not filling then
          selected = id
          fillCard()
        end
      end
      first = first or guild.id
      if guild.id == selected then found = row end
    end
  end
  filling = true
  if found then
    find.list:focusChild(found)
  else
    selected = first
    local child = find.list:getFirstChild()
    if child then find.list:focusChild(child) end
  end
  filling = false
  fillCard()
end

function onSearch()
  if filling or not window then return end
  if searchEvent then removeEvent(searchEvent) end
  searchEvent = scheduleEvent(function()
    searchEvent = nil
    send({a = 'list', q = panel('find').search:getText()})
  end, 400)
end

function applySelected()
  if selected then send({a = 'apply', id = selected}) end
end

local function kindButtons(parent, current, onPick, width)
  parent:destroyChildren()
  for index, name in ipairs(KINDS) do
    local option = g_ui.createWidget('GuildOption', parent)
    option:setWidth(width)
    option:setText(name)
    option:setOn(index == current)
    option.onClick = function() onPick(index) end
  end
end

local function nameWindow(title, info, okText, withKinds, onOk)
  if foundWindow then foundWindow:destroy() end
  foundWindow = g_ui.displayUI('found')
  local this = foundWindow
  this:setText(title)
  this.info:setText(info)
  this.ok:setText(okText)
  local kind = 1
  if withKinds then
    local function pick(index)
      kind = index
      kindButtons(this.kinds, kind, pick, 66)
    end
    pick(1)
  else
    this.kinds:setVisible(false)
  end
  this.onDestroy = function() if foundWindow == this then foundWindow = nil end end
  local function confirm()
    onOk(this.name:getText(), kind)
    this:destroy()
  end
  this.ok.onClick = confirm
  this.onEnter = confirm
  this:raise()
  this:focus()
  this.name:focus()
end

function showFound()
  local rules = state and state.found or {level = 20, cost = 10000}
  nameWindow('Found a guild', string.format('Needs level %d and %s gold carried, inside a protection zone.', rules.level, gold(rules.cost)),
    'Found', true, function(name, kind) send({a = 'found', name = name, kind = kind}) end)
end

-- My guild ---------------------------------------------------------------------

local function upkeepNumbers(guild, dues, share, officer, soldier)
  local counts = {0, 0, 0, 0}
  for _, member in ipairs(state.members or {}) do
    counts[member.rank] = (counts[member.rank] or 0) + 1
  end
  local income = dues * #(state.members or {})
  local salaries = officer * counts[3] + soldier * counts[2]
  local base = guild.fund + income
  local paid = math.min(base, salaries)
  local bought = 0
  if base >= salaries and guild.level < MAX_LEVEL then
    bought = math.floor((base - paid) * share / 100)
  end
  return {income = income, salaries = paid, bought = bought, after = base - paid - bought, officers = counts[3], soldiers = counts[2]}
end

local function refreshGuild()
  local guild = state.guild
  local this = panel('guild')
  setCrest(this.head.crest, guild.crest, guild.level >= MAX_LEVEL)
  this.head.name:setText(guild.name)
  this.head.sub:setText((KINDS[guild.kind] or 'Guild') .. ', led by ' .. (guild.leader or '') .. (guild.motto ~= '' and (', "' .. guild.motto .. '"') or ''))
  this.head.level:setText('Level ' .. guild.level)
  this.head.rank:setText(RANKS[myRank()] or '')
  if guild.level >= MAX_LEVEL then
    this.head.xp:setText('max level')
    this.head.bar:setPercent(100)
  else
    this.head.xp:setText(gold(guild.xp) .. ' / ' .. gold(guild.next) .. ' XP')
    this.head.bar:setPercent(math.floor(guild.xp * 100 / math.max(1, guild.next)))
  end
  local online = 0
  for _, member in ipairs(state.members or {}) do
    if member.on then online = online + 1 end
  end
  local numbers = upkeepNumbers(guild, guild.dues, guild.share, guild.so, guild.ss)
  local stats = this.stats
  stats.members.label:setText('Members')
  stats.members.value:setText(guild.members .. ' of ' .. guild.cap)
  stats.members.note:setText(online .. ' online now')
  stats.fund.label:setText('Guild fund')
  stats.fund.value:setText(gold(guild.fund) .. ' gp')
  stats.fund.value:setColor(GOLD)
  stats.fund.note:setText('dues ' .. gold(guild.dues) .. ' gp a week')
  stats.upkeep.label:setText('Next weekly upkeep')
  local days = math.floor((tonumber(state.week) or 0) / 86400)
  stats.upkeep.value:setText(days >= 1 and ('Sunday, in ' .. days .. (days == 1 and ' day' or ' days')) or 'Sunday save, today')
  stats.upkeep.note:setText(guild.share .. '% buys ' .. gold(numbers.bought) .. ' XP')
  stats.fief.label:setText('Fief')
  stats.fief.value:setText('None')
  stats.fief.value:setColor(DIM)
  stats.fief.note:setText('city capture comes later')

  this.bonusBox.lines:destroyChildren()
  local nextShown = false
  for _, bonus in ipairs(BONUSES) do
    if guild.level >= bonus[1] then
      addLine(this.bonusBox.lines, 'Lv ' .. bonus[1] .. '  ' .. bonus[2] .. ': ' .. bonus[3])
    elseif not nextShown then
      nextShown = true
      addLine(this.bonusBox.lines, 'Lv ' .. bonus[1] .. '  ' .. bonus[2] .. ': ' .. bonus[3] .. ' (next)', DIM)
    end
  end
  addLine(this.bonusBox.lines, '')
  addLine(this.bonusBox.lines, 'No skull and no unjustified kill between members.', GREEN)
  addLine(this.bonusBox.lines, 'Each guild level opens 2 more member slots.')

  this.logBox.lines:destroyChildren()
  for _, entry in ipairs(state.log or {}) do
    local line = addLine(this.logBox.lines, entry[1] .. '  ' .. entry[2])
    line:setTooltip(entry[2])
  end
  this.logBox.leave:setText((myRank() == 4 and guild.members <= 1) and 'Disband guild' or 'Leave guild')
end

local function confirm(title, text, onYes)
  local box
  local function yes()
    if box then box:destroy() box = nil end
    onYes()
  end
  local function no()
    if box then box:destroy() box = nil end
  end
  box = displayGeneralBox(title, text, {{text = 'Yes', callback = yes}, {text = 'No', callback = no}, anchor = AnchorHorizontalCenter}, yes, no)
end

function leaveGuild()
  if not state or not state.guild then return end
  local guild = state.guild
  local text = 'Leave ' .. guild.name .. '?'
  if myRank() == 4 and guild.members <= 1 then
    text = 'Disband ' .. guild.name .. '? The fund goes to your depot.'
  end
  confirm('Guild', text, function() send({a = 'leave'}) end)
end

-- Members -----------------------------------------------------------------------

local function memberMenu(member, position)
  local rank = myRank()
  local me = g_game.getCharacterName()
  if rank < 3 or member.name == me or member.rank >= rank then return false end
  local menu = g_ui.createWidget('PopupMenu')
  menu:setGameMenu(true)
  local top = rank == 4 and 3 or 2
  if member.rank < top then
    menu:addOption('Promote to ' .. RANKS[member.rank + 1], function() send({a = 'rank', id = member.id, to = member.rank + 1}) end)
  end
  if member.rank > 1 then
    menu:addOption('Demote to ' .. RANKS[member.rank - 1], function() send({a = 'rank', id = member.id, to = member.rank - 1}) end)
  end
  if rank == 4 and member.rank == 3 then
    menu:addOption('Make Leader', function()
      confirm('Guild', 'Pass the leadership to ' .. member.name .. '? You become an Officer.', function() send({a = 'leader', id = member.id}) end)
    end)
  end
  menu:addSeparator()
  menu:addOption('Remove from the guild', function()
    confirm('Guild', 'Remove ' .. member.name .. ' from the guild?', function() send({a = 'kick', id = member.id}) end)
  end)
  menu:display(position)
  return true
end

local function refreshMembers()
  local guild = state.guild
  local this = panel('members')
  local rank = myRank()
  local online = 0
  for _, member in ipairs(state.members or {}) do
    if member.on then online = online + 1 end
  end
  this.count:setText(guild.members .. ' of ' .. guild.cap .. ' members, ' .. online .. ' online')
  local applications = state.applications or {}
  this.invite:setVisible(rank >= 3)
  this.applications:setVisible(rank >= 3)
  if #applications == 0 then showApplications = false end
  this.applications:setText(showApplications and 'Show members' or ('Applications (' .. #applications .. ')'))
  this.applications:setEnabled(#applications > 0 or showApplications)
  local titles = this.header.titles
  titles.name:setText('Name')
  titles.rank:setText('Rank')
  titles.level:setText('Level')
  titles.region:setText('Region')
  titles.salary:setText('Salary')
  titles.donated:setText('Donated')
  for _, id in ipairs({'name', 'rank', 'level', 'region', 'salary', 'donated'}) do
    titles[id]:setColor(DIM)
    titles[id]:setFont('verdana-11px-antialised')
  end
  this.header:setVisible(not showApplications)
  this.list:destroyChildren()
  if showApplications then
    for _, application in ipairs(applications) do
      local row = g_ui.createWidget('GuildApplicationRow', this.list)
      row.name:setText(application.name .. ', level ' .. application.level .. vocation(application.voc))
      local id = application.id
      row.accept.onClick = function() send({a = 'answer', id = id, ok = true}) end
      row.refuse.onClick = function() send({a = 'answer', id = id, ok = false}) end
    end
    return
  end
  local salary = {0, guild.ss, guild.so, 0}
  for _, member in ipairs(state.members or {}) do
    local row = g_ui.createWidget('GuildMemberRow', this.list)
    row.name:setText(member.name)
    row.rank:setText(RANKS[member.rank] or '')
    row.rank:setColor(RANK_COLORS[member.rank] or WHITE)
    row.level:setText(member.level .. vocation(member.voc))
    row.region:setText(member.region or '')
    row.region:setColor(member.on and GREEN or DIM)
    row.salary:setText(gold(salary[member.rank] or 0) .. ' gp')
    row.donated:setText(gold(member.donated) .. ' gp')
    if (tonumber(member.missed) or 0) > 0 then
      row:setTooltip('Missed the dues ' .. member.missed .. ' of 3 times')
    end
    local data = member
    row.onMouseRelease = function(widget, position, mouseButton)
      if mouseButton == MouseRightButton then
        return memberMenu(data, position)
      end
      return false
    end
  end
end

function toggleApplications()
  showApplications = not showApplications
  if state and state.guild then refreshMembers() end
end

function showInvite()
  nameWindow('Invite player', 'The character sees the invitation in the Guilds window and accepts it there.',
    'Invite', false, function(name) send({a = 'invite', name = name}) end)
end

-- Crest and name ------------------------------------------------------------------

local function refreshCrest()
  local guild = state.guild
  local this = panel('crest')
  local leader = myRank() == 4
  if not draft then
    draft = {c = {unpack(guild.crest)}, kind = guild.kind}
    filling = true
    this.left.name:setText(guild.name)
    this.left.motto:setText(guild.motto or '')
    this.left.recruiting:setChecked(guild.rec == true)
    filling = false
  end
  setCrest(this.left.crest, draft.c, guild.level >= MAX_LEVEL)
  this.left.save:setEnabled(leader)
  this.left.name:setEnabled(leader)
  this.left.motto:setEnabled(leader)
  this.left.recruiting:setEnabled(leader)
  kindButtons(this.left.kinds, draft.kind, function(index)
    if leader then draft.kind = index refreshCrest() end
  end, 51)
  local options = this.right.options
  local function textRow(parent, names, slot, width)
    parent:destroyChildren()
    for index, name in ipairs(names) do
      local option = g_ui.createWidget('GuildOption', parent)
      option:setWidth(width)
      option:setText(name)
      option:setOn(draft.c[slot] == index)
      option.onClick = function() draft.c[slot] = index refreshCrest() end
    end
  end
  textRow(options.shapes, SHAPES, 1, 60)
  textRow(options.patterns, PATTERNS, 2, 60)
  options.emblems:destroyChildren()
  for index, name in ipairs(EMBLEMS) do
    local option = g_ui.createWidget('GuildEmblemButton', options.emblems)
    option.icon:setImageSource(IMG .. 'emblem_' .. index)
    option:setTooltip(name)
    option:setOn(draft.c[3] == index)
    option.onClick = function() draft.c[3] = index refreshCrest() end
  end
  for row = 1, 3 do
    local parent = options['color' .. row]
    parent:destroyChildren()
    for index, color in ipairs(COLORS) do
      local swatch = g_ui.createWidget('GuildSwatch', parent)
      swatch:setBackgroundColor(color)
      swatch:setTooltip(COLOR_NAMES[index])
      swatch:setOn(draft.c[3 + row] == index)
      swatch.onClick = function() draft.c[3 + row] = index refreshCrest() end
    end
  end
  options.hint:setText(leader and 'The crest shows in this window and in the guild list. A new name shows on the characters after the next server save.'
    or 'Only the Leader can save the crest, the name and the motto. You can try combinations here.')
end

function saveCrest()
  if not draft or myRank() ~= 4 then return end
  local this = panel('crest')
  send({a = 'crest', c = draft.c, kind = draft.kind, name = this.left.name:getText(),
    motto = this.left.motto:getText(), rec = this.left.recruiting:isChecked()})
  draft = nil
end

-- Fund and salaries ---------------------------------------------------------------

local SLIDERS = {
  dues = {step = 250, max = 5000, field = 'dues', label = 'Weekly dues per member: %s gp'},
  share = {step = 5, min = 10, max = 50, field = 'share', label = 'Share of the fund that buys guild XP each week: %s%%'},
  officer = {step = 250, max = 5000, field = 'so', label = 'Officer salary: %s gp a week'},
  soldier = {step = 100, max = 2000, field = 'ss', label = 'Soldier salary: %s gp a week'},
}

local function sliderValue(id)
  local config = SLIDERS[id]
  return panel('fund').left.sliders[id].bar:getValue() * config.step
end

local function refreshSums()
  local guild = state.guild
  local this = panel('fund')
  local dues, share, officer, soldier = sliderValue('dues'), sliderValue('share'), sliderValue('officer'), sliderValue('soldier')
  for id, config in pairs(SLIDERS) do
    local value = sliderValue(id)
    local text = string.format(config.label, config.field == 'share' and tostring(value) or gold(value))
    this.left.sliders[id].label:setText(text)
  end
  local numbers = upkeepNumbers(guild, dues, share, officer, soldier)
  local sums = this.right.sums
  sums:destroyChildren()
  g_ui.createWidget('GuildTitle', sums):setText('Next Sunday save')
  addSum(sums, 'Fund today', gold(guild.fund) .. ' gp')
  addSum(sums, 'Dues coming in (' .. #(state.members or {}) .. ')', '+' .. gold(numbers.income) .. ' gp', GREEN)
  addSum(sums, 'Salaries (' .. numbers.officers .. ' + ' .. numbers.soldiers .. ')', '-' .. gold(numbers.salaries) .. ' gp', RED)
  addSum(sums, 'Turned into XP (' .. share .. '%)', '-' .. gold(numbers.bought) .. ' gp', RED)
  addSum(sums, 'Fund after', gold(numbers.after) .. ' gp', GOLD)
  addLine(sums, '')
  g_ui.createWidget('GuildTitle', sums):setText('Guild XP')
  addSum(sums, 'This week', '+' .. gold(numbers.bought) .. ' XP')
  if guild.level >= MAX_LEVEL then
    addSum(sums, 'Level', 'max level', GOLD)
  else
    local missing = guild.next - guild.xp
    addSum(sums, 'Missing for level ' .. (guild.level + 1), gold(missing) .. ' XP')
    local weeks = numbers.bought > 0 and math.ceil(missing / numbers.bought) or 0
    addSum(sums, 'Level ' .. (guild.level + 1) .. ' in about', weeks > 0 and (weeks .. (weeks == 1 and ' week' or ' weeks')) or 'never at this rate', GOLD)
  end
  addLine(sums, '')
  local note = addLine(sums, 'If the fund cannot pay every salary, all salaries are cut alike and no XP is bought that week.', DIM)
  note:setTextWrap(true)
  note:setHeight(44)
end

local function refreshFund()
  local guild = state.guild
  local this = panel('fund')
  local leader = myRank() == 4
  this.left.fund:setText(gold(guild.fund) .. ' gp')
  filling = true
  for id, config in pairs(SLIDERS) do
    local bar = this.left.sliders[id].bar
    bar:setMinimum((config.min or 0) / config.step)
    bar:setMaximum(config.max / config.step)
    bar:setValue(math.floor((tonumber(guild[config.field]) or 0) / config.step + 0.5))
    bar:setEnabled(leader)
    bar.onValueChange = function() if not filling then refreshSums() end end
  end
  filling = false
  this.left.save:setEnabled(leader)
  refreshSums()
end

function donate()
  local this = panel('fund')
  local amount = tonumber(this.left.amount:getText())
  if not amount or amount < 1 then
    setStatus('Type how much gold to donate.', RED)
    return
  end
  send({a = 'donate', gold = math.floor(amount)})
  this.left.amount:setText('')
end

function saveSettings()
  if myRank() ~= 4 then return end
  send({a = 'settings', dues = sliderValue('dues'), share = sliderValue('share'), so = sliderValue('officer'), ss = sliderValue('soldier')})
end

-- Levels and bonuses ---------------------------------------------------------------

local function refreshLevels()
  local this = panel('levels')
  local current = state and state.guild and state.guild.level or 1
  viewLevel = viewLevel or current
  local bar = this.top.view.bar
  filling = true
  bar:setMinimum(1)
  bar:setMaximum(MAX_LEVEL)
  bar:setValue(viewLevel)
  filling = false
  bar.onValueChange = function(_, value)
    if not filling then
      viewLevel = value
      refreshLevels()
    end
  end
  this.top.view.label:setText('Look at level ' .. viewLevel .. (state and state.guild and viewLevel == current and ' (your guild)' or ''))
  local total = 0
  for level = 1, viewLevel - 1 do total = total + level * XP_PER_LEVEL end
  this.top.facts:destroyChildren()
  local function fact(label, value, width)
    local stat = g_ui.createWidget('GuildStat', this.top.facts)
    stat:setWidth(width)
    stat.label:setText(label)
    stat.value:setText(value)
    stat.note:setVisible(false)
    stat:setImageSource('')
  end
  fact('Member slots', tostring(BASE_SLOTS + 2 * (viewLevel - 1)), 86)
  fact('Bonuses', math.floor(viewLevel / 4) .. ' of 10', 70)
  fact('XP for the next level', viewLevel >= MAX_LEVEL and 'max level' or gold(viewLevel * XP_PER_LEVEL), 132)
  fact('Total XP so far', gold(total), 120)
  this.cells:destroyChildren()
  local width = math.floor((this.cells:getWidth() - 39 * 2) / 40)
  for level = 1, MAX_LEVEL do
    local cell = g_ui.createWidget('GuildCell', this.cells)
    cell:setWidth(width)
    local milestone = level % 4 == 0
    cell:setBackgroundColor(level <= viewLevel and (milestone and '#F0D98A' or '#C9A227') or (milestone and '#5D5A52' or '#2C2B28'))
    cell:setTooltip('Level ' .. level)
  end
  this.cards:destroyChildren()
  for _, bonus in ipairs(BONUSES) do
    local card = g_ui.createWidget('GuildBonusCard', this.cards)
    local active = viewLevel >= bonus[1]
    card.head:setText('Level ' .. bonus[1] .. (active and ', active' or ', locked'))
    card.head:setColor(active and GOLD or DIM)
    card.name:setText(bonus[2])
    card.text:setText(bonus[3])
  end
end

-- Window ---------------------------------------------------------------------------

function refresh()
  if not window then return end
  local hasGuild = state and state.guild ~= nil
  for _, name in ipairs(TABS) do
    window.tabs[name]:setOn(name == tab)
    panel(name):setVisible(false)
  end
  window.content.nonePanel:setVisible(false)
  if NEEDS_GUILD[tab] and not hasGuild then
    window.content.nonePanel:setVisible(true)
    return
  end
  panel(tab):setVisible(true)
  if tab == 'find' then
    refreshList()
  elseif tab == 'guild' then
    refreshGuild()
  elseif tab == 'members' then
    refreshMembers()
  elseif tab == 'crest' then
    refreshCrest()
  elseif tab == 'fund' then
    refreshFund()
  elseif tab == 'levels' then
    refreshLevels()
  end
end

function selectTab(name)
  tab = name
  if window then window.status:setText('') end
  if name == 'crest' then draft = nil end
  if name == 'levels' then viewLevel = nil end
  if name == 'find' then
    send({a = 'list', q = panel('find').search:getText()})
  elseif NEEDS_GUILD[name] then
    send({a = 'open'})
  end
  refresh()
end

function onOpcode(protocol, opcode, buffer)
  if not window or type(buffer) ~= 'string' then return end
  local ok, data = pcall(json.decode, buffer)
  if not ok or type(data) ~= 'table' then return end
  if data.a == 'state' then
    local had = state and state.guild ~= nil
    state = data
    if type(data.bonuses) == 'table' and #data.bonuses == #BONUSES then BONUSES = data.bonuses end
    if (state.guild ~= nil) ~= had then
      draft = nil
      viewLevel = nil
      if window:isVisible() and state.guild and tab == 'find' then tab = 'guild' end
    end
    if window:isVisible() then refresh() end
  elseif data.a == 'list' then
    guilds = type(data.guilds) == 'table' and data.guilds or {}
    if window:isVisible() and tab == 'find' then refreshList() end
  elseif data.a == 'msg' then
    setStatus(tostring(data.text or ''), data.ok and GREEN or RED)
  end
end

function show()
  if not window or not g_game.isOnline() then return end
  window:show()
  window:raise()
  window:focus()
  syncToolbar()
  setStatus('')
  if not state then tab = 'find' end
  send({a = 'open'})
  send({a = 'list', q = panel('find').search:getText()})
  refresh()
end

function hide()
  if not window then return end
  window:hide()
  syncToolbar()
  if foundWindow then foundWindow:destroy() end
end

function toggle()
  if window and window:isVisible() then hide() else show() end
end

local function reset()
  state, guilds, selected, draft, viewLevel = nil, {}, nil, nil, nil
  showApplications = false
  tab = 'find'
  hide()
end

local function online()
  reset()
end

function init()
  window = g_ui.displayUI('guilds')
  window:hide()
  connect(g_game, {onGameStart = online, onGameEnd = reset})
  ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode, true)
end

function terminate()
  disconnect(g_game, {onGameStart = online, onGameEnd = reset})
  ProtocolGame.unregisterExtendedOpcode(OPCODE)
  if searchEvent then removeEvent(searchEvent) searchEvent = nil end
  if foundWindow then foundWindow:destroy() foundWindow = nil end
  if window then window:destroy() window = nil end
end
