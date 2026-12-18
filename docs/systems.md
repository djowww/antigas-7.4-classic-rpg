# Sistemas do Antigas

Este guia apresenta o comportamento dos sistemas customizados do Antigas - 7.4 classic rpg. As interfaces dependem dos módulos correspondentes do cliente oficial e das extensões de comunicação do servidor.

## Onde fica cada sistema

Cada sistema próprio fica numa pasta `data/custom/<sistema>/`: `lib.lua` guarda as regras e é carregado por [`data/custom/init.lua`](../data/custom/init.lua); `creature.lua`, `action.lua`, `globalevent.lua` e `talkaction.lua` são os scripts que os XML do servidor registram. As pastas do TFS (`data/actions`, `data/creaturescripts`, `data/globalevents`...) guardam só os scripts do 7.4. Quando o sistema tem janela no cliente, servidor e cliente conversam por um opcode estendido próprio.

| Sistema | Servidor | Cliente (`client/modules/`) | Opcode |
| --- | --- | --- | --- |
| Market | `market/` | `game_market_antigas` | 202 |
| Store | `store/` | `game_shop` | 201 |
| Achievements (Trophy Hall) | `achievements/` (`deeds.lua`: salas II e III) | `game_achievements` | 126 |
| Bestiary e Game Wiki | `bestiary/` | `game_wiki` | 124 |
| Diário de quests | `questlog/` | `game_questlog` | 125 |
| Raridade | `rarity/` e [`src/groundrarity.cpp`](../src/groundrarity.cpp) | `game_inventory`, `game_rarityvisuals` e `game_groundrarity` | 127 e 129 |
| Canal Loot | `loot/` e [`src/loot.cpp`](../src/loot.cpp) | `game_loot` | 128 |
| Loja dos NPCs no balcão | [`src/npctrade.cpp`](../src/npctrade.cpp) | `game_npcshop` | 130 |
| Comida e regeneração na janela Skills | `regenstatus/` | `game_skills` | 131 |
| Baús de exploração | `exploration/` | `game_exploration` | 132 |
| Comandos de GM (`!commands`, `/ghost`) | `gmtools/` | `game_gmcommands` e `game_walking` | 134 e 133 |
| Detecção de bots | `botdetector/` | `game_humancheck` e `game_botinspect` | 138 e 135 |
| Guardian (sessão do launcher) | `guardian/` | `game_guardian` | 136 |
| Casas | `houses/` | `game_houses` | 137 |
| Janela Info | `infopanel/` | `game_info` | 139 |
| Mural de tasks e Bounty Hunter | `taskboard/` e `bounty/` | `game_taskboard` | 140 |
| Tournament Camp e áreas de treino das cidades | `camp/` | `game_camptraining` | 141 |
| Recompensas diárias | `dailyrewards/` | `game_dailyrewards` | 142 |
| Móveis em pacote | `furniture/` | `game_furniture` | 143 |
| Analisadores de loot, experiência e suprimentos | [`data/lib/core/analyzersLib.lua`](../data/lib/core/analyzersLib.lua) | `game_analyzers` e `game_lootstatistics`, do cliente base (fora deste repositório) | 120 a 123 |

Sistemas só do servidor, sem janela própria:

- `economy/`: compras e troca de moedas gravam item e banco juntos, à prova de crash.
- `globalboost/`: `/globalboost` (GOD) aumenta experiência, skill ou magia por algumas horas.
- `onlinebonus/`: +0,2% de experiência e skill por hora online sem parar, até 5%.
- `huntrules/`: noite de caça (+25% de experiência das 19:00 às 05:00 do jogo) e cansaço por criatura.
- `cityguards/`: os guardas atacam monstros dentro das cidades.
- `citylights/`: as luzes das cidades acendem ao anoitecer e não apagam até o amanhecer.
- `books/`: conta os livros lidos para o achievement Bookworm.
- `maptiles/`: teleportes e marcas de storage dos tiles do mapa, pelo movement id.
- `server/`: save automático a cada 5 minutos e conexão do banco mantida viva.

