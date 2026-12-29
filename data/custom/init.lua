-- Loads the libraries of the project's own systems (data/custom/<system>/).
-- Each system folder keeps everything it needs together: lib.lua plus the
-- scripts that the XML files of the engine register (creature.lua,
-- action.lua, globalevent.lua, talkaction.lua...). The folders of the engine
-- (actions, creaturescripts, globalevents...) only keep the base 7.4 scripts.

-- Crash-safe inventory/SQL changes for purchases and currency exchange.
dofile('data/custom/economy/lib.lua')

-- Global experience/skill/magic boost started with /globalboost.
dofile('data/custom/globalboost/lib.lua')

-- Persistent online bonus and fixed-point fractional gain accounting.
dofile('data/custom/onlinebonus/lib.lua')
dofile('data/custom/regenstatus/lib.lua')

-- Persistent per-character Bestiary kill progress.
dofile('data/custom/bestiary/lib.lua')
dofile('data/custom/achievements/lib.lua')

-- Night hunts and per-creature hunting fatigue.
dofile('data/custom/huntrules/lib.lua')
-- Fixed town lights that turn on at dusk and cannot be put out until dawn.
dofile('data/custom/citylights/lib.lua')
-- Town guards attack monsters that enter the towns (no lure into towns).
dofile('data/custom/cityguards/lib.lua')
-- Gold bounty on players who kill unjustified.
dofile('data/custom/bounty/lib.lua')

-- Hidden exploration chests: one per region, permanent per-character rewards.
dofile('data/custom/exploration/lib.lua')

-- Behaviour-based bot detection: scores and staff alerts, no punishment.
dofile('data/custom/botdetector/lib.lua')

-- Launcher sessions (Guardian): what the official launcher reports, read by the bot detector.
dofile('data/custom/guardian/lib.lua')

-- Disconnect protection: a failed connection during a hunt does not cost the death.
dofile('data/custom/disconnect/lib.lua')

-- Automatic tutor of the Help channel and its 1 minute cooldown.
dofile('data/custom/helptutor/lib.lua')

-- Rename (1 free per account, then a name change scroll from the Store) and delete from the character list.
dofile('data/custom/charmanage/lib.lua')

-- Staff command list for the client F1 window, read from talkactions.xml.
dofile('data/custom/gmtools/lib.lua')

-- House list and the Buy house / Leave house options of the door menu.
dofile('data/custom/houses/lib.lua')
dofile('data/custom/furniture/lib.lua')

-- Info window: world time, rates, frags, bounties, fatigue (the old "!" commands).
dofile('data/custom/infopanel/lib.lua')

-- Task board of the depots: 3 hunting tasks drawn per level range and the wanted player killers.
dofile('data/custom/taskboard/lib.lua')

-- Reward board of the depots: three seals a day (visit, experience, one task) and the weekly chest.
dofile('data/custom/dailyrewards/lib.lua')

-- Tournament Camp: damage test dummies and offline training on the straw mats.
dofile('data/custom/camp/lib.lua')

-- Guilds: crest, ranks, fund, weekly upkeep, levels and passive bonuses.
dofile('data/custom/guilds/lib.lua')

-- Achievements of rooms II and III of the Trophy Hall (travel, quests, houses, tasks...).
dofile('data/custom/achievements/deeds.lua')
-- Titles of the achievements: one can be worn and shows on look.
dofile('data/custom/achievements/titles.lua')

-- GM Island (staff only): teleports to every hunting place and quest chest.
dofile('data/custom/gmisland/lib.lua')

-- Race war mode (prototype): race selection, race lobbies and 3v3 lane matches.
dofile('data/custom/racewar/lib.lua')
