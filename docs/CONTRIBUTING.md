# Como contribuir

Antigas - 7.4 classic rpg reúne código C++, scripts Lua e os módulos do cliente. Comece pela [documentação](INDEX.md) e pelo [guia de compilação](building.md).

## Relatar um problema

Abra uma [issue](https://github.com/djowww/antigas-7.4-classic-rpg/issues) com o comportamento esperado, o que aconteceu, a versão ou commit utilizado e os passos para reproduzir. Inclua apenas o trecho de log necessário.

Para vulnerabilidades, use o relato privado em [Report a vulnerability](https://github.com/djowww/antigas-7.4-classic-rpg/security/advisories/new).

## Propor uma mudança

1. Crie uma branch a partir da `main` atual.
2. Mantenha o pull request focado em uma mudança e explique o problema que ela resolve.
3. Preserve os avisos de autoria e licença dos arquivos.
4. Atualize a documentação quando mudar uma regra, configuração ou interface.
5. Descreva as verificações realizadas e eventuais limitações.

Use uma instalação isolada para alterações que dependam do mundo, do banco ou de contas. Configurações pessoais, chaves privadas, dumps, logs de jogadores e resultados operacionais ficam fora do Git.

## Onde colocar cada coisa

- Sistemas próprios do projeto ficam em `data/custom/<sistema>/`, uma pasta por sistema, separados dos scripts da base 7.4 (que ficam em `data/actions`, `data/creaturescripts` etc.). A pasta junta tudo do sistema: `lib.lua` (carregada por `data/custom/init.lua`) e os scripts que os XMLs registram, com o nome do tipo: `creature.lua`, `action.lua`, `globalevent.lua`, `talkaction.lua`.
- Nos XMLs, um script de sistema próprio é registrado com o caminho a partir de `data/`, por exemplo `script="data/custom/market/creature.lua"`. Caminho sem `data/` continua relativo a `<tipo>/scripts/`.
- Sistema novo: crie a pasta em `data/custom/`, adicione o `dofile` do `lib.lua` em `data/custom/init.lua` e registre os eventos no XML do tipo.
- Mapa e itens: use os [editores do projeto](dev-tools.md) (RME com o perfil "Antigas 7.4" e o Item Editor), que já conhecem os ids e as sprites do servidor.
- Módulos do cliente ficam em `client/modules/`. O site e o launcher de produção não fazem parte deste repositório.
- Registre mudanças visíveis para jogadores no [CHANGELOG](../CHANGELOG.md).

## Verificações

Para documentação, confira os links relativos e execute `git diff --check`. Para alterações no servidor, compile com CMake e teste no servidor de teste; indique no pull request o que foi conferido.

Os módulos em [`client/`](../client/) precisam ser integrados a um cliente completo para validação da interface.