## Market

O Market permite criar ofertas de compra e venda em **Gold** ou **Antigas Coins**. Uma oferta reserva os itens ou a moeda necessários e pode ser negociada parcialmente. Cancelamentos e negociações geram entregas pendentes, recolhidas pelo personagem na interface do Market.

O histórico registra compras, vendas e cancelamentos junto às operações do sistema. A coleta parcial preserva o saldo pendente; a coleta completa registra a entrega como recolhida. Não há banco, como no 7.4: as ofertas são pagas com as moedas carregadas na mochila, e Gold (em crystal, platinum e gold coins), itens e Antigas Coins são entregues ao depot da cidade do personagem. O Market só responde dentro de protection zone.

O catálogo oferece filtro de itens próprios e os melhores preços das ofertas ativas por moeda. Esses valores representam as ofertas disponíveis, sem misturar Gold e Antigas Coins nem garantir que uma negociação será concluída naquele preço.

As ofertas representam tipo e quantidade de item. Equipamentos raros ou refinados são recusados, pois carregam atributos individuais que esse formato não preserva. Containers, fluid containers, portas, fields, splashes e itens com action id ou unique id também são recusados, porque não podem ser recriados só a partir do id e da quantidade. Wands e rods de combate são bloqueadas para novas ofertas; a fishing rod permanece disponível.

Cada personagem tem no máximo 15 ofertas ativas, e uma oferta reserva no máximo 100.000.000 de Gold ou 10.000 Antigas Coins. Quem tem Rookgaard como cidade (sem depot) fica com as entregas reservadas até chegar ao continente.

O cliente usa o módulo próprio [`game_market_antigas`](../client/modules/game_market_antigas/) (opcode 202); o `game_market` do OTClient usa o protocolo do Market oficial, que este servidor não tem. As moedas são o gold coin (3031, trocado em platinum 3035 e crystal 3043) e a Antigas Coin (5130). As tabelas `market_offers`, `market_claims`, `market_requests` e `market_history` estão em [`local/schema.sql`](../local/schema.sql).

Referências: [`market.lua`](../data/custom/market/creature.lua) e [`economy.lua`](../data/custom/economy/lib.lua).

## Achievements

As conquistas acompanham objetivos do personagem e guardam progresso e recompensas em storages persistentes. O servidor calcula os contadores, os marcos e os prêmios; o cliente exibe o progresso e solicita o resgate.

O painel destaca metas próximas e recompensas pendentes. Ao atingir uma meta, o direito ao prêmio fica registrado antes da tentativa de entrega. Se faltar capacidade ou espaço, a recompensa permanece pendente para resgate posterior. Repetir o pedido não entrega novamente um prêmio já recebido.

Referências: [`antigasAchievements.lua`](../data/custom/achievements/lib.lua) e [`achievements.lua`](../data/custom/achievements/creature.lua).

## Bestiary

O Bestiary mantém contadores de abates por monstro e personagem. Os dados são persistidos no servidor e enviados ao cliente para apresentação do catálogo e do progresso. Monstros invocados por jogadores não contam para esse progresso.

Cada Bestiary concluído concede um bônus permanente de **0,2% de experiência**. O servidor controla os contadores e o total de conclusões.

No cliente, o Bestiary é uma aba da **Game Wiki** (botão Wiki do inventário), ao lado da Itempedia e do Hunting Guide. Os dados dessas abas são gerados dos arquivos do servidor por um script do mantenedor (fora do repositório): locais vêm de `spawns.xml`, loot dos monstros, atributos de `items.otb`/`items.xml` e compra e venda dos NPCs. Eles são refeitos depois de mudanças em spawns, monstros, itens ou NPCs.

Referências: [`antigasBestiary.lua`](../data/custom/bestiary/lib.lua) e [`bestiary.lua`](../data/custom/bestiary/creature.lua).

## Diário de quests

