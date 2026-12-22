local OPCODE = 126
local window, refreshEvent, timeoutEvent, startupEvent, requestEvent
local current, incoming, latestSnapshot, lastRequest
local readyCount = 0
local ranks = {
  {name='Novice', numeral='I', fraction=0},
  {name='Adventurer', numeral='II', fraction=0.10},
  {name='Veteran', numeral='III', fraction=0.25},
  {name='Elite', numeral='IV', fraction=0.50},
  {name='Master', numeral='V', fraction=0.75},
  {name='Legend', numeral='VI', fraction=1}
}
local rankTrophies = {'Deer trophy', 'Wolf trophy', 'Orc trophy', 'Cyclops trophy', 'Dragon lord trophy', 'Demon trophy'}

-- The trophy hall. Every number here mirrors tools/generate/generate-achievement-hall.py,
-- which draws the pictures: tile (0, 0) of the room sits at pixel (40, 48) of
-- the 600 x 320 picture and the pedestals stand on the columns and rows below.
local HALL_WIDTH, HALL_HEIGHT, ORIGIN_X, ORIGIN_Y = 600, 320, 40, 48
local PEDESTAL_COLUMNS, PEDESTAL_ROWS = {2, 4, 6, 10, 12, 14}, {2, 5}
local RANK_COLUMNS = {3, 5, 7, 9, 11, 13}
local IMAGES = '/images/achievements/'

local function commas(value)
  local text = tostring(math.floor(value))
  while true do
    local replaced, count = text:gsub('^(%d+)(%d%d%d)', '%1,%2')
    text = replaced
    if count == 0 then return text end
  end
end

local function short(value)
  if value >= 1000000 then return (value / 1000000) .. 'M' end
  if value >= 10000 then return (value / 1000) .. 'k' end
  return commas(value)
end

local function reach(what) return function(target) return 'Reach ' .. what .. ' ' .. target end end

-- One pedestal per track, in the order of the rows of hall_items.png. `prefix`
-- is the id the server gives the five objectives of the track.
local tracks = {
  {prefix='steps_', name='Steps walked', short='Steps', title=function(target) return 'Walk ' .. commas(target) .. ' steps' end,
    items={'Leather boots', 'Soft boots', 'Steel boots', 'Boots of haste', 'Golden boots'}},
  {prefix='level_', name='Character level', short='Level', title=reach('level'),
    items={'Gold coin', 'Platinum coin', 'Crystal coin', 'Golden helmet', 'Crown'}},
  {prefix='monsterKills_', name='Monsters defeated', short='Monsters', title=function(target) return 'Defeat ' .. commas(target) .. ' monsters' end,
    items={'Wolf trophy', 'Orc trophy', 'Cyclops trophy', 'Dragon lord trophy', 'Demon trophy'}},
  {prefix='pvpKills_', name='PvP kills', short='PvP', title=function(target) return target == 1 and 'Win your first PvP fight' or 'Reach ' .. commas(target) .. ' PvP kills' end,
    items={'Leather helmet', 'Soldier helmet', 'Warrior helmet', 'Crusader helmet', 'Demon helmet'}},
  {prefix='deaths_', name='Deaths', short='Deaths', title=function(target) return target == 1 and 'Die for the first time' or 'Die ' .. commas(target) .. ' times' end,
    items={'Bone', 'Big bone', 'Skull', 'Skull of Ratha', 'Burning skull'}},
  {prefix='skill_7_', name='Magic level', short='Magic', title=reach('magic level'),
    items={'Spell rune', 'Spellbook', 'Crystal ball', 'Orb', 'Spellbook'}},
  {prefix='skill_0_', name='Fist fighting', short='Fist', title=reach('fist fighting'),
    items={'Power ring', 'Power ring', 'Power ring', 'Power ring', 'Power ring'}},
  {prefix='skill_1_', name='Club fighting', short='Club', title=reach('club fighting'),
    items={'Club', 'Mace', 'Morning star', 'War hammer', 'Thunder hammer'}},
  {prefix='skill_2_', name='Sword fighting', short='Sword', title=reach('sword fighting'),
    items={'Sword', 'Longsword', 'Two handed sword', 'Giant sword', 'Magic sword'}},
  {prefix='skill_3_', name='Axe fighting', short='Axe', title=reach('axe fighting'),
    items={'Axe', 'Battle axe', 'Double axe', 'Knight axe', 'Great axe'}},
  {prefix='skill_4_', name='Distance fighting', short='Distance', title=reach('distance fighting'),
    items={'Spear', 'Bow', 'Crossbow', 'Burst arrow', 'Power bolt'}},
  {prefix='skill_5_', name='Shielding', short='Shielding', title=reach('shielding'),
    items={'Wooden shield', 'Steel shield', 'Dragon shield', 'Demon shield', 'Mastermind shield'}}
}

-- Rooms II and III: the deeds of the server (data/custom/achievements/deeds.lua),
-- one pedestal each, with one to three tiers. Same order as the rows of
-- hall_items.png after the twelve tracks above.
local function deed(key, name, title, items)
  return {prefix='deed_' .. key .. '_', name=name, short=name, title=title, items=items}
