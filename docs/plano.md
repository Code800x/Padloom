# Requisitos e evolução

O objetivo é configurar no Linux os recursos que o Space Station oferece para o Vader 4 Pro por cabo. A matriz de paridade deve identificar a versão do firmware, do Space Station e o comportamento observado em cada recurso. Os recursos disponíveis podem variar entre revisões.

| Área | Entrega e critério de aceitação |
|---|---|
| Conexão | Identificar o modelo pelo descritor e pela resposta do controle. Informar acesso negado, cabo desconectado e firmware desconhecido. Liberar a interface após cada operação. |
| Perfis | Identificar slot, listar, nomear, exportar, importar e selecionar. Confirmar em hardware o efeito de ler outros slots e preservar a seleção do usuário. |
| Botões | Configurar botões frontais, C/Z, M1–M4, turbo e macros conforme o firmware. Confirmar cada ação com entrada física e após reconectar. |
| Analógicos e gatilhos | Editar zonas mortas, limites e curvas suportadas. Visualizar entrada ao vivo e medir os pontos configurados. |
| Movimento, vibração e luz | Mapear giroscópio, intensidade dos motores e efeitos/cores disponíveis. Verificar leitura, comportamento físico e persistência por grupo. |
| Ajustes adicionais | Inventariar calibração, taxa de atualização e opções específicas do firmware na interface oficial. Documentar unidades, limites e reversibilidade antes de habilitar a edição. |
| Firmware | Identificar versões desde a primeira etapa. Tratar atualização como entrega independente, condicionada a imagem oficial compatível, integridade verificada e procedimento de recuperação validado. |
| Experiência | Navegação por teclado, rótulos traduzíveis, estado de conexão, indicação de alterações pendentes, confirmação do slot e resultado da verificação. |
| Distribuição | Aplicativo Linux x86_64 em AppImage, instruções de acesso USB por usuário e teste numa segunda distribuição. |

## Entrega 0.3.0

No Vader 4 Pro modelo 85 com firmware 6.9.3.0, a enumeração encontrou os quatro slots e devolveu a seleção original. O ensaio USB aplicou alterações de analógico, gatilho, turbo, macro, giroscópio e vibração no slot 1 e conferiu o perfil após reativação. Um segundo ensaio alterou o brilho e conferiu o bloco de iluminação v2.0. A restauração final coincidiu com os originais nos 840 bytes de perfil e nos 500 bytes de luz. M1 e M2 também passaram pelo teste físico após reconexão. A resposta física de cada curva, efeito, macro e motor continua sem medição individual. A atualização de firmware é feita pelo software oficial da Flydigi.

## Matriz inicial de paridade do Vader 4 Pro por cabo

