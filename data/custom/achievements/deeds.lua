-- Deeds: the achievements of rooms II and III of the Trophy Hall.
--
-- Each deed counts on the character (player storages 18100-18199) and is
-- completed for the whole ACCOUNT: the first character of an account that
-- reaches a tier completes it, and other characters of the account see it
-- completed and cannot earn its reward again. Completion is kept in
-- server_config as "achdeed_<account id>" (one character per tier, '1' done)
-- for the deeds of rooms II and III, and as "achdeedb_<account id>" (one
-- character per deed) for the single tier deeds of rooms IV to XII: the
-- value column holds 256 characters at most.
--
-- Rooms IV to XII only give a trophy. Most of them read what other systems
-- already keep (Bestiary kills, quest storages, raids, the counters of rooms
-- II and III); only the deaths and the deepest floor have counters of their own.
--
-- Rewards are small on purpose: a trophy in the hall (nothing but the picture),
-- +0.1% experience for the whole account (counted with the level and skill
-- milestones, all of them capped at +6%) or one furniture kit of the shops.
-- No gold and no tradable equipment. What involves another player only counts
-- when that player is on another account and another connection.
AntigasDeeds = AntigasDeeds or {}
local D = AntigasDeeds

D.CONFIG_PREFIX = 'achdeed_'
D.CONFIG_PREFIX_B = 'achdeedb_' -- deeds of rooms IV to XII, one character per deed
D.PROGRESS_BASE = 18100 -- 18100 + deed index: counter of a deed of rooms II and III on this character
D.PROGRESS_BASE_B = 18300 -- 18300 + deed index (18325-18432): counter of a deed of rooms IV to XII
D.BOOK_A_SIZE = 24 -- deeds 1-24 are rooms II and III
D.STORAGE = {
	TEMPLES = 18125,     -- bit per town temple visited
	RAIDS = 18126,       -- 18126-18127: bit per raid (order of data/raids/raids.xml)
	PORTS = 18128,       -- bit per port reached by boat, ship or carpet
	CLOSE_CALL = 18129,  -- set by the engine (Game::combatChangeHealth)
	HOUSE_SINCE = 18130, -- day (os.time / 86400) the character was first seen owning its house
	HOUSE_ID = 18131,
	BOOKS = 18140,       -- 18140-18172: 33 x 31 bits of books read (by text)
}
D.BOOK_BUCKETS = 33 * 31
D.REFRESH_SECONDS = 60
D.MAX_TIERS = 5

