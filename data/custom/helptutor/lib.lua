-- Help Tutor: an automatic tutor that answers the players in the Help channel.
-- When a player writes in Help, the tutor looks for known words in the message
-- (English, Portuguese and Spanish) and answers the best topic twice: a short
-- line in the Help channel, in orange and addressed to the player, and the full
-- answer in a private message (red), so it stands out from the chat.
-- The answer comes in the language of the message: English, Portuguese or Spanish
-- (translations.lua).
-- A question with no known word gets only a private hint with the topics, at most
-- once every 10 minutes per character; normal chat gets no answer. Trade offers
-- are pointed to the Trade channel. Players can also ask the tutor in private
-- (hook in Game::playerSpeakTo, src/game.cpp).
-- The Help channel also has a cooldown of 1 minute per character (staff and
-- tutors are exempt): see data/chatchannels/scripts/help.lua. Staff and human
-- tutors are answered only when they clearly ask something.

HelpTutor = HelpTutor or {}

HELP_TUTOR_NAME = "Antigas Tutor"
HELP_TUTOR_CHANNEL = 7
HELP_CHANNEL_COOLDOWN = 60 -- seconds between two messages of the same character
HELP_TUTOR_REPLY_DELAY = 700 -- ms, so the answer shows after the question
HELP_TUTOR_HINT_INTERVAL = 600 -- seconds between two "no topic found" hints
HELP_TUTOR_PRIVATE_COOLDOWN = 10 -- seconds between two questions to the tutor in private
HELP_TUTOR_REPEAT_INTERVAL = 30 -- a topic answered in Help this recently gets a shorter line there
-- TALKTYPE_PRIVATE_RED of src/const.h (not exported to Lua): red private message.
HELP_TUTOR_PRIVATE_TYPE = 11

-- Players with the Help channel open (onJoin/onLeave), by creature id.
HelpTutor.members = HelpTutor.members or {}
-- Last message in Help and last "no topic" hint, by player guid.
HelpTutor.lastSpeak = HelpTutor.lastSpeak or {}
HelpTutor.lastHint = HelpTutor.lastHint or {}
-- Last time each topic was answered in the Help channel, by its Help line.
HelpTutor.lastTopic = HelpTutor.lastTopic or {}
-- Last private question to the tutor, by player guid.
HelpTutor.lastPrivate = HelpTutor.lastPrivate or {}

