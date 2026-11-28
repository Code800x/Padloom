# Arquitetura e desenvolvimento

O Padloom é um aplicativo desktop local. A janela e a ferramenta de terminal são dois pontos de entrada para o mesmo backend C++20. A comunicação com o controle ocorre por USB; o monitor de entrada lê os eventos que o kernel Linux entrega à sessão.

| Camada | Tecnologia e arquivos | Responsabilidade |
|---|---|---|
| Interface | Qt Quick, QML, Qt Quick Controls e Layouts em `qml/` | Janelas, mapas frente/verso, editores, validação visual e navegação por teclado. `qml/style/` concentra tema e rascunhos. |
| Integração Qt | `src/app/controller.hpp`, Qt Core e Qt Concurrent | Expõe propriedades, sinais e ações a QML. Coordena leituras, backups, gravações e releituras fora da thread da janela. |
| Monitor de entrada | `src/app/axis_monitor.cpp`, Linux evdev | Lê botões e eixos lógicos para diagnóstico e visualização ao vivo. |
| Modelo de perfil | `src/profile/`, biblioteca `profile_codec` | Decodifica e serializa o perfil v3.1, preservando os bytes fora dos campos alterados. |
| Transporte | `src/usb/reader.cpp`, libusb 1.0, biblioteca `controller_usb` | Identifica o controle, obtém a interface, transmite comandos, recebe os fragmentos e libera o dispositivo. |
| CLI | `src/usb/vader4.cpp` | Consulta e exportação pelo terminal usando o mesmo leitor da interface gráfica. |
| Distribuição | CMake, CTest, Bash e Python em `packaging/` | Compila o código C++, reúne o runtime Qt e gera o AppImage x86_64. |

## Do clique à gravação

Ao abrir o aplicativo, o controlador consulta os slots e envia seus nomes e atribuições à interface. Uma edição fica como rascunho de sessão. Ao salvar um perfil, o backend compara o estado de partida, cria o backup e envia as alterações. A releitura confere o resultado antes de comunicar sucesso. A iluminação usa um bloco separado de 500 bytes e os ajustes globais afetam todos os slots. Os detalhes de compatibilidade e os ensaios em hardware estão no [registro técnico](plano.md).

## Obter o código

```sh
git clone https://github.com/Code800x/Padloom.git
cd Padloom
git switch --detach v0.12.15  # para reproduzir a versão publicada
```

## Gerar o AppImage

Para construir outro pacote, use uma pasta de trabalho nova, Linux x86_64, Python 3, ar, bsdtar, bubblewrap e as ferramentas oficiais [appimagetool](https://github.com/AppImage/appimagetool) e [type2-runtime](https://github.com/AppImage/type2-runtime). O script baixa os pacotes Debian trixie amd64, verifica seus SHA-256, compila em ambiente isolado, executa o CTest e gera a imagem. O manifesto e as licenças ficam em `app/runtime/` dentro do AppImage.

    packaging/build-appimage.sh ./build-appimage ./dist /caminho/appimagetool.AppImage /caminho/runtime-x86_64

## Compilar para o sistema local

Requer CMake 3.21+, compilador C++20, pkg-config, Qt 6.5+ com Qt Quick, Layouts, Quick Controls, Quick Dialogs e Concurrent, libusb 1.0 e cabeçalhos de desenvolvimento do Fontconfig. A conta precisa ter acesso ao dispositivo USB. Durante a consulta, o leitor assume a interface temporariamente e a devolve ao driver ao terminar.

    cmake -S . -B build
    cmake --build build
    ./build/padloom

Para consultar pelo terminal, execute `./build/vader4`. Com `perfil`, o leitor mostra os fragmentos recebidos. Para exportar um perfil v3.1 validado, execute `./build/vader4 exportar meu-perfil.bin`. O exportador exige duas leituras idênticas e um destino novo.

## Testar

```sh
ctest --test-dir build --output-on-failure
```

A suíte inclui eventos de entrada digital, codec de perfil e fluxos da interface com USB simulado. O teste da interface usa a plataforma Qt offscreen. Os ensaios físicos de persistência estão documentados separadamente no [histórico de validação](plano.md).
