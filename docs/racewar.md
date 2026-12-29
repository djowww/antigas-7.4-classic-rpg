# Guerra das Raças (protótipo local)

Um modo de jogo novo em cima do servidor do Antigas: o jogador escolhe uma raça de criatura, vive na cave dessa raça com os outros jogadores dela e joga partidas 3v3 em linhas, no estilo Direct Strike com as raças de War of Races. Este branch é só para testar no seu PC: nada aqui vai para o servidor público.

## Como o modo funciona

1. **Escolha de raça.** Ao entrar, o jogador vê a janela de raças (módulo do cliente) ou a lista no chat, e escolhe com um clique ou com `!raca troll`. São 8 raças: Trolls, Orcs, Rats, Goblins, Minotaurs, Dwarfs, Elves e Undead. O personagem vira a criatura: aparência, vida e velocidade da raça, mais um ataque da raça (o golpe do troll, a flecha do elfo, a pedra do goblin) além da arma.
2. **Lobby da raça.** Depois de escolher, o jogador vai para a cave da raça: trolls na cave dos trolls de Edron (se lotar, a de baixo, depois a de Thais), orcs na Orc Fortress, ratos no esgoto, minotauros em Mintwallin, e assim por diante. Todo mundo da mesma raça se vê lá. Os monstros selvagens ignoram os jogadores do modo, então a cave é segura.
3. **Play (3v3).** O botão Play, ou `!play`, entra na fila. Com 6 jogadores a partida começa; se faltar gente, bots completam as vagas depois de 10 segundos, então dá para jogar sozinho.
4. **A partida.** A arena tem 3 linhas. Cada jogador tem o hall da sua raça no começo da sua linha (um totem para os trolls, com camas de palha atrás, uma estátua para goblins e minotauros, uma cripta para os undead...). A cada 15 segundos o hall manda uma onda de criaturas da raça (trolls, swamp trolls e frost trolls; orcs, lanceiros e xamãs...), que anda pela linha até o hall inimigo e briga com o que encontrar. O jogador anda junto e luta: ataca as criaturas e os halls do outro time, e as criaturas inimigas atacam ele. Quem cai espera 5 segundos atrás do seu hall e volta, sem perder nada.
5. **Auto ou na mão.** `!auto` (ou o botão Auto) faz o personagem andar com a frente da sua onda e atacar sozinho. Sem o auto, você joga na mão: clica na criatura inimiga e o seu personagem bate com a arma e com o ataque da raça.
6. **Vitória.** Ganha o time que derrubar os 3 halls do outro. Se em 12 minutos ninguém conseguir, ganha quem tem mais vida somada nos halls. No fim, todo mundo volta para o lobby e as vitórias e derrotas ficam salvas no personagem.

Os jogadores não batem diretamente uns nos outros: a briga é contra as criaturas e os halls. Os times se reconhecem pela caveira na cabeça (verde para o Oeste, amarela para o Leste).

## O que tem no branch

| Onde | O que é |
| --- | --- |
| `data/custom/racewar/config.lua` | Tudo que dá para balancear: raças, caves, ondas, vida e dano de cada criatura, tamanho e tempo da partida |
| `data/custom/racewar/lib.lua` | O modo: escolha de raça, lobby, fila, arenas, partidas e o que as criaturas fazem |
| `data/monster/racewar/` | As criaturas e os halls do modo (só nome e aparência; os números vêm do config.lua) |
| `client/modules/game_racewar/` | Janela de raças, barra com Play, Sair, Auto e Raça, e o painel da partida (tempo, vida dos halls, abates) |
| `tools/racewar/install-windows.ps1` | Instala o modo numa cópia do pacote Antigas v4 no Windows |
| `tools/racewar/gen_monsters.py` | Gera os arquivos das criaturas, para adicionar uma raça nova |

O mapa não muda: as arenas são criadas pelo servidor quando ele liga, fora do mapa (perto de x 34000, y 31000), e o servidor confere antes que não tem nada lá.

## Rodar no seu PC (Windows)

