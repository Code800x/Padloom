# Padloom

Configurador Linux para o Flydigi Vader 4 Pro por cabo. Nesta versão, a janela Qt Quick consulta o firmware. O leitor de linha de comando também exporta o perfil ativo.

## Executar

Requer CMake 3.21+, compilador C/C++20, pkg-config, Qt 6.5+ com Qt Quick, Layouts e Quick Controls, e libusb 1.0. Para exportar, use Python 3. A conta precisa ter acesso ao dispositivo USB. Durante a consulta, o leitor assume a interface temporariamente e a devolve ao driver ao terminar.

    cmake -S . -B build
    cmake --build build
    ./build/padloom

Para consultar pelo terminal, execute `./build/vader4`. Com `perfil`, o leitor mostra os fragmentos recebidos. Para exportar um perfil v3.1 validado, execute `python3 build/backup.py meu-perfil.bin`. O exportador exige duas leituras idênticas e um destino novo.

## Evidência no equipamento

VADER4, modelo 85, firmware 6.9.3.0, USB XInput 045e:028e. O protótipo leu o slot 1, “Geral”, com 84 fragmentos e 840 bytes. O backup pessoal está em `local/`, excluído do Git. O arquivo de perfil cobre o bloco de configuração lido. A cobertura de iluminação e outras áreas de memória depende de validação própria.

Consulte [o plano de produto e arquitetura](docs/plano.md).