end
local function count(text) return function(target) return string.format(text, commas(target)) end end
local function fixed(text) return function() return text end end
local deeds = {
  deed('wayfarer', 'Wayfarer', count('Visit the temple of %s towns'), {'Ankh'}),
  deed('oldSalt', 'Old Salt', count('Arrive by boat or carpet at %s ports'), {'Bottle'}),
  deed('rookie', 'Rookie No More', function() return 'Leave Rookgaard at level 8' end, {'Club'}),
  deed('treasure', 'Treasure Seeker', count('Find the treasure of %s regions'), {'White pearl', 'Chest', 'Treasure chest'}),
  deed('bookworm', 'Bookworm', count('Read %s different books'), {'Book', 'Purple tome'}),
  deed('questor', 'Questor', count('Complete %s quests'), {'Letter', 'Scroll', 'Map'}),
  deed('naturalist', 'Naturalist', count('Complete %s Bestiary journals'), {'Sling herb', 'Small ruby', 'Small diamond'}),
  deed('demonbane', 'Demonbane', function() return 'Complete the Bestiary journal of the Demon' end, {'Demon armor'}),
  deed('nightHunter', 'Night Hunter', count('Defeat %s monsters at night'), {'Lit torch'}),
  deed('raidBreaker', 'Raid Breaker', count('Defeat raiders of %s different raids'), {'Dark armor', 'Golden armor'}),
  deed('luckyFind', 'Lucky Find', function(target) return 'Loot ' .. ({'a rare', 'an epic', 'a legendary'})[target] .. ' item' end,
    {'Blue gem', 'Violet gem', 'Phoenix egg'}),
  deed('closeCall', 'Close Call', function() return 'Survive a monster with less than 5% health' end, {'Life ring'}),
  deed('contractor', 'Contractor', count('Complete %s tasks of the Task Board'), {'Trap', 'Shovel', 'Rope'}),
  deed('headhunter', 'Headhunter', count('Collect %s bounties'), {'Skull', 'Skull staff'}),
  deed('faithful', 'Faithful', count('Open %s weekly reward chests'), {'Watch', 'Piggy bank', 'Lyre'}),
  deed('annihilator', 'Annihilator', function() return 'Complete the Annihilator' end, {'Stonecutter axe'}),
  deed('legend', 'Legend of 7.4', function() return 'Annihilator, Demon Helmet and Paradox Tower' end, {'Magic plate armor'}),
  deed('homeowner', 'Homeowner', count('Keep a house for %s days'), {'Golden key'}),
  deed('designer', 'Interior Designer', count('Build %s different furniture in your house'), {'Throne'}),
  deed('trader', 'Trader', count('Sell %s times in the Market to other players'), {'Parcel'}),
  deed('disciplined', 'Disciplined', count('Train %s times for an hour in the Tournament Camp'), {'Wooden shield', 'Steel shield'}),
  deed('ironWill', 'Iron Will', count('Train %s hours offline'), {'Elven amulet'}),
  deed('sharedSpoils', 'Shared Spoils', count('Defeat %s monsters in a party of the four vocations'), {'Present'}),
  deed('angler', 'Patient Angler', count('Catch %s fish'), {'Fishing rod'}),
-- Rooms IV to XII: one trophy each (deeds 25-132 of the server).
  -- Hall IV: common prey of the Bestiary
  deed('slayRat', 'Rat Catcher', count('Rat: %s kills in the Bestiary'), {'Cheese'}),
  deed('slayRotworm', 'Worm Turner', count('Rotworm: %s kills in the Bestiary'), {'Big Bone'}),
  deed('slayTroll', 'Troll Bane', count('Troll: %s kills in the Bestiary'), {'Studded Club'}),
  deed('slayWolf', 'Wolf Hunter', count('Wolf: %s kills in the Bestiary'), {'Wolf Tooth Chain'}),
  deed('slayBear', 'Bear Wrestler', count('Bear: %s kills in the Bestiary'), {'Ham'}),
  deed('slayOrc', 'Orc Breaker', count('Orc: %s kills in the Bestiary'), {'Orc Trophy'}),
  deed('slayMinotaur', 'Minotaur Hunter', count('Minotaur: %s kills in the Bestiary'), {'Minotaur Trophy'}),
  deed('slayDwarf', 'Dwarf Smasher', count('Dwarf: %s kills in the Bestiary'), {'Dwarven Helmet'}),
  deed('slayElf', 'Elf Stalker', count('Elf: %s kills in the Bestiary'), {'Serpent Sword'}),
  deed('slayAmazon', 'Amazon Slayer', count('Amazon: %s kills in the Bestiary'), {'Sabre'}),
  deed('slayCyclops', 'Cyclops Hunter', count('Cyclops: %s kills in the Bestiary'), {'Cyclops Trophy'}),
  deed('slaySkeleton', 'Bone Breaker', count('Skeleton: %s kills in the Bestiary'), {'Bone'}),
  -- Hall V: dwellers of tombs and dungeons
  deed('slayGhoul', 'Ghoul Burner', count('Ghoul: %s kills in the Bestiary'), {'Torch'}),
  deed('slayMummy', 'Tomb Raider', count('Mummy: %s kills in the Bestiary'), {'Scarab Coin'}),
  deed('slayScarab', 'Scarab Crusher', count('Scarab: %s kills in the Bestiary'), {'Scarab Amulet'}),
  deed('slayDemonSkeleton', 'Grave Keeper', count('Demon Skeleton: %s kills in the Bestiary'), {'Bone Shield'}),
  deed('slayBonebeast', 'Bonebeast Breaker', count('Bonebeast: %s kills in the Bestiary'), {'Bone Club'}),
  deed('slayVampire', 'Vampire Hunter', count('Vampire: %s kills in the Bestiary'), {'Garlic Necklace'}),
  deed('slayStoneGolem', 'Golem Breaker', count('Stone Golem: %s kills in the Bestiary'), {'Stone Skin Amulet'}),
  deed('slayBeholder', 'Eye Gouger', count('Beholder: %s kills in the Bestiary'), {'Beholder Shield'}),
  deed('slayNecromancer', 'Necromancer Hunter', count('Necromancer: %s kills in the Bestiary'), {'Candlestick'}),
  deed('slayBanshee', 'Banshee Silencer', count('Banshee: %s kills in the Bestiary'), {'Mirror'}),
  deed('slayOrcBerserker', 'Berserker Tamer', count('Orc Berserker: %s kills in the Bestiary'), {'Battle Shield'}),
  deed('slayDwarfGuard', 'Guard Breaker', count('Dwarf Guard: %s kills in the Bestiary'), {'Dwarven Shield'}),
  -- Hall VI: legendary prey
  deed('slayDragon', 'Dragon Slayer', count('Dragon: %s kills in the Bestiary'), {'Dragon Shield'}),
  deed('slayDragonLord', 'Dragon Lord Slayer', count('Dragon Lord: %s kills in the Bestiary'), {'Dragon Scale Mail'}),
  deed('slayGiantSpider', 'Spider Bane', count('Giant Spider: %s kills in the Bestiary'), {'Knight Legs'}),
  deed('slayBehemoth', 'Behemoth Hunter', count('Behemoth: %s kills in the Bestiary'), {'Behemoth Trophy'}),
  deed('slayHydra', 'Flame Queller', count('Fire Elemental: %s kills in the Bestiary'), {'Fire Mushroom'}),
  deed('slayWarlock', 'Warlock Bane', count('Warlock: %s kills in the Bestiary'), {'Mind Stone'}),
  deed('slayBlackKnight', 'Black Knight\'s End', count('Black Knight: %s kills in the Bestiary'), {'Dark Helmet'}),
  deed('slayHero', 'Hero Hunter', count('Hero: %s kills in the Bestiary'), {'Crown Shield'}),
  deed('slayLich', 'Lich Bane', count('Lich: %s kills in the Bestiary'), {'Blue Robe'}),
  deed('slaySerpentSpawn', 'Priestess Bane', count('Priestess: %s kills in the Bestiary'), {'Talon'}),
  deed('slayNightmare', 'Gargoyle Breaker', count('Gargoyle: %s kills in the Bestiary'), {'Morning Star'}),
  deed('slayAncientScarab', 'Scarab Lord', count('Ancient Scarab: %s kills in the Bestiary'), {'Holy Scarab'}),
  -- Hall VII: raids and invasions
  deed('raidOrshabaal', 'Orshabaal Repelled', fixed('Defeat a demon of Orshabaal\'s raid on Edron'), {'Demon Shield'}),
  deed('raidDemodras', 'Demodras Felled', fixed('Defeat a raider of Demodras on the Plains of Havoc'), {'Dragon Lance'}),
  deed('raidDharalion', 'Dharalion\'s Fall', fixed('Defeat a raider of Dharalion in Shadowthorn'), {'Holy Falcon'}),
  deed('raidNecropolis', 'Necropolis Watch', fixed('Defeat a raider of the Necropolis beholders'), {'Strange Symbol'}),
  deed('raidMinoGeneral', 'General\'s Defeat', fixed('Defeat a raider of the minotaur general of Mintwallin'), {'Horned Helmet'}),
  deed('raidDrefia', 'Drefia Cleansed', fixed('Defeat a raider of the necromancers of Drefia'), {'Candelabrum'}),
  deed('raidSpiderPlague', 'Spider Plague', fixed('Defeat a raider of the spider plague of Kazordoon'), {'Machete'}),
  deed('raidUndead', 'Undead Tide', fixed('Defeat a raider of the undead invasion of Darashia'), {'Blessed Ankh'}),
  deed('raidScarabs', 'Scarab Swarm', fixed('Defeat a raider of the scarab invasion of Ankrahmun'), {'Sandals'}),
  deed('raidThaisOrcs', 'Defender of Thais', fixed('Defeat a raider of the orc invasion of Thais'), {'Battle Hammer'}),
  deed('raidCarlinOrcs', 'Defender of Carlin', fixed('Defeat a raider of the orcs at the tower of Carlin'), {'Viking Helmet'}),
  deed('raidYetis', 'Yeti Hunter', fixed('Defeat a raider of the yetis of Folda'), {'Football'}),
  -- Hall VIII: stories of the world
  deed('qBlueDjinn', 'Friend of the Marid', fixed('Complete the missions of the Marid'), {'Mystic Turban'}),
  deed('qGreenDjinn', 'Friend of the Efreet', fixed('Complete the missions of the Efreet'), {'Green Gem'}),
  deed('qApeCity', 'Behemoth\'s Hoard', fixed('Open a chest of the Behemoth Quest'), {'Golden Armor'}),
  deed('qBanshee', 'The Banshee\'s Trial', fixed('Complete the Banshee Quest'), {'Wedding Ring'}),
  deed('qExplorers', 'Fire Axe', fixed('Open the chest of the Fire Axe Quest'), {'Fire Axe'}),
  deed('qErrands', 'Dwarven Armor', fixed('Open the chest of the Dwarven Armor Quest'), {'Dwarven Armor'}),
  deed('qOldDragon', 'The Old Dragon', fixed('Help the old dragon'), {'White Mushroom'}),
  deed('qPostman', 'Archpostman', fixed('Become an archpostman'), {'Present'}),
  deed('qWhiteRaven', 'White Raven Monastery', fixed('Return Brother Fugio\'s diary'), {'Red Robe'}),
  deed('qWindtrouser', 'Windtrouser\'s Friend', fixed('Gain the friendship of Windtrouser'), {'Green Tunic'}),
  deed('qSamBackpack', 'Sam\'s Old Backpack', fixed('Return Sam\'s old backpack and the dwarven armor'), {'Dwarven Armor'}),
  deed('qParadoxClues', 'The Tale of Hugo', fixed('Follow the four clues of the tale of Hugo'), {'Wooden Doll'}),
  -- Hall IX: famous treasures
  deed('tDemonHelmet', 'Demon Helmet', fixed('Open the chest of the Demon Helmet'), {'Demon Helmet'}),
  deed('tBanshee', 'Banshee\'s Reward', fixed('Open a reward chest of the Banshee Quest'), {'Stealth Ring'}),
  deed('tAncientHelmet', 'Helmet of the Ancients', fixed('Open the seven chests of the Helmet of the Ancients'), {'Helmet of the Ancients'}),
  deed('tOrcFortress', 'Orc Fortress', fixed('Open a treasure chest of the Orc Fortress'), {'Fire Sword'}),
  deed('tBlackKnight', 'Black Knight\'s Treasure', fixed('Open a chest of the Black Knight'), {'Crown Armor'}),
  deed('tNobleArmor', 'Noble Armor', fixed('Open a chest of the Noble Armor quest'), {'Noble Armor'}),
  deed('tDevilHelmet', 'Devil Helmet', fixed('Open a chest of the Devil Helmet quest'), {'Devil Helmet'}),
  deed('tDesertDungeon', 'Desert Dungeon', fixed('Open the chest of the Desert Dungeon'), {'Time Ring'}),
  deed('tMedusa', 'Medusa Shield', fixed('Open the chest of the Medusa Shield'), {'Medusa Shield'}),
  deed('tCrusader', 'Crusader Helmet', fixed('Open the chest of the Crusader Helmet'), {'Crusader Helmet'}),
  deed('tNaginata', 'Naginata', fixed('Open the chest of the Naginata'), {'Naginata'}),
  deed('tParadox', 'Paradox Tower', fixed('Open a reward chest of the Paradox Tower'), {'Might Ring'}),
  -- Hall X: quest chests of every region
  deed('cRookgaard', 'Rookgaard Secrets', count('Open %s quest chests near Rookgaard'), {'Copper Key'}),
  deed('cThais', 'Thais Hoard', count('Open %s quest chests near Thais'), {'Silver Key'}),
  deed('cCarlin', 'Carlin Cache', count('Open %s quest chests near Carlin'), {'Bone Key'}),
  deed('cKazordoon', 'Kazordoon Vaults', count('Open %s quest chests near Kazordoon'), {'Golden Mug'}),
  deed('cAbDendriel', 'Ab\'Dendriel Stash', count('Open %s quest chests near Ab\'Dendriel'), {'Teddy Bear'}),
  deed('cVenore', 'Venore Coffers', count('Open %s quest chests near Venore'), {'Crystal Necklace'}),
  deed('cEdron', 'Edron Relics', count('Open %s quest chests near Edron'), {'Protection Amulet'}),
  deed('cDarashia', 'Darashia Sands', count('Open %s quest chests near Darashia'), {'Platinum Amulet'}),
  deed('cAnkrahmun', 'Ankrahmun Tombs', count('Open %s quest chests near Ankrahmun'), {'Ancient Amulet'}),
  deed('cSolitude', 'Isle of Solitude', count('Open %s quest chests near the Isle of Solitude'), {'Family Brooch'}),
  deed('cAll50', 'Chest Hunter', count('Open %s quest chests'), {'Great Shield'}),
  deed('cAll100', 'Chest Legend', count('Open %s quest chests'), {'Phoenix Shield'}),
  -- Hall XI: marks of the veteran
  deed('vLibrarian', 'Librarian', count('Read %s different books'), {'Spellbook'}),
  deed('vMasterAngler', 'Master Angler', count('Catch %s fish'), {'Salmon'}),
  deed('vTaskmaster', 'Taskmaster', count('Complete %s tasks of the Task Board'), {'Closed Trap'}),
  deed('vBountyLegend', 'Bounty Legend', count('Collect %s bounties'), {'Skull Staff'}),
  deed('vDevoted', 'Devoted', count('Open %s weekly reward chests'), {'Piggy Bank'}),
  deed('vMerchant', 'Merchant Prince', count('Sell %s times in the Market to other players'), {'Bag'}),
  deed('vNightStalker', 'Creature of the Night', count('Defeat %s monsters at night'), {'Lamp'}),
  deed('vBrothers', 'Brothers in Arms', count('Defeat %s monsters in a party of the four vocations'), {'Guardian Halberd'}),
  deed('vUnbreakable', 'Unbreakable', count('Train %s hours offline'), {'Elven Amulet'}),
  deed('vTireless', 'Tireless', count('Train %s times for an hour in the Tournament Camp'), {'Steel Shield'}),
  deed('vLandlord', 'Landlord', count('Keep a house for %s days'), {'Golden Key'}),
  deed('vMasterNaturalist', 'Master Naturalist', count('Complete %s Bestiary journals'), {'Dark Mushroom'}),
  -- Hall XII: fates and roads
  deed('promoted', 'Promoted', fixed('Get the promotion of your vocation'), {'Golden Helmet'}),
  deed('knight50', 'Knight of Renown', count('Reach level %s as a knight'), {'Giant Sword'}),
  deed('paladin50', 'Paladin of Renown', count('Reach level %s as a paladin'), {'Crossbow'}),
  deed('sorcerer50', 'Sorcerer of Renown', count('Reach level %s as a sorcerer'), {'Orb'}),
  deed('druid50', 'Druid of Renown', count('Reach level %s as a druid'), {'Magic Light Wand'}),
  deed('untouched', 'Untouched', count('Reach level %s without ever dying'), {'Amulet of Loss'}),
  deed('rookVeteran', 'Rookgaard Veteran', count('Reach level %s in Rookgaard, before choosing a vocation'), {'Leather Armor'}),
  deed('deepDelver', 'Deep Delver', fixed('Reach the deepest floor of the world'), {'Pick'}),
  deed('deathRat', 'Rat\'s Revenge', fixed('Be killed by a rat'), {'Mug'}),
  deed('deathDragon', 'Dragon\'s Breath', fixed('Be killed by a dragon'), {'Fire Axe'}),
  deed('deathSpider', 'Caught in the Web', fixed('Be killed by a giant spider'), {'Poison Dagger'}),
  deed('deathDemon', 'Demon\'s Toy', fixed('Be killed by a demon'), {'Demon Trophy'}),
}
for _, track in ipairs(deeds) do tracks[#tracks + 1] = track end
local ROOMS = {
  {'I', 'Hall I: level, skills and hunting'},
  {'II', 'Hall II: travel, quests and the Bestiary'},
  {'III', 'Hall III: tasks, houses, trade and training'},
  {'IV', 'Hall IV: common prey of the Bestiary'},
  {'V', 'Hall V: dwellers of tombs and dungeons'},
  {'VI', 'Hall VI: legendary prey'},
  {'VII', 'Hall VII: raids and invasions'},
  {'VIII', 'Hall VIII: stories of the world'},
  {'IX', 'Hall IX: famous treasures'},
  {'X', 'Hall X: quest chests of every region'},
  {'XI', 'Hall XI: marks of the veteran'},
  {'XII', 'Hall XII: fates and roads'},
}
local PEDESTALS = 12
-- Rows of hall_items.png: the 12 tracks of room I and the deeds of rooms II and
-- III. The trophies of rooms IV to XII are the rows of hall_items2.png.
local FIRST_SHEET_ROWS = 36
local MAX_ENTRIES = 300
local room = 1
local roomCount = 1

local hall = {scale=0, lights={}, glows={}, items={}, frames={}, dots={}, spots={}, trophies={}}
local selected, userSelected = nil, false
-- Rows shown in the list of titles, to rebuild it only when something changed.
local titleSignature

-- Track shown on pedestal `index` (1-12) of the current room.
local function trackAt(index) return (room - 1) * PEDESTALS + index end

local function cancel(event) if event then removeEvent(event) end end

local function syncPlayerBarSelection()
  local playerBars = modules.game_playerbars
  if playerBars and playerBars.setActionSelected then
    playerBars.setActionSelected('achievements', window and window:isVisible())
  end
end

local function send(action, id)
  if not g_game.isOnline() or not g_game.getFeature(GameExtendedOpcode) then return false end
  local protocol = g_game.getProtocolGame()
  if not protocol then return false end
  -- deeds and rooms: this client shows rooms II to XII, so the server may send them.
  protocol:sendExtendedOpcode(OPCODE, json.encode({action = action, id = id, deeds = true, rooms = #ROOMS}))
  return true
end

local function updateUnread(count)
  if modules.game_playerbars and modules.game_playerbars.setAchievementsUnread then
    modules.game_playerbars.setAchievementsUnread(math.max(0, tonumber(count) or 0) + readyCount)
  end
end

local function updateClaimButton()
  if window then
    window.claimButton:setVisible(readyCount > 0)
    window.claimButton:setEnabled(readyCount > 0 and not timeoutEvent and not requestEvent
      and g_game.isOnline() and g_game.getFeature(GameExtendedOpcode))
  end
end

local function place(widget, x, y, width, height)
  widget:setMarginLeft(x)
  widget:setMarginTop(y)
  widget:setSize({width=width, height=height})
  return widget
end

local function picture(class, parent, image, x, y, width, height)
  local widget = place(g_ui.createWidget(class, parent), x, y, width, height)
  if image then widget:setImageSource(IMAGES .. image) end
  return widget
end

-- Cell of hall_items.png (or hall_items2.png from room IV on): one row per
-- track, five lit items then their silhouettes.
local function itemClip(track, tier, lit)
  local row = track > FIRST_SHEET_ROWS and track - FIRST_SHEET_ROWS or track
  return {x=((lit and 0 or 5) + tier - 1) * 32, y=(row - 1) * 32, width=32, height=32}
end

-- Shows the trophy of `track` on `widget`, switching the sheet when needed.
local function showItem(widget, track, tier, lit)
  local sheet = IMAGES .. (track > FIRST_SHEET_ROWS and 'hall_items2' or 'hall_items')
  if widget.sheet ~= sheet then
    widget:setImageSource(sheet)
    widget.sheet = sheet
  end
  widget:setImageClip(itemClip(track, tier, lit))
end

function selectPedestal(index)
  local track = trackAt(index)
  if not tracks[track] then return end
  selected, userSelected = track, true
  render()
end

function selectRoom(index)
  if not ROOMS[index] or index > roomCount or index == room then return end
  room, selected, userSelected = index, nil, false
  render()
end

-- The arrows beside the room name; they wrap around.
function stepRoom(step)
  if roomCount <= 1 then return end
  selectRoom((room - 1 + step) % roomCount + 1)
end

-- Lays the room out once for a zoom of 1 or 2; render() only repaints it.
local function buildHall(scale)
  if hall.scale == scale then return end
  local panel = window.hall
  panel:destroyChildren()
  hall = {scale=scale, lights={}, glows={}, items={}, frames={}, dots={}, spots={}, trophies={}}
  place(panel, 0, 0, HALL_WIDTH * scale, HALL_HEIGHT * scale)
  local function p(value) return value * scale end
  local position = {}
  for _, row in ipairs(PEDESTAL_ROWS) do
    for _, column in ipairs(PEDESTAL_COLUMNS) do
      position[#position + 1] = {x=ORIGIN_X + column * 32, y=ORIGIN_Y + row * 32}
    end
  end
  hall.statue = picture('HallImage', panel, 'hall_statue', p(HALL_WIDTH / 2 - 4 - 80), p(84 - 80), p(160), p(160))
  for index, tile in ipairs(position) do
    hall.lights[index] = picture('HallImage', panel, 'hall_light', p(tile.x + 8 - 64), p(tile.y + 10 - 64), p(128), p(128))
  end
  for index, column in ipairs(RANK_COLUMNS) do
    hall.trophies[index] = picture('HallSpot', panel, 'hall_ranks', p(ORIGIN_X + column * 32 - 32), p(ORIGIN_Y), p(64), p(32))
  end
  for index, tile in ipairs(position) do
    hall.glows[index] = picture('HallImage', panel, 'hall_glow', p(tile.x - 20), p(tile.y - 20), p(56), p(56))
    hall.items[index] = picture('HallImage', panel, 'hall_items', p(tile.x - 8), p(tile.y - 8), p(32), p(32))
    hall.frames[index] = picture('HallFrame', panel, nil, p(tile.x - 9), p(tile.y - 9), p(35), p(39))
    hall.frames[index]:setBorderWidth(scale)
    hall.dots[index] = {}
    for tier = 1, 5 do
      hall.dots[index][tier] = picture('HallImage', panel, nil, p(tile.x - 2 + (tier - 1) * 5), p(tile.y + 32), p(3), p(3))
    end
    local spot = picture('HallSpot', panel, nil, p(tile.x - 10), p(tile.y - 12), p(40), p(50))
    spot.onClick = function() selectPedestal(index) end
    hall.spots[index] = spot
  end

  -- At zoom 2 the two plaques lie over the lower wall; at zoom 1 they go below the room.
  local big = scale == 2
  local plaqueTop = big and p(HALL_HEIGHT) - 114 or HALL_HEIGHT + 6
  place(window.plaque, big and 14 or 0, plaqueTop, big and 496 or 297, 104)
  place(window.tiers, big and p(HALL_WIDTH) - 466 or 303, plaqueTop, big and 452 or 297, 104)
  local frame = window.plaque.bigFrame
  frame:setSize({width=big and 68 or 34, height=big and 68 or 34})
  frame.bigItem:setSize({width=big and 64 or 32, height=big and 64 or 32})
  for tier = 1, 5 do window.tiers.tierRow['tier' .. tier]:setWidth(big and 83 or 50) end
  -- The room buttons sit at the top of the big room; in the small one the
  -- bonuses take that space, so they go on the lower wall, over the doorway.
  window.rooms:setMarginTop(big and 8 or HALL_HEIGHT - 26)
  -- The title goes under the rank; in the small room, on the lower wall.
  window.titleButton:setMarginTop(big and 42 or HALL_HEIGHT - 26)
  window.titleButton:setWidth(big and 240 or 224)
  window.message:setMarginTop(big and 66 or 42)
  window.titlePanel:setMarginTop(big and 66 or 42)
  window.titlePanel:setHeight(big and 380 or HALL_HEIGHT - 72)
  for column, id in ipairs({'speed', 'attack', 'pvp', 'death', 'xp'}) do
    window.bonuses[id].icon:setImageClip({x=(column - 1) * 32, y=0, width=32, height=32})
  end
  hall.big = big
  window:setSize({width=p(HALL_WIDTH) + 14, height=(big and p(HALL_HEIGHT) or HALL_HEIGHT + 110) + 35})
end

-- Groups the flat catalog of the server into the twelve tracks of the hall.
local function trackStates()
  local byId, states = {}, {}
  for _, entry in ipairs(current and current.entries or {}) do byId[entry.id] = entry end
  for index, track in ipairs(tracks) do
    local state = {track=track, tiers={}, done=0, count=0}
    for tier = 1, 5 do
      local entry = byId[track.prefix .. tier]
      if not entry then break end
      state.tiers[tier], state.count = entry, tier
      -- Tiers are earned in order, so the first open one is the next goal.
      if entry.completed and state.done == tier - 1 then state.done = tier end
    end
    -- The tracks of room I always have five tiers; deeds have one to three.
    state.known = state.count > 0 and (index > PEDESTALS or state.count == 5)
    if not state.known then state.tiers, state.done, state.count = {}, 0, 0 end
    state.next = state.tiers[state.done + 1]
    state.ratio = state.next and state.next.progress / state.next.target or (state.known and 1 or 0)
    states[index] = state
  end
  return states
end

local function rankOf(completed, total)
  local rankIndex, thresholds = 1, {}
  for index, rank in ipairs(ranks) do
    thresholds[index] = math.ceil(total * rank.fraction)
    if total > 0 and completed >= thresholds[index] then rankIndex = index end
  end
  return rankIndex, thresholds
end

local function updateRank(completed, total)
  local rankIndex, thresholds = rankOf(completed, total)
  local rank = ranks[rankIndex]
  local goal = thresholds[math.min(#ranks, rankIndex + 1)]
  window.rankName:setText(rank.name)
  window.rankIcon:setImageClip({x=(rankIndex - 1) * 64, y=total > 0 and 0 or 32, width=64, height=32})
  window.rankBar:setText(total > 0 and completed .. ' / ' .. goal or '')
  window.rankBar:setPercent(total > 0 and math.min(100, 100 * completed / goal) or 0)
  if total == 0 then
    window.rankBar:setTooltip('')
  elseif rankIndex == #ranks then
    window.rankBar:setTooltip('Every achievement completed')
  else
    window.rankBar:setTooltip(string.format('%d more to reach %s', goal - completed, ranks[rankIndex + 1].name))
  end
  if hall.statue then hall.statue:setImageClip({x=(rankIndex - 1) * 160, y=0, width=160, height=160}) end
  for index, trophy in ipairs(hall.trophies) do
    local earned = total > 0 and index <= rankIndex
    trophy:setImageClip({x=(index - 1) * 64, y=earned and 0 or 32, width=64, height=32})
    trophy:setTooltip(string.format('%s\n%s', ranks[index].name,
      earned and 'Earned' or (total > 0 and thresholds[index] .. ' / ' .. total or 'Not earned yet')))
  end
end

local function rewardText(entry)
  -- Servers from before the trophy hall still name the retired item reward.
  return entry.reward == 'Item reward retired' and 'Rank progress' or entry.reward
end

local function renderPlaque(index, state)
  local track, plaque, tiers = state.track, window.plaque, window.tiers
  local shown = math.max(1, state.done)
  showItem(plaque.bigFrame.bigItem, index, shown, state.done > 0)
  -- The pictures are trophies of the hall, never items the player receives.
  plaque.bigFrame:setTooltip(state.done > 0 and ('Trophy: ' .. track.items[math.min(state.done, #track.items)]) or '')
  plaque.trackName:setText(track.name)
  local goal = state.next
  if not state.known then
    plaque.bar:setText(''); plaque.reward:setText(''); plaque.bar:setPercent(0)
  elseif goal then
    -- The reward only shows when it is more than the step toward the next rank.
    local reward = rewardText(goal)
    plaque.bar:setText(commas(goal.progress) .. ' / ' .. commas(goal.target))
    plaque.reward:setText(reward ~= 'Rank progress' and reward or '')
    plaque.bar:setPercent(math.min(100, 100 * goal.progress / goal.target))
  else
    plaque.bar:setText(commas(state.tiers[state.count].target)); plaque.reward:setText(''); plaque.bar:setPercent(100)
  end
  plaque.bar:setBackgroundColor(state.known and not goal and '#c9a45c' or '#8E805E')
  local shownTiers = state.known and state.count or (index <= PEDESTALS and 5 or #track.items)
  for tier = 1, 5 do
    local box, entry = tiers.tierRow['tier' .. tier], state.tiers[tier]
    box:setVisible(tier <= shownTiers)
    local status = tier <= state.done and 'Completed' or 'Locked'
    showItem(box.slot.item, index, tier, tier <= state.done)
    box.caption:setText(entry and short(entry.target) or '-')
    box.caption:setColor(tier <= state.done and '#8fbf7a' or (tier == state.done + 1 and '#DDD8C6' or '#8f8e84'))
    if entry and tier == state.done + 1 then status = commas(entry.target - entry.progress) .. ' to go' end
    local trophy = track.items[math.min(tier, #track.items)]
    local wear = entry and entry.wear and '\nTitle: ' .. entry.wear or ''
    box:setTooltip(entry and string.format('%s\nTrophy: %s\nReward: %s%s\n%s', track.title(entry.target), trophy, rewardText(entry), wear, status)
      or ('Trophy: ' .. trophy))
  end
end

-- The bonuses at the top right, icon and value only: account experience first.
-- Speed only shows once earned (steps give it only on some servers).
local BONUSES = {
  {id='xp', key='accountExperience', name='XP', sign='+', percent=true, good=true, always=true,
    tip='Extra experience from monsters for every character of the account.\nEach level or skill milestone and each achievement of halls II and III adds +0.1%, up to +6%.'},
  {id='speed', key='speed', name='Speed', sign='+', tip='Extra speed from the steps walked while hunting.'},
  {id='attack', key='attack', name='Damage', sign='+', percent=true,
    tip='Extra damage on direct physical and magic hits.\n+1% at 100, 1,000, 10,000, 100,000 and 1,000,000 monster kills.'},
  {id='pvp', key='pvp', name='PvP', sign='+', percent=true,
    tip='Extra damage against players.\n+1% at 1, 10, 100, 1,000 and 10,000 PvP kills.'},
  {id='death', key='deathReduction', name='Death loss', sign='-', percent=true, good=true,
    tip='Less experience and skills lost on death.\n1% less at 1, 10, 100, 1,000 and 10,000 deaths.'},
}

function renderBonuses(b)
  local width, shown = 0, 0
  for _, bonus in ipairs(BONUSES) do
    local widget = window.bonuses[bonus.id]
    local value = tonumber(b[bonus.key])
    local visible = value ~= nil and (value > 0 or bonus.id ~= 'speed')
    widget:setVisible(visible)
    if visible then
      local text = bonus.sign .. string.format('%g', value) .. (bonus.percent and '%' or '')
      widget.value:setText(text)
      widget:setTooltip(bonus.tip)
      widget.value:setColor(bonus.good and value > 0 and '#8FD46A' or '#DDD8C6')
      widget:setWidth(32 + widget.value:getTextSize().width + 4)
      width = width + widget:getWidth()
      shown = shown + 1
    end
  end
  window.bonuses:setWidth(math.max(1, width + math.max(0, shown - 1) * 2))
end

-- ------------------------------------------------------------ titles

-- Titles of the completed achievements, in alphabetical order, and how many exist.
local function earnedTitles()
  local goals, list, total = {}, {}, 0
  for _, track in ipairs(tracks) do
    for tier = 1, 5 do goals[track.prefix .. tier] = track end
  end
  for _, entry in ipairs(current and current.entries or {}) do
    if entry.wear then
      total = total + 1
      if entry.completed then
        local track = goals[entry.id]
        list[#list + 1] = {id=entry.id, text=entry.wear, tip=track and track.title(entry.target) or entry.title}
      end
    end
  end
  table.sort(list, function(a, b) return a.text < b.text end)
  return list, total
end

local function addTitleRow(id, text, tip)
  local row = g_ui.createWidget('HallTitle', window.titlePanel.list)
  row:setText(text)
  row:setTooltip(tip)
  row:setOn(id == current.chosenTitle)
  row.onClick = function() chooseTitle(id) end
end

local function renderTitles()
  -- Servers from before the titles do not send them.
  local list, total = earnedTitles()
  window.titleButton:setVisible(total > 0)
  if total == 0 then
    window.titlePanel:setVisible(false)
    titleSignature = nil
    return
  end
  local worn, ids = 'none', {current.chosenTitle}
  for _, title in ipairs(list) do
    if title.id == current.chosenTitle then worn = title.text end
    ids[#ids + 1] = title.id
  end
  window.titleButton:setText('Title: ' .. worn)
  window.titlePanel.count:setText(#list .. ' / ' .. total)
  local signature = table.concat(ids, ' ')
  if signature == titleSignature then return end
  titleSignature = signature
  window.titlePanel.list:destroyChildren()
  addTitleRow('', 'No title', 'Others see only your name, level and vocation.')
  for _, title in ipairs(list) do addTitleRow(title.id, title.text, title.tip) end
end

function toggleTitles()
  window.titlePanel:setVisible(not window.titlePanel:isVisible())
  if window.titlePanel:isVisible() then window.titlePanel:raise() end
end

-- '' takes the title off. The server answers with the title it kept.
function chooseTitle(id)
  window.titlePanel:setVisible(false)
  if current and id ~= current.chosenTitle then send('setTitle', id) end
end

-- Escape closes the list of titles first, then the window.
function escape()
  if window.titlePanel:isVisible() then window.titlePanel:setVisible(false) else hide() end
end

function render()
  if not window then return end
  local states = trackStates()
  local completed, total = 0, current and #current.entries or 0
  readyCount = 0
  for _, entry in ipairs(current and current.entries or {}) do
    if entry.completed then completed = completed + 1
    elseif entry.ready then readyCount = readyCount + 1 end
  end
  -- Servers before the deeds only fill room I; servers before v140 rooms I to III.
  roomCount = 1
  for index = 2, #ROOMS do
    if states[(index - 1) * PEDESTALS + 1] and states[(index - 1) * PEDESTALS + 1].known then roomCount = index end
  end
  if room > roomCount then room, selected, userSelected = 1, nil, false end
  window.rooms:setVisible(roomCount > 1)
  window.rooms.roomName:setText(ROOMS[room][1] .. ' / ' .. ROOMS[roomCount][1])
  window.rooms.roomName:setTooltip(ROOMS[room][2])
  window.rooms.prevRoom:setEnabled(roomCount > 1)
  window.rooms.nextRoom:setEnabled(roomCount > 1)
  -- Until the player picks a pedestal, the plaque follows the closest goal of the room.
  if not userSelected or not selected then
    selected = trackAt(1)
    local best = -1
    for index = 1, PEDESTALS do
      local state = states[trackAt(index)]
      if state and state.next and state.ratio > best then selected, best = trackAt(index), state.ratio end
    end
  end
  updateRank(completed, total)
  for index = 1, PEDESTALS do
    local track = trackAt(index)
    local state = states[track]
    local done = state.done
    if hall.items[index] then
      hall.lights[index]:setVisible(done > 0)
      -- The light grows with the share of tiers done (a deed of one tier shines fully).
      local glow = state.count > 0 and math.max(1, math.floor(done * 5 / state.count + 0.5)) or done
      if done > 0 then hall.lights[index]:setImageClip({x=(glow - 1) * 128, y=(index - 1) * 128, width=128, height=128}) end
      hall.glows[index]:setVisible(done > 0 and done == state.count)
      showItem(hall.items[index], track, math.max(1, done), done > 0)
      hall.frames[index]:setVisible(track == selected)
      local dots = state.known and state.count or (track <= PEDESTALS and 5 or #state.track.items)
      for tier = 1, 5 do
        hall.dots[index][tier]:setVisible(tier <= dots)
        hall.dots[index][tier]:setBackgroundColor(tier <= done and '#e6b84a' or '#0c0c0c')
      end
      hall.spots[index]:setTooltip(state.next and string.format('%s\n%s / %s', state.track.name,
        commas(state.next.progress), commas(state.next.target)) or state.track.name)
    end
  end
  renderPlaque(selected, states[selected])
  renderTitles()
  local b = current and current.bonuses
  if b then renderBonuses(b) end
  window.bonuses:setVisible(b ~= nil)
  if current then
    window.message:setText(readyCount > 0 and 'Make room in your inventory, then use Claim rewards.' or '')
  end
  updateClaimButton()
end

local function validEntry(entry)
  if type(entry) ~= 'table' then return false end
  for _, key in ipairs({'id', 'title', 'category', 'reward'}) do
    if type(entry[key]) ~= 'string' or #entry[key] > 200 then return false end
  end
  if entry.wear ~= nil and (type(entry.wear) ~= 'string' or #entry.wear > 60) then return false end
  return type(entry.completed) == 'boolean' and (entry.ready == nil or type(entry.ready) == 'boolean') and type(entry.progress) == 'number'
    and type(entry.target) == 'number' and entry.target > 0 and entry.target <= 2147483647
    and entry.progress >= 0 and entry.progress <= entry.target
    and entry.progress == math.floor(entry.progress) and entry.target == math.floor(entry.target)
end

local function acceptProgress(payload)
  if type(payload.entries) ~= 'table' or #payload.entries > MAX_ENTRIES then return end
  for _, entry in ipairs(payload.entries) do if not validEntry(entry) then return end end
  local id, page, pages = payload.snapshotId, payload.page, payload.pages
  if type(id) ~= 'number' or id < 1 or id > 2147483647 or id ~= math.floor(id)
    or type(page) ~= 'number' or type(pages) ~= 'number' or pages < 1 or pages > 40
    or page < 1 or page > pages or page ~= math.floor(page) or pages ~= math.floor(pages) then return end
  if latestSnapshot and id < latestSnapshot then return end
  if not incoming or incoming.id ~= id then
    if latestSnapshot == id then return end
    latestSnapshot = id
    incoming = {id=id, total=pages, parts={}, received=0}
  end
  if incoming.total ~= pages or incoming.parts[page] then return end
  incoming.parts[page] = payload.entries
  incoming.received = incoming.received + 1
  if incoming.received < pages then return end

  local entries, ids = {}, {}
  for index = 1, pages do
    for _, entry in ipairs(incoming.parts[index]) do
      if ids[entry.id] or #entries >= MAX_ENTRIES then incoming=nil; return end
      ids[entry.id] = true
      entries[#entries + 1] = entry
    end
  end
  current = {entries=entries, bonuses=payload.bonuses,
    chosenTitle=type(payload.chosenTitle) == 'string' and payload.chosenTitle or ''}
  incoming = nil
  cancel(timeoutEvent); timeoutEvent=nil
  render()
  if window:isVisible() then send('markSeen'); updateUnread(0)
  else updateUnread(tonumber(payload.unread) or 0) end
end

local function onOpcode(protocol, opcode, buffer)
  if not window or opcode ~= OPCODE or type(buffer) ~= 'string' or #buffer > 8192 then return end
  local ok, payload = pcall(json.decode, buffer)
  if not ok or type(payload) ~= 'table' then return end
  if payload.action == 'progress' then acceptProgress(payload)
  elseif payload.action == 'title' then
    if current and type(payload.id) == 'string' then
      current.chosenTitle = payload.id
      renderTitles()
    end
  elseif payload.action == 'seen' then updateUnread(0) end
end

local function request(action)
  if not window or timeoutEvent or requestEvent then return end
  if action == 'claimRewards' and readyCount == 0 then return end
  local now = g_clock.millis()
  if lastRequest and now - lastRequest < 2100 then
    requestEvent = scheduleEvent(function() requestEvent=nil; request(action); updateClaimButton() end, 2100 - (now-lastRequest))
    updateClaimButton()
    return
  end
  if not send(action) then
    window.message:setText('Connect to the game to view your achievement progress.')
    return
  end
  lastRequest = now
  window.message:setText(action == 'claimRewards' and 'Claiming achievement rewards...' or 'Updating achievement progress...')
  timeoutEvent = scheduleEvent(function()
    timeoutEvent=nil; incoming=nil
    if window then
      window.message:setText(action == 'claimRewards' and 'Reward claim could not be confirmed. Please try Refresh.' or 'Progress could not be updated. Please try Refresh.')
      updateClaimButton()
    end
  end, 8000)
  updateClaimButton()
end

function refresh() request('getProgress') end

function claimRewards() request('claimRewards') end

function show()
  if not window then return end
  local size = g_ui.getRootWidget():getSize()
  buildHall((size.width >= 1230 and size.height >= 700) and 2 or 1)
  window:show(); window:raise(); window:focus()
  render()
  if current then send('markSeen'); updateUnread(0) end
  refresh()
  cancel(refreshEvent)
  local function poll()
    refreshEvent=nil
    if window and window:isVisible() and g_game.isOnline() then
      refresh()
      refreshEvent=scheduleEvent(poll, 10000)
    end
  end
  refreshEvent=scheduleEvent(poll, 10000)
end

function hide()
  cancel(refreshEvent); refreshEvent=nil
  if window then
    window.titlePanel:setVisible(false)
    window:hide()
  end
end

function toggle()
  if window and window:isVisible() then hide() else show() end
end

local function onGameStart()
  cancel(startupEvent)
  -- onGameStart precedes the server's extended-opcode handshake.
  startupEvent=scheduleEvent(function() startupEvent=nil; refresh() end, 1000)
end

local function onGameEnd()
  hide()
  cancel(timeoutEvent); cancel(startupEvent); cancel(requestEvent)
  timeoutEvent,startupEvent,requestEvent=nil,nil,nil
  current,incoming,latestSnapshot,lastRequest=nil,nil,nil,nil
  readyCount=0
  selected,userSelected=nil,false
  if window then
    render()
    window.message:setText('Connect to the game to view your achievement progress.')
  end
  updateUnread(0)
end

function init()
  window=g_ui.displayUI('achievements'); window:hide()
  buildHall(1)
  render()
  connect(window, {onVisibilityChange=syncPlayerBarSelection})
  syncPlayerBarSelection()
  connect(g_game,{onGameStart=onGameStart,onGameEnd=onGameEnd})
  ProtocolGame.registerExtendedOpcode(OPCODE,onOpcode,true)
  if g_game.isOnline() then onGameStart() end
end

function terminate()
  onGameEnd()
  disconnect(g_game,{onGameStart=onGameStart,onGameEnd=onGameEnd})
  if window then disconnect(window, {onVisibilityChange=syncPlayerBarSelection}) end
  ProtocolGame.unregisterExtendedOpcode(OPCODE)
  if window then window:destroy() end
  window=nil
  titleSignature=nil
  hall={scale=0, lights={}, glows={}, items={}, frames={}, dots={}, spots={}, trophies={}}
end
