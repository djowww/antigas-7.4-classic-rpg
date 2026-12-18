# Compilação e configuração do servidor

O servidor usa CMake 3.16 ou posterior, C++11, Boost system/filesystem, LuaJIT, PugiXML, GMP, threads e a biblioteca cliente MySQL/MariaDB. [CMakeLists.txt](../CMakeLists.txt) define o build.

## Ubuntu Linux

Na raiz do repositório, instale as dependências (Ubuntu 22.04 ou 24.04):

```sh
sudo apt-get update
sudo apt-get install --no-install-recommends -y \
  build-essential cmake pkg-config \
  libboost-system-dev libboost-filesystem-dev \
  libluajit-5.1-dev luajit libpugixml-dev \
  libmariadb-dev libmariadb-dev-compat libgmp-dev

cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel 2
```

O executável gerado fica em `build/tfs`; a pasta `build/` é ignorada pelo Git. `libmariadb-dev-compat` fornece a interface `mysqlclient` procurada via pkg-config.

## Pré-requisitos para executar

Para uma instalação local automatizada, use [Tibia74-Local.exe e o guia local](../local/README.md). O Compose fornece MariaDB, schema vazio, personagem de demonstração e chave RSA nova; não requer importar dados de produção. O restante desta seção trata da instalação manual.

Copie a configuração do ambiente local, [local/config.lua](../local/config.lua), para a raiz como `config.lua` e ajuste banco (`mysqlHost`, `mysqlUser`, `mysqlPass`, `mysqlDatabase`), portas, nome do servidor e mensagem de boas-vindas para o seu ambiente:

```sh
cp local/config.lua config.lua
```

O `config.lua` da raiz é ignorado pelo Git. O programa carrega a configuração e `data/` em relação ao diretório de execução; ao executar `./build/tfs`, use a raiz do repositório como diretório de trabalho.

Disponibilize uma base compatível antes de iniciar. [local/schema.sql](../local/schema.sql) contém a estrutura completa, incluindo as tabelas do Market (`market_offers`, `market_claims`, `market_requests` e `market_history`), e uma conta de demonstração; não importe essa conta em produção.

## Chave RSA e cliente

A inicialização exige que `ANTIGAS_RSA_KEY_FILE` aponte para um arquivo privado legível pelo processo. O [carregador RSA](../src/rsa.cpp) espera exatamente dois primos decimais, `p` e `q`, separados por espaço ou quebra de linha, cujo módulo tenha 1024 bits; o expoente público é 65537. Um PEM não é o formato esperado por esse carregador.

Mantenha o arquivo fora do repositório e configure a variável no ambiente que inicia o servidor. O cliente precisa usar a chave pública correspondente ao par privado escolhido. A chave pública incluída no snapshot do cliente não fornece a chave privada necessária para uma instalação independente.

O projeto utiliza extensões próprias de comunicação. Consulte [cliente, launcher e site](client-and-web.md) para montar uma distribuição compatível com o servidor.
