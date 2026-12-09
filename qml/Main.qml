import "style"
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs as Files

ApplicationWindow {
    id: window
    width: 1100; height: 790
    minimumWidth: 690; minimumHeight: 490
    color: Theme.ink
    FontLoader { id: interfaceFont; source: "fonts/InterVariable.ttf" }
    font.family: interfaceFont.status===FontLoader.Ready ? interfaceFont.name : "DejaVu Sans"
    font.pixelSize: 13
    palette.windowText: Theme.text
    palette.text: Theme.text
    palette.buttonText: Theme.text
    palette.button: Theme.surface
    palette.window: Theme.surface
    palette.light: Theme.hover
    palette.dark: Theme.ink
    palette.placeholderText: Theme.muted
    palette.highlight: Theme.primaryStart
    palette.highlightedText: "#ffffff"
    palette.base: Theme.field
    palette.mid: Theme.stroke
    readonly property bool compact: width < 840
    readonly property var icons: ["profiles","buttons","sticks","triggers","gyro","vibe","macro","led","live","device"]
    visible: true
    title: "Padloom"
    readonly property var pages: [qsTr("Visão geral"),qsTr("Botões"),qsTr("Analógicos"),qsTr("Gatilhos"),qsTr("Giroscópio"),qsTr("Vibração"),qsTr("Macros"),qsTr("Iluminação"),qsTr("Entrada ao vivo"),qsTr("Dispositivo")]
    readonly property var activeAssignments: controller.activeAssignments
    property int page: 0
    property bool lightingReadQueued: false
    function requestLightingRead() {
        lightingReadQueued = true
        Qt.callLater(window.readQueuedLighting)
    }
    function readQueuedLighting() {
        if (page !== 7 || !lightingReadQueued || controller.busy) return
        lightingReadQueued = false
        controller.loadActiveLights()
    }
    property bool profileMapOpen: false
    onProfileMapOpenChanged: if (page === 0 && Theme.motionEnabled) pageReveal.restart()

    ParallelAnimation {
        id: pageReveal
        NumberAnimation {
            targets: [pageContents, pinnedGuideSlot]
            property: "opacity"
            from: 0.68; to: 1
            duration: Theme.standardMotion
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: pageOffset
            property: "y"
            from: 7; to: 0
            duration: Theme.standardMotion
            easing.type: Easing.OutCubic
        }
    }
    property int selectedTarget: -1
    property int chosenSlot: 1
    onPageChanged: {
        mappingDialog.close()
        controller.dismissSuccess()
        if (page === 0) historyItems = controller.backupHistory()
        if (page !== 8) testSource = -1
        axisMonitor.setActive(page === 8 || page === 6 || page === 2 || page === 3)
        if (scroll.contentItem) scroll.contentItem.contentY = 0
        if (Theme.motionEnabled) pageReveal.restart()
        if (page === 7) requestLightingRead()
        else lightingReadQueued = false
    }
    Component.onCompleted: {
        Theme.dark=controller.darkAppearance()
        historyItems=controller.backupHistory()
        controller.readProfile()
    }
    property int storedTurbo: 0
    property int storedRate: 0
    property int openingSlot: 0
    property int openingKey: 0
    property string reviewAfterSwitch: ""
    property string conflictKey: ""
    property var conflictBase: null
    function checkConflict(key,base) {
        if (!Drafts.conflicts(key,base)) return
        conflictKey=key; conflictBase=base; conflictDraft=Drafts.entries[key].value; conflict.open()
    }
    property var backupSummary: ({})
    property var pendingLightBackup: null
    property var historyItems: []
    property int testSource: -1
    property int testDestination: -1
    property bool testPassed: false
    property bool closeAfterOperation: false
    property string awaitingConflict: ""
    property var conflictDraft: null
    function testMapping() {
        const key=source.currentIndex, dest=controller.currentTarget
        testSource=key; testDestination=dest===255 ? key : dest; testPassed=false; page=8
    }
    Connections {
        target: axisMonitor
        function onOutputPressed(key) { if (page===8 && testSource>=0 && key===testDestination) testPassed=true }
    }
    function saveMapping(remove) { controller.applyMapping(selectedTarget,turbo.currentIndex,rate.value,remove) }
    function requestMapping() {
        if (controller.currentTarget===32 && controller.macroFor(source.currentIndex).exists) macroChoice.open()
        else saveMapping(false)
    }
    property string previewKey: ""
    function previewDraft(key) {
        previewKey=key
        localDraft.open()
    }
    function draftDescription(key,v) {
        if(!key || v===undefined || v===null) return ""
        const type=key.split("/")[1]
        if(type==="device") return device.describeValues(v)
        if(type==="mapping") {
            const target=v[0]===255 ? qsTr("Função original") : controller.buttons[v[0]] || qsTr("Código %1").arg(v[0])
            return target+(v[1] ? " · Turbo "+v[2]+" Hz" : "")
        }
        if(type==="macro") {
            const events=macroPanel.decode(v[0] || "")
            if(!events) return String(v[0])
            const modes=[qsTr("Uma vez"),qsTr("Enquanto pressionado"),qsTr("Alternar")]
            const lines=events.map(e=>e.ms+" ms   ·   "+(e.down ? qsTr("Pressionar") : qsTr("Soltar"))+" "+controller.buttons[e.key])
            return [qsTr("%1 eventos").arg(events.length)+"   ·   "+(modes[v[1]] || "")].concat(lines).join("\n")
        }
        if(type==="light") return (lights.names[v[0]] || qsTr("Padrão"))+" · "+v[1]+"% · "+qsTr("ciclo %1").arg(v[2])+"\n"+(v[3] || []).join(" ")
        return Array.isArray(v) ? v.join(" · ") : String(v)
    }
    function reviewAction(key) {
        const slot=Number(key.split("/")[0])
        return slot && slot!==controller.slot ? qsTr("Ativar %1 e revisar").arg(controller.slotNames[slot-1]) : qsTr("Revisar")
    }
    property bool closingRequested: false
    function mappingBase() { return [controller.currentTarget,storedTurbo,Math.max(1,storedRate)] }
    function mappingSummary(target, mode, hz) {
        const destination = target===255 ? qsTr("%1 (original)").arg(source.currentText)
            : controller.buttons[target] || controller.targetLabel
        const repetition = mode>0 ? turbo.options[mode]+" · "+hz+" Hz" : qsTr("Turbo desligado")
        return destination+"  ·  "+repetition
    }
    function featureSummary() {
        switch (page) {
        case 1:
            return controller.slot
                ? qsTr("%1 · %2").arg(source.currentText).arg(controller.targetLabel)
                : qsTr("Remapeamento, turbo e saída local para teclado e mouse.")
        case 2:
            return qsTr("Curva de resposta, zona morta e circularidade.")
        case 3:
            return qsTr("Curso, zona morta e resposta de LT e RT.")
        case 4:
            return controller.editable && settings.draft.length
                ? qsTr("Destino: %1").arg(settings.options(0)[settings.draft[0]] || qsTr("Código %1").arg(settings.draft[0]))
                : qsTr("Destino, sensibilidade e ativação por movimento.")
        case 5:
            return qsTr("Intensidade das empunhaduras e dos gatilhos.")
        case 6:
            return controller.editable && macroPanel.steps.length
                ? qsTr("%1 eventos · %2 ms").arg(macroPanel.steps.length).arg(macroPanel.duration)
                : qsTr("Grave ou edite uma sequência de botões.")
        case 7:
            return lights.loaded && controller.editable
                ? qsTr("%1 · Brilho %2%").arg(lights.savedEffect).arg(lights.current[1])
                : qsTr("Efeitos, cores e brilho da faixa frontal.")
        case 8:
            if (!livePanel.connected) return qsTr("Teste botões, analógicos e gatilhos em tempo real.")
            const count=livePanel.pressedKeys.length
            if (count === 0) return qsTr("Controle detectado · Nenhum botão pressionado")
            if (count === 1) return qsTr("Controle detectado · 1 botão pressionado")
            return qsTr("Controle detectado · %1 botões pressionados").arg(count)
        case 9:
            return controller.installedFirmware ? qsTr("Firmware %1 · Vader 4 Pro").arg(controller.installedFirmware)
                : qsTr("Acesso USB, calibração e firmware.")
        default: return ""
        }
    }
    function relatedPages() {
        const destinations = [[], [6, 8], [3, 8], [2, 5], [8, 9], [3, 8], [1, 8], [0, 9], [1, 9], [8, 0]]
        return destinations[page].map(index => ({page: index, title: pages[index]}))
    }
    function rememberMapping() {
        Drafts.put(Drafts.key("mapping",source.currentIndex),mappingBase(),[selectedTarget,turbo.currentIndex,turbo.currentIndex ? rate.value : mappingBase()[2]],qsTr("Botão · %1").arg(source.currentText))
    }
    function previewFile(path,light,originSlot=0) {
        backupSummary=controller.previewBackup(path,light)
        if (backupSummary.path) {
            confirmImport.originSlot=originSlot
            confirmImport.open()
        }
    }
    function openMappingEditor(key) {
        source.currentIndex = key
        controller.selectButton(key)
        if (!controller.editable || controller.busy) return
        mappingDialog.open()
        checkConflict(Drafts.key("mapping", key), mappingBase())
    }
    function openDraft(key) {
        const [slot,kind,index]=key.split("/")
        if (!controller.editable || controller.busy) return
        if (+slot && +slot!==controller.slot) {
            reviewAfterSwitch=key; openingSlot=+slot; controller.switchSlot(+slot); return
        }
        const i=Number(index)
        if (kind==="name") { page=0; controller.inspectSlot(controller.slot); titleField.forceActiveFocus() }
        if (kind==="mapping") openMappingEditor(i)
        else if (kind==="section") { page=i<2?2:i<4?3:i===4?4:5; side.currentIndex=i%2; settings.reload() }
        else if (kind==="macro") { page=6; macroPanel.openKey(i) }
        else if (kind==="light") {
            page=7
            awaitingConflict=key
            requestLightingRead()
        }
        else if (kind==="device") { page=9; device.tab=0; if (!controller.hardware.length) { awaitingConflict=key; controller.queryHardware() } }
        if (kind==="name") checkConflict(key,profileName())
        if (kind==="section") checkConflict(key,settings.original)
        if (kind==="macro") checkConflict(key,[macroPanel.original,macroPanel.originalMode])
        if (kind==="device" && controller.hardware.length) checkConflict(key,device.base)
    }
    onClosing: close => {
        if (controller.busy) { close.accepted=false; waitingClose.open(); return }
        if (Drafts.keys.length) { close.accepted=false; closingRequested=true; review.open() }
    }
    function refreshMapping() {
        selectedTarget = controller.currentTarget
        const mode=controller.field(14+3*source.currentIndex)
        storedTurbo = mode===1 || mode===2 ? mode : 0
        storedRate = controller.field(15+3*source.currentIndex)
        turbo.currentIndex = storedTurbo
        const restored=Drafts.restore(Drafts.key("mapping",source.currentIndex),mappingBase())
        selectedTarget=restored[0]; turbo.currentIndex=restored[1]; rate.value=restored[2]
    }
    function profileName() { return (controller.slotNames[controller.slot-1] || "").split(" · ").slice(1).join(" · ") }
    function refreshName() {
        const base=profileName(), restored=Drafts.restore(Drafts.key("name",0),base)
        titleField.text=restored===base ? "" : restored
    }
    function refresh() {
        refreshName()
        refreshMapping()
        chosenSlot = Math.max(1,controller.viewedSlot)
        macroPanel.reload()
        if (openingSlot && !controller.busy && controller.slot===openingSlot && !controller.stale) {
            openingSlot=0
            const key=reviewAfterSwitch; reviewAfterSwitch=""
            if (key) openDraft(key)
            else openMappingEditor(openingKey)
        }

    }
    Connections {
        target: controller
        function onProfileUpdated() {
            window.refresh()
            if (window.page === 7 && !controller.lightSettings.length && controller.editable)
                window.requestLightingRead()
        }
        function onSelectionChanged() { window.refreshMapping() }
        function onBackupsChanged() { if (window.page===0) window.historyItems=controller.backupHistory() }
        function onHardwareRead() {
            if (window.awaitingConflict===device.key || window.page===9) {
                window.awaitingConflict=""
                Qt.callLater(()=>{if(window.page===9) window.checkConflict(device.key,Array.from(controller.hardware))})
            }
        }
        function onChanged() {
            axisMonitor.setHostProfile(controller.stale ? 0 : controller.slot)
            if (window.lightingReadQueued && !controller.busy)
                Qt.callLater(window.readQueuedLighting)
            if (!controller.busy && (waitingClose.visible || window.closeAfterOperation)) {
                waitingClose.close()
                if(window.closeAfterOperation) Qt.callLater(()=>{ if(!controller.busy && window.closeAfterOperation) {window.closeAfterOperation=false; window.close()} })
            }
            if (controller.stale && !controller.busy) { window.openingSlot=0; window.reviewAfterSwitch=""; window.awaitingConflict=""; window.pendingLightBackup=null; window.chosenSlot=controller.viewedSlot } }
        function onLightsRead() {
            window.lightingReadQueued = false
            const key=Drafts.key("light",0)
            if (window.awaitingConflict===key || window.page===7) {window.awaitingConflict=""; Qt.callLater(()=>{if(window.page===7 && key===Drafts.key("light",0)) window.checkConflict(key,controller.lightSignature)})}
            if (window.pendingLightBackup) {
                const backup=window.pendingLightBackup
                window.pendingLightBackup=null
                window.previewFile(backup.path,true,backup.slot)
            }
        }
    }
    Files.FileDialog {
        id: openProfile
        title: qsTr("Selecionar perfil v3.1")
        nameFilters: [qsTr("Perfil (*.bin)")]
        onAccepted: { window.previewFile(controller.localPath(selectedFile),false) }
    }
    Files.FileDialog {
        id: exportProfile
        fileMode: Files.FileDialog.SaveFile
        title: qsTr("Exportar cópia do perfil")
        defaultSuffix: "bin"
        nameFilters: [qsTr("Perfil (*.bin)")]
        onAccepted: controller.exportFile(controller.localPath(selectedFile))
    }
    Files.FileDialog {
        id: openLed
        title: qsTr("Restaurar backup de iluminação")
        nameFilters: [qsTr("Iluminação (*.led)")]
        onAccepted: {window.previewFile(controller.localPath(selectedFile),true)}
    }
    StudioDialog {
        id: waitingClose; modal: true; width: Math.min(window.width-40,420); anchors.centerIn: parent
        title: qsTr("Operação USB em andamento")
        contentItem: ColumnLayout {
            Label { text: controller.status; wrapMode: Text.Wrap; Layout.fillWidth: true }
            StudioButton { text: qsTr("Fechar ao terminar"); onClicked: {window.closeAfterOperation=true; waitingClose.close()} }
            StudioButton { text: qsTr("Continuar aqui"); onClicked: {window.closeAfterOperation=false; waitingClose.close()} }
        }
    }
    StudioDialog {
        id: mappingDialog
        modal: true
        focus: true
        closePolicy: Popup.CloseOnEscape
        width: Math.min(window.width - 40, 590)
        anchors.centerIn: parent
        title: qsTr("Configurar %1").arg(source.currentText)
        onOpened: if (!conflict.visible) destinationSelect.forceActiveFocus(Qt.PopupFocusReason)
        onClosed: mappingScroll.contentItem.contentY = 0

        contentItem: ColumnLayout {
            spacing: 10
            ScrollView {
                id: mappingScroll
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(mappingEditor.implicitHeight, window.height - 150)
                contentWidth: availableWidth
                contentHeight: mappingEditor.implicitHeight
                clip: true
                ColumnLayout {
                    id: mappingEditor
                    enabled: controller.editable && !controller.busy
                    width: mappingScroll.availableWidth
                    spacing: 10
                    RowLayout {
                        Layout.fillWidth: true; spacing: 14
                        ColumnLayout {
                            Layout.fillWidth: true; Layout.preferredWidth: 200
                            Label { text: qsTr("Botão de origem"); font.bold: true }
                            StudioSelect { id: source; Accessible.name: qsTr("Botão de origem"); Layout.fillWidth: true; model: controller.buttons; onActivated: n=>controller.selectButton(n) }
                        }
                        Label { text: "→"; color: Theme.secondary }
                        ColumnLayout {
                            Layout.fillWidth: true; Layout.preferredWidth: 200
                            Label { text: qsTr("Novo destino"); font.bold: true }
                            StudioSelect {
                                id: destinationSelect
                                Layout.fillWidth: true
                                model: [qsTr("Função original")].concat(Array.from(controller.buttons))
                                displayText: currentIndex<0 ? qsTr("Escolher destino…") : currentText
                                Accessible.name: qsTr("Novo destino")
                                currentIndex: selectedTarget===255 ? 0 : selectedTarget>=0 && selectedTarget<22 ? selectedTarget+1 : -1
                                onActivated: n=>{window.selectedTarget=n===0?255:n-1; window.rememberMapping()}
                            }
                        }
                    }
                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.faint }
                    Label { text: qsTr("Repetição (turbo)"); font.weight: Font.DemiBold }
                    GridLayout {
                        Layout.fillWidth: true
                        columns: width>=565 ? 2 : 1
                        columnSpacing: 18; rowSpacing: 6
                        StudioSegments {
                            id: turbo
                            options: [qsTr("Desligado"),qsTr("Enquanto pressionado"),qsTr("Alternar ao pressionar")]
                            Accessible.name: qsTr("Modo de repetição")
                            onActivated: index=>{ currentIndex=index; window.rememberMapping() }
                        }
                        RowLayout {
                            visible: turbo.currentIndex>0
                            Label { text: qsTr("Frequência"); color: Theme.secondary }
                            StudioSpinBox {
                                id: rate; editable: true; from: 1; to: 30
                                Accessible.name: qsTr("Acionamentos por segundo")
                                onValueModified: window.rememberMapping()
                            }
                            Label { text: "Hz"; color: Theme.secondary }
                        }
                    }
                    Pane {
                        visible: mappingActions.dirty
                        Layout.fillWidth: true; padding: 10
                        background: Rectangle { color: Theme.surface; radius: Theme.controlRadius; border.color: Theme.panelBorder }
                        contentItem: GridLayout {
                            columns: 2; columnSpacing: 12; rowSpacing: 4
                            Label { text: qsTr("No controle"); color: Theme.secondary }
                            Label {
                                Layout.fillWidth: true; wrapMode: Text.Wrap
                                text: window.mappingSummary(controller.currentTarget,window.storedTurbo,window.storedRate)
                            }
                            Label { text: qsTr("Ao salvar"); color: Theme.accent; font.weight: Font.DemiBold }
                            Label {
                                Layout.fillWidth: true; wrapMode: Text.Wrap; font.weight: Font.DemiBold
                                text: window.mappingSummary(window.selectedTarget,turbo.currentIndex,rate.value)
                            }
                        }
                    }
                    RowLayout {
                        id: mappingActions
                        readonly property bool dirty: selectedTarget!==controller.currentTarget
                            || turbo.currentIndex!==window.storedTurbo
                            || (turbo.currentIndex>0 && rate.value!==window.storedRate)
                        StudioButton { primary: true; text: qsTr("Salvar no slot %1").arg(controller.slot)
                            enabled: parent.dirty && (selectedTarget===255 || selectedTarget>=0 && selectedTarget<22)
                            onClicked: window.requestMapping()
                        }
                        StudioButton { visible: parent.dirty; text: qsTr("Desfazer edição"); onClicked: { Drafts.drop(Drafts.key("mapping",source.currentIndex)); window.refreshMapping() } }
                    }
                }
            }
            Label {
                Layout.fillWidth: true
                visible: controller.busy || controller.stale
                text: controller.status
                color: Theme.secondary
                wrapMode: Text.Wrap
            }
            StudioButton {
                Layout.alignment: Qt.AlignRight
                text: qsTr("Fechar")
                onClicked: mappingDialog.close()
            }
        }
    }
    StudioDialog {
        id: macroChoice; modal: true; width: Math.min(window.width-40,440); anchors.centerIn: parent
        title: qsTr("Substituir a macro de %1?").arg(source.currentText)
        contentItem: ColumnLayout {
            StudioButton { text: qsTr("Remover macro e liberar espaço"); onClicked: {macroChoice.close(); window.saveMapping(true)} }
            StudioButton { text: qsTr("Manter sequência desativada"); onClicked: {macroChoice.close(); window.saveMapping(false)} }
            StudioButton { text: qsTr("Cancelar"); onClicked: macroChoice.close() }
        }
    }
    function conflictText(draft) {
        if (!conflictKey || conflictDraft===null) return ""
        const value=draft ? conflictDraft : conflictBase
        if (conflictKey===device.key) return device.describeValues(value)
        if (conflictKey.includes("/light/")) {
            const v=draft ? value : Array.from(controller.lightSettings)
            const effect=draft && !v[0] ? qsTr("Manter efeito") : lights.names[v[0]] || qsTr("Padrão")
            return effect+" · "+v[1]+"% · "+qsTr("ciclo %1").arg(v[2])+"\n"+(draft ? (v[3] || []) : Array.from(controller.lightPalette)).join(" ")
        }
        return draftDescription(conflictKey,value)
    }
    StudioDialog {
        id: confirmImport; title: qsTr("Revisar restauração")
        modal: true; anchors.centerIn: parent; width: Math.min(window.width-60,540)
        property bool showPath: false
        property int originSlot: 0
        onOpened: showPath=false
        contentItem: ColumnLayout {
            spacing: 8
            Label { text: qsTr("Destino no controle"); color: Theme.secondary }
            Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: window.backupSummary.destination || ""
                textFormat: Text.PlainText
                font.pixelSize: 18
                font.weight: Font.DemiBold
            }
            Label {
                visible: confirmImport.originSlot > 0
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: confirmImport.originSlot === controller.slot ? Theme.secondary : Theme.warm
                text: qsTr("Cópia de origem · Slot %1").arg(confirmImport.originSlot)
            }
            RowLayout {
                Layout.fillWidth: true
                Label {
                    Layout.fillWidth: true; elide: Text.ElideMiddle; textFormat: Text.PlainText
                    text: window.backupSummary.fileName || ""
                }
                StudioButton { text: confirmImport.showPath ? qsTr("Ocultar caminho") : qsTr("Ver caminho"); onClicked: confirmImport.showPath=!confirmImport.showPath }
            }
            ReviewText {
                visible: confirmImport.showPath; Layout.fillWidth: true; heightLimit: 56
                text: window.backupSummary.path || ""; Accessible.name: qsTr("Caminho do backup")
            }
            ReviewText {
                Layout.fillWidth: true; heightLimit: Math.min(130,window.height*0.24)
                text: window.backupSummary.summary || ""; Accessible.name: qsTr("Conteúdo do backup")
            }
            Label {
                Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.secondary
                text: window.backupSummary.identical ? qsTr("O slot já contém esses valores.") : qsTr("O estado atual será copiado para os backups antes da gravação.")
            }
            RowLayout {
                Layout.alignment: Qt.AlignRight
                StudioButton { text: window.backupSummary.identical ? qsTr("Fechar") : qsTr("Cancelar"); onClicked: confirmImport.reject() }
                StudioButton { visible: !window.backupSummary.identical; primary: true; text: qsTr("Restaurar no slot %1").arg(controller.slot); onClicked: confirmImport.accept() }
            }
        }
        onAccepted: if (!window.backupSummary.identical) controller.restorePreview()
    }
    StudioDialog {
        id: conflict; title: qsTr("O valor no controle mudou"); modal: true; anchors.centerIn: parent
        width: Math.min(window.width-40,500)
        contentItem: ColumnLayout {
            Label { Layout.fillWidth: true; wrapMode: Text.Wrap; text: qsTr("O rascunho foi criado a partir de outra leitura. Confira a nova configuração antes de salvar.") }
            RowLayout {
                Layout.fillWidth: true
                Repeater {
                    model: [qsTr("No controle"),qsTr("No rascunho")]
                    ColumnLayout {
                        required property int index
                        required property string modelData
                        Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.alignment: Qt.AlignTop
                        Label { text: modelData; font.bold: true }
                        ReviewText { Layout.fillWidth: true; heightLimit: Math.min(172,window.height*0.32); text: window.conflictText(index===1); Accessible.name: modelData }
                    }
                }
            }
            StudioButton { text: qsTr("Usar valores do controle"); onClicked: { Drafts.drop(window.conflictKey); conflict.close(); window.openDraft(window.conflictKey) } }
            StudioButton { text: qsTr("Recuperar rascunho para editar"); onClicked: {
                const key=window.conflictKey, item=Drafts.entries[key]
                if (item) {
                    let value=item.value
                    if (key===device.key) {
                        const prior=JSON.parse(item.base)
                        value=window.conflictBase.map((n,i)=>prior[i]===value[i] ? n : value[i])
                    }
                    Drafts.put(key,window.conflictBase,value,item.label)
                }
                conflict.close(); if (key===device.key) device.reload(); if (key.includes("/light/")) lights.reload(); window.openDraft(key)
            } }
        }
    }
    StudioDialog {
        id: localDraft; modal: true; width: Math.min(window.width-50,460); anchors.centerIn: parent
        title: Drafts.entries[previewKey]?.label || qsTr("Rascunho")
        contentItem: ColumnLayout {
            Label { text: previewKey.startsWith("0/") ? qsTr("Dispositivo · todos os perfis") : controller.slotNames[Number(previewKey.split("/")[0])-1] || ""; color: Theme.secondary }
            ReviewText { Layout.fillWidth: true; heightLimit: Math.min(220,window.height*0.42); text: window.draftDescription(previewKey,Drafts.entries[previewKey]?.value); Accessible.name: qsTr("Conteúdo do rascunho") }
            RowLayout {
                Layout.alignment: Qt.AlignRight
                StudioButton { text: qsTr("Voltar"); onClicked: localDraft.close() }
                StudioButton { primary: true; text: window.reviewAction(previewKey); enabled: controller.editable && !controller.busy; onClicked: {localDraft.close(); review.close(); window.openDraft(previewKey)} }
            }
        }
    }
    StudioDialog {
        id: review; title: qsTr("Alterações pendentes"); modal: true; anchors.centerIn: parent
        width: Math.min(window.width-50,540)
        property string discardedKey: ""
        property var discardedEntry: null

        function reloadEditors() {
            window.refresh()
            settings.reload()
            lights.reload()
            device.reload()
        }
        function discard(key) {
            discardedKey=key
            discardedEntry=Drafts.entries[key]
            Drafts.drop(key)
            reloadEditors()
            Qt.callLater(() => { if (review.opened && undoDiscard.visible) undoDiscard.forceActiveFocus() })
        }
        function restoreDiscard() {
            if (!discardedEntry) return
            Drafts.put(discardedKey,JSON.parse(discardedEntry.base),discardedEntry.value,discardedEntry.label)
            discardedKey=""
            discardedEntry=null
            reloadEditors()
        }
        contentItem: ColumnLayout {
            Label {
                text: Drafts.keys.length ? qsTr("Abra um rascunho para revisar e salvar no controle.") : qsTr("Nenhuma alteração pendente.")
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
            ScrollView {
                Layout.fillWidth: true; Layout.preferredHeight: Math.min(250,window.height*0.44,records.implicitHeight); contentWidth: availableWidth; clip: true
                Column {
                    id: records; width: parent.width; spacing: 6
                    Repeater {
                        model: Drafts.keys
                        RowLayout {
                            required property string modelData
                            width: parent.width
                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 1
                                Label { Layout.fillWidth: true; wrapMode: Text.Wrap; text: Drafts.entries[modelData]?.label || ""; font.weight: Font.DemiBold }
                                Label { Layout.fillWidth: true; elide: Text.ElideRight; font.pixelSize: 12; color: Theme.secondary; text: modelData.startsWith("0/") ? qsTr("Dispositivo · todos os perfis") : controller.slotNames[Number(modelData.split("/")[0])-1] || "" }
                            }
                            StudioButton { text: qsTr("Revisar"); Accessible.name: qsTr("Revisar %1").arg(Drafts.entries[modelData]?.label || ""); onClicked: { if (+modelData.split("/")[0] && +modelData.split("/")[0]!==controller.slot) window.previewDraft(modelData); else if(controller.editable && !controller.busy) {review.close(); window.openDraft(modelData)} else window.previewDraft(modelData) } }
                            StudioButton {
                                text: qsTr("Descartar")
                                Accessible.name: qsTr("Descartar %1").arg(Drafts.entries[modelData]?.label || "")
                                onClicked: review.discard(modelData)
                            }
                        }
                    }
                }
            }
            RowLayout {
                visible: !!review.discardedEntry
                Layout.fillWidth: true
                Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: qsTr("Rascunho descartado · %1").arg(review.discardedEntry?.label || "")
                }
                StudioButton {
                    id: undoDiscard
                    text: qsTr("Desfazer")
                    Accessible.name: qsTr("Desfazer descarte do rascunho")
                    onClicked: review.restoreDiscard()
                }
            }
            RowLayout {
                StudioButton { text: Drafts.keys.length ? qsTr("Continuar editando") : qsTr("Fechar"); onClicked: review.close() }
                StudioButton { visible: window.closingRequested; text: Drafts.keys.length ? qsTr("Descartar tudo e sair") : qsTr("Sair"); onClicked: {Drafts.entries={}; review.close(); window.close()} }
            }
        }
        onClosed: {
            discardedKey=""
            discardedEntry=null
            window.closingRequested=false
        }
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Theme.ink }
            GradientStop { position: 0.65; color: Theme.ink }
            GradientStop { position: 1; color: Theme.canvasEdge }
        }
        RowLayout {
            anchors.fill: parent
            spacing: 0

            Rectangle {
                id: navigationRail
                Layout.preferredWidth: window.compact ? 156 : 190
                Layout.fillHeight: true
                color: Theme.chrome

                Rectangle {
                    anchors.right: parent.right
                    height: parent.height
                    width: 1
                    color: Theme.panelBorder
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: window.compact ? 8 : 12
                    spacing: 2

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 5
                        Layout.bottomMargin: window.height < 610 ? 9 : 17
                        Layout.leftMargin: 3
                        spacing: 9

                        Rectangle {
                            Layout.preferredWidth: 33
                            Layout.preferredHeight: 33
                            radius: 11
                            color: Theme.dark ? Theme.selection : "#542e8b"
                            border.color: Theme.panelBorder
                            Image {
                                anchors.centerIn: parent
                                source: "art/logo.png"
                                width: 21
                                height: 21
                                mipmap: true
                            }
                        }
                        Label {
                            text: "Padloom"
                            font.pixelSize: 21
                            font.weight: Font.DemiBold
                        }
                    }

                    Repeater {
                        id: navigationItems
                        model: window.pages
                        ColumnLayout {
                            id: navigationItem
                            required property int index
                            required property string modelData
                            readonly property alias button: nav
                            Layout.fillWidth: true
                            spacing: 2

                            Label {
                                visible: navigationItem.index === 0 || navigationItem.index === 8
                                Layout.leftMargin: 9
                                Layout.topMargin: navigationItem.index === 8 ? 7 : 2
                                Layout.bottomMargin: 3
                                text: navigationItem.index === 0 ? qsTr("Configuração") : qsTr("Controle")
                                color: Theme.muted
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }

                            AbstractButton {
                                id: nav
                                Layout.fillWidth: true
                                implicitHeight: window.height < 610 ? 30 : 38
                                readonly property bool selected: window.page === navigationItem.index
                                text: navigationItem.modelData
                                hoverEnabled: true
                                Accessible.role: Accessible.PageTab
                                Accessible.checkable: true
                                Accessible.checked: selected
                                onClicked: window.page = navigationItem.index
                                Keys.onPressed: event => {
                                    const index = navigationItem.index
                                    let next = index
                                    switch (event.key) {
                                    case Qt.Key_Up: next = Math.max(0, index - 1); break
                                    case Qt.Key_Down: next = Math.min(navigationItems.count - 1, index + 1); break
                                    case Qt.Key_Home: next = 0; break
                                    case Qt.Key_End: next = navigationItems.count - 1; break
                                    case Qt.Key_Return:
                                    case Qt.Key_Enter: clicked(); break
                                    default: return
                                    }
                                    if (next !== index)
                                        navigationItems.itemAt(next).button.forceActiveFocus(Qt.TabFocusReason)
                                    event.accepted = true
                                }
                                background: Rectangle {
                                    radius: Theme.controlRadius
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop {
                                            position: 0
                                            color: nav.selected || nav.down ? Theme.selection : nav.hovered ? Theme.hover : "transparent"
                                            Behavior on color { ColorAnimation { duration: Theme.quickMotion } }
                                        }
                                        GradientStop {
                                            position: 1
                                            color: nav.selected ? Theme.surface : "transparent"
                                            Behavior on color { ColorAnimation { duration: Theme.quickMotion } }
                                        }
                                    }
                                    border.color: nav.visualFocus ? Theme.focus : nav.selected ? Theme.panelBorder : "transparent"
                                    border.width: nav.visualFocus ? 2 : 1
                                    Rectangle {
                                        opacity: nav.selected ? 1 : 0
                                        scale: nav.selected || !Theme.motionEnabled ? 1 : 0.5
                                        Behavior on opacity { NumberAnimation { duration: Theme.quickMotion } }
                                        Behavior on scale { NumberAnimation { duration: Theme.standardMotion; easing.type: Easing.OutCubic } }
                                        anchors.left: parent.left
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 3
                                        height: parent.height - 15
                                        radius: 1.5
                                        color: Theme.accent
                                    }
                                }
                                contentItem: RowLayout {
                                    spacing: 9
                                    Image {
                                        Layout.leftMargin: 10
                                        Layout.preferredWidth: 17
                                        Layout.preferredHeight: 17
                                        source: (Theme.dark ? "art/" : "art/light/") + window.icons[navigationItem.index] + ".png"
                                        mipmap: true
                                    }
                                    Label {
                                        Layout.fillWidth: true
                                        Layout.rightMargin: 7
                                        text: nav.text
                                        color: nav.selected ? Theme.accent : Theme.text
                                        font.weight: nav.selected ? Font.DemiBold : Font.Normal
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 58
                    color: Theme.chrome
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.panelBorder }
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: window.compact ? 14 : 18; anchors.rightMargin: window.compact ? 12 : 16
                        Rectangle {
                            Layout.preferredWidth: 7
                            Layout.preferredHeight: 7
                            radius: 4
                            color: controller.usbAccessDenied ? Theme.errorText : controller.stale ? Theme.warm
                                : controller.slot ? Theme.signalColor : Theme.muted
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Label {
                                text: "Vader 4 Pro"
                                font.weight: Font.DemiBold
                                font.pixelSize: 15
                            }
                            Label {
                                objectName: "connectionSummary"
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                color: Theme.secondary
                                font.pixelSize: 11
                                text: {
                                    if (controller.busy) return qsTr("Consultando controle…")
                                    if (controller.usbAccessDenied) return qsTr("Acesso USB negado")
                                    if (controller.stale) return qsTr("Leitura desatualizada · Slot %1").arg(controller.slot)
                                    if (!controller.slot) return qsTr("Perfil indisponível")
                                    if (!controller.editable) return qsTr("Somente leitura · Slot %1").arg(controller.slot)
                                    return (window.page>=1 && window.page<=7 ? qsTr("Editando · %1") : qsTr("Ativo · %1"))
                                        .arg(controller.slotNames[controller.slot-1])
                                    }
                            }
                        }
                        Rectangle {
                            objectName: "themeSelector"
                            implicitWidth: switchRow.implicitWidth+6; implicitHeight: 35; radius: Theme.cardRadius
                            color: Theme.field; border.color: Theme.stroke
                            Row {
                                id: switchRow; anchors.centerIn: parent; spacing: 2
                                Repeater {
                                    model: [qsTr("Claro"),qsTr("Escuro")]
                                    AbstractButton {
                                        id: choice
                                        required property int index
                                        required property string modelData
                                        implicitWidth: 58; implicitHeight: 29; text: modelData
                                        checked: Theme.dark===(index===1)
                                        Accessible.name: qsTr("Tema %1").arg(modelData)
                                        onClicked: { Theme.dark=index===1; controller.storeDarkAppearance(Theme.dark) }
                                        background: Rectangle { radius: Theme.insetRadius; color: choice.checked ? Theme.selection : "transparent"; border.color: choice.visualFocus ? Theme.focus : choice.checked ? Theme.stroke : "transparent" }
                                        contentItem: Text { text: choice.text; font.pixelSize: 12; color: choice.checked ? Theme.accent : Theme.secondary; font.weight: choice.checked ? Font.DemiBold : Font.Normal; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                                    }
                                }
                            }
                        }
                        Item {
                            Layout.preferredWidth: 24; Layout.preferredHeight: 24
                            BusyIndicator { anchors.fill: parent; running: controller.busy; visible: running }
                        }
                        StudioButton {
                            objectName: "refreshProfiles"
                            primary: controller.usbAccessDenied || controller.stale || !controller.slot
                            text: controller.stale || (!controller.slot && !controller.busy) ? qsTr("Tentar novamente") : qsTr("Consultar perfil")
                            enabled: !controller.busy
                            onClicked: controller.readProfile()
                        }
                    }
                }
                RowLayout {
                    id: workArea
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    readonly property int contentMargin: Math.max(window.compact ? 12 : 22, Math.round((width - 1320) / 2))
                    readonly property int pageTopMargin: window.compact ? 12 : 18
                    readonly property bool pinGuide: window.page > 0 && width - 2 * contentMargin >= 795
                    spacing: pinGuide ? 12 : 0

                    ColumnLayout {
                        id: pinnedGuideSlot
                        visible: workArea.pinGuide
                        Layout.preferredWidth: 211
                        Layout.leftMargin: workArea.contentMargin
                        Layout.topMargin: workArea.pageTopMargin
                        Layout.alignment: Qt.AlignTop
                    }

                    ScrollView {
                        id: scroll
                        Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                        contentWidth: availableWidth
                        ColumnLayout {
                            id: pageContents
                            width: scroll.availableWidth
                            transform: Translate { id: pageOffset }
                            readonly property int margin: workArea.contentMargin
                            spacing: 14
                            Label {
                                visible: window.page === 0
                                Layout.leftMargin: parent.margin
                                Layout.topMargin: window.compact ? 14 : 20
                                text: window.profileMapOpen ? qsTr("Perfis do controle") : window.pages[0]
                                font.pixelSize: window.compact ? 27 : 36
                                font.weight: Font.DemiBold
                            }
                            ColumnLayout {
                                id: workspaceControls
                                Layout.fillWidth: true
                                Layout.leftMargin: workArea.pinGuide ? 0 : workArea.contentMargin
                                Layout.rightMargin: workArea.contentMargin
                                Layout.topMargin: window.page === 0 ? 0 : workArea.pageTopMargin
                                Layout.bottomMargin: 16
                                spacing: 10

                                FeatureWorkspace {
                                    id: featureWorkspace
                                    parent: workArea.pinGuide ? pinnedGuideSlot : workspaceControls
                                    visible: window.page > 0
                                    Layout.fillWidth: true
                                    compact: !workArea.pinGuide
                                    feature: window.page
                                    heading: window.pages[window.page]
                                    summary: window.featureSummary()
                                    related: window.relatedPages()
                                    onOpenPage: next => window.page=next
                                }
                                Panel {
                                    framed: window.page !== 0
                                    padding: framed ? (window.compact ? 15 : 22) : 0
                                    Layout.alignment: Qt.AlignTop
                                    contentItem: ColumnLayout {
                                        spacing: 13
                                        Label {
                                            id: profileAvailability
                                            visible: !controller.editable && window.page !== 8
                                            text: {
                                                if (controller.busy) return qsTr("Lendo o controle…")
                                                if (controller.usbAccessDenied)
                                                    return qsTr("O Linux bloqueou o acesso ao controle. Selecione Conceder acesso USB e autentique-se.")
                                                if (controller.stale) return qsTr("Consulte o perfil para voltar a editar.")
                                                if (controller.slot)
                                                    return qsTr("O firmware %1 permite consultar o perfil ativo. A edição e a consulta dos outros slots estão disponíveis nos firmwares 6.9.3.0 e 6.9.3.3 do modelo 85.").arg(controller.installedFirmware)
                                                return qsTr("Conecte o Vader 4 Pro por cabo em modo XInput e selecione Tentar novamente.")
                                            }
                                            wrapMode: Text.Wrap; Layout.fillWidth: true
                                        }
                                RowLayout {
                                    visible: window.page !== 8 && (controller.usbAccessDenied || controller.usbSetupRunning)
                                    Layout.fillWidth: true
                                    StudioButton {
                                        objectName: "grantUsbAccess"
                                        text: controller.usbSetupRunning ? qsTr("Aplicando regra…") : qsTr("Conceder acesso USB")
                                        enabled: !controller.busy && !controller.usbSetupRunning
                                        onClicked: controller.grantUsbAccess()
                                    }
                                    Label {
                                        Layout.fillWidth: true
                                        visible: text.length > 0
                                        wrapMode: Text.Wrap
                                        textFormat: Text.PlainText
                                        text: controller.usbSetupStatus
                                    }
                                }
                                ColumnLayout {
                                    spacing: 13; Layout.fillWidth: true; visible: page===0; enabled: !controller.busy
                                    GridLayout {
                                        id: profileGrid
                                        visible: controller.slot>0
                                        Layout.fillWidth: true
                                        columns: width<480 ? 2 : 4
                                        columnSpacing: 8
                                        rowSpacing: 8
                                        Repeater {
                                            id: slotCards
                                            model: controller.slotNames
                                            AbstractButton {
                                                id: slotTile
                                                required property int index
                                                required property string modelData
                                                Layout.fillWidth: true; Layout.preferredWidth: 100
                                                horizontalPadding: window.compact ? 10 : 14
                                                verticalPadding: window.compact ? 8 : 10
                                                implicitHeight: Math.max(60,implicitContentHeight+topPadding+bottomPadding)
                                                visible: controller.editable || controller.slot===index+1
                                                hoverEnabled: true; enabled: controller.editable
                                                readonly property bool inUse: controller.slot===index+1 && !controller.stale
                                                Accessible.name: modelData+(inUse ? qsTr(", em uso") : "")
                                                Accessible.checked: chosenSlot===index+1
                                                ToolTip.delay: 550
                                                ToolTip.visible: profileTitle.truncated && (hovered || visualFocus)
                                                ToolTip.text: modelData
                                                onClicked: { window.chosenSlot=index+1; controller.inspectSlot(index+1) }
                                                background: Rectangle {
                                                    radius: Theme.cardRadius
                                                    color: chosenSlot===index+1 ? Theme.selection : slotTile.hovered ? Theme.hover : Theme.panel
                                                    border.color: chosenSlot===index+1 || slotTile.visualFocus ? Theme.accent : Theme.panelBorder
                                                    border.width: slotTile.visualFocus ? 2 : 1
                                                }
                                                contentItem: Item {
                                                    implicitHeight: labels.implicitHeight
                                                    Column {
                                                        id: labels
                                                        width: parent.width; anchors.verticalCenter: parent.verticalCenter
                                                        spacing: 4
                                                        Item {
                                                            width: parent.width
                                                            height: Math.max(slotNumber.implicitHeight,activeLabel.implicitHeight)
                                                            Label {
                                                                id: slotNumber
                                                                anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                                                                anchors.right: activeLabel.visible ? activeLabel.left : parent.right
                                                                anchors.rightMargin: activeLabel.visible ? 4 : 0
                                                                text: qsTr("Slot %1").arg(index+1)
                                                                font.pixelSize: 11; color: Theme.secondary; elide: Text.ElideRight
                                                            }
                                                            Label {
                                                                id: activeLabel
                                                                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                                                visible: slotTile.inUse; text: qsTr("Em uso")
                                                                font.pixelSize: 11; font.weight: Font.DemiBold; color: Theme.accent
                                                            }
                                                        }
                                                        Label {
                                                            id: profileTitle
                                                            width: parent.width; elide: Text.ElideRight
                                                            text: slotTile.modelData.split(" · ").slice(1).join(" · ") || "—"
                                                            textFormat: Text.PlainText
                                                            font.pixelSize: window.compact ? 15 : 17; font.weight: Font.DemiBold
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                    RowLayout {
                                        visible: controller.slot>0 && chosenSlot===controller.viewedSlot && chosenSlot!==controller.slot
                                        Layout.fillWidth: true
                                        spacing: 12
                                        Label {
                                            Layout.fillWidth: true
                                            wrapMode: Text.Wrap
                                            color: Theme.secondary
                                            text: qsTr("Você está consultando o slot %1. O slot %2 continua em uso.").arg(chosenSlot).arg(controller.slot)
                                        }
                                        StudioButton {
                                            id: activateProfile
                                            text: qsTr("Ativar slot %1").arg(chosenSlot)
                                            primary: true
                                            enabled: controller.editable && !controller.busy
                                            onClicked: controller.switchSlot(chosenSlot)
                                        }
                                    }
                                    ProfileOverview {
                                        id: profileOverview
                                        visible: !window.profileMapOpen
                                        Layout.fillWidth: true
                                        profile: controller.slot ? controller.slotNames[chosenSlot - 1] || "" : qsTr("Conexão USB")
                                        mapAvailable: controller.slot > 0 && chosenSlot === controller.viewedSlot
                                        inspectingOtherSlot: controller.slot > 0 && chosenSlot !== controller.slot
                                        onOpenFeature: targetPage => window.page=targetPage
                                        onOpenMap: key => {
                                            window.profileMapOpen=true
                                            if (key>=0) {
                                                profileMap.rear=false
                                                profileMap.selected=key
                                            }
                                            if (scroll.contentItem) scroll.contentItem.contentY=0
                                        }
                                    }
                                    StudioButton {
                                        visible: window.profileMapOpen
                                        text: qsTr("‹ Voltar à visão geral")
                                        onClicked: {
                                            window.profileMapOpen=false
                                            if (scroll.contentItem) scroll.contentItem.contentY=0
                                        }
                                    }
                                    Rectangle {
                                        visible: window.profileMapOpen && controller.busy && chosenSlot!==controller.viewedSlot
                                        Layout.fillWidth: true; implicitHeight: profileMap.implicitHeight; radius: Theme.panelRadius; color: Theme.ink
                                        Label { anchors.centerIn: parent; color: Theme.secondary; text: qsTr("Consultando o mapa do slot %1…").arg(chosenSlot) }
                                    }
                                    ProfileMap {
                                        id: profileMap
                                        visible: window.profileMapOpen && controller.slot>0 && chosenSlot===controller.viewedSlot
                                        Layout.fillWidth: true; assignments: controller.assignments
                                        profileName: controller.slotNames[controller.viewedSlot-1] || ""
                                        activeSlot: controller.viewedSlot===controller.slot
                                        canEdit: controller.editable && !controller.busy
                                        onEditRequested: key=>{
                                            if (chosenSlot===controller.slot) {
                                                window.openMappingEditor(key)
                                            } else {
                                                window.openingSlot=chosenSlot; window.openingKey=key; controller.switchSlot(chosenSlot)
                                            }
                                        }
                                    }
                                    RowLayout {
                                        visible: controller.editable && chosenSlot===controller.slot
                                        StudioField { id: titleField; enabled: controller.editable && chosenSlot===controller.slot; onTextEdited: { const base=window.profileName(); Drafts.put(Drafts.key("name",0),base,text.trim() || base,qsTr("Nome do perfil")) }
                                            Accessible.name: qsTr("Novo nome do perfil em uso")
                                            placeholderText: qsTr("Novo nome do perfil"); maximumLength: 10; Layout.fillWidth: true }
                                        StudioButton { text: qsTr("Renomear"); enabled: chosenSlot===controller.slot && controller.editable && titleField.text.trim().length>0; onClicked: controller.renameProfile(titleField.text.trim()) }
                                    }
                                    AbstractButton {
                                        id: filesToggle
                                        Layout.fillWidth: true; implicitHeight: 38; checkable: true; hoverEnabled: true
                                        text: qsTr("Arquivos e backups")
                                        Accessible.name: text; Accessible.description: checked ? qsTr("Expandido") : qsTr("Recolhido")
                                        background: Rectangle { radius: Theme.controlRadius; color: filesToggle.hovered ? Theme.hover : Theme.surface; border.color: filesToggle.visualFocus ? Theme.focus : Theme.panelBorder }
                                        contentItem: RowLayout {
                                            Label { Layout.leftMargin: 12; Layout.fillWidth: true; text: filesToggle.text; font.weight: Font.DemiBold }
                                            Label { Layout.rightMargin: 12; text: filesToggle.checked ? "−" : "+"; font.pixelSize: 18; color: Theme.accent }
                                        }
                                    }
                                    ColumnLayout {
                                        visible: filesToggle.checked; Layout.fillWidth: true; spacing: 9
                                        Label { text: qsTr("Arquivo de perfil (.bin)"); font.bold: true }
                                        RowLayout {
                                            StudioButton { text: qsTr("Exportar cópia"); enabled: controller.slot>0 && chosenSlot===controller.slot; onClicked:exportProfile.open() }
                                            StudioButton { text: qsTr("Importar perfil…"); enabled: controller.editable && chosenSlot===controller.slot; onClicked:openProfile.open() }
                                        }
                                        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.faint; Layout.topMargin: 4 }
                                        RowLayout {
                                            Layout.fillWidth: true
                                            Label { text: qsTr("Backups automáticos"); font.weight: Font.DemiBold; Layout.fillWidth: true }
                                            StudioButton { text: qsTr("Atualizar"); Accessible.name: qsTr("Atualizar histórico"); onClicked: window.historyItems=controller.backupHistory() }
                                        }
                                        Label {
                                            visible: controller.slot>0 && chosenSlot!==controller.slot
                                            Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.secondary
                                            text: qsTr("Ative o slot %1 para importar ou restaurar uma cópia nele.").arg(chosenSlot)
                                        }
                                        BackupHistory {
                                            id: backupHistory
                                            entries: window.historyItems; slot: window.chosenSlot
                                            canReview: controller.editable && window.chosenSlot===controller.slot
                                            onReviewRequested: (path,lighting,originSlot)=>{
                                                if (lighting && !controller.lightSettings.length) {
                                                    window.pendingLightBackup={path:path,slot:originSlot}
                                                    controller.loadLights()
                                                    if (!controller.busy) window.pendingLightBackup=null
                                                } else window.previewFile(path,lighting,originSlot)
                                            }
                                        }
                                        RowLayout {
                                            Layout.fillWidth: true
                                            StudioField { Layout.fillWidth: true; text: controller.backupFolder; readOnly: true; selectByMouse: true; Accessible.name: qsTr("Pasta dos backups") }
                                            StudioButton { text: qsTr("Abrir pasta"); onClicked: Qt.openUrlExternally(controller.backupUrl()) }
                                        }
                                    }
                                }
                                ColumnLayout {
                                    visible: page===1 && controller.slot>0; enabled: !controller.busy
                                    spacing: 10; Layout.fillWidth: true
                                    Label {
                                        visible: !controller.editable
                                        Layout.fillWidth: true
                                        wrapMode: Text.Wrap
                                        text: qsTr("%1 no perfil ativo · %2").arg(source.currentText).arg(controller.targetLabel)
                                    }
                                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.faint }
                                    Label {
                                        Layout.fillWidth: true
                                        text: qsTr("Mapa de botões")
                                        font.pixelSize: 17
                                        font.weight: Font.DemiBold
                                    }
                                    Repeater {
                                        model: [
                                            { title: qsTr("Botões adicionais"), keys: [18, 19, 20, 21, 16, 17] },
                                            { title: qsTr("Botões frontais"), keys: [4, 5, 7, 8, 0, 2, 1, 3, 6, 9, 14, 15] },
                                            { title: qsTr("Botões superiores"), keys: [10, 11, 12, 13] }
                                        ]
                                        ColumnLayout {
                                            id: buttonGroup
                                            required property var modelData
                                            Layout.fillWidth: true
                                            Label { text: buttonGroup.modelData.title; font.weight: Font.DemiBold }
                                            GridLayout {
                                                Layout.fillWidth: true
                                                columns: width >= 660 ? 4 : 2
                                                Repeater {
                                                    model: buttonGroup.modelData.keys
                                                    StudioButton {
                                                        required property int modelData
                                                        Layout.fillWidth: true
                                                        Layout.preferredWidth: 1
                                                        readonly property var assignment: window.activeAssignments[modelData]
                                                        primary: source.currentIndex === modelData
                                                        Accessible.checkable: true
                                                        Accessible.checked: source.currentIndex === modelData
                                                        text: controller.buttons[modelData] + (assignment ? " → " + assignment.target : "")
                                                        objectName: "mappingButton" + modelData
                                                        onClicked: window.openMappingEditor(modelData)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                                StudioButton {
                                    visible: page===1 && controller.slot>0 && !controller.stale && !controller.busy &&
                                             (!controller.editable || !mappingActions.dirty) &&
                                             (controller.currentTarget<16 || controller.currentTarget===255 && source.currentIndex<16) && controller.currentTarget>=0
                                    text: qsTr("Testar %1 → %2").arg(source.currentText).arg(controller.buttons[controller.currentTarget===255 ? source.currentIndex : controller.currentTarget] || "")
                                    onClicked: window.testMapping()
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true; visible: page>=2 && page<=5 && controller.editable
                                    enabled: !controller.busy && controller.editable
                                    FeaturePicker {
                                        id: side
                                        visible: page===2 || page===3
                                        options: [
                                            { key: page===3 ? "LT" : "LS", title: qsTr("Esquerdo") },
                                            { key: page===3 ? "RT" : "RS", title: qsTr("Direito") }
                                        ]
                                        onActivated: index=>currentIndex=index
                                    }
                                    Settings { id: settings; Layout.fillWidth: true; section: page===2 ? side.currentIndex : page===3 ? 2+side.currentIndex : page===4 ? 4 : 5 }
                                }
                                MacroEditor {
                                    id: macroPanel
                                    Layout.fillWidth: true; visible: page===6 && controller.editable
                                    enabled: !controller.busy && controller.editable
                                }
                                LightingEditor {
                                    id: lights
                                    visible: page===7; enabled: !controller.busy
                                    reading: window.lightingReadQueued || controller.lightsReading
                                    onRefreshRequested: window.requestLightingRead()
                                    onRestoreRequested: { openLed.currentFolder=controller.backupUrl(); openLed.open() }
                                }
                                DeviceSettings { id: device; Layout.fillWidth: true; visible: page===9; enabled: !controller.busy; onMonitorRequested: window.page=8 }
                                ColumnLayout {
                                    id: hostMapping
                                    visible: page === 1
                                    Layout.fillWidth: true
                                    readonly property var targets: axisMonitor.hostTargets()
                                    property int targetCode: 0

                                    function reloadTarget() {
                                        targetCode = axisMonitor.hostMapping(hostSource.currentIndex)
                                    }

                                    Connections {
                                        target: axisMonitor
                                        function onHostMappingChanged() { hostMapping.reloadTarget() }
                                    }

                                    Label { text: qsTr("Teclado e mouse no Linux"); font.weight: Font.DemiBold }
                                    Label {
                                        Layout.fillWidth: true
                                        wrapMode: Text.Wrap
                                        text: controller.slot && !controller.stale
                                            ? qsTr("Atribuições locais do slot %1. Funcionam enquanto o Padloom estiver aberto, junto com a entrada de jogo.").arg(controller.slot)
                                            : qsTr("Atribuições locais usadas quando o Padloom não consegue ler o slot ativo. Funcionam enquanto o Padloom estiver aberto.")
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        enabled: !axisMonitor.hostMappingActive
                                        StudioSelect {
                                            id: hostSource
                                            Layout.fillWidth: true
                                            model: controller.buttons.slice(0, 16)
                                            Accessible.name: qsTr("Botão para teclado ou mouse")
                                            onCurrentIndexChanged: hostMapping.reloadTarget()
                                        }
                                        StudioSelect {
                                            Layout.fillWidth: true
                                            model: hostMapping.targets
                                            textRole: "label"
                                            Accessible.name: qsTr("Saída de teclado ou mouse")
                                            currentIndex: hostMapping.targets.findIndex(target => target.code === hostMapping.targetCode)
                                            onActivated: index => axisMonitor.setHostMapping(hostSource.currentIndex, hostMapping.targets[index].code)
                                        }
                                    }
                                    StudioButton {
                                        text: axisMonitor.hostMappingActive ? qsTr("Desativar saída virtual") : qsTr("Ativar saída virtual")
                                        onClicked: axisMonitor.setHostMappingActive(!axisMonitor.hostMappingActive)
                                    }
                                    Label {
                                        visible: text.length > 0
                                        Layout.fillWidth: true
                                        wrapMode: Text.Wrap
                                        text: axisMonitor.hostMappingStatus
                                            || (axisMonitor.hostMappingActive ? axisMonitor.status : "")
                                        color: axisMonitor.hostMappingStatus ? Theme.errorText : Theme.secondary
                                    }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true; visible: page===8
                                    Label {
                                        visible: window.testSource>=0; Layout.fillWidth: true; wrapMode: Text.Wrap; font.bold: true
                                        text: window.testPassed ? qsTr("✓ Saída %1 recebida").arg(controller.buttons[testDestination] || "") :
                                              qsTr("Pressione %1 no controle. Saída esperada · %2").arg(controller.buttons[testSource] || "").arg(controller.buttons[testDestination] || "")
                                    }
                                    RowLayout {
                                        visible: window.testSource>=0
                                        StudioButton { visible: window.testPassed; text: qsTr("Testar novamente"); onClicked: window.testPassed=false }
                                        StudioButton { text: qsTr("Voltar ao mapeamento"); onClicked: window.page=1 }
                                    }
                                    LiveInput {
                                        id: livePanel
                                        Layout.fillWidth: true
                                        axes: axisMonitor.values; pressedKeys: axisMonitor.pressed
                                        lastKey: axisMonitor.lastKey; duration: axisMonitor.duration; status: axisMonitor.status
                                    }
                                }
                                    }
                                }
                            }
                        }
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    visible: controller.status.length>0 || Drafts.keys.length>0
                    implicitHeight: Math.max(31,statusRow.implicitHeight+8)
                    color: Theme.chrome
                    Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: Theme.panelBorder }
                    RowLayout {
                        id: statusRow
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left; anchors.right: parent.right
                        anchors.leftMargin: window.compact ? 16 : 28; anchors.rightMargin: anchors.leftMargin
                        Label {
                            Layout.fillWidth: true; wrapMode: Text.Wrap
                            font.pixelSize: 12; color: controller.stale ? Theme.warm : Theme.secondary
                            textFormat: Text.PlainText; text: controller.status.replace(/\n/g,"  ·  ")
                        }
                        StudioButton { visible: Drafts.keys.length>0; text: qsTr("Revisar alterações (%1)").arg(Drafts.keys.length); onClicked: review.open() }
                    }
                }
            }
        }
    }
}
