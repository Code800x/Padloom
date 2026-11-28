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
    palette.highlight: "#6557a8"
    palette.highlightedText: "#ffffff"
    palette.base: Theme.field
    palette.mid: Theme.stroke
    readonly property bool compact: width < 840
    readonly property var icons: ["profiles","buttons","sticks","triggers","gyro","vibe","macro","led","live","device"]
    readonly property var sections: [qsTr("Gestão dos perfis"), qsTr("Atribuição de botões"), qsTr("Resposta dos analógicos"), qsTr("Curso dos gatilhos"), qsTr("Sensor de movimento"), qsTr("Motores de vibração"), qsTr("Sequência de eventos"), qsTr("Efeitos e cores"), qsTr("Botões e eixos"), qsTr("Ajustes do controle")]
    visible: true
    title: "Padloom"
    readonly property var pages: [qsTr("Perfis"),qsTr("Botões e turbo"),qsTr("Analógicos"),qsTr("Gatilhos"),qsTr("Giroscópio"),qsTr("Vibração"),qsTr("Macros"),qsTr("Iluminação"),qsTr("Entrada ao vivo"),qsTr("Dispositivo")]
    property int page: 0
    property int selectedTarget: -1
    property int chosenSlot: 1
    onPageChanged: { controller.dismissSuccess(); if(page===0) historyItems=controller.backupHistory(); if(page!==8) testSource=-1; axisMonitor.setActive(page===8 || page===2 || page===3); if (scroll.contentItem) scroll.contentItem.contentY = 0 }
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
    property string historyLed: ""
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
    function rememberMapping() {
        Drafts.put(Drafts.key("mapping",source.currentIndex),mappingBase(),[selectedTarget,turbo.currentIndex,turbo.currentIndex ? rate.value : mappingBase()[2]],qsTr("Botão · %1").arg(source.currentText))
    }
    function previewFile(path,light) {
        backupSummary=controller.previewBackup(path,light)
        if (backupSummary.path) confirmImport.open()
    }
    function openDraft(key) {
        const [slot,kind,index]=key.split("/")
        if (!controller.editable || controller.busy) return
        if (+slot && +slot!==controller.slot) {
            reviewAfterSwitch=key; openingSlot=+slot; controller.switchSlot(+slot); return
        }
        const i=Number(index)
        if (kind==="name") { page=0; controller.inspectSlot(controller.slot); titleField.forceActiveFocus() }
        if (kind==="mapping") { page=1; source.currentIndex=i; controller.selectButton(i) }
        else if (kind==="section") { page=i<2?2:i<4?3:i===4?4:5; side.currentIndex=i%2; settings.reload() }
        else if (kind==="macro") { page=6; macroPanel.openKey(i) }
        else if (kind==="light") { page=7; if (!controller.lightSettings.length) { awaitingConflict=key; controller.loadLights() } }
        else if (kind==="device") { page=9; device.tab=0; if (!controller.hardware.length) { awaitingConflict=key; controller.queryHardware() } }
        if (kind==="name") checkConflict(key,profileName())
        if (kind==="mapping") checkConflict(key,mappingBase())
        if (kind==="section") checkConflict(key,settings.original)
        if (kind==="macro") checkConflict(key,[macroPanel.original,macroPanel.originalMode])
        if (kind==="light" && controller.lightSettings.length) checkConflict(key,controller.lightSignature)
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
            else { page=1; source.currentIndex=openingKey; controller.selectButton(openingKey) }
        }

    }
    Connections { target: controller; function onProfileUpdated() { window.refresh() }
        function onSelectionChanged() { window.refreshMapping() }
        function onBackupsChanged() { if (window.page===0) window.historyItems=controller.backupHistory() }
        function onHardwareRead() {
            if (window.awaitingConflict===device.key || window.page===9) {
                window.awaitingConflict=""
                Qt.callLater(()=>{if(window.page===9) window.checkConflict(device.key,Array.from(controller.hardware))})
            }
        }
        function onChanged() {
            if (!controller.busy && (waitingClose.visible || window.closeAfterOperation)) {
                waitingClose.close()
                if(window.closeAfterOperation) Qt.callLater(()=>{ if(!controller.busy && window.closeAfterOperation) {window.closeAfterOperation=false; window.close()} })
            }
            if (controller.stale && !controller.busy) { window.openingSlot=0; window.reviewAfterSwitch=""; window.awaitingConflict=""; window.historyLed=""; window.chosenSlot=controller.viewedSlot } }
        function onLightsRead() {
            const key=Drafts.key("light",0)
            if (window.awaitingConflict===key || window.page===7) {window.awaitingConflict=""; Qt.callLater(()=>{if(window.page===7 && key===Drafts.key("light",0)) window.checkConflict(key,controller.lightSignature)})}
            if (window.historyLed) { const path=window.historyLed; window.historyLed=""; window.previewFile(path,true) } } }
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
        onOpened: showPath=false
        contentItem: ColumnLayout {
            spacing: 8
            Label { text: qsTr("Destino no controle"); color: Theme.secondary }
            Label { text: window.backupSummary.destination || ""; textFormat: Text.PlainText; font.pixelSize: 18; font.weight: Font.DemiBold }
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
        contentItem: ColumnLayout {
            Label { text: qsTr("Abra um rascunho para revisar e salvar no controle."); wrapMode: Text.Wrap; Layout.fillWidth: true }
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
                                Label { Layout.fillWidth: true; elide: Text.ElideRight; text: Drafts.entries[modelData]?.label || ""; font.weight: Font.DemiBold }
                                Label { Layout.fillWidth: true; elide: Text.ElideRight; font.pixelSize: 12; color: Theme.secondary; text: modelData.startsWith("0/") ? qsTr("Dispositivo · todos os perfis") : controller.slotNames[Number(modelData.split("/")[0])-1] || "" }
                            }
                            StudioButton { text: qsTr("Revisar"); onClicked: { if (+modelData.split("/")[0] && +modelData.split("/")[0]!==controller.slot) window.previewDraft(modelData); else if(controller.editable && !controller.busy) {review.close(); window.openDraft(modelData)} else window.previewDraft(modelData) } }
                            StudioButton { text: qsTr("Descartar"); onClicked: {Drafts.drop(modelData); window.refresh(); settings.reload(); lights.reload(); device.reload(); if (!Drafts.keys.length) review.close()} }
                        }
                    }
                }
            }
            RowLayout {
                StudioButton { text: qsTr("Continuar editando"); onClicked: review.close() }
                StudioButton { visible: window.closingRequested; text: qsTr("Descartar tudo e sair"); onClicked: {Drafts.entries={}; review.close(); window.close()} }
            }
        }
        onClosed: window.closingRequested=false
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Theme.backgroundStart }
            GradientStop { position: 0.50; color: Theme.ink }
            GradientStop { position: 1; color: Theme.backgroundEnd }
        }
    }
    RowLayout {
        anchors.fill: parent
        spacing: 0
        Rectangle {
            id: rail
            radius: Theme.panelRadius; color: Theme.chrome; border.color: Theme.panelBorder
            Layout.leftMargin: 10; Layout.topMargin: 10; Layout.bottomMargin: 10
            Layout.preferredWidth: window.compact ? 72 : 205
            Layout.fillHeight: true
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: window.compact ? 9 : 14
                spacing: 8
                RowLayout {
                    Layout.topMargin: window.compact ? 7 : 12; Layout.bottomMargin: window.compact ? 5 : 15
                    Layout.alignment: window.compact ? Qt.AlignHCenter : Qt.AlignLeft
                    spacing: 10
                    Rectangle {
                        width: 38; height: 38; radius: Theme.cardRadius; gradient: Gradient {
                            GradientStop {position:0; color:"#9177dc"}
                            GradientStop {position:1; color:"#4b528e"}
                        }
                        Image { anchors.centerIn: parent; width: 27; height: 27; source: "art/logo.png"; mipmap: true }
                    }
                    Label { visible: !window.compact; text: "Padloom"; color: Theme.text; font.pixelSize: 23; font.weight: Font.DemiBold }
                }
                ScrollView {
                    id: navigationScroll
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                    contentWidth: availableWidth
                    function reveal(button) {
                        const view = contentItem
                        const top = button.mapToItem(view.contentItem, 0, 0).y
                        const bottom = top + button.height
                        if (top < view.contentY)
                            view.contentY = top
                        else if (bottom > view.contentY + view.height)
                            view.contentY = bottom - view.height
                    }
                    Column {
                        width: parent.width
                        Repeater {
                            id: navigationItems
                            model: window.pages
                            Column {
                                required property int index
                                required property string modelData
                                property alias button: nav
                                width: parent.width
                                Item {
                                    visible: index===0 || index===8
                                    height: window.compact ? (index===0 ? 2 : 12) : (index===0 ? 24 : 37); width: parent.width
                                    Label {
                                        anchors.left: parent.left; anchors.leftMargin: 8; anchors.bottom: parent.bottom; anchors.bottomMargin: 6
                                        visible: !window.compact
                                        text: index===0 ? qsTr("CONFIGURAÇÃO") : qsTr("DIAGNÓSTICO")
                                        color: Theme.muted; font.pixelSize: 10; font.letterSpacing: 1.4; font.bold: true
                                    }
                                }
                                AbstractButton {
                                    id: nav
                                    width: parent.width; height: 38
                                    text: modelData; hoverEnabled: true
                                    Accessible.name: text
                                    Accessible.checkable: true
                                    Accessible.checked: window.page===index
                                    onClicked: window.page=index
                                    onActiveFocusChanged: if (activeFocus) navigationScroll.reveal(nav)
                                    Keys.onPressed: event => {
                                        let next = index
                                        switch (event.key) {
                                        case Qt.Key_Up: next = Math.max(0, index-1); break
                                        case Qt.Key_Down: next = Math.min(navigationItems.count-1, index+1); break
                                        case Qt.Key_Home: next = 0; break
                                        case Qt.Key_End: next = navigationItems.count-1; break
                                        case Qt.Key_Return:
                                        case Qt.Key_Enter: window.page=index; break
                                        default: return
                                        }
                                        if (next!==index)
                                            navigationItems.itemAt(next).button.forceActiveFocus(Qt.TabFocusReason)
                                        event.accepted = true
                                    }
                                    ToolTip.visible: window.compact && (hovered || visualFocus)
                                    ToolTip.text: text
                                    background: Rectangle {
                                        radius: Theme.controlRadius; color: window.page===index ? Theme.selection : nav.hovered ? Theme.hover : "transparent"
                                        border.color: nav.visualFocus ? Theme.focus : "transparent"
                                        border.width: nav.visualFocus ? 2 : 0
                                        Rectangle {
                                            visible: window.page===index
                                            anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                                            width: 3; height: 16; radius: 1; color: Theme.accent
                                        }
                                    }
                                    contentItem: Row {
                                        leftPadding: window.compact ? (nav.width-20)/2 : 10
                                        spacing: 11
                                        Image { anchors.verticalCenter: parent.verticalCenter; source: (Theme.dark ? "art/" : "art/light/")+window.icons[index]+".png"; width: 20; height: 20; mipmap: true }
                                        Label { visible: !window.compact; anchors.verticalCenter: parent.verticalCenter; text: nav.text; color: window.page===index ? Theme.text : Theme.secondary; font.weight: window.page===index ? Font.DemiBold : Font.Normal }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true; Layout.fillHeight: true; spacing: 0
            Rectangle {
                Layout.fillWidth: true; implicitHeight: 58; radius: Theme.panelRadius; Layout.margins: 10; color: Theme.chrome; border.color: Theme.panelBorder
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: window.compact ? 14 : 18; anchors.rightMargin: window.compact ? 12 : 16
                    Rectangle { width: 8; height: 8; radius: 4; color: controller.stale ? Theme.warm : controller.slot ? Theme.signalColor : Theme.muted }
                    Label { Layout.fillWidth: true; elide: Text.ElideRight; text: controller.stale ? qsTr("Última leitura desatualizada · Slot %1").arg(controller.slot) : controller.slot ? (window.page>=1 && window.page<=7 ? qsTr("Editando · %1") : qsTr("Ativo · %1")).arg(controller.slotNames[controller.slot-1]) : controller.busy ? qsTr("Consultando controle…") : qsTr("Perfil indisponível"); font.bold: true }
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
                    StudioButton { objectName: "refreshProfiles"; text: controller.stale || (!controller.slot && !controller.busy) ? qsTr("Tentar novamente") : qsTr("Consultar perfil"); enabled: !controller.busy; onClicked: controller.readProfile() }
                }
            }
            ScrollView {
                id: scroll
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                contentWidth: availableWidth
                ColumnLayout {
                    width: scroll.availableWidth
                    readonly property int margin: window.compact ? 16 : Math.max(28, Math.round((width-(window.page===0 ? 1280 : 1024))/2))
                    spacing: 14
                    Label { Layout.leftMargin: parent.margin; Layout.topMargin: window.compact ? 7 : 14; text: window.pages[window.page]; font.pixelSize: window.compact ? 27 : 32; font.letterSpacing: -0.6; font.weight: Font.DemiBold }
                    ControllerView {
                        visible: window.page!==0 && (!window.compact || window.page===1) && (!controller.slot || ![2,3,6,7].includes(window.page))
                        Layout.leftMargin: parent.margin; Layout.rightMargin: parent.margin; Layout.fillWidth: true
                        Layout.preferredHeight: window.compact ? 155 : 183
                        page: window.page; selected: source.currentIndex
                        interactive: window.page===1 && controller.editable && !controller.busy
                        onPicked: key => { source.currentIndex=key; controller.selectButton(key) }
                    }
                    Panel {
                        padding: window.compact ? 15 : 20
                        Layout.leftMargin: parent.margin; Layout.rightMargin: parent.margin; Layout.bottomMargin: 16
                        contentItem: ColumnLayout {
                            spacing: 13
                            RowLayout {
                                visible: window.page!==0
                                spacing: 10
                                Rectangle {
                                    width: 32; height: 32; radius: Theme.controlRadius; color: Theme.selection
                                    Image { anchors.centerIn: parent; width: 21; height: 21; mipmap: true; source: (Theme.dark ? "art/" : "art/light/")+window.icons[window.page]+".png" }
                                }
                                Label { text: window.sections[window.page]; font.pixelSize: 19; font.weight: Font.DemiBold }
                            }
                            Rectangle { visible: window.page!==0; Layout.fillWidth: true; implicitHeight: 1; color: Theme.faint }
                            Label {
                                visible: !controller.editable && window.page!==8
                                text: controller.stale ? qsTr("Consulte o perfil para voltar a editar.")
                                    : controller.slot ? qsTr("Edição disponível no modelo 85, firmware 6.9.3.0.")
                                    : controller.busy ? qsTr("Lendo os perfis do controle…")
                                    : qsTr("Conecte o Vader 4 Pro por cabo em modo XInput e selecione Tentar novamente.")
                                wrapMode: Text.Wrap; Layout.fillWidth: true
                            }
                    ColumnLayout {
                        spacing: 10; Layout.fillWidth: true; visible: page===0; enabled: !controller.busy
                        GridLayout {
                            id: profileGrid
                            visible: controller.slot>0
                            Layout.fillWidth: true
                            columns: width<560 ? 2 : 4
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
                                    implicitHeight: Math.max(64,implicitContentHeight+topPadding+bottomPadding)
                                    hoverEnabled: true; enabled: controller.editable
                                    readonly property bool inUse: controller.slot===index+1 && !controller.stale
                                    Accessible.name: modelData+(inUse ? qsTr(", em uso") : "")
                                    Accessible.checked: chosenSlot===index+1
                                    ToolTip.delay: 550
                                    ToolTip.visible: profileTitle.truncated && (hovered || visualFocus)
                                    ToolTip.text: modelData
                                    onClicked: { window.chosenSlot=index+1; controller.inspectSlot(index+1) }
                                    background: Rectangle {
                                        radius: Theme.controlRadius
                                        color: chosenSlot===index+1 ? Theme.selection : slotTile.hovered ? Theme.hover : Theme.field
                                        border.color: chosenSlot===index+1 || slotTile.visualFocus ? Theme.accent : Theme.stroke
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
                                                    text: (chosenSlot===index+1 ? "✓ " : "")+qsTr("Slot %1").arg(index+1)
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
                        Rectangle {
                            visible: controller.busy && chosenSlot!==controller.viewedSlot
                            Layout.fillWidth: true; implicitHeight: profileMap.implicitHeight; radius: Theme.panelRadius; color: Theme.ink
                            Label { anchors.centerIn: parent; color: Theme.secondary; text: qsTr("Consultando o mapa do slot %1…").arg(chosenSlot) }
                        }
                        ProfileMap {
                            id: profileMap
                            visible: controller.slot>0 && chosenSlot===controller.viewedSlot
                            Layout.fillWidth: true; assignments: controller.assignments
                            profileName: controller.slotNames[controller.viewedSlot-1] || ""
                            activeSlot: controller.viewedSlot===controller.slot
                            canEdit: controller.editable && !controller.busy
                            onEditRequested: key=>{
                                if (chosenSlot===controller.slot) {
                                    window.page=1; source.currentIndex=key; controller.selectButton(key)
                                } else {
                                    window.openingSlot=chosenSlot; window.openingKey=key; controller.switchSlot(chosenSlot)
                                }
                            }
                        }
                        RowLayout {
                            visible: controller.slot>0 && chosenSlot===controller.slot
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
                                onReviewRequested: (path,lighting)=>{
                                    if (lighting && !controller.lightSettings.length) { window.historyLed=path; controller.loadLights() }
                                    else window.previewFile(path,lighting)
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
                        visible: page===1 && controller.slot>0; enabled: controller.editable && !controller.busy
                        spacing: 10; Layout.fillWidth: true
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
                    StudioButton {
                        visible: page===1 && controller.editable && !controller.busy && !mappingActions.dirty &&
                                 (controller.currentTarget<16 || controller.currentTarget===255 && source.currentIndex<16) && controller.currentTarget>=0
                        text: qsTr("Testar %1 → %2").arg(source.currentText).arg(controller.buttons[controller.currentTarget===255 ? source.currentIndex : controller.currentTarget] || "")
                        onClicked: window.testMapping()
                    }
                    ColumnLayout {
                        Layout.fillWidth: true; visible: page>=2 && page<=5 && controller.slot>0
                        enabled: !controller.busy && controller.editable
                        StudioSegments {
                            id: side
                            visible: page===2 || page===3
                            options: page===3 ? [qsTr("LT · Esquerdo"),qsTr("RT · Direito")] : [qsTr("LS · Esquerdo"),qsTr("RS · Direito")]
                            onActivated: index=>currentIndex=index
                        }
                        Settings { id: settings; Layout.fillWidth: true; section: page===2 ? side.currentIndex : page===3 ? 2+side.currentIndex : page===4 ? 4 : 5 }
                    }
                    MacroEditor {
                        id: macroPanel
                        Layout.fillWidth: true; visible: page===6 && controller.slot>0
                        enabled: !controller.busy && controller.editable
                    }
                    LightingEditor {
                        id: lights
                        visible: page===7; enabled: !controller.busy && controller.editable
                        onRestoreRequested: { openLed.currentFolder=controller.backupUrl(); openLed.open() }
                    }
                    DeviceSettings { id: device; Layout.fillWidth: true; visible: page===9; enabled: !controller.busy; onMonitorRequested: window.page=8 }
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
                    StudioButton { visible: Drafts.keys.length>0; text: qsTr("Pendentes (%1)").arg(Drafts.keys.length); onClicked: review.open() }
                }
            }
        }
    }
}
