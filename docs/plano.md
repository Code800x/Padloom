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

## Decisões de arquitetura

Qt Quick/QML cuida das telas. C++20 integra Qt e oferece tipos para as operações de domínio. Libusb mantém acesso ao protocolo já comprovado. CMake compila os componentes juntos. O frontend atual chama o leitor C existente via QProcess assíncrono. Assim já usa exatamente o caminho testado com o controle, sem bloquear a janela. O exportador Python continua disponível para reproduzir a leitura inicial.

Na primeira edição de perfil, extrair do leitor os limites abaixo e migrar GUI e CLI para os mesmos serviços. Evitar interpretar saída textual da CLI como contrato da futura API.

| Componente | Responsabilidade |
|---|---|
| Transporte USB | Descoberta, aquisição/liberação, prazos, transferência e erros de desconexão. Uma sessão exclusiva por dispositivo. |
| Protocolo clássico | Enquadrar comandos, validar resposta, remontar parcelas e relatar lacunas. Testável com bytes em memória. |
| Perfil | Decodificar campos conhecidos por versão. Manter bytes desconhecidos e limitar a escrita a campos validados. |
| Operações | Ler, exportar, comparar, aplicar e verificar alterações. Trabalhar com uma cópia editável e um original confirmado. |
| Adaptador Qt | Expor propriedades, progresso e erros para QML. Executar E/S fora da thread da interface. |
| QML | Exibir estado e receber intenção do usuário. Reutilizar controles quando houver ao menos dois usos reais. |

## Etapas e critérios de saída

1. **Fundação e leitura** — projeto independente, identificação na GUI, exportação da CLI e registro de hardware. Próximo incremento: mostrar o perfil na GUI e distinguir ausência de permissão de desconexão.
2. **Codec v3.1** — obter amostras consentidas ou sintéticas, testar truncamento, repetição divergente e versão desconhecida. Decodificar e recodificar uma amostra sem mudar um byte. Reunir a matriz de paridade com o Space Station.
3. **Primeira gravação** — fazer backup de um slot de teste escolhido, alterar um mapeamento, reler, reconectar, testar a ação e restaurar. Se a conexão cair durante gravação, reler antes de qualquer nova tentativa. Registrar diferenças geradas pelo próprio firmware.
4. **Paridade incremental** — entregar um grupo da tabela por vez, incluindo editor QML, testes do codec, comparação de bytes e teste físico. Começar por mapeamentos, seguir para analógicos/gatilhos, depois macros, movimento, motores e luz.
5. **Distribuição** — testar acesso por usuário, reconexão, teclado, mensagens, idiomas e AppImage em ambiente limpo. Publicar tabela de modelos/firmwares efetivamente testados.
6. **Atualizador** — investigar protocolo de bootloader e origem das imagens em separado. Exigir teste de recuperação antes de oferecer atualização pela GUI.

Cada mudança de protocolo deve registrar comando, firmware, entrada, resposta e teste que sustenta a interpretação. Usar dados sintéticos no Git, deixar backups pessoais em local/. Revisar diffs de bytes antes de ampliar o suporte de escrita. Referência inicial de enquadramento e consultas: https://github.com/uiltonlopes/flydigi-space-station-mac/tree/649b9f36cbba80deb7e7ac11309615d44f382a8e .
