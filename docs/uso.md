# Tutorial do Padloom

## Primeiro mapeamento · M1 para A

1. Baixe e abra o [AppImage para Linux x86_64](https://github.com/Code800x/Padloom/releases/latest). As instruções para executar estão no [README](../README.md#início-rápido).
2. Conecte o Vader 4 Pro por USB no modo XInput. Em **Visão geral → Perfis do controle**, espere os quatro cartões aparecerem e confira qual está marcado **Em uso**.
3. Se quiser guardar uma cópia fora da pasta automática, abra **Arquivos e backups → Exportar cópia** no slot ativo. Escolha um arquivo novo com extensão `.bin`.
4. No mapa do perfil desejado, escolha **Verso → M1**. Abra **Editar M1** pelo rodapé. O modal abre sobre o mapa. Se estiver consultando outro slot, **Ativar e editar** faz dele o perfil em uso.
5. Em **Novo destino**, escolha **A** e deixe o turbo em **Desligado**. Compare **No controle** com **Ao salvar**. Clique em **Salvar no slot** e aguarde a confirmação da releitura.
6. Feche o modal, abra **Botões** e clique em **Testar M1 → A** e pressione somente M1. O diagnóstico deve reconhecer a saída lógica A. Para conferir a persistência, reconecte o cabo, consulte o perfil e repita o teste.
7. Para voltar à configuração anterior, abra **Perfis → Arquivos e backups**, localize a cópia anterior pela data, clique em **Revisar** e confira o destino e as diferenças antes de confirmar. A lista abre filtrada pelo slot selecionado. **Todos os slots** inclui cópias de outras origens.

## Guia das telas

A navegação lateral dá acesso a todas as telas. Em janelas largas, o guia ilustrado fica fixo à esquerda enquanto o editor à direita rola. Use `--reduce-motion` ao iniciar o AppImage para desativar as animações. Em **Botões**, clique em uma entrada do mapa para editar o destino e o turbo em um modal. Ao fechar, o mapa volta a receber foco na mesma posição. A saída virtual de teclado e mouse usa um mapeamento local no Linux.

Conecte o controle e abra o Padloom. A tela **Visão geral** carrega automaticamente os nomes e os mapas dos quatro slots e restaura a seleção original. O cartão com **Em uso** identifica o slot ativo. Clique em outro cartão para consultar o mapa, depois selecione um botão na ilustração ou na legenda. O rodapé do mapa mostra a atribuição e a ação de edição. Expanda **Arquivos e backups** para exportar, importar ou restaurar uma cópia. Use **Consultar perfil** para atualizar todos os slots após uma alteração externa. Confira o número e o nome do slot antes de salvar. Use **Frente** e **Verso** para localizar as 22 entradas. Com o seletor em foco, as setas esquerda e direita alternam a face. Passe o ponteiro sobre uma legenda ou navegue até ela pelo teclado para destacar sua ligação com o desenho. Clique em uma legenda para ver o destino e detalhes de turbo ou macro. **Ativar e editar** muda o perfil em uso e abre o botão escolhido no editor.

Ao restaurar um backup, confira o slot de destino e as diferenças na prévia. **Ver caminho** revela a localização do arquivo. Quando a cópia é idêntica, basta fechar a prévia. Em **Alterações pendentes**, cada rascunho indica o perfil ou o dispositivo a que pertence. A prévia de uma macro permite percorrer a sequência inteira de eventos.

Em **Analógicos** e **Gatilhos**, escolha o lado, ajuste P1 e P2 no gráfico e acompanhe a entrada física ao lado. Nos gatilhos, os traços crescentes ao redor de LT ou RT se acendem de baixo para cima conforme a pressão aumenta. Os controles de zona morta e limite exibem porcentagens. **Ajustar valores exatos** abre a edição numérica. **Desfazer edição** recupera os valores lidos. **Salvar no slot** aplica o rascunho.

Em **Macros**, escolha o botão de ativação e clique em **Adicionar toque** para criar um par pressionar/soltar. Use **Gravar…** para capturar entradas e revisar a sequência antes de aplicá-la. Selecione um cartão para alterar o botão, o instante ou a ação. **Editar texto** permite colar sequências existentes. As mudanças só são gravadas em **Salvar no slot**.

Ao abrir **Iluminação**, o Padloom consulta automaticamente o efeito do perfil ativo. A leitura é atualizada se você trocar de perfil com a tela aberta. Use **Reler do controle** para repetir a consulta. Para personalizar a paleta, selecione uma amostra e use **Editar cor** para abrir o seletor. A faixa em V mostra uma prévia estática da paleta. **Manter efeito e cores** preserva a programação existente ao ajustar brilho e ciclo.

O mapa usa os pontos de seleção do Space Station como referência de interação e desenhos próprios das duas faces do Vader. O acabamento preto, os anéis de tensão e o direcional facetado foram desenhados com base nas [fotos do equipamento](https://www.gamesradar.com/hardware/gaming-controllers/flydigi-vader-4-pro-review/). A disposição física segue o [manual do Vader 4 Pro](https://shops.flydigi.com/pages/flydigi-vader-4-pro-gaming-controller-user-manual).

| Tela | O que você pode fazer |
|---|---|
| Perfis | Consultar, selecionar e renomear os quatro slots. Exportar um perfil de 840 bytes e importar um backup. |
| Botões e turbo | Escolher origem e destino entre 22 botões de jogo, restaurar a função original e ajustar repetição. |
| Analógicos e gatilhos | Editar zonas mortas, limites e pontos das curvas de resposta. |
| Giroscópio e vibração | Ajustar ativação e sensibilidade do movimento e configurar os dois motores de empunhadura. |
| Macros | Criar, editar e remover sequências de pressão e soltura com tempo por evento. |
| Iluminação | Ler o efeito atual, ajustar efeito, cores, brilho e ciclo. Restaurar o bloco de iluminação a partir de um arquivo .led. |
| Entrada ao vivo | Acompanhar os seis eixos e os botões acionados que o Linux recebe. |
| Dispositivo | Consultar versão e ajustes globais, alterar a taxa de comunicação e acessar as instruções de calibração e o software oficial para atualizar o firmware. |

Antes de gravar um perfil, o aplicativo guarda uma cópia local do slot e compara a leitura atual com o perfil aberto. Após salvar, relê o perfil e verifica os 840 bytes. A iluminação possui um bloco próprio de 500 bytes. A tela **Perfis** mostra o caminho da pasta de backups. Os ajustes globais do dispositivo são independentes dos arquivos de perfil.

## Acesso no Linux

Use o AppImage com sua conta de usuário. Se aparecer **Acesso USB negado**, clique em **Conceder acesso USB**, autorize a instalação da regra e reconecte o cabo. Para configurar manualmente, o administrador pode conceder acesso à sessão local ativa criando o arquivo `/etc/udev/rules.d/70-padloom.rules` com a linha abaixo, recarregando as regras com `sudo udevadm control --reload-rules` e reconectando o cabo.

    SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{idVendor}=="045e", ATTR{idProduct}=="028e", ATTR{product}=="Flydigi VADER4", TAG+="uaccess"

A entrada ao vivo também precisa de leitura no dispositivo de entrada do controle em `/dev/input/`. Em sistemas sem FUSE, abra com `./Padloom-0.13.0-x86_64.AppImage --appimage-extract-and-run`. Para consultar o firmware pelo terminal, acrescente `--cli`.

## Revisar e recuperar alterações

O botão **Pendentes** reúne os rascunhos da sessão por slot e editor. Você pode trocar de botão, perfil ou tema e voltar à edição. Use **Revisar** para conferir uma edição. Para um slot inativo, a prévia é local. **Ativar slot e revisar** troca o perfil em uso e abre o editor. Ao fechar o aplicativo, revise as alterações ou descarte os rascunhos. Uma falha USB preserva a última leitura e bloqueia a gravação até a próxima consulta.

Em **Dispositivo → Ajustes**, leia os valores, faça as alterações e confirme o resumo. Esses ajustes afetam todos os perfis. Em **Perfis**, o histórico permite conferir o arquivo e o slot de destino antes de restaurar um backup. A página **Entrada ao vivo** mostra as saídas que o Linux recebe após o mapeamento.

Depois de salvar uma atribuição, **Testar** abre o diagnóstico com o botão de origem e a saída esperada. Pressione somente a origem. Para LT e RT, passe da metade do curso. O Linux informa a saída lógica do mapeamento. O testador registra a última saída e a duração do toque. A tela mostra os eixos X/Y dos analógicos e o curso dos gatilhos em porcentagem. Ative **Mostrar valores brutos do Linux** para consultar os seis valores originais. O atalho está disponível para destinos observáveis em XInput.

Ao substituir uma macro, escolha liberar a memória ou guardar a sequência desativada. A tela **Macros** permite reativá-la. Após uma aplicação parcial dos ajustes globais, consulte o perfil novamente. O Padloom relê os ajustes, identifica os aplicados, prepara os pendentes e mantém o valor encontrado para cada divergência até você escolher outro.
