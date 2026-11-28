# Padloom

Configurador desktop para o **Flydigi Vader 4 Pro no Linux**. Conecte o controle por cabo, veja o que cada botão faz e edite o perfil em uma interface ilustrada. O Padloom identifica os quatro slots e indica qual está em uso.

**[Baixar o AppImage 0.12.15 para Linux x86_64](https://github.com/Code800x/Padloom/releases/download/v0.12.15/Padloom-0.12.15-x86_64.AppImage)** · [Todas as versões](https://github.com/Code800x/Padloom/releases)

![Editor de mapeamento com M1 selecionado no verso do Vader 4 Pro e prévia da atribuição a A](docs/imagens/mapeamento.png)

## Compatibilidade

| Item | Suporte desta versão |
|---|---|
| Sistema e pacote | Linux x86_64, AppImage |
| Conexão | USB por cabo em modo XInput |
| Gravação habilitada | Vader 4 Pro modelo 85, firmware 6.9.3.0 |
| Firmware | O Padloom consulta a versão instalada. A atualização é feita pelo software oficial da Flydigi. |

## Início rápido

Baixe o AppImage pelo link acima. Na pasta do download, dê permissão de execução e abra o programa com sua conta de usuário.

```sh
chmod +x Padloom-0.12.15-x86_64.AppImage
./Padloom-0.12.15-x86_64.AppImage
```

Para conferir a integridade, baixe também o arquivo [SHA256SUMS.txt](https://github.com/Code800x/Padloom/releases/download/v0.12.15/SHA256SUMS.txt) na mesma pasta e execute `sha256sum -c SHA256SUMS.txt`. Se o sistema não tiver FUSE, use `./Padloom-0.12.15-x86_64.AppImage --appimage-extract-and-run`.

Em **Perfis**, selecione o slot e clique em um botão do desenho para consultar sua atribuição. O [tutorial de uso](docs/uso.md) acompanha um exemplo completo de **M1 → A**, da cópia de segurança ao teste depois de reconectar. Para resolver acesso USB negado, consulte [Acesso no Linux](docs/uso.md#acesso-no-linux).

## Recursos

- **Perfis e botões** — consulte os quatro slots, remapeie 22 entradas, configure turbo e crie macros com eventos de pressionar e soltar.
- **Resposta do controle** — ajuste curvas, zonas mortas, gatilhos, sensibilidade do giroscópio e intensidade dos motores.
- **Iluminação** — edite a paleta, o efeito, o brilho e o ciclo com prévia da faixa RGB.
- **Diagnóstico e recuperação** — acompanhe o que o Linux recebe, revise rascunhos e restaure cópias locais de perfil ou iluminação.

## Uso pelo terminal

O AppImage inclui o utilitário `vader4`. Conecte o controle antes das consultas. Para exportar, escolha um nome de arquivo novo.

```sh
./Padloom-0.12.15-x86_64.AppImage --cli
./Padloom-0.12.15-x86_64.AppImage --cli resumo
./Padloom-0.12.15-x86_64.AppImage --cli exportar meu-perfil.bin
```

## Tecnologias e documentação

O frontend usa **Qt 6, Qt Quick e QML**. O backend em **C++20** compartilha o protocolo USB e o codec de perfis entre a janela e a CLI. O acesso USB usa **libusb** e o diagnóstico de entrada usa **evdev**. A construção usa **CMake**, com testes via **CTest**.

- [Tutorial, guia de telas, backups e permissões USB](docs/uso.md)
- [Arquitetura, dependências, compilação local, testes e empacotamento](docs/desenvolvimento.md)
- [Requisitos, histórico de validação e limites dos ensaios físicos](docs/plano.md)
