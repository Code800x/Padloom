# Padloom

Configurador desktop para o **Flydigi Vader 4 Pro no Linux**. Conecte o controle por cabo, veja o que cada botão faz e edite o perfil em uma interface ilustrada. O Padloom identifica os quatro slots e indica qual está em uso.

**[Baixar o AppImage 0.13.0 para Linux x86_64](https://github.com/Code800x/Padloom/releases/download/v0.13.0/Padloom-0.13.0-x86_64.AppImage)** · [Todas as versões](https://github.com/Code800x/Padloom/releases)

![Visão geral do Padloom com o Vader 4 Pro e os quatro slots de perfil](docs/imagens/visao-geral.webp)

## Compatibilidade

| Item | Suporte desta versão |
|---|---|
| Sistema e pacote | Linux x86_64, AppImage |
| Conexão | USB por cabo em modo XInput |
| Gravação habilitada | Vader 4 Pro modelo 85, firmwares 6.9.3.0 e 6.9.3.3 |
| Firmware | O Padloom consulta a versão instalada. A atualização é feita pelo software oficial da Flydigi. |

## Início rápido

Baixe o AppImage pelo link acima. Na pasta do download, dê permissão de execução e abra o programa com sua conta de usuário.

```sh
chmod +x Padloom-0.13.0-x86_64.AppImage
./Padloom-0.13.0-x86_64.AppImage
```

Para conferir a integridade, baixe também o arquivo [SHA256SUMS.txt](https://github.com/Code800x/Padloom/releases/download/v0.13.0/SHA256SUMS.txt) na mesma pasta e execute `sha256sum -c SHA256SUMS.txt`. Se o sistema não tiver FUSE, use `./Padloom-0.13.0-x86_64.AppImage --appimage-extract-and-run`.

Na **Visão geral**, abra **Perfis do controle** para consultar os quatro slots e identificar o perfil em uso. Se o Linux bloquear o acesso ao controle, use **Conceder acesso USB** e reconecte o cabo após a instalação da regra. [Tutorial de uso e permissões USB](docs/uso.md)

## O que mudou na 0.13.0

- **Interface ilustrada** com navegação lateral, tema claro e escuro e guias de tela. Em janelas mais largas, o guia fica fixo enquanto você rola o editor. As transições de telas, modais e controles podem ser desativadas com `--reduce-motion`.
- **Botões e turbo** com mapa de 22 entradas. Clique no botão para abrir o modal de remapeamento e ajustar o destino, o modo e a frequência do turbo. O mapa mantém a posição ao fechar. Há também saída local opcional para teclado e mouse via Linux.
- **Analógicos e gatilhos** com curvas, zonas mortas e prévia da entrada. **Giroscópio** e **Vibração** têm editores ilustrados para movimento e intensidade dos motores.
- **Macros** com criação manual ou gravação de entradas, edição de tempos e revisão antes de salvar no perfil.
- **Iluminação** com consulta automática ao abrir a tela e ao trocar de perfil ativo. O editor mostra o efeito, o brilho e a prévia das cores, com restauração de backups `.led`.
- **Entrada ao vivo e Dispositivo** com diagnóstico dos eixos e botões, ajustes globais, instruções de calibração, instalação da regra USB, consulta de firmware e simulação local do fluxo de atualização. A instalação de firmware é feita pelo software oficial da Flydigi.
- **Rascunhos e backups** com revisão por slot, comparação antes de salvar ou restaurar e verificação por releitura.

## Telas

![Modal de configuração do botão M1 com destino e modo de turbo](docs/imagens/modal-botao.webp)

![Editor de iluminação com efeito ativo, faixa RGB, brilho e paleta](docs/imagens/iluminacao.webp)

[Abrir o guia de telas](docs/uso.md#guia-das-telas)

## Uso pelo terminal

O AppImage inclui o utilitário `vader4`. Conecte o controle antes das consultas. Para exportar, escolha um nome de arquivo novo.

```sh
./Padloom-0.13.0-x86_64.AppImage --cli
./Padloom-0.13.0-x86_64.AppImage --cli resumo
./Padloom-0.13.0-x86_64.AppImage --cli exportar meu-perfil.bin
```

## Tecnologias e documentação

O frontend usa **Qt 6, Qt Quick e QML**. O backend em **C++20** compartilha o protocolo USB e o codec de perfis entre a janela e a CLI. O acesso USB usa **libusb** e o diagnóstico de entrada usa **evdev**. A construção usa **CMake**, com testes via **CTest**.

- [Tutorial, guia de telas, backups e permissões USB](docs/uso.md)
- [Arquitetura, dependências, compilação local, testes e empacotamento](docs/desenvolvimento.md)
- [Requisitos, histórico de validação e limites dos ensaios físicos](docs/plano.md)