O diário acompanha as descobertas do personagem. Listas, busca, filtros e detalhes incluem apenas quests conhecidas e etapas aceitas ou concluídas; o servidor filtra as respostas antes de enviá-las ao cliente.

O catálogo interpreta os estados existentes das quests. Uma missão sem sinal de início pode aparecer somente quando sua conclusão é registrada. As notas apresentam o progresso conhecido, e recompensas específicas são mostradas apenas quando os registros permitem identificar o item recebido.

Esse diário organiza a informação para o jogador sem substituir os scripts originais de NPCs, missões e recompensas.

Referências: [`questJournal.lua`](../data/custom/questlog/journal.lua), [`questCatalog.lua`](../data/custom/questlog/catalog.lua) e [`questlog.lua`](../data/custom/questlog/creature.lua).

## Raridade de equipamentos

Equipamentos elegíveis do loot de monstros podem receber raridade e atributos adicionais. Há cinco tiers: **incomum, raro, épico, lendário e mítico**. A raridade pertence ao exemplar do item e acompanha sua persistência e transformações.

O cliente utiliza bordas, cores e tooltips para apresentar os atributos. A identificação visual aparece no inventário, nos containers abertos e nos itens no chão. As integrações de comércio protegem itens com atributos individuais contra negociações que perderiam esses dados.

Consulte [raridade de equipamentos](item-rarity.md) para conhecer os pesos, bônus, itens elegíveis e detalhes da persistência.

## Loot

O canal **Loot** abre ao entrar no jogo e pode ser reaberto na lista de canais. Cada morte gera uma mensagem para o dono do loot e os membros da party naquele momento. Os nomes dos itens usam a raridade de cada exemplar, permitindo cores diferentes para itens do mesmo tipo.

Drops com raridade também geram um efeito e texto animado para os destinatários com o corpo visível. A cor do aviso corresponde à maior raridade encontrada.

Referências: [`loot.cpp`](../src/loot.cpp) e [`loot.lua`](../data/custom/loot/chatchannel.lua).

## Baús de exploração

Cada região tem um baú escondido: Thais, Carlin, Kazordoon, Ab'Dendriel, Edron, Darashia, Venore, Ankrahmun, Rookgaard e Port Hope. A cada início do servidor o baú de cada região é sorteado entre alguns esconderijos possíveis, em cantos fora do caminho e longe de casas e áreas protegidas.

Ao abrir um baú, o jogador escolhe um de três prêmios na janela **Exploration**:

- **Ouro:** 0,4% da experiência total do personagem.
- **Mana:** +0,2% de mana máxima e regeneração extra de mana.
- **Vida:** +0,3% de vida máxima e regeneração extra de vida.

Cada baú só pode ser pego uma vez por personagem, e os bônus de atributo continuam valendo depois de sair e entrar de novo. A janela mostra quantas regiões o personagem já explorou. A equipe vê a lista dos baús do boot atual com o comando `/chests`.

Referências: [`explorationChests.lua`](../data/custom/exploration/lib.lua), [`exploration_chest.lua`](../data/custom/exploration/action.lua) e o módulo do cliente [`game_exploration`](../client/modules/game_exploration/).

## Luz e tochas

A luz do jogo fica sempre ligada no cliente, como no 7.4: a opção de desligar as luzes e o ajuste de luz ambiente foram travados, então lugares escuros continuam escuros. Para compensar, as tochas acesas duram o dobro do tempo original.

O terminal Lua do cliente (Ctrl+T) só abre para contas da equipe.

Referências: [`options.lua`](../client/modules/client_options/options.lua), [`terminal.lua`](../client/modules/client_terminal/terminal.lua) e os tempos das tochas em `data/items/items.xml` (atributo `duration`).

## Janela de Skills

As barras de progresso das skills usam um trilho escuro discreto, sem contorno preto, e ficam vazias em 0%. A janela também mostra o tempo restante de comida na linha Food.

Referências: [`skills.otui`](../client/modules/game_skills/skills.otui) e [`skills.lua`](../client/modules/game_skills/skills.lua).

