-- Race war mode (prototype): every value you would want to balance is here.
-- Rules and the plan are in docs/racewar.md.
--
-- The monster files (data/monster/racewar/) only give the name and the look;
-- health, speed and damage below are applied when a creature is spawned.
-- To add a creature or a race with a new look, add it to
-- tools/racewar/gen_monsters.py and run the script once.

return {
	-- false: the server plays as usual (Antigas) and nothing of this mode runs.
	enabled = true,

	-- Extended opcode of the client module game_racewar.
	opcode = 160,

	-- Group of the players while the mode is on (data/XML/groups.xml, id 4):
	-- monsters ignore them and players cannot hit each other directly. Players
	-- fight the creatures and halls of the other team; the enemy creatures hit them.
	group = 4,
	normalGroup = 1,

	-- Storages (players). 64000-64009 are free in this project.
	storage = {
		race = 64000,
		lookType = 64001, lookHead = 64002, lookBody = 64003, lookLegs = 64004, lookFeet = 64005,
		wins = 64006, losses = 64007, kills = 64008, healthMax = 64009,
	},

	match = {
		teamSize = 3,          -- 3v3
		duration = 12 * 60,    -- seconds; then the team with more hall health left wins
		waveInterval = 15,     -- seconds between the waves of each hall
		firstWave = 5,         -- seconds after the start
		maxUnitsPerHall = 14,  -- alive creatures of one hall at the same time
		hallHealth = 2500,
		botFillAfter = 10,     -- seconds in the queue before bots fill the empty slots
		minPlayers = 1,        -- players needed to start (bots fill the rest)
		respawnSeconds = 5,    -- a player who falls waits this long behind the hall
		botRespawnSeconds = 12,
		backToLobby = 8,       -- seconds after the end before going back to the lobby
		aggroRange = 5,        -- creatures leave the lane for an enemy this close
		tick = 100,            -- ms between two updates of a match
		groundSpeed = 150,     -- speed of the arena grass (item 102), for the step time
	},

	-- Arenas are built by the server when it starts, out of the map, so the
	-- map file stays the same. Each one is a field of `width` x `height` with
	-- three lanes. The server checks that no tile exists there first.
	arena = {
		origin = {x = 34000, y = 31000, z = 7},
		count = 3,             -- matches at the same time
		gap = 40,              -- tiles between two arenas (in y)
		width = 46,
		height = 25,
		lanes = {4, 12, 20},   -- y of each lane inside the arena
		hallX = {5, 40},       -- x of the halls of team 1 (west) and team 2 (east)
		ground = 102,          -- grass
		border = 3614,         -- fir tree around the field
		decor = {2515},        -- straw mats around the halls (the "hay beds")
	},

	-- Team marks (skull over the head of players and creatures).
	teams = {
		{name = "Oeste", skull = SKULL_GREEN, color = "#5ad25a"},
		{name = "Leste", skull = SKULL_YELLOW, color = "#e8d24a"},
	},

	-- Races. order = order on the selection screen.
	--  player: what the player becomes (look, health, speed and the race attack,
	--          done on the creature the player attacks, besides the weapon).
	--  lobbies: caves where the race lives; the first one with room is used.
	--  hall:   monster of the hall (look in gen_monsters.py).
	--  wave:   creatures of each wave; every = only every N waves.
	--  hero:   creature that plays in the place of a missing player (bot).
	races = {
		troll = {
			order = 1, name = "Trolls",
			description = "Muitos e baratos. Regeneram a linha com números.",
			player = {lookType = 15, health = 520, speed = 230, attack = {min = 18, max = 34, range = 1, interval = 1200, combat = COMBAT_PHYSICALDAMAGE, effect = CONST_ME_DRAWBLOOD}},
			lobbies = {
				{name = "Edron, cave dos trolls", pos = {x = 33098, y = 31735, z = 8}, capacity = 25},
				{name = "Edron, cave de baixo", pos = {x = 33112, y = 31740, z = 9}, capacity = 25},
				{name = "Thais, cave dos trolls", pos = {x = 32109, y = 31616, z = 8}, capacity = 25},
			},
			hall = "rw troll hall",
			wave = {
				{unit = "troll", count = 3},
				{unit = "swamp troll", count = 1},
				{unit = "frost troll", count = 1, every = 2},
			},
			hero = "troll champion",
		},
		orc = {
			order = 2, name = "Orcs",
			description = "Linha equilibrada, com lanceiros e xamãs atirando de longe.",
			player = {lookType = 7, health = 560, speed = 220, attack = {min = 20, max = 36, range = 1, interval = 1300, combat = COMBAT_PHYSICALDAMAGE, effect = CONST_ME_DRAWBLOOD}},
			lobbies = {
				{name = "Orc Fortress", pos = {x = 32948, y = 31769, z = 7}, capacity = 25},
				{name = "Cave dos orcs", pos = {x = 32364, y = 32228, z = 10}, capacity = 25},
			},
			hall = "rw orc hall",
			wave = {
				{unit = "orc", count = 2},
				{unit = "orc spearman", count = 1},
				{unit = "orc warrior", count = 1, every = 2},
				{unit = "orc shaman", count = 1, every = 3},
			},
			hero = "orc warlord",
		},
		rat = {
			order = 3, name = "Rats",
			description = "Enxame rápido e fraco: muitos ratos por onda.",
			player = {lookType = 56, health = 400, speed = 270, attack = {min = 12, max = 24, range = 1, interval = 900, combat = COMBAT_PHYSICALDAMAGE, effect = CONST_ME_DRAWBLOOD}},
			lobbies = {
				{name = "Esgoto de Rookgaard", pos = {x = 32013, y = 32200, z = 10}, capacity = 25},
				{name = "Esgoto de Carlin", pos = {x = 32400, y = 31642, z = 8}, capacity = 25},
			},
			hall = "rw rat hall",
			wave = {
				{unit = "rat", count = 4},
				{unit = "cave rat", count = 2},
			},
			hero = "rat king",
		},
		goblin = {
			order = 4, name = "Goblins",
			description = "Atiradores de pedra atrás de uma linha de goblins.",
			player = {lookType = 61, health = 440, speed = 240, attack = {min = 14, max = 28, range = 3, interval = 1400, combat = COMBAT_PHYSICALDAMAGE, shoot = CONST_ANI_SMALLSTONE, effect = CONST_ME_DRAWBLOOD}},
			lobbies = {
				{name = "Edron, cave dos goblins", pos = {x = 33062, y = 31806, z = 10}, capacity = 25},
				{name = "Edron, goblins de cima", pos = {x = 33093, y = 31845, z = 8}, capacity = 25},
			},
			hall = "rw goblin hall",
			wave = {
				{unit = "goblin", count = 2},
				{unit = "goblin thrower", count = 2},
			},
			hero = "goblin chief",
		},
		minotaur = {
			order = 5, name = "Minotaurs",
			description = "Poucos e fortes: guarda na frente, arqueiro e mago atrás.",
			player = {lookType = 29, health = 620, speed = 215, attack = {min = 24, max = 42, range = 1, interval = 1400, combat = COMBAT_PHYSICALDAMAGE, effect = CONST_ME_DRAWBLOOD}},
			lobbies = {
				{name = "Mintwallin", pos = {x = 32417, y = 32162, z = 15}, capacity = 25},
				{name = "Cave dos minotauros", pos = {x = 32041, y = 31603, z = 10}, capacity = 25},
			},
			hall = "rw minotaur hall",
			wave = {
				{unit = "minotaur", count = 1},
				{unit = "minotaur archer", count = 1},
				{unit = "minotaur guard", count = 1, every = 2},
				{unit = "minotaur mage", count = 1, every = 3},
			},
			hero = "minotaur champion",
		},
		dwarf = {
			order = 6, name = "Dwarfs",
			description = "Resistentes: soldados com besta e geomantes de terra.",
			player = {lookType = 70, health = 600, speed = 210, attack = {min = 20, max = 38, range = 1, interval = 1300, combat = COMBAT_PHYSICALDAMAGE, effect = CONST_ME_DRAWBLOOD}},
			lobbies = {
				{name = "Minas de Kazordoon", pos = {x = 32514, y = 31880, z = 9}, capacity = 25},
				{name = "Minas de baixo", pos = {x = 32534, y = 31961, z = 8}, capacity = 25},
			},
			hall = "rw dwarf hall",
			wave = {
				{unit = "dwarf", count = 2},
				{unit = "dwarf soldier", count = 1},
				{unit = "dwarf guard", count = 1, every = 2},
				{unit = "dwarf geomancer", count = 1, every = 3},
			},
			hero = "dwarf champion",
		},
		elf = {
			order = 7, name = "Elves",
			description = "Frágeis e de longe: flechas e magia de energia.",
			player = {lookType = 64, health = 420, speed = 250, attack = {min = 16, max = 30, range = 4, interval = 1300, combat = COMBAT_PHYSICALDAMAGE, shoot = CONST_ANI_ARROW, effect = CONST_ME_DRAWBLOOD}},
			lobbies = {
				{name = "Floresta dos elfos", pos = {x = 33092, y = 32139, z = 7}, capacity = 25},
				{name = "Cave dos elfos", pos = {x = 33049, y = 32160, z = 8}, capacity = 25},
			},
			hall = "rw elf hall",
			wave = {
				{unit = "elf", count = 1},
				{unit = "elf scout", count = 2},
				{unit = "elf arcanist", count = 1, every = 3},
			},
			hero = "elf champion",
		},
		undead = {
			order = 8, name = "Undead",
			description = "Esqueletos que não param de vir, e um demon skeleton de vez em quando.",
			player = {lookType = 37, health = 540, speed = 215, attack = {min = 18, max = 34, range = 1, interval = 1300, combat = COMBAT_PHYSICALDAMAGE, effect = CONST_ME_DRAWBLOOD}},
			lobbies = {
				{name = "Cemitério", pos = {x = 32819, y = 32250, z = 7}, capacity = 25},
				{name = "Cripta", pos = {x = 32772, y = 31563, z = 11}, capacity = 25},
			},
			hall = "rw undead hall",
			wave = {
				{unit = "skeleton", count = 3},
				{unit = "ghoul", count = 1, every = 2},
				{unit = "demon skeleton", count = 1, every = 4},
			},
			hero = "bone lord",
		},
	},

	-- Creatures of the waves and the heroes (bots). monster = file in
	-- data/monster/racewar; range 1 = melee. Damage is per hit.
	units = {
		["troll"] = {monster = "rw troll", health = 110, speed = 160, min = 7, max = 15, range = 1, interval = 1500},
		["swamp troll"] = {monster = "rw swamp troll", health = 100, speed = 160, min = 6, max = 14, range = 1, interval = 1500, combat = COMBAT_EARTHDAMAGE, effect = CONST_ME_HITBYPOISON},
		["frost troll"] = {monster = "rw frost troll", health = 150, speed = 170, min = 10, max = 20, range = 1, interval = 1500},
		["troll champion"] = {monster = "rw troll champion", health = 650, speed = 210, min = 20, max = 38, range = 1, interval = 1200, hero = true},

		["orc"] = {monster = "rw orc", health = 140, speed = 165, min = 9, max = 18, range = 1, interval = 1500},
		["orc spearman"] = {monster = "rw orc spearman", health = 110, speed = 165, min = 8, max = 18, range = 4, interval = 2000, shoot = CONST_ANI_SPEAR},
		["orc warrior"] = {monster = "rw orc warrior", health = 220, speed = 175, min = 12, max = 24, range = 1, interval = 1500},
		["orc shaman"] = {monster = "rw orc shaman", health = 100, speed = 150, min = 12, max = 26, range = 4, interval = 2500, combat = COMBAT_FIREDAMAGE, shoot = CONST_ANI_FIRE, effect = CONST_ME_HITBYFIRE},
		["orc warlord"] = {monster = "rw orc warlord", health = 700, speed = 210, min = 22, max = 40, range = 1, interval = 1300, hero = true},

		["rat"] = {monster = "rw rat", health = 55, speed = 190, min = 3, max = 9, range = 1, interval = 1000},
		["cave rat"] = {monster = "rw cave rat", health = 75, speed = 200, min = 4, max = 11, range = 1, interval = 1000},
		["rat king"] = {monster = "rw rat king", health = 520, speed = 250, min = 14, max = 28, range = 1, interval = 900, hero = true},

		["goblin"] = {monster = "rw goblin", health = 90, speed = 160, min = 6, max = 14, range = 1, interval = 1400},
		["goblin thrower"] = {monster = "rw goblin thrower", health = 70, speed = 160, min = 6, max = 14, range = 4, interval = 1800, shoot = CONST_ANI_SMALLSTONE},
		["goblin chief"] = {monster = "rw goblin chief", health = 560, speed = 220, min = 16, max = 30, range = 3, interval = 1300, shoot = CONST_ANI_SMALLSTONE, hero = true},

		["minotaur"] = {monster = "rw minotaur", health = 200, speed = 170, min = 12, max = 24, range = 1, interval = 1600},
		["minotaur archer"] = {monster = "rw minotaur archer", health = 140, speed = 165, min = 10, max = 22, range = 5, interval = 2000, shoot = CONST_ANI_BOLT},
		["minotaur guard"] = {monster = "rw minotaur guard", health = 320, speed = 170, min = 14, max = 26, range = 1, interval = 1600},
		["minotaur mage"] = {monster = "rw minotaur mage", health = 150, speed = 165, min = 14, max = 30, range = 4, interval = 2500, combat = COMBAT_ENERGYDAMAGE, shoot = CONST_ANI_ENERGY, effect = CONST_ME_ENERGYHIT},
		["minotaur champion"] = {monster = "rw minotaur champion", health = 800, speed = 205, min = 24, max = 44, range = 1, interval = 1400, hero = true},

		["dwarf"] = {monster = "rw dwarf", health = 160, speed = 160, min = 9, max = 18, range = 1, interval = 1500},
		["dwarf soldier"] = {monster = "rw dwarf soldier", health = 150, speed = 160, min = 9, max = 20, range = 4, interval = 2000, shoot = CONST_ANI_BOLT},
		["dwarf guard"] = {monster = "rw dwarf guard", health = 300, speed = 170, min = 12, max = 24, range = 1, interval = 1600},
		["dwarf geomancer"] = {monster = "rw dwarf geomancer", health = 160, speed = 160, min = 14, max = 28, range = 4, interval = 2500, combat = COMBAT_EARTHDAMAGE, shoot = CONST_ANI_SMALLSTONE, effect = CONST_ME_HITBYPOISON},
		["dwarf champion"] = {monster = "rw dwarf champion", health = 780, speed = 200, min = 22, max = 40, range = 1, interval = 1300, hero = true},

		["elf"] = {monster = "rw elf", health = 120, speed = 185, min = 8, max = 16, range = 1, interval = 1400},
		["elf scout"] = {monster = "rw elf scout", health = 100, speed = 200, min = 9, max = 20, range = 5, interval = 1800, shoot = CONST_ANI_ARROW},
		["elf arcanist"] = {monster = "rw elf arcanist", health = 140, speed = 190, min = 14, max = 30, range = 4, interval = 2400, combat = COMBAT_ENERGYDAMAGE, shoot = CONST_ANI_ENERGY, effect = CONST_ME_ENERGYHIT},
		["elf champion"] = {monster = "rw elf champion", health = 520, speed = 240, min = 18, max = 34, range = 4, interval = 1300, shoot = CONST_ANI_ARROW, hero = true},

		["skeleton"] = {monster = "rw skeleton", health = 90, speed = 160, min = 6, max = 14, range = 1, interval = 1500},
		["ghoul"] = {monster = "rw ghoul", health = 180, speed = 150, min = 10, max = 20, range = 1, interval = 1600, effect = CONST_ME_DRAWBLOOD},
		["demon skeleton"] = {monster = "rw demon skeleton", health = 400, speed = 170, min = 18, max = 34, range = 1, interval = 1600},
		["bone lord"] = {monster = "rw bone lord", health = 700, speed = 205, min = 20, max = 38, range = 1, interval = 1300, hero = true},
	},
}