-- Topics, most specific first: on a tie the first one wins.
-- keys: single words (also matching their plural with -s/-es, "house" matches
-- "houses") or phrases with spaces; they point to the topic on their own.
-- weak: words that are also used in normal chat ("light", "level", "pick"); they
-- only count when the message is a question or asks for help.
-- asked: like weak, but says more (they count 2 in a question, weak counts 1).
-- always: phrases that are answered even when the message asks nothing ("too dark").
-- help: the short line for the Help channel. pm: lines of the private answer.
HelpTutor.topics = {
	{
		keys = {"who are you", "are you bot", "you bot", "voce e bot", "vc e bot", "quem e voce", "quem e vc", "quien eres", "eres bot", "antigas tutor", "real person", "are you real", "um bot respondendo", "e um bot", "is this bot", "are you human", "e robo"},
		help = "I am the automatic tutor of this channel, not a person.",
		pm = {
			"I am the automatic tutor of the Help channel. I look for known words in your question and answer with what I know; human tutors and staff also read the channel.",
		},
	},
	{
		keys = {"promotion", "promovo", "promote", "promoted", "promocao", "promover", "promocion", "king", "rei", "queen", "elite knight", "royal paladin", "master sorcerer", "elder druid", "promotar", "promovido", "promueve", "promociona"},
		help = "a king promotes you from level 20 for 10,000 gold.",
		pm = {
			"Promotion needs level 20 and 10,000 gold carried with you. Say hi and then promotion to King Tibianus (Thais), Queen Eloise (Carlin), Emperor Kruzak (Kazordoon) or Ishebad (Ankrahmun).",
			"Being promoted also lowers what you lose in a death.",
		},
	},
	{
		keys = {"botting", "bot", "bots", "macro", "macros", "cavebot", "elfbot", "multi client", "multiclient", "mc", "2 chars", "two chars", "dois chars", "2 characters", "cheat", "cheating", "hack", "report player", "denunciar", "denuncio", "denuncia", "rule", "regra", "2 contas", "duas contas", "2 accounts", "two accounts", "denunciado", "2 cuentas", "dos cuentas", "prohibido", "otra cuenta"},
		asked = {"botter"},
		help = "bots are forbidden and each player may have only one account.",
		pm = {
			"Bots and any program that plays for you are forbidden. The server watches for automated play and warns the staff.",
			"Each player may have only one account, with one character online at a time. To report a player, use the Discord: https://discord.gg/CVneyh53mZ",
		},
	},
	{
		keys = {"rename", "rename button", "delete button", "delete character", "delete char", "apagar char", "apagar personagem", "deletar", "change name", "mudar nome", "trocar nome", "deleto", "deletar personagem", "troco nome", "troco de nome", "borrar personaje", "cambiar nombre", "borro personaje", "borro mi personaje", "renamed", "renomear", "renomeio", "renombrar", "renombro", "nome do char", "nome do personagem", "nome char", "nome personagem", "novo nome", "new name", "name change", "name change scroll", "change char name", "change character name", "change nick", "trocar nick", "mudar nick", "mudo nome", "mudo de nome", "cambio nombre", "cambio de nombre", "cambio mi nombre", "nombre de mi personaje", "apago char", "apago personagem", "apagar meu char", "excluir personagem", "excluir char", "excluo", "elimino personaje", "eliminar personaje", "delete this char", "delete this character", "remove character", "trocar de nome", "mudar de nome", "cambiar de nombre"},
		always = {"delete character", "rename character", "change name please"},
		help = "log out and use the Rename or Delete button of the character list.",
		pm = {
			"Log out, choose the character on the character list and use the buttons next to Enter Game: Rename (the scroll) or Delete (the skull).",
			"Rename asks for the new name: 3 to 25 letters, no staff titles or creature names. The first change of each account is free; each later one uses up a Name Change Scroll (10 premium points in the Utilities of the Store), which that character keeps in the backpack or depot.",
			"Delete asks you to type the name of the character to confirm. It goes away with its items and gold. House owners, guild leaders and characters with open Market offers cannot be deleted.",
		},
	},
	{
		keys = {"password", "mudo de sexo", "mudar de sexo", "trocar de sexo", "change sex", "perdi personagem", "perdi meu personagem", "crio conta", "create account where", "esqueci senha", "forgot password", "senha", "contrasena", "hacked", "hackeado", "hackearam", "minha conta", "conta hackeada", "perdi conta", "outro personagem", "outro char", "new character", "new char", "create character", "criar personagem", "criar char", "char por conta", "chars por conta", "personagens por conta", "characters per account", "chars per account", "my account", "lost account", "recover account", "stole account", "characters can i have", "conta roubada", "criar conta", "create account", "forgot password", "olvide contrasena", "mi cuenta", "crear cuenta", "crear personaje", "mudar sexo", "trocar sexo", "cambiar sexo", "cambiar de sexo", "otro personaje"},
		always = {"forgot password", "esqueci senha", "olvide contrasena"},
		help = "accounts and characters are managed at tibia74.tech, under My account.",
		pm = {
			"At https://tibia74.tech, under My account, you can change the password and create characters (up to 8 per account).",
			"There is no password recovery by e-mail yet, and no option to change the sex of a character. For a lost or stolen account, talk to the staff on Discord: https://discord.gg/CVneyh53mZ. Never tell your password to anyone.",
		},
	},
	{
		keys = {"hotkey", "atalho", "no f1", "on f1", "no f2", "on f2"},
		asked = {"f1", "f2", "key", "keys", "tecla", "teclas"},
		help = "press Ctrl+K to set your hotkeys.",
		pm = {
			"Press Ctrl+K (or the Hotkeys button on the top bar) and choose a key and the text or spell it says.",
			"As in 7.4, runes and fluids are not shot at players or creatures by hotkey: use them with the mouse.",
		},
	},
	{
		keys = {"outfit", "mount", "montaria", "montura", "addon", "roupa", "ropa"},
		asked = {"clothes", "color", "colour", "cor", "cores"},
		help = "right-click your character and choose Set Outfit.",
		pm = {
			"Right-click your own character and choose Set Outfit to change clothes and colours. All outfits are free. There are no addons or mounts, as in 7.4.",
		},
	},
	{
		keys = {"guild"},
		help = "click the shield icon (Guilds) to search guilds, apply or found your own.",
		pm = {
			"Click the shield icon (Guilds) in the icon bar. In Find guilds you can search the guilds and apply to the ones that are recruiting.",
			"To found your own you need level 20 and 10,000 gold carried, inside a protection zone: press Found a new guild in that window.",
		},
	},
	{
		keys = {"raid", "evento", "event", "boss", "bosses", "chefe", "invasion", "invasao", "orshabaal", "ferumbras", "dia tem evento"},
		help = "raids happen during the week, with no published schedule.",
		pm = {
			"Raids happen on several days of the week and most are announced to everyone in the game. There is no published schedule: stay tuned to the messages on the screen.",
		},
	},
	{
		keys = {"how many online", "players online", "quantos online", "quantos estao online", "people online", "ppl online", "ppl on", "quantos players", "quantos jogadores", "cuantos online", "gente online", "players are online", "jogadores online", "online right now", "are online", "is online", "players on", "jugadores hay", "cuantos jugadores", "pessoas online", "personas online"},
		help = "the number of players online is not shown in the game.",
		pm = {
			"The number of players online is not shown in the game. World Chat and the Discord are the best places to find company: https://discord.gg/CVneyh53mZ",
		},
	},
	{
		keys = {"mobile", "igual global", "igual ao global", "vai resetar", "server resetar", "server reset", "reset server", "celular", "android", "iphone", "ios", "linux", "mac", "7 4", "version", "versao", "wipe"},
		help = "this is Tibia 7.4, played with the Windows client of tibia74.tech.",
		pm = {
			"This server follows Tibia 7.4. The official client is for Windows; download the launcher at https://tibia74.tech and it keeps the game updated.",
			"News about the server come out on the site and on Discord: https://discord.gg/CVneyh53mZ",
		},
	},
	{
		keys = {"death", "lost backpack", "perdi backpack", "perdi bp", "die", "dying", "died", "bless", "blessing", "morro", "morrer", "morri", "morte", "muero", "morir", "muerte", "bencao", "bendicion", "aol", "amulet of loss", "lost items", "perdi set", "perdi meu set", "morrendo", "perdi tudo", "perdi meus itens", "perdi itens", "mori", "perdi todo"},
		asked = {"lose", "perde", "perco", "perder", "perdeu", "pierdo"},
		help = "a death costs 10% of your experience and skills; promotion and blessings lower it.",
		pm = {
			"You wake up in the temple of your home town. A death takes 10% of your experience and skills, 3% less when promoted and 1% less for each blessing.",
			"Without an amulet of loss your backpack always drops and each other item may drop too. The amulet keeps all your items once (it breaks), except with a red skull.",
			"There are five blessings, sold by NPCs in five sacred places. Norf, in the whiteflower temple, tells you about all of them.",
		},
	},
	{
		keys = {"bank", "put money", "saco dinheiro", "sacar dinheiro", "put my money", "banker", "deposito dinheiro", "deposito gold", "deposit money", "deposit gold", "banco", "banquero", "banqueiro", "deixar dinheiro", "dinheiro seguro", "leave money"},
		asked = {"guardo", "guardar", "safely", "store gold", "guardo dinheiro", "guardar dinheiro", "guardo gold"},
		weak = {"deposit", "withdraw", "balance", "depositar", "sacar", "saldo"},
		help = "there is no bank, as in 7.4: you pay with the coins you carry.",
		pm = {
			"There is no bank, as in Tibia 7.4. Pay with the coins in your backpack.",
			"Gold from the Market, tasks or bounties that does not fit in your bags goes to the depot of your home town. NPCs still change gold, platinum and crystal coins for you.",
		},
	},
	{
		keys = {"task", "quadro de missoes", "missoes de caca", "board de task", "taskboard", "task board", "tarefa", "tarea", "npc task", "taks", "taskboards", "tomar otra task", "otra task"},
		weak = {"mural"},
		help = "use the task board in any depot to take a hunting task.",
		pm = {
			"Every depot has a task board (in Ab'Dendriel it is a sign). Stand within 3 tiles and use it: it draws 3 hunting tasks for your level range.",
			"One task at a time, up to 3 paid tasks a day (the day turns at the server save). The reward is gold to your bags plus experience, and the third task of the day adds a ring or amulet.",
			"A monster hit by a town guard does not count.",
		},
	},
	{
		keys = {"daily", "seal", "weekly", "weekly chest", "semanal", "reward board", "diaria", "diario", "recompensa", "selo", "login reward", "presente diario", "daily reward"},
		weak = {"reward"},
		help = "the reward board next to the task board gives 3 seals a day.",
		pm = {
			"The reward board hangs next to the task board in every depot. Each day it has 3 seals: bronze for visiting the board, silver for earning experience hunting and gold for finishing a task.",
			"Claim each seal at the board. 7 days with all 3 seals open the weekly chest. Each seal pays once a day per connection.",
		},
	},
	{
		keys = {"bounty", "recompensa por pk", "cabeca de alguem", "a premio", "bounties", "bounty hunter", "wanted", "pker", "recompensa por cabeca", "price on head", "cabeca a premio", "recompensa cabeca", "premio cabeca", "recompensa na cabeca"},
		weak = {"hunter"},
		help = "the Bounty Hunter tab of the task board lists the wanted killers.",
		pm = {
			"Each unjustified kill puts 100 gold per level of the killer on their head, taken from the money they carry.",
			"Kill a wanted player to collect the whole bounty (it goes to your backpack, or the depot). The Bounty Hunter tab of the task board shows the 9 biggest bounties. A kill from the same connection as the wanted player pays nothing.",
		},
	},
	{
		keys = {"skull", "sem motivo", "matando sem", "killing me", "no reason", "red skull", "white skull", "pvp", "frag", "unjustified", "redskull", "caveira", "calavera", "pk", "kill player", "kill players", "matar player", "matar players", "matar jogador", "matar jugador", "banishment", "skulled", "pz", "pzlock", "pz locked", "battle sign", "battle", "deslogar", "logout", "log out", "banned for killing", "killing people", "killing players", "kill people", "protection level", "fui atacado", "me atacaram", "attacked me", "me mataram"},
		always = {"matando sem motivo", "killing me for no reason", "ta me matando"},
		weak = {"kill", "matar"},
		help = "the world is PvP; your frags and skull time show in the Info window.",
		pm = {
			"This world is PvP, with the classic white and red skulls. Unjustified kills give a white skull for 15 minutes and count as frags: 3 in a day, 5 in a week or 10 in a month give a red skull for 30 days.",
			"6 in a day, 10 in a week or 20 in a month lead to a banishment. The Info window (Info button on the top bar) shows your frags, and each unjustified kill puts a bounty on your head.",
			"After attacking a player you cannot log out or enter a protection zone for a while. Rest the mouse on the battle sign to see the seconds left.",
		},
	},
	{
		keys = {"furniture", "kit", "unwrap", "wrap", "moveis", "movel", "mueble", "mobilia", "table in house", "trocar cama", "mover cama", "colocar cama", "mesa na casa", "decorate house", "decorar casa", "put bed", "my bed", "bed in house", "minha cama", "cama", "mesa", "cadeira", "silla", "buy bed", "buy table", "cama"},
		weak = {"decorate", "decorar"},
		help = "furniture shops sell kits that only unpack inside your house.",
		pm = {
			"Furniture shops sell furniture as light kits. A kit only becomes furniture inside a house you own or share: drop it on the floor there, or use it from a bag to build it on the tile you face.",
			"Right-click > Wrap packs it again. When the house changes owner, the kit furniture goes to the owner's depot.",
		},
	},
	{
		keys = {"house", "ksa", "comprar ksa", "rent", "sqm", "casa", "aluguel", "alquiler", "invite to house", "kick from house", "aleta sio", "leave house", "casinha"},
		help = "right-click a house door and choose Buy house.",
		pm = {
			"Stand within 5 tiles of the door, right-click it and choose Buy house. The price is 400 gold per tile, paid with the money you carry, and includes the first week.",
			"Later the weekly rent is taken from the depot of the house's town. One house per character. The Houses button on the top bar shows every house with price, rent and owner.",
			"Inside the house, say aleta sio to edit the guests, aleta som for the subowners and alana sio \"name\" to send someone out. To give it up, right-click the door and choose Leave house.",
		},
	},
	{
		keys = {"train", "colchao", "colchao de palha", "training", "trainer", "offline", "straw mat", "dummy", "dummies", "treino", "treinar", "treina", "entrenar", "entreno", "raise skill", "upar skill", "subir skill", "skill up", "subir skills", "up skill"},
		weak = {"mat", "skill", "magic level", "ml", "sword", "axe", "club", "distance", "shielding", "espada", "machado"},
		help = "use a straw mat of a training ground and log out to train offline.",
		pm = {
			"Offline training: use a straw mat (Tournament Camp north of Thais, or the training ground near the depot or temple of each town), pick a skill and log out there.",
			"It is paid from your rest reserve, which fills while you play (1 hour for every 2 hours online, up to 12). The dummies of the camp only measure your damage.",
		},
	},
	{
		keys = {"market", "wont open", "market nao abre", "mercado nao abre", "market not open", "open market", "mercado", "pros players", "to players", "para players", "to other players", "auction", "leilao", "subasta", "sold item", "vendi market", "item sold", "market no abre", "mercado no abre"},
		always = {"market no abre", "mercado no abre"},
		weak = {"offer", "oferta"},
		help = "the Market opens inside a protection zone, with offers in gold or Antigas Coins.",
		pm = {
			"The Market (button on the top bar) opens only inside a protection zone. Create buy or sell offers in Gold or Antigas Coins; your offer reserves the items or coins.",
			"Sales and cancellations become deliveries you collect in the Market window; gold and items go to your town depot. Rare or refined items cannot be sold there.",
		},
	},
	{
		keys = {"store", "pontos premium", "ganho pontos", "store nao abre", "antigas coin", "pay to win", "p2w", "premium point", "in shop", "cash shop", "donate", "donation", "loja", "tienda", "doar", "buy coin", "buy coins", "comprar coin", "comprei coin", "compro coin", "pix", "paypal", "antigas coins", "pagar pra jogar", "pagar para jogar", "pay to play"},
		weak = {"points", "pontos", "puntos", "coin"},
		help = "the Store sells utilities, backpacks and house items for points, nothing that gives an edge.",
		pm = {
			"The Store opens inside a protection zone and sells only utilities, coloured backpacks, toys and house items for premium points.",
			"Using an Antigas Coin adds 1 point. The site sells nothing: look for Antigas Coins from other players in the Market.",
		},
	},
	{
		keys = {"premium", "pacc", "vip", "facc", "pago", "gratis", "free or paid", "f2p", "free to play"},
		help = "premium is free for every account here.",
		pm = {
			"Premium is free for every account, so all premium areas, spells and houses are open to you.",
		},
	},
	{
		keys = {"rookgaard", "level 8 what", "lvl 8 what", "best vocation", "melhor vocacao", "melhor voc", "escolho cidade", "escolher cidade", "choose city", "rook", "oracle", "oraculo", "vocation", "mainland", "vocacao", "vocacoes", "vocacion", "profissao", "main", "voc", "vocacoes", "level 8 now", "lvl 8 now", "lvl 8 e agora", "level 8 e agora", "lvl 8 agora", "become knight", "become paladin", "become druid", "become sorcerer", "virar knight"},
		always = {"lvl 8 e agora", "level 8 e agora", "am level 8"},
		asked = {"knight", "paladin", "druid", "sorcerer", "mage"},
		help = "reach level 8 and talk to the Oracle to leave Rookgaard.",
		pm = {
			"At level 8, go to the Oracle at the top of the academy in Rookgaard and say hi. Choose your vocation (knight, paladin, sorcerer or druid) and your new home town.",
		},
	},
	{
		keys = {"spell", "paralyze", "paralisia", "ml precisa", "que ml", "magia", "hechizo", "exura", "utevo", "exori", "exevo", "exana", "utani", "adori", "adevo", "adura", "adana", "utamo", "utura", "fireball", "rune", "runa", "mana fluid", "manafluid", "uh", "sd", "gfb", "explo", "blank rune", "blank runes", "pra hmm", "for hmm"},
		weak = {"magic", "cast", "fluid", "mf"},
		help = "spells are learned from the NPCs of your vocation and need magic level.",
		pm = {
			"Spells are bought from the spell teachers of your vocation in the towns. Here the requirement of a spell is your MAGIC level, the number the NPC tells you, not your character level.",
			"Runes are made from blank runes with the rune spell. Raise magic level by spending mana, or train it offline on a straw mat.",
			"The magic shops of the towns sell blank runes and mana fluids.",
		},
	},
	{
		keys = {"fatigue", "exp is lower", "xp is lower", "xp caiu", "exp caiu", "noite de caca", "noite caca", "fadiga", "cansaco", "fatiga", "less exp", "less xp", "menos xp", "menos exp", "hunting night", "night bonus", "menos experiencia", "ganhando menos", "getting less", "exp diminuiu", "xp diminuiu", "less experience"},
		always = {"xp caiu", "exp caiu"},
		weak = {"night", "noite", "noche"},
		help = "hunting night gives +25% experience from 19:00 to 05:00 game time.",
		pm = {
			"From 19:00 to 05:00 game time monsters give 25% more experience (hunting night).",
			"Killing the same creature non-stop causes fatigue: -1% experience every 20 kills, up to -40%, recovering 100 kills per hour. Change hunts now and then. The Info window shows both.",
		},
	},
	{
		keys = {"hunt", "spot", "hunting", "uppar", "upar", "uppo", "upo", "cacar", "caco", "cazar", "cazo", "best place to exp", "subir de nivel", "subo de nivel", "subir nivel", "level up", "best exp", "best xp", "lugar com", "lugar pra", "lugar para", "good exp", "good xp", "donde cazar"},
		asked = {"mato", "acho", "achar", "encontro", "encontrar"},
		weak = {"respawn", "spawn", "caca", "experience", "exp", "xp", "level", "nivel"},
		help = "the Hunting Guide in the Game Wiki lists hunts for your level.",
		pm = {
			"Open the Game Wiki (Wiki button next to the inventory) and the Hunting Guide tab: it lists hunts by level with monsters, loot and where they are.",
			"The Bestiary tab also shows where a creature lives once you have killed 100 of it.",
			"Hunting night (19:00 to 05:00 game time) gives +25% experience, and changing hunts avoids fatigue. Tasks of the depot board also give extra experience.",
		},
	},
	{
		keys = {"rarity", "uncommon", "epic", "legendary", "mythic", "aura", "raridade", "rareza", "epico", "lendario", "mitico", "legendario", "item azul", "item roxo", "item verde", "item dourado", "purple border", "blue border", "borda", "border", "item colorido", "colored item", "glowing item", "brilhando", "brilha", "shining", "rare item", "rare sword", "rare armor", "rare items", "objeto raro", "objetos raros", "item raro"},
		always = {"tem aura"},
		weak = {"rare", "raro", "rara"},
		help = "dropped equipment can come uncommon, rare, epic, legendary or mythic.",
		pm = {
			"About 1 in 10 equipment drops gets a rarity with small bonuses (health, mana, resistance, skill, attack, defense or speed). The colour of the aura behind the slot shows the tier.",
			"The Loot channel colours the names by rarity. Rare items cannot go on the Market.",
		},
	},
	{
		keys = {"bestiary", "quanto de vida", "how much hp", "how much health", "wiki", "itempedia", "bestiario", "dropa", "who drops", "what drops", "monster loot", "monster drop", "quem dropa", "cai", "dropam", "dropar", "que monstruo suelta", "suelta"},
		asked = {"drop"},
		weak = {"monster", "creature", "criatura", "monstro", "monstruo", "loot", "drop"},
		help = "the Game Wiki (Wiki button by the inventory) has the Bestiary and the Itempedia.",
		pm = {
			"The Game Wiki has the Bestiary, the Itempedia, the Hunting Guide and Houses. Creatures you never killed show as shadows; their page opens at 1, 100, 500 and 1,000 kills.",
			"A completed creature gives +0.2% experience for good. The Itempedia shows who drops an item and which NPCs buy or sell it.",
		},
	},
	{
		keys = {"achievement", "trophy", "trophies", "conquista", "logro", "trofeu", "trofeus", "trofeo"},
		help = "achievements are in the Trophy Hall and give trophies, furniture or account experience.",
		pm = {
			"Achievements show in the Trophy Hall, with three rooms. Each one completes once per account and gives a trophy, a furniture kit or +0.1% experience for the whole account.",
			"Level and skill marks count too. Kills or sales between characters of the same connection do not count.",
		},
	},
	{
		keys = {"exploration", "hidden chest", "exploration chest", "bau escondido", "cofre escondido", "exploracao", "exploracion", "hidden chests", "chest of"},
		weak = {"explore", "explorar", "chest", "bau", "cofre"},
		help = "each region hides one exploration chest, moved on every server start.",
		pm = {
			"Each region (Thais, Carlin, Kazordoon, Ab'Dendriel, Edron, Darashia, Venore, Ankrahmun and Rookgaard) hides one chest in a quiet corner, at a new spot on every server start.",
			"Opening it lets you pick gold, more mana or more health, once per character.",
		},
	},
	{
		keys = {"quest", "questlog", "quest log", "missao", "missoes", "mision", "misiones", "annihilator", "anihi", "poi", "pits of inferno", "demon helmet quest", "addon quest", "que misiones"},
		weak = {"mission", "journal"},
		help = "the Quest Log (Ctrl+J) follows what you have discovered.",
		pm = {
			"Open the Quest Log with Ctrl+J. It lists the quests and steps you already found. Talk to NPCs: many of them drop hints about quests on their own.",
		},
	},
	{
		keys = {"boat", "ship", "travel", "captain", "carpet", "barco", "navio", "viagem", "viajar", "viaje", "viajo", "go to", "ir para", "ir pra", "llego", "voy a", "sail", "sail to"},
		asked = {"chego", "sair", "leave", "leaving", "get to"},
		weak = {"thais", "carlin", "venore", "edron", "kazordoon", "darashia", "ankrahmun", "ab dendriel", "abdendriel", "port hope", "cormaya", "harbour", "harbor", "porto", "puerto"},
		help = "captains at the harbours sail between towns; they are marked on the minimap.",
		pm = {
			"Talk to a captain at the harbour: say hi, then the town name. If that captain does not sail there, ask for passage to see the towns they serve. Boats, carpets, shops and depots are marked on the minimap.",
			"As in 7.4, there is no Port Hope: the colony was only founded in a later version.",
		},
	},
	{
		keys = {"depot", "itens do depot", "items from depot", "depot cheio", "depot full", "locker", "dp", "keep items", "store items", "guardar itens", "guardo itens", "guardo loot", "guardar loot", "eu guardo loot"},
		always = {"depot ta cheio", "depot cheio", "depot is full", "dp ta cheio", "dp cheio"},
		weak = {"full", "cheio", "cheia", "deposito"},
		help = "every town has a depot, marked on the minimap.",
		pm = {
			"Every town has a depot, marked on the minimap. Gold and items that do not fit in your bags, Market deliveries and rewards go to the depot of your home town.",
		},
	},
	{
		keys = {"guard", "guard attacks", "guarda matou", "guard killed", "guarda atacou", "lure", "lured", "guarda", "guardia", "lurar", "lurei", "lurando", "guardias mataron", "guardias atacan"},
		always = {"guarda matou", "guard killed", "guardas mataram", "guardias mataron"},
		help = "town guards attack monsters lured into town; those drop no loot.",
		pm = {
			"Town guards attack monsters that come into town, so luring into towns does not work. A monster hit by a guard drops no loot and counts for no task, Bestiary or achievement.",
		},
	},
	{
		keys = {"food", "cogumelo", "mushroom", "eat", "hungry", "hunger", "regeneration", "regenerating", "regenerate", "regen", "comida", "comer", "fome", "hambre", "regenerar", "regenera", "not healing", "not going up", "nao sobe", "not regenerating", "nao regenera", "nao enche", "no sube", "tengo hambre", "regenero"},
		always = {"to regenerando", "am hungry", "im hungry", "to com fome", "mana nao sobe", "nao to regenerando", "tengo hambre", "estou com fome", "no regenero", "nao regenero"},
		weak = {"mana", "hp", "vida", "health"},
		help = "eat food to regenerate; the Skills window shows the food time left.",
		pm = {
			"You only regenerate health and mana while fed. Eat food (ham, meat, fish, mushrooms...) and check the Food line of the Skills window.",
			"The bronze seal of the daily reward board gives brown mushrooms.",
		},
	},
	{
		keys = {"money", "vendo armas", "vendo armadura", "vendo armor", "vender armas", "vendo loot", "vendo itens", "troco gold", "sell", "sell loot", "vender loot", "vender itens", "platinum", "crystal coin", "dinheiro", "grana", "dinero", "ganhar gold", "make gold", "npc buy", "quem compra", "who buys", "quanto vale", "npc que compra", "how much is worth", "worth"},
		weak = {"gold", "gp", "vender", "vendo", "buys", "buy", "oro"},
		help = "sell loot to NPCs and do the tasks of the depot board to earn gold.",
		pm = {
			"Earn gold by selling loot to NPCs (the Itempedia in the Game Wiki shows who buys each item) and with the tasks of the depot board. NPCs change gold, platinum and crystal coins.",
			"Carry your money: there is no bank.",
		},
	},
	{
		keys = {"rope", "uso pa", "picareta", "shovels", "shovel", "general store", "machete", "scythe", "corda", "ferramenta", "cuerda", "herramienta", "pickaxe", "de pa", "uma pa", "fishing rod", "vara de pescar", "uma pa", "pala", "palas", "onde acho pa", "acho pa"},
		asked = {"hole", "buraco"},
		weak = {"pick", "tool", "pala"},
		help = "tools are sold in the general stores and in the Store.",
		pm = {
			"Rope, shovel, pick, machete and scythe are sold by the general store NPCs of the towns (marked on the minimap) and in the Utilities of the Store.",
		},
	},
	{
		keys = {"dark", "magia de luz", "light spell", "torch", "torches", "escuro", "tocha", "oscuro", "antorcha", "too dark", "enxergo", "enxergar", "utevo lux", "utevo gran lux", "fullbright", "full bright", "cant see", "see nothing", "escura", "escuras"},
		always = {"muito escuro", "escuro demais", "too dark", "very dark", "mt escuro", "mto escuro", "so dark", "muy oscuro", "esta oscuro", "escura demais", "muito escura"},
		weak = {"light", "luz", "claro"},
		help = "light is always the game's own: bring torches or a light spell.",
		pm = {
			"Light is always the game's own, as in 7.4, so caves are dark. Bring torches (they last twice as long here) or use a light spell. Town lights stay on from dusk to dawn.",
		},
	},
	{
		keys = {"shared exp", "exp share", "xp share", "shared xp", "share exp", "share xp", "shared experience", "dividir xp", "dividir exp", "divide xp", "divide exp", "party", "party hunt", "pt"},
		asked = {"share"},
		weak = {"grupo"},
		help = "right-click a player to invite them; parties do not share experience, as in 7.4.",
		pm = {
			"To make a party, right-click a player and choose Invite to Party. As in 7.4 there is no shared experience. The party is still there to invite, lead and receive the loot notices in the Loot channel.",
		},
	},
	{
		keys = {"rates", "rate de xp", "rate de exp", "servidor reinicia", "server reinicia", "tem online", "comandos do jogo", "server restarts", "exp rate", "experience rate", "xp rate", "command", "comando", "server save", "serversave", "game time", "rate exp", "rate xp", "rate do server", "server rate", "server restart", "restart", "reset que horas", "horas reset", "uptime", "que hora", "hora jogo", "que horas save", "horas e save", "server up", "how long server"},
		always = {"comandos do jogo", "horas servidor reinicia", "que horas servidor"},
		asked = {"que horas"},
		weak = {"rate", "info", "save", "horario", "hora"},
		help = "the Info button on the top bar shows time, rates, frags and fatigue.",
		pm = {
			"There are no ! commands: everything is done with buttons and windows. The Info button on the top bar shows game time, hunting night, rates, frags, bounties and fatigue. Houses, Market, Store and Quest Log have their own buttons.",
			"The server save is every day at 06:00 server time; the server restarts and is back in a few minutes.",
		},
	},
	{
		keys = {"stuck", "cai num", "cai no buraco", "consigo sair", "fell in hole", "trapped", "preso", "presa", "atascado", "atascada", "atorado", "en hoyo"},
		always = {"estoy atascado", "estoy atorado"},
		weak = {"hueco"},
		help = "if you are stuck, try the rope, a shovel or logging out and in.",
		pm = {
			"Stuck in a hole? Use a rope on the rope spot to climb. Loose stones and some holes open with a shovel.",
			"If you are really stuck, log out and in, and if it still happens tell us the place on Discord: https://discord.gg/CVneyh53mZ",
		},
	},
	{
		keys = {"bug", "discord", "launcher", "lag", "lagging", "laggy", "ping", "crashing", "crashando", "consigo logar", "crashes", "login", "log in", "cannot login", "lagado", "travando", "crash", "error", "erro", "freeze", "freezing", "frozen", "travou", "travado jogo", "jogo travou", "kicked", "caiu", "server down", "servidor caiu", "disconnect", "disconnected", "desconectado", "dc", "client fechou", "jogo fechou", "fechou sozinho", "nao abre", "nao consigo entrar", "white screen", "tela branca", "tela preta", "black screen", "cierra solo", "no abre juego"},
		weak = {"report", "client", "cliente", "download", "site", "website"},
		help = "for bugs, reports and account help use our Discord (discord.gg/CVneyh53mZ) or tibia74.tech.",
		pm = {
			"Report bugs and ask the community on Discord: https://discord.gg/CVneyh53mZ",
			"Site, account, password change and launcher download: https://tibia74.tech",
		},
	},
	{
		keys = {"citizen", "cidadao", "ciudadano", "temple", "templo", "hometown", "home town", "mudo cidade", "mudar cidade", "mudar de cidade", "change city", "change town", "cidade natal", "ciudad natal", "cambiar ciudad"},
		help = "the portal at each temple makes you a citizen of that town.",
		pm = {
			"You wake up in the temple of your home town when you die. The Oracle of Rookgaard sets your first home town.",
			"To change it, step into the magic portal in or right next to the temple of the new town (it can be one floor up or down).",
		},
	},
	{
		keys = {"map mark", "marcar no minimapa", "marcar minimapa", "minimapa", "mark map", "marcar mapa", "marco mapa", "marco no mapa", "marcar no mapa", "mark on map", "minimap mark"},
		help = "right-click the minimap and choose Create mark.",
		pm = {
			"Right-click the place on the minimap and choose Create mark. Right-click a mark to delete it.",
		},
	},
	{
		keys = {"private message", "bloqueio", "bloquear", "to vip", "someone to vip", "vip add", "na minha vip", "add vip", "mensagem privada", "mensaje privado", "private chat", "uso chat", "use chat", "vip list", "na vip", "lista vip", "add friend", "adiciono amigo", "adicionar amigo", "ignore", "ignoro", "ignorar", "bloquear player", "block player", "mando pm", "send pm"},
		help = "right-click a player to send a message, add to the VIP list or ignore.",
		pm = {
			"Right-click a player, or a name in the chat, to choose Message to, Add to VIP list or Ignore (Ignore is in the chat).",
			"Ctrl+O opens the list of channels, where you can also type a name to open a private chat.",
		},
	},
	{
		keys = {"pet", "cassino", "casino", "prey", "imbuement", "charm", "familiar", "mascote"},
		help = "that is not part of this server, which follows Tibia 7.4.",
		pm = {
			"This server follows Tibia 7.4, so pets, prey, charms and imbuements do not exist here, and there is no casino run by the server.",
		},
	},
	{
		keys = {"gm", "gamemaster", "game master", "admin", "staff", "moderador", "item sumiu", "itens sumiram", "item disappeared"},
		always = {"chama gm", "chama um gm", "chamem gm"},
		help = "the staff answers on Discord (discord.gg/CVneyh53mZ).",
		pm = {
			"I cannot call the staff from here. Talk to them on Discord and say your character, the time and what happened: https://discord.gg/CVneyh53mZ",
		},
	},
	{
		keys = {"ladder", "escada", "stairs", "escalera", "desco buraco", "desco no buraco", "descer buraco", "go down", "subir andar", "bajo hoyo", "bajar hoyo", "subo escalera", "desco aqui", "como bajo"},
		help = "walk on stairs, use ladders, and dig closed holes with a shovel.",
		pm = {
			"Walk onto stairs and open holes to change floor. Ladders: right-click and Use. A closed hole (loose stones) opens with a shovel, and a rope on the rope spot takes you up.",
		},
	},
	{
		keys = {"locked door", "is locked", "door is locked", "porta ta trancada", "porta trancada", "chave", "llave", "open door", "abro porta", "abrir porta", "find key", "house key", "key for", "porta nao abre", "puerta cerrada"},
		always = {"door is locked", "porta trancada"},
		help = "a locked door opens only with the key of the same number.",
		pm = {
			"Use the key on the door: it only opens the door with the same number. Keys come from quests and NPCs. I do not know where each one is: ask in World Chat.",
		},
	},
	{
		keys = {"fishing", "pesco", "pescar", "pesca", "minhoca", "worm", "fish", "lombriz", "lombrices"},
		help = "use a fishing rod on water with fish; no worms needed.",
		pm = {
			"Use a fishing rod on water that shows fish. Worms are not needed here. Each try trains your fishing skill, but not while you stand in a protection zone.",
		},
	},
	{
		keys = {"vial", "empty flask", "empty flasks", "sell vial", "sell vials", "flask", "frasco", "vials", "empty vial", "frasco vazio", "frasco vacio", "frascos vazios", "frascos vacios", "compra frasco"},
		help = "many shops pay 5 gold for each empty vial.",
		pm = {
			"Many NPC shops, mostly the magic ones, pay 5 gold for each empty vial: say hi and then vial or deposit.",
			"To fill a vial, use it on the liquid, for example water.",
		},
	},
	{
		keys = {"mail", "parcel", "letter", "carta", "mailbox", "correio", "encomenda", "correo", "post office", "paquete"},
		help = "buy letters and parcels at the post office and drop them in a mailbox.",
		pm = {
			"Post office NPCs sell letters (8 gold) and parcels (15 gold). Write the name of the receiver in the first line and the town in the second.",
			"For a parcel, write that on the label and put the label inside the parcel. Then drop it on a mailbox: it goes to the depot of that town.",
		},
	},
	{
		keys = {"capacity", "capacidade", "cap", "capacidad"},
		help = "capacity only grows with your level.",
		pm = {
			"Capacity grows with each level: 25 for knights, 20 for paladins and 10 for the others. Sell loot or leave it in the depot to free capacity.",
		},
	},
	{
		keys = {"equipment", "melhor espada", "best sword", "melhor machado", "best axe", "melhor escudo", "best shield", "best weapon", "melhor arma", "best set", "melhor set", "best armor", "melhor armadura", "armadura", "equipamento", "equipo", "which weapon", "que arma", "qual arma"},
		help = "compare weapons and armors in the Itempedia of the Game Wiki.",
		pm = {
			"Open the Game Wiki (Wiki button next to the inventory) and use the Itempedia to compare weapons and armors, and to see who drops, buys and sells each one.",
		},
	},
	{
		keys = {"arrow", "flecha", "bolt", "spear", "bow", "arco", "crossbow", "lanca", "besta", "throwing star"},
		help = "weapon shops sell spears, arrows and bolts; spears never break here.",
		pm = {
			"Weapon and bow shops of the towns sell spears, arrows and bolts. Spears and throwing stars never break, as in 7.4: pick them up from the floor.",
			"Bows shoot arrows and crossbows shoot bolts. Paladins can also make 20 arrows with exevo con (magic level 2).",
		},
	},
	{
		keys = {"summon", "summonar", "sumonar", "invoco", "invocar", "utevo res", "summon creature", "invoco monstro"},
		help = "sorcerers and druids summon with utevo res, from magic level 16.",
		pm = {
			"Sorcerers and druids summon with utevo res \"creature name\", from magic level 16, with at most 2 summons at a time.",
		},
	},
	{
		keys = {"soul", "serve soul", "soul point", "ganho soul"},
		help = "soul points hardly matter here: almost no spell uses them.",
		pm = {
			"Almost no spell uses soul points here: only the intense and ultimate healing runes cost 1. They come back by themselves with time.",
		},
	},
}

