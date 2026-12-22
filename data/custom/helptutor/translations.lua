-- Answers of the Help tutor in Portuguese (pt) and Spanish (es), by the first key of
-- the topic in lib.lua. Saved in UTF-8; lib.lua converts them to the Latin-1 of the
-- client. Names of buttons, windows and items stay as the client shows them.
-- When a topic changes in lib.lua, change it here too.

HelpTutor.translations = {
	pt = {
		["rename"] = {
			help = "deslogue e use o botão Rename ou Delete na lista de personagens.",
			pm = {
				"Deslogue, escolha o personagem na lista de personagens e use os botões ao lado de Enter Game: Rename (o pergaminho) ou Delete (a caveira).",
				"O Rename pede o nome novo: 3 a 25 letras sem acento, sem título de staff nem nome de criatura. A primeira troca de cada conta é grátis; cada uma depois gasta um Name Change Scroll (10 premium points em Utilities, na Store), que o próprio personagem guarda na backpack ou no depot.",
				"O Delete pede que você digite o nome do personagem para confirmar. Ele some com os itens e o gold. Dono de casa, líder de guild e quem tem oferta aberta no Market não podem ser apagados.",
			},
		},
		["who are you"] = {
			help = "eu sou o tutor automático deste canal, não uma pessoa.",
			pm = {
				"Sou o tutor automático do canal Help. Procuro palavras conhecidas na sua pergunta e respondo com o que sei; tutores humanos e a staff também leem o canal.",
			},
		},
		["promotion"] = {
			help = "um rei promove você a partir do level 20 por 10.000 gold.",
			pm = {
				"A promotion pede level 20 e 10.000 gold com você. Diga hi e depois promotion para King Tibianus (Thais), Queen Eloise (Carlin), Emperor Kruzak (Kazordoon) ou Ishebad (Ankrahmun).",
				"Com a promotion você também perde menos ao morrer.",
			},
		},
		["botting"] = {
			help = "bot é proibido e cada jogador pode ter apenas uma conta.",
			pm = {
				"Bots e qualquer programa que joga por você são proibidos. O servidor vigia o jogo automático e avisa a staff.",
				"Cada jogador pode ter apenas uma conta, com um personagem online por vez. Para denunciar um jogador, use o Discord: https://discord.gg/CVneyh53mZ",
			},
		},
		["password"] = {
			help = "conta e personagens ficam em tibia74.tech, em My account.",
			pm = {
				"Em https://tibia74.tech, em My account, você troca a senha e cria personagens (até 8 por conta).",
				"Ainda não há recuperação de senha por e-mail, nem opção de mudar o sexo do personagem. Se perdeu a conta ou ela foi roubada, fale com a staff no Discord: https://discord.gg/CVneyh53mZ. Nunca conte sua senha a ninguém.",
			},
		},
		["hotkey"] = {
			help = "aperte Ctrl+K para configurar suas hotkeys.",
			pm = {
				"Aperte Ctrl+K (ou o botão Hotkeys na barra de cima), escolha uma tecla e o texto ou magia que ela vai falar.",
				"Como no 7.4, runas e fluids não são usados em jogadores ou criaturas por hotkey: use o mouse.",
			},
		},
		["outfit"] = {
			help = "clique com o botão direito no seu personagem e escolha Set Outfit.",
			pm = {
				"Clique com o botão direito no seu próprio personagem e escolha Set Outfit para mudar roupa e cores. Todos os outfits são grátis. Não há addons nem mounts, como no 7.4.",
			},
		},
		["guild"] = {
			help = "clique no ícone de escudo (Guilds) para procurar guilds, pedir vaga ou fundar a sua.",
			pm = {
				"Clique no ícone de escudo (Guilds) na barra de ícones. Em Find guilds você procura as guilds e pede vaga nas que estão recrutando.",
				"Para fundar a sua é preciso level 20 e 10.000 gold carregados, dentro de uma protection zone: aperte Found a new guild nessa janela.",
			},
		},
		["raid"] = {
			help = "há raids durante a semana, sem horário divulgado.",
			pm = {
				"As raids acontecem em vários dias da semana e a maioria é anunciada para todos no jogo. Não há horário divulgado: fique de olho nas mensagens da tela.",
			},
		},
		["how many online"] = {
			help = "o número de jogadores online não aparece no jogo.",
			pm = {
				"O número de jogadores online não aparece no jogo. O World Chat e o Discord são os melhores lugares para achar companhia: https://discord.gg/CVneyh53mZ",
			},
		},
		["mobile"] = {
			help = "aqui é Tibia 7.4, jogado com o cliente para Windows de tibia74.tech.",
			pm = {
				"Este servidor segue o Tibia 7.4. O cliente oficial é para Windows; baixe o launcher em https://tibia74.tech e ele mantém o jogo atualizado.",
				"As novidades do servidor saem no site e no Discord: https://discord.gg/CVneyh53mZ",
			},
		},
		["death"] = {
			help = "morrer custa 10% da sua experiência e skills; promotion e blessings diminuem isso.",
			pm = {
				"Você acorda no templo da sua cidade natal. A morte tira 10% da experiência e das skills, 3% a menos com promotion e 1% a menos por blessing.",
				"Sem um amulet of loss sua backpack sempre cai, e cada outro item também pode cair. O amuleto salva todos os seus itens uma vez (ele quebra), menos com red skull.",
				"São cinco blessings, vendidas por NPCs em cinco lugares sagrados. Norf, no templo da flor branca (whiteflower temple), explica todas.",
			},
		},
		["bank"] = {
			help = "não existe banco, como no 7.4: você paga com o dinheiro que carrega.",
			pm = {
				"Não existe banco, como no Tibia 7.4. Pague com as moedas da sua backpack.",
				"O gold do Market, das tasks ou de bounties que não couber nas suas bolsas vai para o depot da sua cidade natal. Os NPCs ainda trocam gold, platinum e crystal coins para você.",
			},
		},
		["task"] = {
			help = "use o task board de qualquer depot para pegar uma task de caça.",
			pm = {
				"Todo depot tem um task board (em Ab'Dendriel é uma placa). Fique a até 3 sqm e use: ele sorteia 3 tasks de caça para a sua faixa de level.",
				"Uma task por vez, até 3 tasks pagas por dia (o dia vira no server save). O prêmio é gold nas suas bolsas e experiência, e a terceira task do dia também dá um anel ou amuleto.",
				"Monstro atingido por um guarda da cidade não conta.",
			},
		},
		["daily"] = {
			help = "o reward board, ao lado do task board, dá 3 selos por dia.",
			pm = {
				"O reward board fica ao lado do task board em todo depot. Cada dia tem 3 selos: bronze por visitar o quadro, prata por ganhar experiência caçando e ouro por terminar uma task.",
				"Pegue cada selo no quadro. 7 dias com os 3 selos abrem o baú semanal. Cada selo paga uma vez por dia por conexão.",
			},
		},
		["bounty"] = {
			help = "a aba Bounty Hunter do task board mostra os assassinos procurados.",
			pm = {
				"Cada morte injustificada põe a cabeça do assassino a prêmio: 100 gold por level dele, tirados do dinheiro que ele carrega.",
				"Mate um procurado para receber o prêmio inteiro (vai para sua backpack ou para o depot). A aba Bounty Hunter do task board mostra os 9 maiores prêmios. Morte feita da mesma conexão do procurado não paga nada.",
			},
		},
		["skull"] = {
			help = "o mundo é PvP; seus frags e o tempo de skull aparecem na janela Info.",
			pm = {
				"Este mundo é PvP, com as white e red skulls clássicas. Mortes injustificadas dão white skull por 15 minutos e contam como frags: 3 em um dia, 5 em uma semana ou 10 em um mês dão red skull por 30 dias.",
				"6 em um dia, 10 em uma semana ou 20 em um mês levam a banimento. A janela Info (botão Info na barra de cima) mostra seus frags, e cada morte injustificada põe sua cabeça a prêmio.",
				"Depois de atacar um jogador você não pode deslogar nem entrar em protection zone por um tempo. Deixe o mouse sobre o sinal de batalha para ver os segundos que faltam.",
			},
		},
		["furniture"] = {
			help = "as lojas de móveis vendem kits que só abrem dentro da sua casa.",
			pm = {
				"As lojas vendem os móveis como kits leves. O kit só vira móvel dentro de uma casa sua ou dividida com você: solte no chão, ou use de dentro da bolsa para montar no sqm à sua frente.",
				"Botão direito > Wrap guarda o móvel de novo. Quando a casa muda de dono, os móveis de kit vão para o depot do dono.",
			},
		},
		["house"] = {
			help = "clique com o botão direito na porta da casa e escolha Buy house.",
			pm = {
				"Fique a até 5 sqm da porta, clique nela com o botão direito e escolha Buy house. O preço é 400 gold por sqm, pago com o dinheiro que você carrega, e inclui a primeira semana.",
				"Depois o aluguel semanal sai do depot da cidade da casa. Uma casa por personagem. O botão Houses na barra de cima mostra todas as casas com preço, aluguel e dono.",
				"Dentro da casa, diga aleta sio para editar os convidados, aleta som para os subowners e alana sio \"nome\" para expulsar alguém. Para devolver a casa, clique com o botão direito na porta e escolha Leave house.",
			},
		},
		["train"] = {
			help = "use um straw mat em um campo de treino e deslogue para treinar offline.",
			pm = {
				"Treino offline: use um straw mat (Tournament Camp ao norte de Thais, ou o campo de treino perto do depot ou do templo de cada cidade), escolha uma skill e deslogue ali.",
				"Ele gasta sua reserva de descanso, que enche enquanto você joga (1 hora a cada 2 horas online, até 12). Os dummies do camp só medem seu dano.",
			},
		},
		["market"] = {
			help = "o Market abre dentro de protection zone, com ofertas em gold ou Antigas Coins.",
			pm = {
				"O Market (botão na barra de cima) só abre dentro de protection zone. Crie ofertas de compra ou venda em Gold ou Antigas Coins; a oferta reserva os itens ou as moedas.",
				"Vendas e cancelamentos viram entregas que você recolhe na janela do Market; gold e itens vão para o depot da sua cidade. Itens raros ou refinados não podem ser vendidos lá.",
			},
		},
		["store"] = {
			help = "a Store vende utilidades, backpacks e itens de casa por pontos, nada que dê vantagem.",
			pm = {
				"A Store abre dentro de protection zone e vende só utilidades, backpacks coloridas, brinquedos e itens de casa por premium points.",
				"Usar uma Antigas Coin soma 1 ponto. O site não vende nada: procure Antigas Coins de outros jogadores no Market.",
			},
		},
		["premium"] = {
			help = "aqui a premium é grátis para todas as contas.",
			pm = {
				"A premium é grátis para todas as contas, então todas as áreas, magias e casas premium estão liberadas para você.",
			},
		},
		["rookgaard"] = {
			help = "chegue ao level 8 e fale com o Oracle para sair de Rookgaard.",
			pm = {
				"No level 8, vá até o Oracle, no topo da academia de Rookgaard, e diga hi. Escolha sua vocação (knight, paladin, sorcerer ou druid) e sua nova cidade natal.",
			},
		},
		["spell"] = {
			help = "as magias são aprendidas com os NPCs da sua vocação e pedem magic level.",
			pm = {
				"As magias são compradas dos professores da sua vocação nas cidades. Aqui o requisito da magia é o seu MAGIC level, o número que o NPC diz, não o level do personagem.",
				"As runas são feitas de blank runes com a magia da runa. Suba o magic level gastando mana, ou treine offline em um straw mat.",
				"As lojas de magia das cidades vendem blank runes e mana fluids.",
			},
		},
		["fatigue"] = {
			help = "a noite de caça dá +25% de experiência das 19:00 às 05:00 na hora do jogo.",
			pm = {
				"Das 19:00 às 05:00 na hora do jogo, os monstros dão 25% a mais de experiência (noite de caça).",
				"Matar a mesma criatura sem parar causa fadiga: -1% de experiência a cada 20 mortes, até -40%, recuperando 100 mortes por hora. Troque de hunt de vez em quando. A janela Info mostra os dois.",
			},
		},
		["hunt"] = {
			help = "o Hunting Guide, na Game Wiki, lista hunts para o seu level.",
			pm = {
				"Abra a Game Wiki (botão Wiki ao lado do inventário) na aba Hunting Guide: ela lista hunts por level, com monstros, loot e onde ficam.",
				"A aba Bestiary também mostra onde a criatura vive depois que você mata 100 dela.",
				"A noite de caça (19:00 às 05:00 na hora do jogo) dá +25% de experiência, e trocar de hunt evita fadiga. As tasks do depot também dão experiência extra.",
			},
		},
		["rarity"] = {
			help = "equipamento dropado pode vir uncommon, rare, epic, legendary ou mythic.",
			pm = {
				"Cerca de 1 em cada 10 equipamentos dropados vem com raridade e pequenos bônus (vida, mana, resistência, skill, ataque, defesa ou velocidade). A cor da aura atrás do slot mostra o nível.",
				"O canal Loot colore os nomes pela raridade. Itens raros não podem ir para o Market.",
			},
		},
		["bestiary"] = {
			help = "a Game Wiki (botão Wiki ao lado do inventário) tem o Bestiary e a Itempedia.",
			pm = {
				"A Game Wiki tem o Bestiary, a Itempedia, o Hunting Guide e Houses. Criaturas que você nunca matou aparecem como sombras; a página delas abre com 1, 100, 500 e 1.000 mortes.",
				"Uma criatura completa dá +0,2% de experiência para sempre. A Itempedia mostra quem dropa um item e quais NPCs compram ou vendem.",
			},
		},
		["achievement"] = {
			help = "as conquistas ficam no Trophy Hall e dão troféus, móveis ou experiência para a conta.",
			pm = {
				"As conquistas aparecem no Trophy Hall, com três salas. Cada uma é completada uma vez por conta e dá um troféu, um kit de móvel ou +0,1% de experiência para a conta toda.",
				"Marcas de level e skill também contam. Mortes ou vendas entre personagens da mesma conexão não contam.",
			},
		},
		["exploration"] = {
			help = "cada região esconde um baú de exploração, que muda de lugar quando o servidor inicia.",
			pm = {
				"Cada região (Thais, Carlin, Kazordoon, Ab'Dendriel, Edron, Darashia, Venore, Ankrahmun e Rookgaard) esconde um baú em um canto quieto, em um lugar novo cada vez que o servidor inicia.",
				"Ao abrir, você escolhe gold, mais mana ou mais vida, uma vez por personagem.",
			},
		},
		["quest"] = {
			help = "o Quest Log (Ctrl+J) acompanha o que você já descobriu.",
			pm = {
				"Abra o Quest Log com Ctrl+J. Ele lista as quests e etapas que você já encontrou. Fale com os NPCs: muitos dão dicas de quests por conta própria.",
			},
		},
		["boat"] = {
			help = "os capitães dos portos levam de uma cidade a outra; eles estão marcados no minimapa.",
			pm = {
				"Fale com um capitão no porto: diga hi e depois o nome da cidade. Se ele não for para lá, diga passage para ver as cidades que ele atende. Barcos, tapetes, lojas e depots estão marcados no minimapa.",
				"Como no 7.4, Port Hope não existe: a colônia só foi fundada em uma versão posterior.",
			},
		},
		["depot"] = {
			help = "toda cidade tem um depot, marcado no minimapa.",
			pm = {
				"Toda cidade tem um depot, marcado no minimapa. Gold e itens que não cabem nas suas bolsas, entregas do Market e recompensas vão para o depot da sua cidade natal.",
			},
		},
		["guard"] = {
			help = "os guardas atacam monstros puxados para a cidade; esses não dão loot.",
			pm = {
				"Os guardas atacam monstros que entram na cidade, então puxar monstros para lá não funciona. Monstro atingido por guarda não dá loot e não conta para task, Bestiary ou conquista.",
			},
		},
		["food"] = {
			help = "coma para regenerar; a janela Skills mostra quanto tempo de comida resta.",
			pm = {
				"Você só regenera vida e mana alimentado. Coma (ham, meat, fish, mushrooms...) e veja a linha Food na janela Skills.",
				"O selo de bronze do reward board dá brown mushrooms.",
			},
		},
		["money"] = {
			help = "venda loot para NPCs e faça as tasks do depot para ganhar gold.",
			pm = {
				"Ganhe gold vendendo loot para NPCs (a Itempedia da Game Wiki mostra quem compra cada item) e fazendo as tasks do depot. Os NPCs trocam gold, platinum e crystal coins.",
				"Carregue seu dinheiro: não existe banco.",
			},
		},
		["rope"] = {
			help = "as ferramentas são vendidas nas general stores e na Store.",
			pm = {
				"Rope, shovel, pick, machete e scythe são vendidas pelos NPCs das general stores das cidades (marcadas no minimapa) e em Utilities, na Store.",
			},
		},
		["dark"] = {
			help = "a luz é sempre a do próprio jogo: leve tochas ou use uma magia de luz.",
			pm = {
				"A luz é sempre a do próprio jogo, como no 7.4, então as cavernas são escuras. Leve tochas (aqui duram o dobro) ou use uma magia de luz. As luzes das cidades ficam acesas do anoitecer ao amanhecer.",
			},
		},
		["shared exp"] = {
			help = "clique com o botão direito em um jogador para convidar; party não divide experiência, como no 7.4.",
			pm = {
				"Para fazer uma party, clique com o botão direito em um jogador e escolha Invite to Party. Como no 7.4, não há experiência dividida. A party serve para convidar, liderar e receber os avisos de loot no canal Loot.",
			},
		},
		["rates"] = {
			help = "o botão Info na barra de cima mostra hora, rates, frags e fadiga.",
			pm = {
				"Não há comandos com !: tudo é feito por botões e janelas. O botão Info na barra de cima mostra hora do jogo, noite de caça, rates, frags, bounties e fadiga. Houses, Market, Store e Quest Log têm seus próprios botões.",
				"O server save é todo dia às 06:00 na hora do servidor; ele reinicia e volta em poucos minutos.",
			},
		},
		["stuck"] = {
			help = "se ficou preso, tente a rope, uma shovel ou deslogar e logar de novo.",
			pm = {
				"Preso em um buraco? Use uma rope no ponto de corda para subir. Pedras soltas e alguns buracos abrem com uma shovel.",
				"Se ficou preso mesmo, deslogue e logue de novo; se continuar, conte o lugar no Discord: https://discord.gg/CVneyh53mZ",
			},
		},
		["bug"] = {
			help = "para bugs, denúncias e ajuda com a conta, use nosso Discord (discord.gg/CVneyh53mZ) ou tibia74.tech.",
			pm = {
				"Relate bugs e fale com a comunidade no Discord: https://discord.gg/CVneyh53mZ",
				"Site, conta, troca de senha e download do launcher: https://tibia74.tech",
			},
		},
		["citizen"] = {
			help = "o portal de cada templo torna você cidadão daquela cidade.",
			pm = {
				"Ao morrer, você acorda no templo da sua cidade natal. O Oracle de Rookgaard define a primeira.",
				"Para mudar, entre no portal mágico que fica no templo da nova cidade ou bem ao lado dele (pode ser um andar acima ou abaixo).",
			},
		},
		["map mark"] = {
			help = "clique com o botão direito no minimapa e escolha Create mark.",
			pm = {
				"Clique com o botão direito no lugar do minimapa e escolha Create mark. Clique com o botão direito em uma marca para apagá-la.",
			},
		},
		["private message"] = {
			help = "clique com o botão direito em um jogador para mandar mensagem, pôr na VIP list ou ignorar.",
			pm = {
				"Clique com o botão direito em um jogador, ou em um nome no chat, e escolha Message to, Add to VIP list ou Ignore (Ignore fica no chat).",
				"Ctrl+O abre a lista de canais, onde você também pode digitar um nome para abrir um chat privado.",
			},
		},
		["pet"] = {
			help = "isso não faz parte deste servidor, que segue o Tibia 7.4.",
			pm = {
				"Este servidor segue o Tibia 7.4, então pets, prey, charms e imbuements não existem aqui, e não há cassino do servidor.",
			},
		},
		["gm"] = {
			help = "a staff atende no Discord (discord.gg/CVneyh53mZ).",
			pm = {
				"Eu não consigo chamar a staff por aqui. Fale com ela no Discord e diga seu personagem, o horário e o que aconteceu: https://discord.gg/CVneyh53mZ",
			},
		},
		["ladder"] = {
			help = "ande sobre as escadas, use as de mão e abra buracos fechados com uma shovel.",
			pm = {
				"Ande sobre escadas e buracos abertos para mudar de andar. Escada de mão: botão direito e Use. Buraco fechado (pedras soltas) abre com uma shovel, e uma rope no ponto de corda leva você para cima.",
			},
		},
		["locked door"] = {
			help = "uma porta trancada só abre com a chave do mesmo número.",
			pm = {
				"Use a chave na porta: ela só abre a porta com o mesmo número. As chaves vêm de quests e NPCs. Eu não sei onde fica cada uma: pergunte no World Chat.",
			},
		},
		["fishing"] = {
			help = "use uma fishing rod na água com peixes; não precisa de minhoca.",
			pm = {
				"Use uma fishing rod na água que mostra peixes. Aqui não precisa de minhoca. Cada tentativa treina sua skill de fishing, mas não dentro de protection zone.",
			},
		},
		["vial"] = {
			help = "muitas lojas pagam 5 gold por vial vazio.",
			pm = {
				"Muitas lojas de NPCs, principalmente as de magia, pagam 5 gold por vial vazio: diga hi e depois vial ou deposit.",
				"Para encher um vial, use-o no líquido, por exemplo água.",
			},
		},
		["mail"] = {
			help = "compre cartas e parcels no correio e solte em uma mailbox.",
			pm = {
				"Os NPCs do correio vendem letters (8 gold) e parcels (15 gold). Escreva o nome de quem recebe na primeira linha e a cidade na segunda.",
				"No parcel, escreva isso no label e coloque o label dentro dele. Depois solte em uma mailbox: ele vai para o depot daquela cidade.",
			},
		},
		["capacity"] = {
			help = "a capacidade só aumenta com o level.",
			pm = {
				"A capacidade aumenta a cada level: 25 para knights, 20 para paladins e 10 para os outros. Venda o loot ou deixe no depot para liberar espaço.",
			},
		},
		["equipment"] = {
			help = "compare armas e armaduras na Itempedia da Game Wiki.",
			pm = {
				"Abra a Game Wiki (botão Wiki ao lado do inventário) e use a Itempedia para comparar armas e armaduras e ver quem dropa, compra e vende cada uma.",
			},
		},
		["arrow"] = {
			help = "as lojas de armas vendem spears, arrows e bolts; spears nunca quebram aqui.",
			pm = {
				"As lojas de armas e arcos das cidades vendem spears, arrows e bolts. Spears e throwing stars nunca quebram, como no 7.4: pegue do chão.",
				"Bows usam arrows e crossbows usam bolts. Paladins também podem fazer 20 arrows com exevo con (magic level 2).",
			},
		},
		["summon"] = {
			help = "sorcerers e druids invocam com utevo res, a partir do magic level 16.",
			pm = {
				"Sorcerers e druids invocam com utevo res \"nome da criatura\", a partir do magic level 16, com no máximo 2 summons por vez.",
			},
		},
		["soul"] = {
			help = "soul points quase não importam aqui: quase nenhuma magia usa.",
			pm = {
				"Quase nenhuma magia usa soul points aqui: só as runas intense healing e ultimate healing custam 1. Eles voltam sozinhos com o tempo.",
			},
		},
		["trade"] = {
			help = "ofertas vão no canal Trade ou no Market.",
			pm = {
				"O canal Help é para perguntas. Escreva sua oferta no canal Trade (uma a cada 2 minutos), ou crie no Market (botão na barra de cima, dentro de protection zone).",
			},
		},
		["item"] = {
			help = "a Itempedia da Game Wiki mostra quem dropa, compra e vende cada item.",
			pm = {
				"Abra a Game Wiki (botão Wiki ao lado do inventário) e procure o nome do item na Itempedia: ela mostra quais criaturas dropam e quais NPCs compram ou vendem.",
				"Para itens que nenhum NPC vende, tente o Market ou o canal Trade.",
			},
		},
	},
	es = {
		["rename"] = {
			help = "desconéctate y usa el botón Rename o Delete en la lista de personajes.",
			pm = {
				"Desconéctate, elige el personaje en la lista de personajes y usa los botones junto a Enter Game: Rename (el pergamino) o Delete (la calavera).",
				"Rename pide el nombre nuevo: 3 a 25 letras sin acento, sin títulos de staff ni nombres de criaturas. El primer cambio de cada cuenta es gratis; cada uno después gasta un Name Change Scroll (10 premium points en Utilities, en la Store), que ese personaje guarda en su backpack o depot.",
				"Delete pide escribir el nombre del personaje para confirmar. Desaparece con sus objetos y su gold. Los dueños de casa, los líderes de guild y quienes tienen ofertas abiertas en el Market no se pueden borrar.",
			},
		},
		["who are you"] = {
			help = "soy el tutor automático de este canal, no una persona.",
			pm = {
				"Soy el tutor automático del canal Help. Busco palabras conocidas en tu pregunta y respondo con lo que sé; los tutores humanos y el staff también leen el canal.",
			},
		},
		["promotion"] = {
			help = "un rey te promueve desde el level 20 por 10.000 gold.",
			pm = {
				"La promotion pide level 20 y 10.000 gold contigo. Di hi y luego promotion a King Tibianus (Thais), Queen Eloise (Carlin), Emperor Kruzak (Kazordoon) o Ishebad (Ankrahmun).",
				"Con la promotion también pierdes menos al morir.",
			},
		},
		["botting"] = {
			help = "los bots están prohibidos y cada jugador puede tener solo una cuenta.",
			pm = {
				"Los bots y cualquier programa que juegue por ti están prohibidos. El servidor vigila el juego automático y avisa al staff.",
				"Cada jugador puede tener solo una cuenta, con un personaje online a la vez. Para denunciar a un jugador, usa el Discord: https://discord.gg/CVneyh53mZ",
			},
		},
		["password"] = {
			help = "la cuenta y los personajes están en tibia74.tech, en My account.",
			pm = {
				"En https://tibia74.tech, en My account, puedes cambiar la contraseña y crear personajes (hasta 8 por cuenta).",
				"Todavía no hay recuperación de contraseña por e-mail, ni opción de cambiar el sexo del personaje. Si perdiste la cuenta o te la robaron, habla con el staff en Discord: https://discord.gg/CVneyh53mZ. Nunca des tu contraseña a nadie.",
			},
		},
		["hotkey"] = {
			help = "pulsa Ctrl+K para configurar tus hotkeys.",
			pm = {
				"Pulsa Ctrl+K (o el botón Hotkeys de la barra superior), elige una tecla y el texto o hechizo que dirá.",
				"Como en 7.4, las runas y los fluids no se usan sobre jugadores o criaturas con hotkey: usa el ratón.",
			},
		},
		["outfit"] = {
			help = "haz clic derecho en tu personaje y elige Set Outfit.",
			pm = {
				"Haz clic derecho en tu propio personaje y elige Set Outfit para cambiar ropa y colores. Todos los outfits son gratis. No hay addons ni mounts, como en 7.4.",
			},
		},
		["guild"] = {
			help = "haz clic en el icono de escudo (Guilds) para buscar guilds, pedir un lugar o fundar la tuya.",
			pm = {
				"Haz clic en el icono de escudo (Guilds) en la barra de iconos. En Find guilds buscas las guilds y pides un lugar en las que están reclutando.",
				"Para fundar la tuya necesitas level 20 y 10.000 gold encima, dentro de una protection zone: pulsa Found a new guild en esa ventana.",
			},
		},
		["raid"] = {
			help = "hay raids durante la semana, sin horario publicado.",
			pm = {
				"Las raids ocurren en varios días de la semana y la mayoría se anuncia a todos en el juego. No hay horario publicado: atento a los mensajes de la pantalla.",
			},
		},
		["how many online"] = {
			help = "el número de jugadores online no se muestra en el juego.",
			pm = {
				"El número de jugadores online no se muestra en el juego. El World Chat y el Discord son los mejores lugares para encontrar compañía: https://discord.gg/CVneyh53mZ",
			},
		},
		["mobile"] = {
			help = "esto es Tibia 7.4, jugado con el cliente para Windows de tibia74.tech.",
			pm = {
				"Este servidor sigue el Tibia 7.4. El cliente oficial es para Windows; descarga el launcher en https://tibia74.tech y mantiene el juego actualizado.",
				"Las novedades del servidor salen en el sitio y en Discord: https://discord.gg/CVneyh53mZ",
			},
		},
		["death"] = {
			help = "morir cuesta 10% de tu experiencia y skills; la promotion y las blessings lo reducen.",
			pm = {
				"Despiertas en el templo de tu ciudad natal. La muerte quita 10% de la experiencia y de las skills, 3% menos con promotion y 1% menos por blessing.",
				"Sin un amulet of loss tu backpack siempre cae, y cada otro objeto también puede caer. El amuleto salva todos tus objetos una vez (se rompe), excepto con red skull.",
				"Hay cinco blessings, vendidas por NPCs en cinco lugares sagrados. Norf, en el templo de la flor blanca (whiteflower temple), las explica todas.",
			},
		},
		["bank"] = {
			help = "no hay banco, como en 7.4: pagas con el dinero que llevas.",
			pm = {
				"No hay banco, como en Tibia 7.4. Paga con las monedas de tu backpack.",
				"El gold del Market, de las tasks o de bounties que no quepa en tus bolsas va al depot de tu ciudad natal. Los NPCs aún cambian gold, platinum y crystal coins.",
			},
		},
		["task"] = {
			help = "usa el task board de cualquier depot para tomar una task de caza.",
			pm = {
				"Cada depot tiene un task board (en Ab'Dendriel es un letrero). Ponte a 3 sqm o menos y úsalo: sortea 3 tasks de caza para tu rango de level.",
				"Una task a la vez, hasta 3 tasks pagadas por día (el día cambia en el server save). El premio es gold en tus bolsas y experiencia, y la tercera task del día añade un anillo o amuleto.",
				"Un monstruo golpeado por un guardia de la ciudad no cuenta.",
			},
		},
		["daily"] = {
			help = "el reward board, junto al task board, da 3 sellos por día.",
			pm = {
				"El reward board está junto al task board en cada depot. Cada día tiene 3 sellos: bronce por visitar el tablero, plata por ganar experiencia cazando y oro por terminar una task.",
				"Reclama cada sello en el tablero. 7 días con los 3 sellos abren el cofre semanal. Cada sello paga una vez al día por conexión.",
			},
		},
		["bounty"] = {
			help = "la pestaña Bounty Hunter del task board muestra a los asesinos buscados.",
			pm = {
				"Cada muerte injustificada pone precio a la cabeza del asesino: 100 gold por cada level suyo, tomados del dinero que lleva.",
				"Mata a un buscado para cobrar toda la recompensa (va a tu backpack o al depot). La pestaña Bounty Hunter del task board muestra las 9 mayores. Una muerte desde la misma conexión del buscado no paga nada.",
			},
		},
		["skull"] = {
			help = "el mundo es PvP; tus frags y el tiempo de skull salen en la ventana Info.",
			pm = {
				"Este mundo es PvP, con las white y red skulls clásicas. Las muertes injustificadas dan white skull por 15 minutos y cuentan como frags: 3 en un día, 5 en una semana o 10 en un mes dan red skull por 30 días.",
				"6 en un día, 10 en una semana o 20 en un mes llevan a un baneo. La ventana Info (botón Info de la barra superior) muestra tus frags, y cada muerte injustificada pone precio a tu cabeza.",
				"Después de atacar a un jugador no puedes desconectarte ni entrar en protection zone por un rato. Deja el ratón sobre la señal de batalla para ver los segundos que faltan.",
			},
		},
		["furniture"] = {
			help = "las tiendas de muebles venden kits que solo se abren dentro de tu casa.",
			pm = {
				"Las tiendas venden los muebles como kits ligeros. El kit solo se vuelve mueble dentro de una casa tuya o compartida contigo: suéltalo en el suelo, o úsalo desde la bolsa para montarlo en el sqm de enfrente.",
				"Clic derecho > Wrap lo guarda de nuevo. Cuando la casa cambia de dueño, los muebles de kit van al depot del dueño.",
			},
		},
		["house"] = {
			help = "haz clic derecho en la puerta de la casa y elige Buy house.",
			pm = {
				"Ponte a 5 sqm o menos de la puerta, haz clic derecho en ella y elige Buy house. El precio es 400 gold por sqm, pagado con el dinero que llevas, e incluye la primera semana.",
				"Luego el alquiler semanal sale del depot de la ciudad de la casa. Una casa por personaje. El botón Houses de la barra superior muestra todas las casas con precio, alquiler y dueño.",
				"Dentro de la casa, di aleta sio para editar los invitados, aleta som para los subowners y alana sio \"nombre\" para echar a alguien. Para dejarla, haz clic derecho en la puerta y elige Leave house.",
			},
		},
		["train"] = {
			help = "usa un straw mat en un campo de entrenamiento y desconéctate para entrenar offline.",
			pm = {
				"Entrenamiento offline: usa un straw mat (Tournament Camp al norte de Thais, o el campo de entrenamiento cerca del depot o del templo de cada ciudad), elige una skill y desconéctate ahí.",
				"Gasta tu reserva de descanso, que se llena mientras juegas (1 hora por cada 2 horas online, hasta 12). Los dummies del camp solo miden tu daño.",
			},
		},
		["market"] = {
			help = "el Market abre dentro de protection zone, con ofertas en gold o Antigas Coins.",
			pm = {
				"El Market (botón de la barra superior) solo abre dentro de protection zone. Crea ofertas de compra o venta en Gold o Antigas Coins; la oferta reserva los objetos o las monedas.",
				"Las ventas y cancelaciones son entregas que recoges en la ventana del Market; el gold y los objetos van al depot de tu ciudad. Los objetos raros o refinados no se pueden vender ahí.",
			},
		},
		["store"] = {
			help = "la Store vende utilidades, backpacks y objetos de casa por puntos, nada que dé ventaja.",
			pm = {
				"La Store abre dentro de protection zone y vende solo utilidades, backpacks de colores, juguetes y objetos de casa por premium points.",
				"Usar una Antigas Coin suma 1 punto. El sitio no vende nada: busca Antigas Coins de otros jugadores en el Market.",
			},
		},
		["premium"] = {
			help = "aquí la premium es gratis para todas las cuentas.",
			pm = {
				"La premium es gratis para todas las cuentas, así que todas las zonas, hechizos y casas premium están abiertos para ti.",
			},
		},
		["rookgaard"] = {
			help = "llega al level 8 y habla con el Oracle para salir de Rookgaard.",
			pm = {
				"En el level 8, ve al Oracle, en lo alto de la academia de Rookgaard, y di hi. Elige tu vocación (knight, paladin, sorcerer o druid) y tu nueva ciudad natal.",
			},
		},
		["spell"] = {
			help = "los hechizos se aprenden con los NPCs de tu vocación y piden magic level.",
			pm = {
				"Los hechizos se compran a los maestros de tu vocación en las ciudades. Aquí el requisito del hechizo es tu MAGIC level, el número que dice el NPC, no el level del personaje.",
				"Las runas se hacen con blank runes y el hechizo de la runa. Sube el magic level gastando mana, o entrénalo offline en un straw mat.",
				"Las tiendas de magia de las ciudades venden blank runes y mana fluids.",
			},
		},
		["fatigue"] = {
			help = "la noche de caza da +25% de experiencia de 19:00 a 05:00, hora del juego.",
			pm = {
				"De 19:00 a 05:00, hora del juego, los monstruos dan 25% más de experiencia (noche de caza).",
				"Matar la misma criatura sin parar causa fatiga: -1% de experiencia cada 20 muertes, hasta -40%, recuperando 100 muertes por hora. Cambia de hunt de vez en cuando. La ventana Info muestra las dos cosas.",
			},
		},
		["hunt"] = {
			help = "el Hunting Guide, en la Game Wiki, lista hunts para tu level.",
			pm = {
				"Abre la Game Wiki (botón Wiki junto al inventario) en la pestaña Hunting Guide: lista hunts por level, con monstruos, loot y dónde están.",
				"La pestaña Bestiary también muestra dónde vive una criatura cuando ya mataste 100.",
				"La noche de caza (19:00 a 05:00, hora del juego) da +25% de experiencia, y cambiar de hunt evita la fatiga. Las tasks del depot también dan experiencia extra.",
			},
		},
		["rarity"] = {
			help = "el equipo que cae puede ser uncommon, rare, epic, legendary o mythic.",
			pm = {
				"Cerca de 1 de cada 10 equipos que caen trae rareza con pequeños bonus (vida, mana, resistencia, skill, ataque, defensa o velocidad). El color del aura detrás del slot muestra el nivel.",
				"El canal Loot colorea los nombres por rareza. Los objetos raros no pueden ir al Market.",
			},
		},
		["bestiary"] = {
			help = "la Game Wiki (botón Wiki junto al inventario) tiene el Bestiary y la Itempedia.",
			pm = {
				"La Game Wiki tiene el Bestiary, la Itempedia, el Hunting Guide y Houses. Las criaturas que nunca mataste salen como sombras; su página se abre con 1, 100, 500 y 1.000 muertes.",
				"Una criatura completa da +0,2% de experiencia para siempre. La Itempedia muestra quién suelta un objeto y qué NPCs lo compran o venden.",
			},
		},
		["achievement"] = {
			help = "los logros están en el Trophy Hall y dan trofeos, muebles o experiencia para la cuenta.",
			pm = {
				"Los logros aparecen en el Trophy Hall, con tres salas. Cada uno se completa una vez por cuenta y da un trofeo, un kit de mueble o +0,1% de experiencia para toda la cuenta.",
				"Las marcas de level y skill también cuentan. Las muertes o ventas entre personajes de la misma conexión no cuentan.",
			},
		},
		["exploration"] = {
			help = "cada región esconde un cofre de exploración, que cambia de lugar cuando el servidor inicia.",
			pm = {
				"Cada región (Thais, Carlin, Kazordoon, Ab'Dendriel, Edron, Darashia, Venore, Ankrahmun y Rookgaard) esconde un cofre en un rincón tranquilo, en un lugar nuevo cada vez que el servidor inicia.",
				"Al abrirlo eliges gold, más mana o más vida, una vez por personaje.",
			},
		},
		["quest"] = {
			help = "el Quest Log (Ctrl+J) sigue lo que ya descubriste.",
			pm = {
				"Abre el Quest Log con Ctrl+J. Lista las quests y los pasos que ya encontraste. Habla con los NPCs: muchos dan pistas de quests por su cuenta.",
			},
		},
		["boat"] = {
			help = "los capitanes de los puertos llevan de una ciudad a otra; están marcados en el minimapa.",
			pm = {
				"Habla con un capitán en el puerto: di hi y luego el nombre de la ciudad. Si no va allí, di passage para ver las ciudades que atiende. Barcos, alfombras, tiendas y depots están marcados en el minimapa.",
				"Como en 7.4, Port Hope no existe: la colonia solo se fundó en una versión posterior.",
			},
		},
		["depot"] = {
			help = "cada ciudad tiene un depot, marcado en el minimapa.",
			pm = {
				"Cada ciudad tiene un depot, marcado en el minimapa. El gold y los objetos que no caben en tus bolsas, las entregas del Market y las recompensas van al depot de tu ciudad natal.",
			},
		},
		["guard"] = {
			help = "los guardias atacan a los monstruos llevados a la ciudad; esos no dan loot.",
			pm = {
				"Los guardias atacan a los monstruos que entran en la ciudad, así que llevarlos allí no funciona. Un monstruo golpeado por un guardia no da loot y no cuenta para task, Bestiary ni logro.",
			},
		},
		["food"] = {
			help = "come para regenerar; la ventana Skills muestra el tiempo de comida que queda.",
			pm = {
				"Solo regeneras vida y mana si has comido. Come (ham, meat, fish, mushrooms...) y mira la línea Food en la ventana Skills.",
				"El sello de bronce del reward board da brown mushrooms.",
			},
		},
		["money"] = {
			help = "vende loot a los NPCs y haz las tasks del depot para ganar gold.",
			pm = {
				"Gana gold vendiendo loot a los NPCs (la Itempedia de la Game Wiki muestra quién compra cada objeto) y con las tasks del depot. Los NPCs cambian gold, platinum y crystal coins.",
				"Lleva tu dinero contigo: no hay banco.",
			},
		},
		["rope"] = {
			help = "las herramientas se venden en las general stores y en la Store.",
			pm = {
				"Rope, shovel, pick, machete y scythe se venden con los NPCs de las general stores de las ciudades (marcadas en el minimapa) y en Utilities, en la Store.",
			},
		},
		["dark"] = {
			help = "la luz es siempre la del propio juego: lleva antorchas o usa un hechizo de luz.",
			pm = {
				"La luz es siempre la del propio juego, como en 7.4, así que las cuevas son oscuras. Lleva antorchas (aquí duran el doble) o usa un hechizo de luz. Las luces de las ciudades quedan encendidas del anochecer al amanecer.",
			},
		},
		["shared exp"] = {
			help = "haz clic derecho en un jugador para invitarlo; la party no comparte experiencia, como en 7.4.",
			pm = {
				"Para hacer una party, haz clic derecho en un jugador y elige Invite to Party. Como en 7.4, no hay experiencia compartida. La party sirve para invitar, liderar y recibir los avisos de loot en el canal Loot.",
			},
		},
		["rates"] = {
			help = "el botón Info de la barra superior muestra hora, rates, frags y fatiga.",
			pm = {
				"No hay comandos con !: todo se hace con botones y ventanas. El botón Info de la barra superior muestra hora del juego, noche de caza, rates, frags, bounties y fatiga. Houses, Market, Store y Quest Log tienen sus propios botones.",
				"El server save es todos los días a las 06:00, hora del servidor; se reinicia y vuelve en pocos minutos.",
			},
		},
		["stuck"] = {
			help = "si estás atascado, prueba la rope, una shovel o desconectarte y volver a entrar.",
			pm = {
				"¿Atascado en un hoyo? Usa una rope en el punto de cuerda para subir. Las piedras sueltas y algunos hoyos se abren con una shovel.",
				"Si de verdad estás atascado, desconéctate y vuelve a entrar; si sigue igual, cuenta el lugar en Discord: https://discord.gg/CVneyh53mZ",
			},
		},
		["bug"] = {
			help = "para bugs, denuncias y ayuda con la cuenta, usa nuestro Discord (discord.gg/CVneyh53mZ) o tibia74.tech.",
			pm = {
				"Reporta bugs y habla con la comunidad en Discord: https://discord.gg/CVneyh53mZ",
				"Sitio, cuenta, cambio de contraseña y descarga del launcher: https://tibia74.tech",
			},
		},
		["citizen"] = {
			help = "el portal de cada templo te hace ciudadano de esa ciudad.",
			pm = {
				"Al morir, despiertas en el templo de tu ciudad natal. El Oracle de Rookgaard define la primera.",
				"Para cambiarla, entra en el portal mágico que está en el templo de la nueva ciudad o justo al lado (puede ser un piso arriba o abajo).",
			},
		},
		["map mark"] = {
			help = "haz clic derecho en el minimapa y elige Create mark.",
			pm = {
				"Haz clic derecho en el lugar del minimapa y elige Create mark. Haz clic derecho en una marca para borrarla.",
			},
		},
		["private message"] = {
			help = "haz clic derecho en un jugador para enviar un mensaje, ponerlo en la VIP list o ignorarlo.",
			pm = {
				"Haz clic derecho en un jugador, o en un nombre del chat, y elige Message to, Add to VIP list o Ignore (Ignore está en el chat).",
				"Ctrl+O abre la lista de canales, donde también puedes escribir un nombre para abrir un chat privado.",
			},
		},
		["pet"] = {
			help = "eso no forma parte de este servidor, que sigue el Tibia 7.4.",
			pm = {
				"Este servidor sigue el Tibia 7.4, así que pets, prey, charms e imbuements no existen aquí, y no hay casino del servidor.",
			},
		},
		["gm"] = {
			help = "el staff atiende en Discord (discord.gg/CVneyh53mZ).",
			pm = {
				"No puedo llamar al staff desde aquí. Habla con ellos en Discord y di tu personaje, la hora y qué pasó: https://discord.gg/CVneyh53mZ",
			},
		},
		["ladder"] = {
			help = "camina sobre las escaleras, usa las de mano y abre hoyos cerrados con una shovel.",
			pm = {
				"Camina sobre escaleras y hoyos abiertos para cambiar de piso. Escalera de mano: clic derecho y Use. Un hoyo cerrado (piedras sueltas) se abre con una shovel, y una rope en el punto de cuerda te sube.",
			},
		},
		["locked door"] = {
			help = "una puerta cerrada con llave solo abre con la llave del mismo número.",
			pm = {
				"Usa la llave en la puerta: solo abre la puerta con el mismo número. Las llaves vienen de quests y NPCs. No sé dónde está cada una: pregunta en World Chat.",
			},
		},
		["fishing"] = {
			help = "usa una fishing rod en agua con peces; no hacen falta lombrices.",
			pm = {
				"Usa una fishing rod en el agua que muestra peces. Aquí no hacen falta lombrices. Cada intento entrena tu skill de fishing, pero no dentro de protection zone.",
			},
		},
		["vial"] = {
			help = "muchas tiendas pagan 5 gold por vial vacío.",
			pm = {
				"Muchas tiendas de NPCs, sobre todo las de magia, pagan 5 gold por vial vacío: di hi y luego vial o deposit.",
				"Para llenar un vial, úsalo en el líquido, por ejemplo agua.",
			},
		},
		["mail"] = {
			help = "compra cartas y parcels en el correo y suéltalos en un mailbox.",
			pm = {
				"Los NPCs del correo venden letters (8 gold) y parcels (15 gold). Escribe el nombre de quien recibe en la primera línea y la ciudad en la segunda.",
				"En el parcel, escribe eso en el label y pon el label dentro. Luego suéltalo en un mailbox: va al depot de esa ciudad.",
			},
		},
		["capacity"] = {
			help = "la capacidad solo sube con el level.",
			pm = {
				"La capacidad sube con cada level: 25 para knights, 20 para paladins y 10 para los demás. Vende el loot o déjalo en el depot para liberar espacio.",
			},
		},
		["equipment"] = {
			help = "compara armas y armaduras en la Itempedia de la Game Wiki.",
			pm = {
				"Abre la Game Wiki (botón Wiki junto al inventario) y usa la Itempedia para comparar armas y armaduras y ver quién suelta, compra y vende cada una.",
			},
		},
		["arrow"] = {
			help = "las tiendas de armas venden spears, arrows y bolts; las spears nunca se rompen aquí.",
			pm = {
				"Las tiendas de armas y arcos de las ciudades venden spears, arrows y bolts. Las spears y throwing stars nunca se rompen, como en 7.4: recógelas del suelo.",
				"Los bows usan arrows y los crossbows usan bolts. Los paladins también pueden hacer 20 arrows con exevo con (magic level 2).",
			},
		},
		["summon"] = {
			help = "sorcerers y druids invocan con utevo res, desde magic level 16.",
			pm = {
				"Sorcerers y druids invocan con utevo res \"nombre de la criatura\", desde magic level 16, con 2 summons como máximo a la vez.",
			},
		},
		["soul"] = {
			help = "los soul points casi no importan aquí: casi ningún hechizo los usa.",
			pm = {
				"Casi ningún hechizo usa soul points aquí: solo las runas intense healing y ultimate healing cuestan 1. Vuelven solos con el tiempo.",
			},
		},
		["trade"] = {
			help = "las ofertas van en el canal Trade o en el Market.",
			pm = {
				"El canal Help es para preguntas. Escribe tu oferta en el canal Trade (una cada 2 minutos), o créala en el Market (botón de la barra superior, dentro de protection zone).",
			},
		},
		["item"] = {
			help = "la Itempedia de la Game Wiki muestra quién suelta, compra y vende cada objeto.",
			pm = {
				"Abre la Game Wiki (botón Wiki junto al inventario) y busca el nombre del objeto en la Itempedia: muestra qué criaturas lo sueltan y qué NPCs lo compran o venden.",
				"Para objetos que ningún NPC vende, prueba el Market o el canal Trade.",
			},
		},
	},
}