A evidência local é do modelo 85 em XInput, firmware 6.9.3.0. O guia de referência descreve o Space Station 3.4. A compilação exata e o comportamento dessa versão com este firmware ainda precisam de conferência no Windows. [Guia do Vader 4 Pro para PC](https://manuals.plus/asin/B0D7ZRXBY4) · [Manual da Flydigi](https://shops.flydigi.com/pages/flydigi-vader-4-pro-gaming-controller-user-manual)

| Recurso | Referência do Space Station ou comparação pendente | Evidência atual no Padloom |
|---|---|---|
| Conexão e firmware | Conferir modelo e versão na mesma conexão por cabo | Consulta 0x10 retornou modelo 85 e firmware 6.9.3.0. |
| Perfis | Conferir nome, numeração, seleção e persistência de cada slot | 0x20 indicou slot 1. Após 0x21 para esse slot, 84 respostas distintas 0x22 formaram o perfil “Geral”. Duas leituras recodificadas coincidiram com o backup de 840 bytes. |
| Botões, turbo e macros | O guia descreve remapeamento de C/Z e M1–M4. Conferir ações, temporização e limites das macros. | M1 → A confirmado no Gamepad Tester antes e depois de reconectar o cabo. Mapeamento e versão originais restaurados e verificados nos 840 bytes. |
| Analógicos e gatilhos | O guia descreve curvas e zonas mortas dos analógicos. Conferir escalas e opções dos gatilhos. | Falta medir entradas e identificar os campos. |
| Movimento, motores e iluminação | O manual descreve configuração de movimento e o guia descreve modos RGB. Conferir modos e intensidades por grupo. | A cobertura desses grupos pelo bloco de 840 bytes continua em aberto. |
| Calibração, taxa de atualização e atualização de firmware | Inventariar as opções disponíveis nessa combinação de versões. | A consulta identifica o firmware instalado. Os procedimentos de ajuste e atualização aguardam validação. |

## Ensaio de gravação em XInput

Vader 4 Pro, modelo 85, firmware 6.9.3.0, slot 1 “Geral”. Duas leituras idênticas formaram o backup local. O destino de M1 está no byte 67. O ensaio trocou `02` por `04` (A). O início da escrita parcial foi `A5 23 06 01 A0 00`, seguido de `A5 24`, os dez bytes do fragmento 6, `A0` e índice relativo zero. Ambos os pacotes têm 15 bytes e soma de verificação no último byte. A resposta de dados começou com `A5 24 01 00 0F` no offset 14. A releitura de 840 bytes confirmou uma única diferença no byte 67.

No primeiro ensaio, repetir o índice absoluto 6 no pacote de dados deslocou a escrita para o fragmento 12. A releitura detectou diferenças nos offsets 120, 121, 122, 124, 127, 128 e 129. O fragmento foi restaurado a partir do backup e os 840 bytes conferidos antes de repetir o teste. A suíte sintética verifica o índice relativo e o conteúdo do pacote. Ao encerrar, o slot 1 foi restaurado e a releitura confirmou igualdade com o backup nos 840 bytes. O teste físico e a conferência após reconectar ficaram pendentes por escolha do usuário.

## Decisões de arquitetura

Qt Quick/QML cuida das telas. C++20 integra Qt e oferece tipos para as operações de domínio. Libusb mantém acesso ao protocolo já comprovado. CMake compila os componentes juntos. A GUI e a CLI usam diretamente o mesmo leitor C++20 e o codec v3.1. O adaptador Qt executa a consulta com Qt Concurrent e entrega o resultado tipado à janela. A CLI exporta o perfil após comparar duas leituras completas.

Na primeira edição de perfil, separar as operações de gravação e verificação seguindo as responsabilidades abaixo.

| Componente | Responsabilidade |
|---|---|
| Transporte USB | Descoberta, aquisição/liberação, prazos, transferência e erros de desconexão. Uma sessão exclusiva por dispositivo. |
| Protocolo clássico | Enquadrar comandos, validar resposta, remontar parcelas e relatar lacunas. Testável com bytes em memória. |
| Perfil | Decodificar campos conhecidos por versão. Manter bytes desconhecidos e limitar a escrita a campos validados. |
| Operações | Ler, exportar, comparar, aplicar e verificar alterações. Trabalhar com uma cópia editável e um original confirmado. |
| Adaptador Qt | Expor propriedades, progresso e erros para QML. Executar E/S fora da thread da interface. |
| QML | Exibir estado e receber intenção do usuário. Reutilizar controles quando houver ao menos dois usos reais. |

## Etapas e critérios de saída

1. **Fundação e leitura** — projeto independente, identificação na GUI, exportação da CLI e registro de hardware. A GUI consulta o slot e o nome do perfil ativo e distingue acesso negado de desconexão. No perfil v3.1 observado, os fragmentos 77 e 78 da resposta 0x22 contêm o nome em UTF-16LE (slot 1, “Geral”, firmware 6.9.3.0).
2. **Codec v3.1** — obter amostras consentidas ou sintéticas, testar truncamento, repetição divergente e versão desconhecida. Decodificar e recodificar uma amostra sem mudar um byte. Reunir a matriz de paridade com o Space Station.
3. **Primeira gravação** — fazer backup de um slot de teste escolhido, alterar um mapeamento, reler, reconectar, testar a ação e restaurar. Se a conexão cair durante gravação, reler antes de qualquer nova tentativa. Registrar diferenças geradas pelo próprio firmware.
4. **Paridade incremental** — entregar um grupo da tabela por vez, incluindo editor QML, testes do codec, comparação de bytes e teste físico. Começar por mapeamentos, seguir para analógicos/gatilhos, depois macros, movimento, motores e luz.
5. **Distribuição** — testar acesso por usuário, reconexão, teclado, mensagens, idiomas e AppImage em ambiente limpo. Publicar tabela de modelos/firmwares efetivamente testados.
6. **Atualizador** — investigar protocolo de bootloader e origem das imagens em separado. Exigir teste de recuperação antes de oferecer atualização pela GUI.

Cada mudança de protocolo deve registrar comando, firmware, entrada, resposta e teste que sustenta a interpretação. Usar dados sintéticos no Git, deixar backups pessoais em local/. Revisar diffs de bytes antes de ampliar o suporte de escrita. Referência inicial de enquadramento e consultas: https://github.com/uiltonlopes/flydigi-space-station-mac/tree/649b9f36cbba80deb7e7ac11309615d44f382a8e .

No ensaio físico seguinte, M1 acionou a seta para baixo no testador. A consulta posterior do slot 1 devolveu 04 no byte 67, única diferença em relação ao backup. A restauração foi confirmada nos 840 bytes. Ainda é preciso identificar como o firmware aplica o mapeamento à entrada ativa.

No teste de ativação do modelo 85 (6.9.3.0), a releitura após a escrita parcial confirmou M1 → A. O comando XInput `A5 50 05 00` recebeu a resposta `A5 50 05` e recarregou o original. Uma consulta independente encontrou o slot 1, byte 67 igual a 02 e zero diferenças nos 840 bytes em relação ao backup. Ativar depois de escrever, nessa sequência, descarta a edição. A sequência de persistência ainda precisa de validação.

No mesmo equipamento, o Padloom consultou a versão do slot com `A5 50 02 00` e enviou `A5 50 03 7F DB` para salvar. Intercalar a leitura completa entre a escrita parcial e o salvamento resultou em um ACK de sucesso, mas a ativação recarregou o original. Enviar o salvamento imediatamente após o ACK da escrita parcial produziu M1 = 04 e versão 7F DB. Após ativar o slot 1, a comparação integral confirmou diferenças apenas nos offsets 67 (02 → 04) e 226 (DA → DB). A restauração usa a versão 7F DA do backup.

Etapa 3 concluída neste firmware. O usuário confirmou no Gamepad Tester que M1 acionou A antes e depois da reconexão por cabo. O Padloom então restaurou M1 = 02 e a versão 7F DA, salvou e reativou o slot 1. A releitura integral coincidiu com o backup original.

Etapa 4, primeiro incremento: o editor QML exibe o destino de M1 e permite alternar entre A e direcional para baixo na combinação de firmware e slot validada. A GUI compara a leitura atual com a cópia exibida antes de escrever e usa a mesma operação de salvamento e verificação da CLI. A consulta da janela foi verificada por USB; seleção, salvamento e atualização da janela foram exercitados com backend simulado.

O segundo incremento da etapa 4 usa o mesmo editor para M1 e M2. No slot 1 “Geral”, modelo 85, firmware 6.9.3.0, o byte 70 (fragmento 7) continha 03, seta para a esquerda. A janela selecionou M2 e salvou A (04). A escrita parcial iniciou com `A5 23 07 01 A0 00`; o ACK de dados trouxe `01 04 00`. A releitura após ativação conferiu o perfil inteiro, incluindo M1 e os bytes vizinhos de M2. O teste sintético cobre os fragmentos distintos dos dois botões.

O usuário confirmou M2 → A no Gamepad Tester antes e depois de reconectar o cabo. A restauração devolveu M2 a 03 e a versão a 7F DA. A releitura após ativação coincidiu nos 840 bytes com o backup anterior ao ensaio.

O editor de remapeamento simples passou a cobrir as 22 entradas de jogo do Vader 4 Pro (IDs 0–21) e o destino de identidade FF. A tabela ocupa três bytes por entrada a partir do offset 13. Converter uma atribuição em simples substitui o destino e zera os dois campos de repetição. A escrita envia os fragmentos alterados da entrada com índices relativos e conserva o restante do perfil. O teste sintético reconstrói os 840 bytes para 22 origens × 23 destinos, incluindo entradas que cruzam o limite de fragmento e o retorno da versão de FFFF para 0000. M1 e M2 têm confirmação física; a cobertura dos demais pares foi verificada em memória.

Etapa 4, entrada ao vivo (0.2.0): a aba de analógicos e gatilhos consulta os seis eixos evdev do controle a cada 40 ms enquanto visível. Uma leitura física via QML mostrou limites de −32768 a 32767 para LX/LY/RX/RY e de 0 a 255 para LT/RT. O ensaio validou a aquisição e o fechamento do monitor ao trocar de aba. Medidas de percurso físico e ajuste de zonas mortas ficam para o incremento seguinte.


## Ensaio no firmware 6.9.3.3

No Vader 4 Pro modelo 85 por USB em XInput, os quatro slots foram lidos com 840 bytes por perfil. A iluminação e os ajustes globais também responderam à consulta. No slot ativo 3, gravei um nome temporário, reli o valor e restaurei o perfil original. A comparação final dos quatro slots com os backups confirmou todos os bytes. O firmware 6.9.3.3 exigiu confirmar o slot por consulta separada e aguardar a conclusão da gravação antes da reativação.