-- The topic with the hunting guide also answers where a creature lives.
for _, topic in ipairs(HelpTutor.topics) do
	if topic.keys[1] == "hunt" then
		HelpTutor.huntTopic = topic
	end
end

HelpTutor.hint = "I answer the Help channel automatically, and you can also ask me here. Write a question with a keyword, for example: bank, task, daily, promotion, house, furniture, training, market, store, spells, rookgaard, hunt, bestiary, rarity, achievements, quest, boat, depot, food, money, light, bounty, skull, death, stuck, hotkeys, outfit, password, bug."

local accentMap = {
	-- UTF-8
	["\195\161"] = "a", ["\195\160"] = "a", ["\195\162"] = "a", ["\195\163"] = "a", ["\195\164"] = "a",
	["\195\169"] = "e", ["\195\168"] = "e", ["\195\170"] = "e", ["\195\171"] = "e",
	["\195\173"] = "i", ["\195\172"] = "i", ["\195\174"] = "i", ["\195\175"] = "i",
	["\195\179"] = "o", ["\195\178"] = "o", ["\195\180"] = "o", ["\195\181"] = "o", ["\195\182"] = "o",
	["\195\186"] = "u", ["\195\185"] = "u", ["\195\187"] = "u", ["\195\188"] = "u",
	["\195\167"] = "c", ["\195\177"] = "n",
	["\195\129"] = "a", ["\195\128"] = "a", ["\195\130"] = "a", ["\195\131"] = "a",
	["\195\137"] = "e", ["\195\138"] = "e", ["\195\141"] = "i", ["\195\147"] = "o",
	["\195\148"] = "o", ["\195\149"] = "o", ["\195\154"] = "u", ["\195\135"] = "c", ["\195\145"] = "n",
}