## Detecção de bots

O servidor acompanha padrões de jogo automatizado e avisa a equipe quando um personagem parece usar bot. Nenhuma punição é automática: a decisão fica com a equipe. Os critérios não são documentados publicamente.

O launcher oficial participa com o **Guardian**. Antes de abrir o jogo ele confere os arquivos do cliente com a lista assinada da versão (`client.files.json`), procura programas de bot conhecidos e pede ao servidor um token de sessão, que o cliente apresenta ao entrar e que o launcher renova a cada minuto. Quem entra sem o launcher, fecha o launcher durante o jogo ou joga com arquivos alterados soma pontos no mesmo alerta para a equipe. O launcher roda no computador do jogador e pode ser burlado, por isso o servidor nunca confia só nele; `requireLauncher` em [`guardian.lua`](../data/custom/guardian/lib.lua) permite recusar quem entra sem o launcher.

## Combate e conteúdo legado

As [fórmulas de combate](combat-formulas.md) descrevem os cálculos do núcleo e seus pontos de integração. Scripts de magias e definições de monstros podem estabelecer valores específicos.

Os sistemas Tusker (NPCs, tarefas e comando `!tasks`), o bounty hunter antigo por comando (`!hunt`; a aba Bounty Hunter do mural de tasks é outro sistema), coleta automática customizada de frascos vazios (`!vial`) e chance legada de dano crítico foram retirados. O uso normal de frascos e os diálogos dos NPCs para comprar, usar ou vender vials permanecem disponíveis.

[`src/tasks.cpp`](../src/tasks.cpp) implementa a infraestrutura interna de filas do servidor e não depende do sistema de tarefas dos NPCs.

## Retirado em 18/12/2026

Uma varredura cruzou o que o servidor carrega (XML, `dofile`, C++, banco e cliente) com o que existe no repositório. Saiu o que nada usava:

- **Montarias:** o 7.4 não tem. Saíram `mounts.xml`, `src/mounts.*` e o código de montar. O protocolo do cliente continua pedindo o campo, então o servidor manda sempre "sem montaria".
- **Janelas modais** (`ModalWindow`): nenhum script abria. O treino offline do Tournament Camp usa a janela própria do opcode 141.
- **Guerra de guildas:** sem comando nem tabela usada. As guildas continuam.
- **Shared experience:** o servidor já não dividia experiência (ver [compatibilidade](classic-74-compatibility.md)); saíram a opção do menu, que só trocava o ícone, e o código.
- **Magias de gelo:** Ice Strike, Avalanche Rune e Icicle Rune estavam desligadas (são do Tibia 8.1).
- **`data/sql/`:** as migrações antigas do Market. As quatro tabelas e o índice já estão em `local/schema.sql`.
- **Banco:** o `local/schema.sql` não cria mais as colunas `lookmount`, `ridingmount`, `offlinetraining_time`, `offlinetraining_skill` e `online_time` de `players` nem as tabelas `guild_invites`, `guild_wars` e `guildwar_kills`. Um banco que já existe não precisa mudar nada.
- **Código morto:** 24 funções Lua antigas que nenhum script chamava (`doCreateItem`, `doPlayerAddItem`, `getWorldLight`, `saveServer`...), cerca de 30 funções C++ sem chamada, `data/lib/core/teleport.lua`, `Player:conjureItem`, `weatherConfig` e uma imagem sem uso do cliente.

Ficam de propósito, mesmo sem uso hoje:

- Os métodos da API Lua do TFS (`Player`, `Item`, `Creature`...) que nenhum script chama: são a caixa de ferramentas para scripts novos.
- Os monstros só de GM (Apocalypse, Ferumbras, Infernatil, Morgaroth, Gamemaster, Mimic), sem spawn no mapa, para eventos.
- O pacote local com Docker (`local/compose.yaml`, `local/Tibia74-Local.exe` e o `.dockerignore` da raiz, que também serve aos builds da VPS), usado pela release de teste.