-- title: what the player can wear on look, one text or one per tier, when the
-- name of the deed does not read as a title of a person (see titles.lua).
-- The order is part of the saved data (account record and storages): new deeds go at the end.
-- reward per tier: 'xp' (+0.1% XP, whole account), 'trophy' or a furniture kit {kit = item id, name = ...}.
D.list = {
	{key = 'wayfarer', name = 'Wayfarer', targets = {9}, rewards = {'xp'}},
	{key = 'oldSalt', name = 'Old Salt', targets = {8}, rewards = {'trophy'}},
	{key = 'rookie', name = 'Rookie No More', targets = {1}, rewards = {'trophy'}},
	{key = 'treasure', name = 'Treasure Seeker', title = {'Treasure Seeker', 'Treasure Hunter', 'Treasure Master'}, targets = {1, 5, 9}, rewards = {'xp', 'xp', 'xp'}},
	{key = 'bookworm', name = 'Bookworm', title = {'Bookworm', 'Scholar'}, targets = {25, 100}, rewards = {'xp', {'xp', kit = 5092, name = 'a bookcase kit'}}},
	{key = 'naturalist', name = 'Naturalist', title = {'Naturalist', 'Beast Scholar', 'Keeper of the Bestiary'}, targets = {10, 50, 85}, rewards = {'xp', 'xp', 'xp'}},
	{key = 'demonbane', name = 'Demonbane', targets = {1}, rewards = {'trophy'}},
	{key = 'nightHunter', name = 'Night Hunter', targets = {1000}, rewards = {'trophy'}},
	{key = 'raidBreaker', name = 'Raid Breaker', title = {'Raid Breaker', 'Invasion Breaker'}, targets = {3, 10}, rewards = {'trophy', 'xp'}},
	{key = 'luckyFind', name = 'Lucky Find', title = {'Rare Finder', 'Epic Finder', 'Legendary Finder'}, targets = {1, 2, 3}, rewards = {'trophy', 'trophy', 'trophy'}},
	{key = 'closeCall', name = 'Close Call', title = 'Hard to Kill', targets = {1}, rewards = {'trophy'}},
	{key = 'contractor', name = 'Contractor', title = {'Contractor', 'Veteran Contractor', 'Master Contractor'}, targets = {10, 50, 200}, rewards = {'xp', 'xp', 'xp'}},
	{key = 'headhunter', name = 'Headhunter', title = {'Headhunter', 'Feared Headhunter'}, targets = {1, 10}, rewards = {'trophy', 'trophy'}},
	{key = 'faithful', name = 'Faithful', title = {'Faithful', 'Ever Faithful', 'Eternally Faithful'}, targets = {1, 4, 12}, rewards = {'trophy', 'trophy', {'trophy', kit = 2801, name = 'a pendulum clock kit'}}},
	{key = 'questor', name = 'Questor', title = {'Questor', 'Veteran Questor', 'Master Questor'}, targets = {5, 15, 30}, rewards = {'xp', 'xp', 'xp'}},
	{key = 'annihilator', name = 'Annihilator', targets = {1}, rewards = {'trophy'}},
	{key = 'legend', name = 'Legend of 7.4', targets = {3}, rewards = {'trophy'}},
	{key = 'homeowner', name = 'Homeowner', targets = {30}, rewards = {{'trophy', kit = 5107, name = 'a flag of Tibia kit'}}},
	{key = 'designer', name = 'Interior Designer', targets = {20}, rewards = {{'trophy', kit = 5108, name = 'a throne kit'}}},
	{key = 'trader', name = 'Trader', targets = {25}, rewards = {'trophy'}},
	{key = 'disciplined', name = 'Disciplined', title = {'Disciplined', 'Highly Disciplined'}, targets = {10, 50}, rewards = {'trophy', 'trophy'}},
	{key = 'ironWill', name = 'Iron Will', targets = {100}, rewards = {'trophy'}, scale = 3600}, -- counted in seconds, shown in hours
	{key = 'sharedSpoils', name = 'Shared Spoils', title = 'Trusted Companion', targets = {500}, rewards = {'xp'}},
	{key = 'angler', name = 'Patient Angler', targets = {1000}, rewards = {{'trophy', kit = 5105, name = 'a water cask kit'}}},
}
-- Rooms IV to XII: one tier each and a trophy only. kind and arg say what is
-- counted (see D.bookStates).
function D.addBook2(list)
	for _, deed in ipairs(list) do
		deed.targets, deed.rewards, deed.book = {deed.target}, {'trophy'}, 2
		D.list[#D.list + 1] = deed
	end
end

-- Rooms IV to XII (deeds 25-132): one tier each, a trophy only. Same order as the client.
D.addBook2({
	-- Hall IV: common prey of the Bestiary
	{key = 'slayRat', name = 'Rat Catcher', kind = 'slay', arg = 'Rat', target = 300},
	{key = 'slayRotworm', name = 'Worm Turner', kind = 'slay', arg = 'Rotworm', target = 500},
	{key = 'slayTroll', name = 'Troll Bane', kind = 'slay', arg = 'Troll', target = 300},
	{key = 'slayWolf', name = 'Wolf Hunter', kind = 'slay', arg = 'Wolf', target = 200},
	{key = 'slayBear', name = 'Bear Wrestler', kind = 'slay', arg = 'Bear', target = 100},
	{key = 'slayOrc', name = 'Orc Breaker', kind = 'slay', arg = 'Orc', target = 300},
	{key = 'slayMinotaur', name = 'Minotaur Hunter', kind = 'slay', arg = 'Minotaur', target = 300},
	{key = 'slayDwarf', name = 'Dwarf Smasher', kind = 'slay', arg = 'Dwarf', target = 300},
	{key = 'slayElf', name = 'Elf Stalker', kind = 'slay', arg = 'Elf', target = 200},
	{key = 'slayAmazon', name = 'Amazon Slayer', kind = 'slay', arg = 'Amazon', target = 200},
	{key = 'slayCyclops', name = 'Cyclops Hunter', kind = 'slay', arg = 'Cyclops', target = 300},
	{key = 'slaySkeleton', name = 'Bone Breaker', kind = 'slay', arg = 'Skeleton', target = 300},
	-- Hall V: dwellers of tombs and dungeons
	{key = 'slayGhoul', name = 'Ghoul Burner', kind = 'slay', arg = 'Ghoul', target = 300},
	{key = 'slayMummy', name = 'Tomb Raider', kind = 'slay', arg = 'Mummy', target = 300},
	{key = 'slayScarab', name = 'Scarab Crusher', kind = 'slay', arg = 'Scarab', target = 300},
	{key = 'slayDemonSkeleton', name = 'Grave Keeper', kind = 'slay', arg = 'Demon Skeleton', target = 300},
	{key = 'slayBonebeast', name = 'Bonebeast Breaker', kind = 'slay', arg = 'Bonebeast', target = 200},
	{key = 'slayVampire', name = 'Vampire Hunter', kind = 'slay', arg = 'Vampire', target = 200},
	{key = 'slayStoneGolem', name = 'Golem Breaker', kind = 'slay', arg = 'Stone Golem', target = 200},
	{key = 'slayBeholder', name = 'Eye Gouger', kind = 'slay', arg = 'Beholder', target = 200},
	{key = 'slayNecromancer', name = 'Necromancer Hunter', kind = 'slay', arg = 'Necromancer', target = 200},
	{key = 'slayBanshee', name = 'Banshee Silencer', kind = 'slay', arg = 'Banshee', target = 100},
	{key = 'slayOrcBerserker', name = 'Berserker Tamer', kind = 'slay', arg = 'Orc Berserker', target = 200},
	{key = 'slayDwarfGuard', name = 'Guard Breaker', kind = 'slay', arg = 'Dwarf Guard', target = 300},
	-- Hall VI: legendary prey
	{key = 'slayDragon', name = 'Dragon Slayer', kind = 'slay', arg = 'Dragon', target = 300},
	{key = 'slayDragonLord', name = 'Dragon Lord Slayer', kind = 'slay', arg = 'Dragon Lord', target = 200},
	{key = 'slayGiantSpider', name = 'Spider Bane', kind = 'slay', arg = 'Giant Spider', target = 200},
	{key = 'slayBehemoth', name = 'Behemoth Hunter', kind = 'slay', arg = 'Behemoth', target = 100},
	{key = 'slayHydra', name = 'Flame Queller', kind = 'slay', arg = 'Fire Elemental', target = 100},
	{key = 'slayWarlock', name = 'Warlock Bane', kind = 'slay', arg = 'Warlock', target = 50},
	{key = 'slayBlackKnight', name = 'Efreet Bane', kind = 'slay', arg = 'Efreet', target = 100},
	{key = 'slayHero', name = 'Hero Hunter', kind = 'slay', arg = 'Hero', target = 200},
	{key = 'slayLich', name = 'Lich Bane', kind = 'slay', arg = 'Lich', target = 100},
	{key = 'slaySerpentSpawn', name = 'Priestess Bane', kind = 'slay', arg = 'Priestess', target = 100},
	{key = 'slayNightmare', name = 'Gargoyle Breaker', kind = 'slay', arg = 'Gargoyle', target = 200},
	{key = 'slayAncientScarab', name = 'Scarab Lord', kind = 'slay', arg = 'Ancient Scarab', target = 200},
	-- Hall VII: raids and invasions
	{key = 'raidOrshabaal', name = 'Orshabaal Repelled', title = 'Defender of Edron', kind = 'raid', arg = 'edronorshabaal', target = 1},
	{key = 'raidDemodras', name = 'Demodras Felled', title = 'Foe of Demodras', kind = 'raid', arg = 'pohdemodras', target = 1},
	{key = 'raidDharalion', name = 'Dharalion\'s Fall', title = 'Foe of Dharalion', kind = 'raid', arg = 'shadowthorndharalion', target = 1},
	{key = 'raidNecropolis', name = 'Necropolis Watch', title = 'Warden of the Necropolis', kind = 'raid', arg = 'necropolisbeholder', target = 1},
	{key = 'raidMinoGeneral', name = 'General\'s Defeat', title = 'Foe of the Minotaur General', kind = 'raid', arg = 'mintwalinminogeneral', target = 1},
	{key = 'raidDrefia', name = 'Drefia Cleansed', title = 'Cleanser of Drefia', kind = 'raid', arg = 'drefianecromancer', target = 1},
	{key = 'raidSpiderPlague', name = 'Spider Plague', title = 'Defender of Kazordoon', kind = 'raid', arg = 'kazordoonspiderplague', target = 1},
	{key = 'raidUndead', name = 'Undead Tide', title = 'Defender of Darashia', kind = 'raid', arg = 'darashiaundeadinvasion', target = 1},
	{key = 'raidScarabs', name = 'Scarab Swarm', title = 'Defender of Ankrahmun', kind = 'raid', arg = 'ankrahmunscarabinvasion', target = 1},
	{key = 'raidThaisOrcs', name = 'Defender of Thais', kind = 'raid', arg = 'thaisorcinvasion', target = 1},
	{key = 'raidCarlinOrcs', name = 'Defender of Carlin', kind = 'raid', arg = 'carlintowerorcs', target = 1},
	{key = 'raidYetis', name = 'Yeti Hunter', kind = 'raid', arg = 'foldayetis', target = 1},
	-- Hall VIII: stories of the world
	{key = 'qBlueDjinn', name = 'Friend of the Marid', kind = 'quest', arg = {'blue-djinn'}, target = 1},
	{key = 'qGreenDjinn', name = 'Friend of the Efreet', kind = 'quest', arg = {'green-djinn'}, target = 1},
	{key = 'qApeCity', name = 'Behemoth\'s Hoard', title = 'Raider of the Behemoths', kind = 'chest', arg = {mode = 'any', keys = {166, 167, 168, 169}}, target = 1},
	{key = 'qBanshee', name = 'The Banshee\'s Trial', title = 'Survivor of the Banshee', kind = 'quest', arg = {'banshee'}, target = 1},
	{key = 'qExplorers', name = 'Fire Axe', title = 'Bearer of the Fire Axe', kind = 'chest', arg = {mode = 'all', keys = {122}}, target = 1},
	{key = 'qErrands', name = 'Dwarven Armor', title = 'Bearer of the Dwarven Armor', kind = 'chest', arg = {mode = 'all', keys = {290}}, target = 1},
	{key = 'qOldDragon', name = 'The Old Dragon', title = 'Friend of the Old Dragon', kind = 'quest', arg = {'old-dragon'}, target = 1},
	{key = 'qPostman', name = 'Archpostman', kind = 'quest', arg = {'postman'}, target = 1},
	{key = 'qWhiteRaven', name = 'White Raven Monastery', title = 'Friend of the White Raven', kind = 'quest', arg = {'white-raven'}, target = 1},
	{key = 'qWindtrouser', name = 'Windtrouser\'s Friend', kind = 'quest', arg = {'windtrouser'}, target = 1},
	{key = 'qSamBackpack', name = 'Sam\'s Old Backpack', title = 'Sam\'s Trusted Friend', kind = 'quest', arg = {'sam-backpack'}, target = 1},
	{key = 'qParadoxClues', name = 'The Tale of Hugo', title = 'Teller of Hugo\'s Tale', kind = 'quest', arg = {'paradox-clues'}, target = 1},
	-- Hall IX: famous treasures
	{key = 'tDemonHelmet', name = 'Demon Helmet', title = 'Bearer of the Demon Helmet', kind = 'chest', arg = {mode = 'all', keys = {187}}, target = 1},
	{key = 'tBanshee', name = 'Banshee\'s Reward', title = 'Conqueror of the Banshee', kind = 'chest', arg = {mode = 'any', keys = {193, 194, 195, 196, 197, 198}}, target = 1},
	{key = 'tAncientHelmet', name = 'Helmet of the Ancients', title = 'Heir of the Ancients', kind = 'chest', arg = {mode = 'all', keys = {261, 262, 263, 264, 265, 266, 267}}, target = 1},
	{key = 'tOrcFortress', name = 'Orc Fortress', title = 'Raider of the Orc Fortress', kind = 'chest', arg = {mode = 'any', keys = {200, 201, 202}}, target = 1},
	{key = 'tBlackKnight', name = 'Black Knight\'s Treasure', title = 'Black Knight\'s Heir', kind = 'chest', arg = {mode = 'any', keys = {154, 50}}, target = 1},
	{key = 'tNobleArmor', name = 'Noble Armor', title = 'Bearer of the Noble Armor', kind = 'chest', arg = {mode = 'any', keys = {151, 152}}, target = 1},
	{key = 'tDevilHelmet', name = 'Devil Helmet', title = 'Bearer of the Devil Helmet', kind = 'chest', arg = {mode = 'any', keys = {146, 147}}, target = 1},
	{key = 'tDesertDungeon', name = 'Desert Dungeon', title = 'Desert Delver', kind = 'chest', arg = {mode = 'all', keys = {37}}, target = 1},
	{key = 'tMedusa', name = 'Medusa Shield', title = 'Bearer of the Medusa Shield', kind = 'chest', arg = {mode = 'all', keys = {127}}, target = 1},
	{key = 'tCrusader', name = 'Crusader Helmet', title = 'Crusader', kind = 'chest', arg = {mode = 'all', keys = {137}}, target = 1},
	{key = 'tNaginata', name = 'Naginata', title = 'Bearer of the Naginata', kind = 'chest', arg = {mode = 'all', keys = {155}}, target = 1},
	{key = 'tParadox', name = 'Paradox Tower', title = 'Solver of the Paradox', kind = 'chest', arg = {mode = 'any', keys = {41, 42, 43, 44}}, target = 1},
	-- Hall X: quest chests of every region
	{key = 'cRookgaard', name = 'Rookgaard Secrets', title = 'Explorer of Rookgaard', kind = 'region', arg = 'Near Rookgaard', target = 13},
	{key = 'cThais', name = 'Thais Hoard', title = 'Explorer of Thais', kind = 'region', arg = 'Near Thais', target = 15},
	{key = 'cCarlin', name = 'Carlin Cache', title = 'Explorer of Carlin', kind = 'region', arg = 'Near Carlin', target = 8},
	{key = 'cKazordoon', name = 'Kazordoon Vaults', title = 'Explorer of Kazordoon', kind = 'region', arg = 'Near Kazordoon', target = 12},
	{key = 'cAbDendriel', name = 'Ab\'Dendriel Stash', title = 'Explorer of Ab\'Dendriel', kind = 'region', arg = 'Near Ab\'Dendriel', target = 5},
	{key = 'cVenore', name = 'Venore Coffers', title = 'Explorer of Venore', kind = 'region', arg = 'Near Venore', target = 10},
	{key = 'cEdron', name = 'Edron Relics', title = 'Explorer of Edron', kind = 'region', arg = 'Near Edron', target = 15},
	{key = 'cDarashia', name = 'Darashia Sands', title = 'Explorer of Darashia', kind = 'region', arg = 'Near Darashia', target = 3},
	{key = 'cAnkrahmun', name = 'Ankrahmun Tombs', title = 'Explorer of Ankrahmun', kind = 'region', arg = 'Near Ankrahmun', target = 5},
	{key = 'cSolitude', name = 'Isle of Solitude', title = 'Explorer of Solitude', kind = 'region', arg = 'Near Isle of Solitude', target = 10},
	{key = 'cAll50', name = 'Chest Hunter', kind = 'region', arg = '*', target = 50},
	{key = 'cAll100', name = 'Chest Legend', kind = 'region', arg = '*', target = 100},
	-- Hall XI: marks of the veteran
	{key = 'vLibrarian', name = 'Librarian', kind = 'vet', arg = 'bookworm', target = 200},
	{key = 'vMasterAngler', name = 'Master Angler', kind = 'vet', arg = 'angler', target = 5000},
	{key = 'vTaskmaster', name = 'Taskmaster', kind = 'vet', arg = 'contractor', target = 500},
	{key = 'vBountyLegend', name = 'Bounty Legend', kind = 'vet', arg = 'headhunter', target = 50},
	{key = 'vDevoted', name = 'Devoted', kind = 'vet', arg = 'faithful', target = 52},
	{key = 'vMerchant', name = 'Merchant Prince', kind = 'vet', arg = 'trader', target = 100},
	{key = 'vNightStalker', name = 'Creature of the Night', kind = 'vet', arg = 'nightHunter', target = 10000},
	{key = 'vBrothers', name = 'Brothers in Arms', kind = 'vet', arg = 'sharedSpoils', target = 5000},
	{key = 'vUnbreakable', name = 'Unbreakable', kind = 'vet', arg = 'ironWill', target = 500},
	{key = 'vTireless', name = 'Tireless', kind = 'vet', arg = 'disciplined', target = 200},
	{key = 'vLandlord', name = 'Landlord', kind = 'vet', arg = 'homeowner', target = 180},
	{key = 'vMasterNaturalist', name = 'Master Naturalist', kind = 'vet', arg = 'naturalist', target = 87},
	-- Hall XII: fates and roads
	{key = 'promoted', name = 'Promoted', kind = 'misc', arg = 'promoted', target = 1},
	{key = 'knight50', name = 'Knight of Renown', kind = 'misc', arg = 'voc4', target = 50},
	{key = 'paladin50', name = 'Paladin of Renown', kind = 'misc', arg = 'voc3', target = 50},
	{key = 'sorcerer50', name = 'Sorcerer of Renown', kind = 'misc', arg = 'voc1', target = 50},
	{key = 'druid50', name = 'Druid of Renown', kind = 'misc', arg = 'voc2', target = 50},
	{key = 'untouched', name = 'Untouched', kind = 'misc', arg = 'untouched', target = 30},
	{key = 'rookVeteran', name = 'Rookgaard Veteran', kind = 'misc', arg = 'rook', target = 15},
	{key = 'deepDelver', name = 'Deep Delver', kind = 'misc', arg = 'deep', target = 1},
	{key = 'deathRat', name = 'Rat\'s Revenge', title = 'Humbled by a Rat', kind = 'death', arg = 'Rat', target = 1},
	{key = 'deathDragon', name = 'Dragon\'s Breath', title = 'Roasted by a Dragon', kind = 'death', arg = 'Dragon', target = 1},
	{key = 'deathSpider', name = 'Caught in the Web', kind = 'death', arg = 'Giant Spider', target = 1},
	{key = 'deathDemon', name = 'Demon\'s Toy', kind = 'death', arg = 'Demon', target = 1},
})

D.byKey = {}
for index, deed in ipairs(D.list) do
	deed.index = index
	D.byKey[deed.key] = deed
end

local function storage(player, key)
	return math.max(0, tonumber(player:getStorageValue(key)) or 0)
end

local function hasBit(mask, bit)
	return math.floor(mask / 2 ^ bit) % 2 == 1
end

local function bitCount(mask)
	local count = 0
	while mask > 0 do
		count = count + mask % 2
		mask = math.floor(mask / 2)
	end
	return count
end

-- Sets bit `bit` (0-30) of a storage; true when it was not set yet.
local function setBit(player, key, bit)
	local mask = storage(player, key)
	if hasBit(mask, bit) then return false end
	player:setStorageValue(key, mask + 2 ^ bit)
	return true
end

local function rewardKind(reward)
	return type(reward) == 'table' and reward[1] or reward
end

function D.rewardLabel(reward)
	local parts = {}
	if rewardKind(reward) == 'xp' then
		parts[#parts + 1] = '+0.1% XP, whole account'
	end
	if type(reward) == 'table' and reward.kit then
		parts[#parts + 1] = reward.name:gsub('^an? ', '')
	end
	return #parts > 0 and table.concat(parts, ' + ') or 'Trophy'
end

-- ------------------------------------------------------------ account record

-- records[1] for rooms II and III, records[2] for rooms IV to XII.
local records = {{}, {}}

local function bookOf(deed)
	return deed.book or 1
end

local function slotOf(deed, tier)
	if bookOf(deed) == 2 then return deed.index - D.BOOK_A_SIZE end
	return (deed.index - 1) * D.MAX_TIERS + tier
end

local function configKey(book, accountId)
	return (book == 2 and D.CONFIG_PREFIX_B or D.CONFIG_PREFIX) .. accountId
end

-- Record of the account for the deeds of `book` (1 when left out).
function D.record(player, book)
	book = book or 1
	local accountId = player.getAccountId and player:getAccountId() or 0
	if not accountId or accountId <= 0 then return nil, 0 end
	local record = records[book][accountId]
	if record == nil then
		record = ''
		local resultId = db.storeQuery('SELECT `value` FROM `server_config` WHERE `config` = ' .. db.escapeString(configKey(book, accountId)))
		if resultId ~= false and resultId ~= nil then
			record = (result.getString(resultId, 'value') or ''):gsub('[^01]', '0')
			result.free(resultId)
		end
		records[book][accountId] = record
	end
	return record, accountId
end

-- `record` is the record of the deed's own book.
function D.isDone(record, deed, tier)
	local slot = slotOf(deed, tier)
	return record ~= nil and record:sub(slot, slot) == '1'
end

-- Tiers with an experience reward completed by the account.
function D.experienceTiers(player)
	local record = D.record(player)
	if not record then return 0 end
	local count = 0
	for _, deed in ipairs(D.list) do
		for tier, reward in ipairs(deed.rewards) do
			if bookOf(deed) == 1 and rewardKind(reward) == 'xp' and D.isDone(record, deed, tier) then count = count + 1 end
		end
	end
	return count
end

local function deliverKit(player, reward)
	local item = Game.createItem(reward.kit, 1)
	if not item then return '' end
	if Economy.addToBags(player, item) == RETURNVALUE_NOERROR then
		return ' ' .. reward.name:gsub('^%l', string.upper) .. ' is in your backpack.'
	end
	local town = Economy.itemToDepot(player, item)
	if town then
		return string.format(' %s went to your depot in %s.', reward.name:gsub('^%l', string.upper), town:getName())
	end
	if player:addItemEx(item, true) == RETURNVALUE_NOERROR then
		return ' ' .. reward.name:gsub('^%l', string.upper) .. ' is at your feet.'
	end
	item:remove()
	return ''
end

-- Marks every tier `value` reaches. Saved before anything is announced or
-- given, so a crash never gives a reward twice.
function D.check(player, deed, value)
	if type(deed) == 'string' then deed = D.byKey[deed] end
	if not deed or not player or not player:isPlayer() then return false end
	local book = bookOf(deed)
	local record, accountId = D.record(player, book)
	if not record then return false end
	local reached = {}
	for tier, target in ipairs(deed.targets) do
		if value >= target and not D.isDone(record, deed, tier) then
			local slot = slotOf(deed, tier)
			if #record < slot then record = record .. string.rep('0', slot - #record) end
			record = record:sub(1, slot - 1) .. '1' .. record:sub(slot + 1)
			reached[#reached + 1] = tier
		end
	end
	if #reached == 0 then return false end
	records[book][accountId] = record
	db.query(string.format("INSERT INTO `server_config` (`config`, `value`) VALUES (%s, %s) ON DUPLICATE KEY UPDATE `value` = %s",
		db.escapeString(configKey(book, accountId)), db.escapeString(record), db.escapeString(record)))
	local delivered = false
	for _, tier in ipairs(reached) do
		local reward = deed.rewards[tier]
		local extra = type(reward) == 'table' and reward.kit and deliverKit(player, reward) or ''
		if extra ~= '' then delivered = true end
		player:setStorageValue(AntigasAchievements.STORAGE.UNREAD, storage(player, AntigasAchievements.STORAGE.UNREAD) + 1)
		local title = #deed.targets > 1 and string.format('%s %s', deed.name, ({'I', 'II', 'III', 'IV', 'V'})[tier]) or deed.name
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format('Achievement completed: %s. Reward: %s.%s%s', title, D.rewardLabel(reward), extra,
			AntigasTitles and AntigasTitles.earnedText('deed_' .. deed.key .. '_' .. tier) or ''))
	end
	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
	-- A kit is saved with the character at once: the account record is already
	-- marked, so a crash before the next save would lose the kit for good.
	if delivered then player:save() end
	AntigasAchievements.sendProgress(player)
	return true
end

-- ------------------------------------------------------------ counters

local function progressKey(deed)
	return (bookOf(deed) == 2 and D.PROGRESS_BASE_B or D.PROGRESS_BASE) + deed.index
end

function D.counter(player, key)
	return storage(player, progressKey(D.byKey[key]))
end

function D.add(player, key, amount)
	local deed = D.byKey[key]
	local value = D.counter(player, key) + (amount or 1)
	player:setStorageValue(progressKey(deed), value)
	D.check(player, deed, math.floor(value / (deed.scale or 1)))
	return value
end

-- Keeps the highest value seen (rarity found).
function D.raise(player, key, value)
	local deed = D.byKey[key]
	if value > D.counter(player, key) then
		player:setStorageValue(progressKey(deed), value)
		D.check(player, deed, value)
	end
end

-- ------------------------------------------------------------ places

D.TEMPLE_TOWNS = {"Rookgaard", "Thais", "Carlin", "Kazordoon", "Ab'Dendriel", "Venore", "Edron", "Darashia", "Ankrahmun"}
D.TEMPLE_RADIUS = 4
local temples

local function templeList()
	if temples then return temples end
	temples = {}
	local positions = {}
	for _, town in ipairs(Game.getTowns() or {}) do
		positions[town:getName():lower()] = town:getTemplePosition()
	end
	for bit, name in ipairs(D.TEMPLE_TOWNS) do
		local position = positions[name:lower()]
		if position then temples[#temples + 1] = {bit = bit - 1, x = position.x, y = position.y, z = position.z} end
	end
	return temples
end

-- Arrival tiles of the paid travel (boats, ships, the steamship, carpets and the ferries), from data/npc.
-- {0, 0, 0} keeps the bit of an arrival that left the map with Port Hope.
D.PORTS = {
	{32313, 32212, 7}, {32390, 31821, 7}, {32734, 31663, 7}, {32958, 32022, 7}, {0, 0, 0},
	{33181, 31764, 7}, {33292, 32481, 7}, {33091, 32881, 7}, {33288, 31956, 7}, {33326, 32154, 5},
	{32204, 31755, 7}, {32188, 31953, 7}, {32025, 31692, 7}, {32048, 31582, 7}, {32126, 31667, 7},
	{32236, 31677, 7}, {32658, 31957, 15}, {33309, 31989, 15}, {33269, 32441, 6}, {33193, 31784, 3},
	{32535, 31837, 4}, {0, 0, 0}, {0, 0, 0}, {0, 0, 0},
}
D.PORT_RADIUS = 2

local function inRookgaard(position)
	return position.x >= 31900 and position.x <= 32250 and position.y >= 32000 and position.y <= 32330
end

local lastPosition, lastRefresh = {}, {}

-- Called after every step (Player:onMoveCreature). A step that starts away
-- from where the last one ended means the character was moved by the server:
-- a boat, a carpet or the oracle.
function D.onWalk(player, fromPosition, toPosition)
	local guid = player:getGuid()
	local last = lastPosition[guid]
	lastPosition[guid] = {x = toPosition.x, y = toPosition.y, z = toPosition.z}
	if last and (last.z ~= fromPosition.z or math.abs(last.x - fromPosition.x) > 1 or math.abs(last.y - fromPosition.y) > 1) then
		D.onArrival(player, last, fromPosition)
	end
	if toPosition.z == 15 and D.counter(player, 'deepDelver') == 0 then D.add(player, 'deepDelver') end
	for _, temple in ipairs(templeList()) do
		if toPosition.z == temple.z and math.abs(toPosition.x - temple.x) <= D.TEMPLE_RADIUS
				and math.abs(toPosition.y - temple.y) <= D.TEMPLE_RADIUS then
			if setBit(player, D.STORAGE.TEMPLES, temple.bit) then
				D.check(player, 'wayfarer', bitCount(storage(player, D.STORAGE.TEMPLES)))
			end
			break
		end
	end
	local now = os.time()
	if (lastRefresh[guid] or 0) + D.REFRESH_SECONDS <= now then
		lastRefresh[guid] = now
		D.refresh(player)
	end
end

function D.onArrival(player, from, to)
	for bit, port in ipairs(D.PORTS) do
		if to.z == port[3] and math.abs(to.x - port[1]) <= D.PORT_RADIUS and math.abs(to.y - port[2]) <= D.PORT_RADIUS then
			if setBit(player, D.STORAGE.PORTS, bit - 1) then
				D.check(player, 'oldSalt', bitCount(storage(player, D.STORAGE.PORTS)))
			end
			break
		end
	end
	-- The oracle sends a level 8 character from Rookgaard to its new home town.
	if inRookgaard(from) and not inRookgaard(to) and player:getVocation():getId() ~= 0 and player:getLevel() <= 8 then
		D.add(player, 'rookie')
	end
end

function D.onLogin(player)
	local position = player:getPosition()
	lastPosition[player:getGuid()] = {x = position.x, y = position.y, z = position.z}
	lastRefresh[player:getGuid()] = os.time()
	D.refresh(player)
end

function D.onLogout(player)
	lastPosition[player:getGuid()] = nil
	lastRefresh[player:getGuid()] = nil
end

-- ------------------------------------------------------------ states read from other systems

local questCatalog
local function quests()
	if questCatalog == nil then
		local ok, catalog = pcall(dofile, 'data/custom/questlog/catalog.lua')
		questCatalog = ok and type(catalog) == 'table' and catalog or {}
	end
	return questCatalog
end

local function questDone(player, quest)
	if #quest.steps == 0 and #quest.complete == 0 then return false end
	for _, rule in ipairs(quest.steps) do
		if player:getStorageValue(rule.key) < rule.target then
			if #quest.complete == 0 then return false end
			break
		end
	end
	for _, rule in ipairs(quest.complete) do
		if player:getStorageValue(rule[1]) < rule[2] then return false end
	end
	return true
end

function D.questsDone(player)
	local count = 0
	for _, quest in ipairs(quests()) do
		if questDone(player, quest) then count = count + 1 end
	end
	return count
end

D.ANNIHILATOR_KEY = 203
D.DEMON_HELMET_KEY = 187
D.PARADOX_KEYS = {41, 42, 43, 44}

function D.legendCount(player)
	local count = (player:getStorageValue(D.ANNIHILATOR_KEY) >= 1 and 1 or 0)
		+ (player:getStorageValue(D.DEMON_HELMET_KEY) >= 1 and 1 or 0)
	for _, key in ipairs(D.PARADOX_KEYS) do
		if player:getStorageValue(key) >= 1 then return count + 1 end
	end
	return count
end

function D.demonDone(player)
	local key = AntigasBestiary.storageKey('Demon')
	return key and player:getStorageValue(key) >= AntigasBestiary.MAX_KILLS and 1 or 0
end

-- Days the character has owned its current house, counted from the first
-- time it was seen as the owner. Losing or leaving the house starts over.
function D.houseDays(player)
	local house = player:getHouse()
	if not house then
		if storage(player, D.STORAGE.HOUSE_ID) ~= 0 then
			player:setStorageValue(D.STORAGE.HOUSE_ID, 0)
			player:setStorageValue(D.STORAGE.HOUSE_SINCE, 0)
		end
		return 0
	end
	local today = math.floor(os.time() / 86400)
	if storage(player, D.STORAGE.HOUSE_ID) ~= house:getId() then
		player:setStorageValue(D.STORAGE.HOUSE_ID, house:getId())
		player:setStorageValue(D.STORAGE.HOUSE_SINCE, today)
	end
	return today - storage(player, D.STORAGE.HOUSE_SINCE)
end

-- Different furniture kits built in the character's house.
function D.furnitureKinds(player)
	local house = player:getHouse()
	if not house or not Furniture then return 0 end
	local kinds, count = {}, 0
	for _, tile in ipairs(house:getTiles() or {}) do
		for _, item in ipairs(tile:getItems() or {}) do
			local kit = item:getActionId() - Furniture.AID_BASE
			if kit > 0 and Furniture.kits[kit] and not kinds[kit] then
				kinds[kit] = true
				count = count + 1
			end
		end
	end
	return count
end

-- Values the deeds read from elsewhere; `cheap` leaves out the house scan.
function D.states(player, cheap)
	local states = {
		wayfarer = bitCount(storage(player, D.STORAGE.TEMPLES)),
		oldSalt = bitCount(storage(player, D.STORAGE.PORTS)),
		treasure = ExplorationChests and (ExplorationChests.counts(player)) or 0,
		naturalist = AntigasBestiary.getCompletedCount(player),
		demonbane = D.demonDone(player),
		raidBreaker = bitCount(storage(player, D.STORAGE.RAIDS)) + bitCount(storage(player, D.STORAGE.RAIDS + 1)),
		closeCall = storage(player, D.STORAGE.CLOSE_CALL) > 0 and 1 or 0,
		questor = D.questsDone(player),
		annihilator = player:getStorageValue(D.ANNIHILATOR_KEY) >= 1 and 1 or 0,
		legend = D.legendCount(player),
		homeowner = D.houseDays(player),
	}
	if not cheap then
		states.designer = D.furnitureKinds(player)
		D.bookStates(player, states)
	end
	return states
end

-- ------------------------------------------------------------ rooms IV to XII

-- Position of each raid in the saved mask (bit 0 first). Never reorder or remove a
-- name, even if the raid leaves raids.xml: add new raids at the end.
local RAID_ORDER = {
	'abdendrielbadgers', 'abdendrielwolfattack', 'ankrahmunscarabinvasion', 'carlintowerorcs',
	'cavesgrorlam0', 'cavesgrorlam1', 'cavesgrorlam2', 'cavesgrorlam3', 'cavesgrorlam4',
	'cavesgrorlam5', 'cormayadwarfattack', 'darashiaundeadinvasion', 'darashiawaspplague',
	'dracoriadieingdragons', 'drefianecromancer', 'edronorshabaal', 'edronskunks', 'foldayetis',
	'horses', 'halloweenhare', 'kazordoonhornedfox', 'kazordoonspiderplague', 'mintwalinminogeneral',
	'mistisledruid', 'necropolisbeholder', 'northroadoutlaws', 'orcbp', 'cyclops', 'pohdemodras',
	'pohwidow', 'rookgaardrats', 'shadowthorndharalion', 'stonehomeghoulattack', 'thaiscaverats',
	'thaislighthouseorcs', 'thaisorcinvasion',
}

local raidBits
local function raidBit(name)
	if not raidBits then
		raidBits = {}
		for index, raidName in ipairs(RAID_ORDER) do
			raidBits[raidName] = index - 1
		end
	end
	return raidBits[name:lower()]
end

local questById, chestQuests
local function questIndex()
	if questById then return end
	questById, chestQuests = {}, {}
	for _, quest in ipairs(quests()) do
		questById[quest.id] = quest
		if quest.kind == 'chest' and quest.steps[1] then
			chestQuests[#chestQuests + 1] = {key = quest.steps[1].key, target = quest.steps[1].target, region = quest.region}
		end
	end
end

local bestiaryKeys = {}
local function bestiaryKills(player, name)
	local key = bestiaryKeys[name]
	if key == nil then
		key = AntigasBestiary and AntigasBestiary.storageKey(name) or false
		bestiaryKeys[name] = key
	end
	return key and storage(player, key) or 0
end

local function raidDone(player, name)
	local bit = raidBit(name)
	if not bit then return false end
	return hasBit(storage(player, D.STORAGE.RAIDS + math.floor(bit / 31)), bit % 31)
end

-- Fills `states` with the value of every deed of rooms IV to XII that reads
-- another system. Needs the states of rooms II and III already in `states`.
function D.bookStates(player, states)
	questIndex()
	local chestsByRegion, chestsTotal = {}, 0
	for _, chest in ipairs(chestQuests) do
		if player:getStorageValue(chest.key) >= chest.target then
			chestsByRegion[chest.region] = (chestsByRegion[chest.region] or 0) + 1
			chestsTotal = chestsTotal + 1
		end
	end
	local vocation, level = player:getVocation():getId(), player:getLevel()
	local base = vocation > 4 and vocation - 4 or vocation
	for index = D.BOOK_A_SIZE + 1, #D.list do
		local deed = D.list[index]
		local kind, arg, value = deed.kind, deed.arg, nil
		if kind == 'slay' then
			value = bestiaryKills(player, arg)
		elseif kind == 'raid' then
			value = raidDone(player, arg) and 1 or 0
		elseif kind == 'quest' then
			value = 1
			for _, id in ipairs(arg) do
				local quest = questById[id]
				if not quest or not questDone(player, quest) then value = 0 break end
			end
		elseif kind == 'chest' then
			local opened = 0
			for _, key in ipairs(arg.keys) do
				if player:getStorageValue(key) >= 1 then opened = opened + 1 end
			end
			value = (arg.mode == 'any' and opened > 0 or opened == #arg.keys) and 1 or 0
		elseif kind == 'region' then
			value = arg == '*' and chestsTotal or chestsByRegion[arg] or 0
		elseif kind == 'vet' then
			local source = D.byKey[arg]
			value = states[arg] or math.floor(D.counter(player, arg) / (source.scale or 1))
		elseif kind == 'misc' then
			if arg == 'promoted' then
				value = vocation > 4 and 1 or 0
			elseif arg:sub(1, 3) == 'voc' then
				value = base == tonumber(arg:sub(4)) and level or 0
			elseif arg == 'untouched' then
				value = storage(player, AntigasAchievements.STORAGE.DEATHS) == 0 and level or 0
			elseif arg == 'rook' then
				value = vocation == 0 and level or 0
			end
		end
		if value then states[deed.key] = value end
	end
	return states
end

-- Called when the character dies: deaths to a given monster.
function D.onDeath(player, killer)
	if not killer or not killer.isMonster or not killer:isMonster() or killer:getMaster() then return end
	local name = killer:getName():lower()
	for index = D.BOOK_A_SIZE + 1, #D.list do
		local deed = D.list[index]
		if deed.kind == 'death' and deed.arg:lower() == name then D.add(player, deed.key) end
	end
end

function D.refresh(player)
	for key, value in pairs(D.states(player)) do
		D.check(player, key, value)
	end
end

function D.checkQuests(player)
	D.check(player, 'questor', D.questsDone(player))
	D.check(player, 'annihilator', player:getStorageValue(D.ANNIHILATOR_KEY) >= 1 and 1 or 0)
	D.check(player, 'legend', D.legendCount(player))
end

-- Value shown in the hall for each deed.
function D.value(player, deed, states)
	if states[deed.key] ~= nil then return states[deed.key] end
	return math.floor(D.counter(player, deed.key) / (deed.scale or 1))
end

-- Entries for AntigasAchievements.sendProgress.
-- rooms: 1 = rooms II and III (clients from v129), 2 = also rooms IV to XII (from v140).
function D.entries(player, rooms)
	local records = {D.record(player) or '', (rooms or 1) >= 2 and D.record(player, 2) or ''}
	local states = D.states(player)
	local last = (rooms or 1) >= 2 and #D.list or D.BOOK_A_SIZE
	local entries = {}
	for index = 1, last do
		local deed = D.list[index]
		local value = D.value(player, deed, states)
		for tier, target in ipairs(deed.targets) do
			local completed = D.isDone(records[bookOf(deed)], deed, tier)
			entries[#entries + 1] = {id = 'deed_' .. deed.key .. '_' .. tier, category = deed.name,
				title = deed.name, progress = completed and target or math.max(0, math.min(value, target)),
				target = target, completed = completed, ready = false, reward = D.rewardLabel(deed.rewards[tier])}
		end
	end
	return entries
end

-- ------------------------------------------------------------ hooks of the other systems


local function baseVocation(player)
	local vocation = player:getVocation()
	local id = vocation:getId()
	return id > 4 and id - 4 or id
end

-- Party with the four vocations, every member on its own connection. Tibia 7.4
-- has no shared experience, so the party itself is all that is asked.
local function fullParty(player)
	local party = player:getParty()
	if not party then return nil end
	local members = party:getMembers() or {}
	members[#members + 1] = party:getLeader()
	local vocations, ips, count = {}, {}, 0
	for _, member in ipairs(members) do
		local ip = member:getIp()
		if ip == 0 or ips[ip] then return nil end
		ips[ip] = true
		local vocation = baseVocation(member)
		if vocation > 0 and not vocations[vocation] then
			vocations[vocation] = true
			count = count + 1
		end
	end
	return count == 4 and members or nil
end

local partyCredited, partyCreditedCount = {}, 0

-- lured: the town guards hit the monster (no kill counters; a raid still counts).
function D.onKill(player, target, lured)
	if not target:isMonster() or target:getMaster() then return end
	if CampTraining and CampTraining.isDummy(target) then return end
	if not lured and isHuntNight and isHuntNight() then D.add(player, 'nightHunter') end
	local raidName = target.getRaidName and target:getRaidName() or ''
	if raidName ~= '' then
		local bit = raidBit(raidName)
		if bit and setBit(player, D.STORAGE.RAIDS + math.floor(bit / 31), bit % 31) then
			D.check(player, 'raidBreaker', D.states(player, true).raidBreaker)
			for index = D.BOOK_A_SIZE + 1, #D.list do
				local deed = D.list[index]
				if deed.kind == 'raid' and deed.arg:lower() == raidName:lower() then D.check(player, deed, 1) end
			end
		end
	end
	-- The last hit and the most damage both call onKill: a monster counts once.
	local members = not lured and not partyCredited[target:getId()] and fullParty(player)
	if members then
		partyCredited[target:getId()] = true
		partyCreditedCount = partyCreditedCount + 1
		if partyCreditedCount > 5000 then partyCredited, partyCreditedCount = {}, 0 end
		for _, member in ipairs(members) do D.add(member, 'sharedSpoils') end
	end
end

-- Loot taken out of a corpse (Player:onMoveItem): rare = 1, epic = 2, legendary or mythic = 3.
function D.onLoot(player, item)
	if not item.getRarityInfo then return end
	local tier = item:getRarityInfo()
	tier = tonumber(tier) or 0
	if tier >= 2 then D.raise(player, 'luckyFind', math.min(3, tier - 1)) end
end

-- A book of the map read (action script of the books): counted once per text.
function D.onRead(player, item)
	local text = item:getAttribute(ITEM_ATTRIBUTE_TEXT)
	if type(text) ~= 'string' or #text < 20 then return end
	-- Only the texts of the map: a book or parchment a player wrote (and dropped
	-- in the street) has a writer, so new texts cannot be written to farm it.
	local writer = item:getAttribute(ITEM_ATTRIBUTE_WRITER)
	if type(writer) == 'string' and writer ~= '' then return end
	local top = item:getTopParent()
	-- Only books lying in the world: not one carried by a player.
	if not top or (top.isCreature and top:isCreature()) then return end
	local tile = item:getTile()
	if not tile or tile:getHouse() then return end
	local hash = 5381
	for index = 1, #text do hash = (hash * 33 + text:byte(index)) % 1000003 end
	local bucket = hash % D.BOOK_BUCKETS
	if setBit(player, D.STORAGE.BOOKS + math.floor(bucket / 31), bucket % 31) then
		D.add(player, 'bookworm')
	end
end

-- Player(number) looks up the creature id, never the guid: the online
-- character of a guid is found in the list of players.
local function onlinePlayer(guid)
	for _, player in ipairs(Game.getPlayers()) do
		if player:getGuid() == guid then return player end
	end
	return nil
end

-- Market: a sale counts for the seller when the buyer is on another account and another connection.
function D.onMarketSale(sellerGuid, buyerGuid)
	local resultId = db.storeQuery(string.format('SELECT `id`, `account_id`, `lastip` FROM `players` WHERE `id` IN (%d, %d)', sellerGuid, buyerGuid))
	if not resultId then return end
	local info = {}
	repeat
		info[result.getNumber(resultId, 'id')] = {account = result.getNumber(resultId, 'account_id'), ip = result.getNumber(resultId, 'lastip')}
	until not result.next(resultId)
	result.free(resultId)
	local seller, buyer = info[sellerGuid], info[buyerGuid]
	if not seller or not buyer then return end
	local sellerPlayer, buyerPlayer = onlinePlayer(sellerGuid), onlinePlayer(buyerGuid)
	if sellerPlayer then seller.ip = sellerPlayer:getIp() end
	if buyerPlayer then buyer.ip = buyerPlayer:getIp() end
	if seller.account == buyer.account or seller.ip == 0 or seller.ip == buyer.ip then return end
	local deed = D.byKey.trader
	if sellerPlayer then
		D.add(sellerPlayer, 'trader')
	else
		-- Offline seller: the counter is saved now and checked when it logs in.
		local key = progressKey(deed)
		db.query(string.format('INSERT INTO `player_storage` (`player_id`, `key`, `value`) VALUES (%d, %d, 1) ON DUPLICATE KEY UPDATE `value` = `value` + 1', sellerGuid, key))
	end
end

-- Counters that only change while the character is offline are checked at login.
function D.checkCounters(player)
	for _, deed in ipairs(D.list) do
		local value = math.floor(D.counter(player, deed.key) / (deed.scale or 1))
		if value > 0 then D.check(player, deed, value) end
	end
end