local latin1Map = {
	[0xE0] = "a", [0xE1] = "a", [0xE2] = "a", [0xE3] = "a", [0xE4] = "a",
	[0xE8] = "e", [0xE9] = "e", [0xEA] = "e", [0xEB] = "e",
	[0xEC] = "i", [0xED] = "i", [0xEE] = "i", [0xEF] = "i",
	[0xF2] = "o", [0xF3] = "o", [0xF4] = "o", [0xF5] = "o", [0xF6] = "o",
	[0xF9] = "u", [0xFA] = "u", [0xFB] = "u", [0xFC] = "u",
	[0xE7] = "c", [0xF1] = "n",
	[0xC0] = "a", [0xC1] = "a", [0xC2] = "a", [0xC3] = "a",
	[0xC9] = "e", [0xCA] = "e", [0xCD] = "i", [0xD3] = "o", [0xD4] = "o", [0xD5] = "o",
	[0xDA] = "u", [0xC7] = "c", [0xD1] = "n",
}

-- Lower case, accents removed, everything else that is not a letter or digit
-- becomes a space. Returns " word word ... " (padded) and the list of words.
function HelpTutor.normalize(text)
	local s = text:gsub("[\195][\128-\191]", function(seq) return accentMap[seq] or " " end)
	s = s:gsub("[\128-\255]", function(c) return latin1Map[c:byte()] or " " end)
	s = s:lower():gsub("[^%w]+", " ")
	local words = {}
	for word in s:gmatch("%S+") do
		words[#words + 1] = word
	end
	return " " .. table.concat(words, " ") .. " ", words
end

-- Words ignored when matching phrases ("sell my loot" matches "sell loot").
local stopWords = {}
for _, word in ipairs({"a", "an", "the", "my", "your", "some", "o", "os", "as", "um", "uma", "meu", "minha", "meus", "minhas", "el", "la", "los", "las", "mi", "mis"}) do
	stopWords[word] = true
end

-- Phrases are compared without those words, so the keys lose them too.
local function strip(words)
	local out = {}
	for _, word in ipairs(words) do
		if not stopWords[word] then
			out[#out + 1] = word
		end
	end
	return out
end

local function keyMatches(key, padded, words)
	if key:find(" ", 1, true) then
		return padded:find(" " .. key .. " ", 1, true) ~= nil
	end
	for _, word in ipairs(words) do
		if word == key or word == key .. "s" or word == key .. "es" then
			return true
		end
	end
	return false
end

-- Words that make a message a question or a request for help, anywhere in it.
local questionWords = {}
for word in ([[how where what when why who which whats wheres hows help need cuales cuantas
	como onde aonde qual quais quanto quantos quantas quando quem porque ajuda ajudem preciso
	donde cual cuanto cuantos cuando quien ayuda necesito
	dnd dnde qnts qnto qnt qto qts wich pq cade]]):gmatch("%S+") do
	questionWords[word] = true
end
-- Words of somebody with a problem, a wish or looking for something: those
-- messages are answered too.
local problemWords = {}
for word in ([[cant cannot dont doesnt isnt not nao lost perdi perdeu sumiu stuck preso trapped hacked want wanna
	quero queria quiero looking procuro cade tomei keeps travou travando fechou crashing crash crashando freezing bug error erro denunciado injusto
	best melhor lugar lista npc atalho price cost chance lag lagging kicked skulled botting stole roubaram hackeada hackeado
	oq esqueci horas escura dark stolen escolhi didnt precisa wont puedo denied serve]]):gmatch("%S+") do
	problemWords[word] = true
end
-- Words that make a question only at the start of the message.
local questionStarts = {}
for word in ("is are can could do does any tem existe posso pode da hay puedo como cuanto existen"):gmatch("%S+") do
	questionStarts[word] = true
end
-- First words of a trade offer ("vendo steel shield", "selling plate armor").
local tradeStarts = {}
for word in ("sell selling buy buying vendo compro troco wts wtb wtt cambio"):gmatch("%S+") do
	tradeStarts[word] = true
end

HelpTutor.tradeTopic = {
	id = "trade",
	keys = {},
	help = "offers go in the Trade channel or in the Market.",
	pm = {
		"The Help channel is for questions. Write your offer in the Trade channel (one offer every 2 minutes), or create it in the Market (button on the top bar, inside a protection zone).",
	},
}

-- Messages that use the words of a topic but are only chat between players.
local socialPhrases = {
	"comigo", "alguem quer", "cacar junto", "hunt junto", "vc entra", "voce entra", "how are you", "my place", "at work", "de novo", "later", "como vc ta", "como voce ta", "minha vida", "with me", "anyone want", "quem quer", "bora", "vamos", "me matou", "kill me", "killed me", "de rir", "what hunter", "conmigo",
}

-- A question about where or how to get something, for the names below.
local searchWords = {}
for word in ([[quanto vale worth where find found get buy sell buys sells drops drop onde aonde donde acho achar encontro encontrar tem
	compra comprar compro vende vender vendo dropa dropam cai mato pego pegar consigo consegue encuentro compran venden]]):gmatch("%S+") do
	searchWords[word] = true
end

-- Questions about a place: "where is the minotaur guard" is about the creature,
-- not about the town guards.
local placeWords = {}
for word in ("where onde aonde donde acho achar encontro encontrar encuentro"):gmatch("%S+") do
	placeWords[word] = true
end

HelpTutor.itemTopic = {
	id = "item",
	keys = {},
	help = "the Itempedia of the Game Wiki shows who drops, buys and sells each item.",
	pm = {
		"Open the Game Wiki (Wiki button next to the inventory) and search the name of the item in the Itempedia: it shows which creatures drop it and which NPCs buy or sell it.",
		"For items that no NPC sells, try the Market or the Trade channel.",
	},
}

-- Offers that do not start with "sell" or "buy".
local tradePhrases = {"alguem vende", "alguem vendendo", "alguem compra", "alguem comprando", "anyone selling", "anyone buying", "anyone sell", "someone selling", "pago", "pay well", "pago bem"}

-- Names of creatures in Portuguese and Spanish that players use.
local creatureNames = {
	dragao = true, dragoes = true, minotauro = true, ciclope = true, aranha = true, rato = true, lobo = true,
	urso = true, esqueleto = true, vampiro = true, demonio = true, amazona = true, amazonas = true, dwarves = true, rota = true, rot = true, gs = true, dl = true,
	dragones = true, minotauros = true, arana = true, rata = true, oso = true,
}

-- Looks for the name of a creature or item of the server in the words, from
-- the longest name (3 words) to the shortest. Returns "creature", "item" or nil, and how many words the name has.
local function findName(words)
	for size = 3, 1, -1 do
		for first = 1, #words - size + 1 do
			local name = table.concat(words, " ", first, first + size - 1)
			local singular = name:match("^(.-)e?s$")
			for _, try in ipairs({name, name:gsub("s$", ""), singular}) do
				if type(try) == "string" and #try > 2 and not searchWords[try] then
					if creatureNames[try] or (MonsterType and MonsterType(try)) then
						return "creature", size
					end
					local item = ItemType and ItemType(try)
					if item and item:getId() ~= 0 and item:isPickupable() then
						return "item", size
					end
				end
			end
		end
	end
	return nil
end

-- Two words that differ by one typed letter: missing, extra, wrong or swapped.
local function almostEqual(a, b)
	if a == b then
		return true
	end
	local la, lb = #a, #b
	if math.abs(la - lb) > 1 then
		return false
	end
	local i = 1
	while i <= la and i <= lb and a:byte(i) == b:byte(i) do
		i = i + 1
	end
	if la == lb then
		return a:sub(i + 1) == b:sub(i + 1) or
			(a:sub(i, i) == b:sub(i + 1, i + 1) and a:sub(i + 1, i + 1) == b:sub(i, i) and a:sub(i + 2) == b:sub(i + 2))
	elseif la > lb then
		return a:sub(i + 1) == b:sub(i)
	end
	return a:sub(i) == b:sub(i + 1)
end

-- Last try: a word of 5 letters or more with one typing mistake ("martket").
local function findTyped(words)
	for _, word in ipairs(words) do
		if #word >= 5 then
			for _, topic in ipairs(HelpTutor.topics) do
				for _, key in ipairs(topic.keys) do
					if #key >= 5 and not key:find(" ", 1, true) and almostEqual(word, key) then
						return topic
					end
				end
			end
		end
	end
	return nil
end

function HelpTutor.isQuestion(text, words)
	if text:find("?", 1, true) or (" " .. table.concat(words, " ") .. " "):find(" o que ", 1, true) or (words[1] == "que" and (words[2] == "es" or words[2] == "hay" or words[2] == "misiones" or words[2] == "hora" or words[2] == "horas" or words[2] == "dia" or words[2] == "barco" or words[2] == "monstruo" or words[2] == "bicho" or words[2] == "npc" or words[2] == "comandos")) or questionStarts[words[1]] then
		return true
	end
	if (" " .. table.concat(words, " ")):find(" por que ", 1, true) then
		return true
	end
	for _, word in ipairs(words) do
		if questionWords[word] then
			return true
		end
	end
	return false
end

function HelpTutor.isProblem(words)
	for _, word in ipairs(words) do
		if problemWords[word] then
			return true
		end
	end
	return false
end

local topicsWithAlways = {}
for _, topic in ipairs(HelpTutor.topics) do
	if topic.always then
		topicsWithAlways[#topicsWithAlways + 1] = topic
	end
end
local townWords = {thais = true, carlin = true, venore = true, edron = true, kazordoon = true, darashia = true, ankrahmun = true, abdendriel = true}

-- Staff and human tutors also answer players in Help, so their messages reach
-- the tutor only when they clearly ask something: a question mark, a question
-- word at the start (after a greeting) or a single word ("bank").
local greetings = {oi = true, ola = true, hi = true, hello = true, hey = true, hola = true}
function HelpTutor.isStaffQuestion(text)
	local _, words = HelpTutor.normalize(text)
	if #words > 1 and greetings[words[1]] then
		table.remove(words, 1)
	end
	local first = words[1]
	if not first then
		return false
	end
	return #words == 1 or text:find("?", 1, true) ~= nil or questionWords[first] == true or questionStarts[first] == true
		or ((first == "que" or first == "o") and HelpTutor.isQuestion(text, words))
end

-- Best topic for a message, or nil; the second value tells if it is a question.
-- In private every message is a question to the tutor.
function HelpTutor.findTopic(text, private)
	local _, all = HelpTutor.normalize(text)
	local words = strip(all)
	if #words == 0 then
		return nil, false
	end
	local padded = " " .. table.concat(words, " ") .. " "
	local question = private or HelpTutor.isQuestion(text, all)
	-- "s> magic sword", "b> uh", "wts boots", "vendo steel shield".
	local offer = text:find("^%s*[sbtSBT]%s*>") or (not question and #all > 1 and tradeStarts[all[1]])
	if not private and not offer and #all > 2 then
		for _, phrase in ipairs(tradePhrases) do
			offer = offer or padded:find(" " .. phrase .. " ", 1, true) == 1
		end
	end
	if offer then
		return HelpTutor.tradeTopic, false
	end
	if not private then
		for _, phrase in ipairs(socialPhrases) do
			if padded:find(" " .. phrase .. " ", 1, true) then
				return nil, false
			end
		end
	end
	local always = false
	for _, topic in ipairs(topicsWithAlways) do
		for _, phrase in ipairs(topic.always) do
			always = always or keyMatches(phrase, padded, words)
		end
	end
	-- "depot de venore": a topic and a town.
	local town = #words <= 3 and townWords[words[#words]] == true
	-- A longer sentence that asks nothing is only chat, whatever words it has.
	if not question and not always and not town and #words > 2 and not HelpTutor.isProblem(all) then
		return nil, false
	end
	-- A single word ("boat", "light") is a request for that topic.
	local useWeak = question or #words == 1
	local best, bestScore = nil, 0
	for _, topic in ipairs(HelpTutor.topics) do
		local score = 0
		for _, key in ipairs(topic.keys) do
			if keyMatches(key, padded, words) then
				-- A phrase says more than a word.
				score = score + (key:find(" ", 1, true) and 4 or 3)
			end
		end
		for _, phrase in ipairs(topic.always or {}) do
			if keyMatches(phrase, padded, words) then
				score = score + 4
			end
		end
		if useWeak and topic.asked then
			for _, key in ipairs(topic.asked) do
				if keyMatches(key, padded, words) then
					score = score + 2
				end
			end
		end
		if useWeak and topic.weak then
			for _, key in ipairs(topic.weak) do
				if keyMatches(key, padded, words) then
					score = score + 1
				end
			end
		end
		if score > bestScore then
			best, bestScore = topic, score
		end
	end
	if question then
		local place = false
		for _, word in ipairs(all) do
			place = place or placeWords[word] == true
		end
		if place then
			local kind, size = findName(words)
			if kind == "creature" and size > 1 then
				return HelpTutor.huntTopic, true
			end
		end
	end
	if question and bestScore < 3 then
		-- Nothing sure: a creature or item by its name, then a typing mistake.
		local searching = false
		for _, word in ipairs(all) do
			searching = searching or searchWords[word] == true
		end
		local kind = searching and findName(words)
		if kind == "creature" then
			return HelpTutor.huntTopic, true
		elseif kind == "item" then
			return HelpTutor.itemTopic, true
		end
		best = best or findTyped(words)
	end
	return best, question
end

-- "Thanks" and the like: no hint for those in Help, only a short reply when said in private.
local thanksWords = {}
for _, word in ipairs({"thanks", "thank", "thx", "ty", "tks", "obrigado", "obrigada", "obg", "vlw", "valeu", "gracias", "grato"}) do
	thanksWords[word] = true
end

function HelpTutor.isThanks(text)
	local _, words = HelpTutor.normalize(text)
	for _, word in ipairs(words) do
		if thanksWords[word] then
			return true
		end
	end
	return false
end

-- Short texts of the tutor itself, by language.
HelpTutor.texts = {
	en = {
		details = "Details sent in private.",
		same = "same answer as above.",
		welcome = "You are welcome! Good hunting.",
		sent = "Message sent to %s.",
		cooldown = "You can write in the Help channel again in %d s.",
		wait = "%s answers again in %d s.",
		hint = HelpTutor.hint,
	},
	pt = {
		details = "Detalhes enviados no privado.",
		same = "mesma resposta de cima.",
		welcome = "De nada! Boa caçada.",
		sent = "Mensagem enviada para %s.",
		cooldown = "Você pode escrever no canal Help de novo em %d s.",
		wait = "%s responde de novo em %d s.",
		hint = "Eu respondo o canal Help automaticamente, e você também pode me perguntar por aqui. Escreva uma pergunta com uma palavra-chave, por exemplo: banco, task, selo, promotion, casa, móveis, treino, market, store, magia, rookgaard, hunt, bestiary, raridade, conquista, quest, barco, depot, comida, dinheiro, tocha, bounty, skull, morte, preso, hotkey, outfit, senha, correio, bug.",
	},
	es = {
		details = "Detalles enviados en privado.",
		same = "misma respuesta de arriba.",
		welcome = "¡De nada! Buena caza.",
		sent = "Mensaje enviado a %s.",
		cooldown = "Puedes escribir en el canal Help de nuevo en %d s.",
		wait = "%s responde de nuevo en %d s.",
		hint = "Respondo el canal Help automáticamente, y también puedes preguntarme por aquí. Escribe una pregunta con una palabra clave, por ejemplo: banco, task, daily, promotion, casa, muebles, entrenar, market, store, hechizo, rookgaard, hunt, bestiary, rareza, logro, quest, barco, depot, comida, dinero, antorcha, bounty, skull, muerte, atascado, hotkey, outfit, contraseña, correo, bug.",
	},
}

dofile('data/custom/helptutor/translations.lua')

-- The client shows Latin-1, and the texts are saved in UTF-8.
local function toLatin1(text)
	return (text:gsub("([\194\195])([\128-\191])", function(lead, byte)
		return string.char(byte:byte() + (lead == "\195" and 64 or 0))
	end))
end

for _, texts in pairs(HelpTutor.texts) do
	for name, text in pairs(texts) do
		texts[name] = toLatin1(text)
	end
end
for lang, topics in pairs(HelpTutor.translations) do
	for _, translation in pairs(topics) do
		translation.help = toLatin1(translation.help)
		for i, line in ipairs(translation.pm) do
			translation.pm[i] = toLatin1(line)
		end
	end
	for _, topic in ipairs(HelpTutor.topics) do
		if not topics[topic.keys[1]] then
			print("[Warning - HelpTutor] No " .. lang .. " text for the topic " .. topic.keys[1])
		end
	end
end

-- Common words that tell the language of a message (no accents). Words that
-- exist in two of them are in both lists; words of the game are in none.
local languageWords = {en = {}, pt = {}, es = {}}
for lang, list in pairs({
	en = [[the is are am i im my you your he it its this that there here how what where when why who which whats wheres hows can cant cannot
		could do does doesnt dont did didnt have has had get got to of in on at for from with and or not will would should need want any some
		many much more best good find buy sell make use open work works working leave go start long last player people please help if be was
		been after before all one two lost killed kill house boat food money furniture light dark rope shovel door key fish weapon armor
		friend change delete name password account play game level way place someone anyone invite take give put stuck night time hungry
		share spells bot allowed still new know yet tell me because about out into daily reward chest travel promotion premium bank hello hi guys thanks fun so see tomorrow forgot
		teaches teach should me going lunch dinner soon by]],
	pt = [[o os um uma uns umas meu minha meus minhas seu sua voce vc vcs eu ele ela nos eles isso esse essa este esta isto aqui ali la como
		onde aonde quando quanto quanta quantos quantas qual quais quem que oq porque pq pra pro pras para por com sem em na nas no nos ao aos do dos da
		das de e ou mas nao sim ja ainda tem tenho temos ta to tava estou sou sao foi ser estar fica ficam faco faz fazer posso pode podem quero
		queria preciso precisa consigo consegue vou vai ir chego chega pego pegar acho achar encontro compro comprar vendo vende vender uso usar
		abro abre abrir jogo jogar jogador jogadores servidor cidade casa dinheiro comida magia magias senha conta bicho monstro
		barco morrer morri morro perdi perco perder ganho ganhar subo subir treino treinar cacar caca upar melhor lugar mais menos muito muita mt mto
		tudo algum alguem agora hoje depois antes novo nova dia dias hora horas semana vale pena quebra funciona preso buraco escada porta
		chave tocha escuro selo bau missao conquista troco trocar mudo mudar apagar crio criar entro entrar saio sair
		proibido pagar gratis loja moveis movel cama aluguel guarda guardas fome travando ajuda qnt qnts qto tbm vcs cade dnd movimento
		carta correio pesco pescar minhoca roupa noite fadiga raridade bichos amigo amigos denunciar vazia vazio armadura arma banco templo regra demais caverna
		galera partiu boa bom boas cara obrigado obrigada valeu blz mano pessoal mesa cadeira baixa aumenta kkk kkkk alguma nenhum nenhuma]],
	es = [[el los las un una unos unas mi mis tu tus usted yo ellos eso ese esa este esta esto aqui alli como donde adonde cuando cuanto cuanta
		cuantos cuantas cual cuales quien que porque para por con sin en al del de y o pero no si ya todavia hay tengo tiene tienes tienen
		estoy esta soy es son fue ser estar hago hace hacer puedo puede pueden quiero necesito necesita voy va ir llego llega tomo conseguir
		consigo encuentro encontrar compro comprar vendo vende vender uso usar abro abre abrir juego jugar jugador jugadores servidor ciudad
		casa dinero comida hechizo hechizos magia contrasena cuenta bicho monstruo barco morir muero muere perdi pierdo perder gano ganar subo subir
		entreno entrenar cazar caza mejor lugar mas menos mucho mucha muy todo algun alguien ahora hoy despues antes nuevo nueva dia dias hora
		horas semana funciona atascado hoyo escalera puerta llave antorcha oscuro sello cofre mision logro cambio cambiar borrar creo crear
		entro entrar salgo salir prohibido pagar gratis tienda muebles mueble alquiler guardia guardias hambre ayuda donde personaje
		carta correo pesco pescar lombriz ropa noche fatiga rareza amigo amigos denunciar vacio vacia armadura arma banco templo regla nivel se le lo pongo veo regenero ahi cerrada puerta
		la puedes cuesta hacen dan sirve rompe rompen abierto hola jajaja bueno buenos buenas gracias promocion misiones
		objeto objetos cueva olvide palas pala otra otro cuentas venden mataron llegar]],
}) do
	for word in list:gmatch("%S+") do
		languageWords[lang][word] = true
	end
end

-- Language of a message: "en", "pt" or "es", and if it was clear. Equal counts
-- of Portuguese and Spanish are Portuguese; with no known word, English.
function HelpTutor.detectLanguage(text)
	local _, words = HelpTutor.normalize(text)
	local score = {en = 0, pt = 0, es = 0}
	for _, word in ipairs(words) do
		for lang, list in pairs(languageWords) do
			if list[word] then
				score[lang] = score[lang] + 1
			end
		end
	end
	-- Letters of one language only: a/o with tilde, c cedilla, e circumflex; n with
	-- tilde and the inverted marks. Both in UTF-8 and in Latin-1.
	local plain = toLatin1(text)
	if plain:find("[\227\245\231\234\195\213\199\202]") then
		score.pt = score.pt + 2
	end
	if plain:find("[\241\209\191\161]") then
		score.es = score.es + 2
	end
	if score.pt == 0 and score.es == 0 and score.en == 0 then
		return "en", false
	end
	if score.en > score.pt and score.en > score.es then
		-- "boat" or "house" alone is used by everybody: not a clear sign.
		return "en", #words > 1
	elseif score.es > score.pt then
		return "es", true
	elseif score.pt > 0 then
		return "pt", true
	end
	return "en", true
end

-- Last language each player used, by guid: a message like "task?" has none.
HelpTutor.lastLanguage = HelpTutor.lastLanguage or {}

function HelpTutor.languageOf(player, text)
	local lang, clear = HelpTutor.detectLanguage(text)
	local guid = player:getGuid()
	if clear then
		HelpTutor.lastLanguage[guid] = lang
		return lang
	end
	return HelpTutor.lastLanguage[guid] or lang
end

-- The answer of a topic in a language (English when there is no translation).
function HelpTutor.localize(topic, lang)
	local topics = HelpTutor.translations[lang]
	return topics and topics[topic.id or topic.keys[1]] or topic
end

-- Private message from the tutor (the engine only sends private messages from
-- real players, so the packet is built here with the same layout).
function HelpTutor.sendPrivate(player, text)
	local msg = NetworkMessage()
	msg:addByte(0xAA)
	msg:addU32(0)
	msg:addString(HELP_TUTOR_NAME)
	msg:addByte(HELP_TUTOR_PRIVATE_TYPE)
	msg:addString(text)
	msg:sendToPlayer(player)
end

-- Line of the tutor in the Help channel, for everyone with the channel open.
function HelpTutor.sendToChannel(text)
	for cid in pairs(HelpTutor.members) do
		local member = Player(cid)
		if member then
			member:sendChannelMessage(HELP_TUTOR_NAME, text, TALKTYPE_CHANNEL_O, HELP_TUTOR_CHANNEL)
		else
			HelpTutor.members[cid] = nil
		end
	end
end

function HelpTutor.onJoin(player)
	HelpTutor.members[player:getId()] = true
end

function HelpTutor.onLeave(player)
	HelpTutor.members[player:getId()] = nil
end

-- The engine runs the channel script before checking that the speaker has the
-- channel open, so a message sent without it must not get an answer.
function HelpTutor.isMember(player)
	return HelpTutor.members[player:getId()] == true
end

-- Seconds the player still has to wait before writing in Help again (0 = free).
function HelpTutor.cooldownLeft(player)
	if player:getAccountType() >= ACCOUNT_TYPE_TUTOR then
		return 0
	end
	local last = HelpTutor.lastSpeak[player:getGuid()]
	if not last then
		return 0
	end
	local left = last + HELP_CHANNEL_COOLDOWN - os.time()
	return left > 0 and left or 0
end

function HelpTutor.markSpoke(player)
	if player:getAccountType() < ACCOUNT_TYPE_TUTOR then
		HelpTutor.lastSpeak[player:getGuid()] = os.time()
	end
end

local function answer(cid, text)
	local player = Player(cid)
	if not player then
		return
	end
	local topic, question = HelpTutor.findTopic(text)
	local lang = HelpTutor.languageOf(player, text)
	local texts = HelpTutor.texts[lang]
	if not topic then
		if not question or HelpTutor.isThanks(text) then
			return
		end
		local guid = player:getGuid()
		local now = os.time()
		local last = HelpTutor.lastHint[guid]
		if not last or now - last >= HELP_TUTOR_HINT_INTERVAL then
			HelpTutor.lastHint[guid] = now
			HelpTutor.sendPrivate(player, texts.hint)
		end
		return
	end
	-- A topic answered a moment ago gets a shorter line that only the player who
	-- asked sees, so the channel does not fill up when many players ask the same
	-- thing at once; the player is always answered in both places.
	local now = os.time()
	local reply = HelpTutor.localize(topic, lang)
	local last = HelpTutor.lastTopic[reply.help]
	if last and now - last < HELP_TUTOR_REPEAT_INTERVAL then
		player:sendChannelMessage(HELP_TUTOR_NAME, player:getName() .. ", " .. texts.same .. " " .. texts.details, TALKTYPE_CHANNEL_O, HELP_TUTOR_CHANNEL)
	else
		HelpTutor.lastTopic[reply.help] = now
		HelpTutor.sendToChannel(player:getName() .. ", " .. reply.help .. " " .. texts.details)
	end
	for _, line in ipairs(reply.pm) do
		HelpTutor.sendPrivate(player, line)
	end
end

-- Private messages to the tutor (src/game.cpp calls onPrivateToNonPlayer when
-- the receiver is not a player). Same answers, only in private: one question
-- every 10 seconds per character.
function HelpTutor.onPrivate(player, text)
	local lang = HelpTutor.languageOf(player, text)
	local texts = HelpTutor.texts[lang]
	local guid = player:getGuid()
	local now = os.time()
	local last = HelpTutor.lastPrivate[guid]
	if last and now - last < HELP_TUTOR_PRIVATE_COOLDOWN then
		local wait = last + HELP_TUTOR_PRIVATE_COOLDOWN - now
		player:sendTextMessage(MESSAGE_STATUS_SMALL, string.format(texts.wait, HELP_TUTOR_NAME, wait))
		return
	end
	HelpTutor.lastPrivate[guid] = now
	player:sendTextMessage(MESSAGE_STATUS_SMALL, string.format(texts.sent, HELP_TUTOR_NAME))
	local cid = player:getId()
	addEvent(function()
		local target = Player(cid)
		if not target then
			return
		end
		local topic = HelpTutor.findTopic(text, true)
		if not topic then
			HelpTutor.sendPrivate(target, HelpTutor.isThanks(text) and texts.welcome or texts.hint)
			return
		end
		for _, line in ipairs(HelpTutor.localize(topic, lang).pm) do
			HelpTutor.sendPrivate(target, line)
		end
	end, HELP_TUTOR_REPLY_DELAY)
end

function onPrivateToNonPlayer(player, receiver, text)
	if receiver:lower() ~= HELP_TUTOR_NAME:lower() then
		return false
	end
	HelpTutor.onPrivate(player, text)
	return true
end

-- Called by the Help channel after a player's message is accepted.
function HelpTutor.onPlayerMessage(player, text)
	if player:getAccountType() >= ACCOUNT_TYPE_TUTOR and not HelpTutor.isStaffQuestion(text) then
		return
	end
	addEvent(answer, HELP_TUTOR_REPLY_DELAY, player:getId(), text)
end