1. Pegue o pacote **Antigas-v4-Windows.zip** do release local-test-v4 (o mesmo que você já usa) e extraia numa pasta nova, por exemplo `C:\Jogos\Antigas-RaceWar`. Use uma cópia separada: o modo muda todos os personagens desse servidor.
2. No GitHub, abra o branch `racewar-prototipo` do antigas-7.4-classic-rpg, clique em **Code > Download ZIP** e extraia.
3. Abra o PowerShell na pasta extraída do branch e rode:

   ```powershell
   powershell -ExecutionPolicy Bypass -File tools\racewar\install-windows.ps1 -Game "C:\Jogos\Antigas-RaceWar"
   ```

   O script guarda uma cópia da pasta `data` em `files\server\data-before-racewar` antes de mexer.
4. Abra `C:\Jogos\Antigas-RaceWar\Antigas.exe`. Na primeira vez ele cria o banco. O console deve mostrar `Race war: 3 arenas of 46x25 built`.
5. Entre com a conta **2 / 2** e escolha um Sample. A janela de raças abre; escolha uma. Se ela não abrir, o módulo do cliente não carregou: tudo funciona pelo chat também (lista abaixo).
6. Diga `!play` (ou o botão Play). Em 10 segundos os bots completam a partida e você vai para a arena.

Para ver uma partida só de bots: entre com a conta **1 / 1** (GOD) e diga `/racewar bots`. O console do Antigas.exe mostra o placar a cada 30 segundos.

### Comandos

| Comando | O que faz |
| --- | --- |
| `!raca` / `!raca troll` | Lista as raças / escolhe uma (no lobby, fora da fila) |
| `!play` | Entra na fila do 3v3 |
| `!sair` | Sai da fila, ou da partida (um bot assume sua vaga) |
| `!auto` | Na partida, liga e desliga o auto |
| `!lobby` | Volta para a cave da sua raça |
| `/racewar bots` / `/racewar status` | Staff: partida só de bots / arenas em uso |

### Desligar ou desinstalar

Em `files\server\data\custom\racewar\config.lua`, troque `enabled = true` por `enabled = false` e reinicie. Cada personagem que entrar volta a ser humano (aparência e vida de antes, grupo de jogador). Só depois disso apague o modo ou volte a pasta `data-before-racewar`: um personagem que ficou no grupo 4 do modo não entra num servidor sem esse grupo. Se acontecer, mude o grupo dele para 1 na página Accounts do Antigas.exe.

## Balancear

Tudo está em `config.lua`. Os campos mais úteis:

- `match.waveInterval`, `match.hallHealth`, `match.duration`: ritmo da partida.
- `match.botFillAfter`, `match.minPlayers`: quanto a fila espera antes dos bots.
- `races.<raça>.wave`: quais criaturas vêm em cada onda (`every = 3` = só a cada 3 ondas).
- `races.<raça>.player`: aparência, vida, velocidade e ataque do jogador daquela raça.
- `units`: vida, velocidade e dano de cada criatura (`range = 1` é corpo a corpo).
- `races.<raça>.lobbies`: as caves de cada raça e quantos jogadores cabem em cada uma.

Depois de mudar, reinicie o servidor.

Para uma raça nova com uma criatura que ainda não está no modo, adicione a criatura e o hall em `tools/racewar/gen_monsters.py`, rode `python tools/racewar/gen_monsters.py` e depois a raça em `config.lua`.

## Limites deste protótipo

- As criaturas andam em linha reta pelo campo aberto da arena, desviando de quem está na frente; não usam o caminho do mapa.
- O dano das criaturas no jogador ignora a armadura do personagem: quem decide a resistência é a raça (`player.health`).
- Abates das criaturas do modo contam no Bestiário e nas tasks como se fossem as criaturas normais (os nomes são os mesmos).
- O módulo do cliente foi escrito para o cliente do Antigas, mas não foi testado nele: o teste foi feito com um cliente de teste no servidor compilado em Linux. Se a janela ou a barra não aparecerem, os comandos de chat fazem tudo.
- Jogar no navegador, auto ou na mão, fica para depois: o servidor já tem o auto, e o próximo passo seria um cliente web conversando com este mesmo modo.
