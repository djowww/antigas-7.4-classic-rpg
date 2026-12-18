# Editores: mapa e itens

Duas ferramentas prontas para editar o mundo do Antigas 7.4 sem montar nada à mão. As duas trabalham direto nos arquivos do repositório (`data/world/map.otbm`, `data/items/items.otb` e `data/items/items.xml`), então o resultado vai para um pull request como qualquer outra mudança.

| Ferramenta | Para quê | Onde |
| --- | --- | --- |
| Map Editor (Remere's Map Editor 3.7 com patch e perfil "Antigas 7.4") | Mapa, spawns, casas, simulador de caminhada | [`tools/editors/map-editor/`](../tools/editors/map-editor/) |
| Item Editor (janela do Map Editor e página no navegador) | Flags do `items.otb` e atributos do `items.xml`, com sprite e checagem | [`tools/editors/item-editor/`](../tools/editors/item-editor/) |

As sprites vêm do `Tibia.dat`/`Tibia.spr` do cliente 7.72 do projeto, que não ficam no Git. Quem já roda o pacote local tem os dois em `local/client/data/things/772`, que é onde o Map Editor procura; se não estiverem lá, ele pede a pasta na primeira vez.

## Map Editor (RME)

Fica pronto em `tools/editors/map-editor/`, sem instalar nada:

```
tools/editors/
  map-editor/
    Antigas Map Editor.exe   o editor (RME 3.7 com o patch do Antigas)
    data/                    perfil "Antigas 7.4": clients.xml, menubar.xml e antigas/ (pincéis, paletas, criaturas)
    rme-default.cfg          pasta das sprites (local/client/data/things/772)
    build/                   patch, script de compilação e gerador do perfil (mantenedores)
  item-editor/               Item Editor no navegador
```

Abra o **`Antigas Map Editor.exe`**: ele já abre o `data/world/map.otbm` do repositório, com `spawns.xml` e `houses.xml`, e salvar grava por cima dos mesmos arquivos. Ele lê o `data/items/items.xml` do servidor direto, então não há cópia para manter. Na primeira vez ele cria `rme.cfg` a partir do `rme-default.cfg` (o `rme.cfg` e a pasta `data/user` ficam fora do Git).

Funciona em pasta com acento (`C:\Users\Usuário`), porque o exe roda com a página de código UTF-8 do Windows (Windows 10 1903 ou mais novo).

### Por que um RME com patch

O RME 3.7 oficial abre o mapa, mas **perde dados ao salvar**:

- os números de chave, fechadura, porta de quest, porta de level e baú de quest (atributos OTBM 23 a 28, uns 540 no mapa);
- o conteúdo dos baús de quest disfarçados de buraco ou tábua solta (2555, 2556);
- o spawn do Oracle, que tem raio 0;
- os NPCs cujo arquivo tem nome de monstro (`beholder.npc`, `cobra.npc`), que viram monstros.

O `Antigas Map Editor.exe` é o RME 3.7 com [`build/rme-3.7-antigas.patch`](../tools/editors/map-editor/build/rme-3.7-antigas.patch): guarda tudo isso, mostra os números na dica do item e na janela de propriedades (seção "Antigas") troca os menus File, Floor e About pelo menu **Antigas** (teclas + e - mudam o andar, [ e ] o tamanho do pincel). A interface tem a cara do cliente: pedra cinza, títulos de miniwindow, slots de item nos pincéis, menu e barra de status escuros. O mapa ocupa a área toda, sem aba e sem barras de rolagem (ande com as setas, Ctrl+arrastar, o botão do meio do mouse ou o minimapa) e abre no templo da primeira cidade. Em volta dele fica a bancada: **régua de ferramentas à esquerda** (modo selecionar/desenhar, borda, borracha, zonas PZ/no-PvP/no-logout/PvP, portas e janelas); **barra de opções no topo** (forma e tamanho do pincel, botões Show para grade, criaturas, spawns, casas, zonas e tooltips, caixa **Find** que abre a busca de pincel já com o texto digitado e caixa **Go to** que aceita `x, y, z`); **painel lateral à direita** com o minimapa (clique vai ao lugar, arrastar move, a roda dá zoom no minimapa; ao lado, andar, zoom do mapa e Go to temple), a paleta (abas em botões, fila **Recent** com os últimos pincéis usados, lista de tilesets com filtro por nome nas vistas de ícones) e a ficha do tile sob o mouse (chão, itens, zona e casa); e a **barra de favoritos** sobre o mapa, que mostra os atalhos 1 a 0 do RME (clique usa, clique direito ou Ctrl+número grava o pincel atual, ou a posição no modo de seleção). A paleta desenha todos os pincéis numa janela só e o mapa é lido em várias threads (tiles e itens vêm do alocador mimalloc), então o editor abre com o mapa inteiro em cerca de 2,5 segundos. Menu **Antigas**: **Save map** (Ctrl+S, grava o `data/world/map.otbm`), **Reload data** (F5), **Preferences...**, **Item Editor...** abre o editor de itens dentro do RME (itens em grade de sprites ou lista, com busca e categorias; ficha com a prévia do "You see..." do jogo; campos para nome, descrição, ataque, defesa, armadura, peso e slot e os demais atributos do `items.xml`; grupo, stack order, velocidade, luz e flags do `items.otb` em botões; lista "Not saved" com Revert por item, "New item based on this", Check embutido e Save, Ctrl+S, gravando os dois arquivos do servidor) e **Item Editor in the browser** abre a página do navegador. **Não salve o mapa com o RME oficial.**

Para gerar o exe de novo, num Linux ou WSL com MinGW-w64, rode `tools/editors/map-editor/build/build-rme-windows.sh`: ele compila as bibliotecas e o RME com o patch e troca o `Antigas Map Editor.exe`.

Teste feito: abrir e salvar o mapa inteiro mantém todos os atributos (chaves, portas, baús, textos, action e unique ids, depots, portas de casa) e o conteúdo dos baús. O que muda no arquivo é só o que o servidor já ignora: o chão escondido embaixo de outro chão (o servidor fica só com o último), tiles vazios, nomes de monstro em minúsculas no `spawns.xml` e o `size` das casas recalculado.

### O que o perfil "Antigas 7.4" muda

- **Ids:** este servidor usa os ids do cliente (gold coin 3031), e o RME 7.60 usa os ids antigos do TFS (gold coin 2148). Todos os pincéis de chão, bordas, paredes e doodads do RME foram traduzidos para os ids do cliente; os poucos itens do 7.60 que o 7.4 não tem saíram.
- **Simulador de caminhada (Antigas > Walk simulator, F12):** põe um personagem no centro da tela e abre um painel do simulador: anda com as setas e/ou W A S D (escolha no painel; diagonal Q E Z C ou numpad 7/9/1/3), seguindo as regras do servidor: itens que bloqueiam, escadas e buracos de `data/movements/scripts/others/floorchange.lua`, escada de mão e bueiro (`teleporters.lua`), corda (`rope.lua`), buraco de pá/picareta (`shovel.lua`, `pick.lua`) e os teleportes do mapa. Espaço usa escada/corda/bueiro/buraco, Home leva o personagem ao tile do mouse, Insert ou a caixa do painel liga o modo fantasma, Esc ou "Stop simulator" sai. Enquanto o simulador roda, os atalhos de uma letra do RME ficam desligados. Se o centro da tela não tiver onde pisar (mar), começa no templo da primeira cidade. A barra de status mostra a posição e o que travou, com "PROBLEM:" quando uma escada, buraco ou teleporte leva a lugar sem chão ou bloqueado. Portas fechadas abrem e mostram a chave, quest ou level pedidos. Lê os scripts direto da pasta `data` do repositório.
- **Abas enxutas:** as ~40 abas do perfil 7.60 do RME viraram 14 abas do servidor, com os brushes e os itens juntos: Grounds (todos os chãos), Borders (só bordas: as soltas primeiro, depois os chãos desenhados como borda), Walls, doors and roofs, Stairs and holes, Nature, Exterior, Interior, Fields and splashes, Corpses, Weapons, Equipment, Containers, Runes e Tools and other items. Nenhum item do servidor fica fora de aba (teste).
- **Monstros e NPCs:** a paleta **Monsters** sai de `data/monster` (164 nomes, com outfit) e a **NPCs** sai de `data/npc` (nome do arquivo, como no `spawns.xml`).
- **Disfarces:** item com `disguise` aparece como o jogador vê, com a sprite do `disguisetarget` (a montanha 1099 aparece como 1128, o quadro de tasks 5365 como 5302). O arquivo do perfil é só para o editor; o servidor continua lendo `data/items/items.otb`.
- **Marcador de spawn:** uma chama mística (item 1959); o RME usava o item 1507, que no 7.4 é uma parede.
- **Formato:** o mapa continua em OTBM 2 com cabeçalho de itens 3.3, como já era salvo.

### Atualizar o perfil (mantenedores)

Depois de adicionar monstros ou NPCs ou mudar `items.otb`/`items.xml` (itens novos só entram nas paletas assim), refaça o perfil:

```sh
python3 tools/editors/map-editor/build/build-rme-profile.py --rme-data <RME 3.7>/data/760
```

## Item Editor

No Map Editor, **Antigas > Item Editor...** abre o editor de itens numa janela do próprio RME, já ligado a `data/items`. A versão do navegador continua em **Antigas > Item Editor in the browser**, ou abra `tools/editors/item-editor/index.html` no Chrome ou no Edge (funciona direto do disco, sem servidor e sem instalar nada).

1. **Open data/items** e escolha a pasta `data/items` do repositório.
2. **Open client sprites** e escolha a pasta com `Tibia.dat` e `Tibia.spr`.
3. Edite e clique em **Save**: os dois arquivos são gravados de volta na pasta. Em outros navegadores, ou abrindo pelo botão **Files…**, eles são baixados para você copiar.

O que ele faz:

- **Lista** com sprite, busca por id ou nome e filtros (alterados, com problema, itens só do servidor). Itens aposentados (`retired-items.json`) ficam escondidos por padrão.
- **Game data (`items.xml`):** artigo, nome e atributos, com sugestão das chaves que o servidor entende, campos mágicos (`field`) com os valores internos e link para o item de destino de `decayto`, `transformequipto`, `disguisetarget` etc.
- **Map flags (`items.otb`):** grupo, flags de mapa, velocidade do chão, luz e ordem na pilha. Flag diferente do que o `Tibia.dat` diz fica em laranja, e **Copy flags from Tibia.dat** copia as do cliente.
- **New item based on this:** cria um item novo do servidor com o próximo id livre, com os dados do item escolhido e a sprite dele por `disguise` + `disguisetarget` (o servidor exige id de servidor igual ao do cliente, então item novo sem sprite nova sempre usa esse caminho).
- **Problems:** checa ids duplicados, item que está só em um dos dois arquivos, referência para item que não existe, `type` inválido, chave desconhecida, item sem sprite e sem disguise, container sem `containersize`, item pegável sem peso e chão andável sem velocidade.
- **Mesmo formato:** abrir e salvar sem mudar nada grava os dois arquivos byte a byte iguais, então o `git diff` mostra só o que foi editado.

Sprite nova de verdade (que não existe no cliente) continua entrando pelo `Tibia.dat`; veja [Itens](items.md).
