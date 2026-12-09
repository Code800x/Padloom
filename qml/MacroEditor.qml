import "style"
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: editor
    spacing: 12
    property var steps: []
    property int selected: -1
    property bool assigned: false
    property bool exists: false
    property bool valid: true
    property int capacity: 0
    function openKey(key) { trigger.currentIndex=key; reload() }
    property string profileStamp: ""
    property string original: ""
    property int originalMode: 0
    readonly property string encoded: steps.map(e=>e.ms+" "+e.key+" "+(e.down?"+":"-")).join("\n")
    readonly property bool dirty: encoded!==original || playback.currentIndex!==originalMode
    readonly property int duration: steps.length ? steps[steps.length-1].ms : 0
    readonly property var event: steps[selected] || null

    function decode(text) {
        if (!text.trim()) return []
        let result=[]
        for (const line of text.trim().split("\n")) {
            const m=/^(\d+)\s+(\d+)\s+([+-])$/.exec(line.trim())
            if (!m || +m[1]>655350 || +m[1]%10 || +m[2]>=controller.buttons.length ||
                    (result.length && +m[1]<result[result.length-1].ms) || result.length===64) return null
            result.push({ms:+m[1],key:+m[2],down:m[3]==="+"})
        }
        return result
    }
    function reload() {
        capacity=controller.macroCapacity(trigger.currentIndex)
        const m=controller.macroFor(trigger.currentIndex)
        original=m.text || ""; originalMode=(m.mode || 1)-1; exists=!!m.exists; assigned=!!m.active
        const initial=decode(original)
        valid=!m.invalid && initial!==null && originalMode>=0 && originalMode<3
        const saved=Drafts.restore(Drafts.key("macro",trigger.currentIndex),[original,originalMode])
        steps=decode(saved[0]) || initial || []
        playback.currentIndex=saved[1]
        select(selected)
    }
    function select(n) {
        selected=Math.min(steps.length-1,Math.max(0,n))
        if(selected>=0) {
            strip.forceLayout()
            strip.positionViewAtIndex(selected,ListView.Contain)
        }
    }
    function moveSelection(offset) {
        select(selected+offset)
        strip.forceActiveFocus(Qt.TabFocusReason)
    }
    function remember() {
        Drafts.put(Drafts.key("macro",trigger.currentIndex),[original,originalMode],[encoded,playback.currentIndex],qsTr("Macro · %1").arg(trigger.currentText))
    }
    function replace(list,index) { steps=list; select(index); remember() }
    function append(pair) {
        if (steps.length+(pair?2:1)>capacity) return
        const ms=steps.length ? Math.min(655350,duration+100) : 0
        const key=event ? event.key : 4
        const list=steps.concat([{ms:ms,key:key,down:pair || !event || !event.down}])
        if (pair) list.push({ms:Math.min(655350,ms+100),key:key,down:false})
        replace(list,steps.length)
    }
    function edit(ms,key,down) {
        if(!event) return
        const list=steps.slice()
        list[selected]={ms:ms,key:key,down:down}
        replace(list,selected)
    }
    function undo() { Drafts.drop(Drafts.key("macro",trigger.currentIndex)); reload() }

    Label { visible: editor.exists && !editor.assigned; text: qsTr("Sequência desativada · ocupa uma posição de macro."); wrapMode: Text.Wrap; Layout.fillWidth: true }
    StudioButton { visible: editor.exists && !editor.assigned && !editor.dirty; text: qsTr("Reativar macro neste botão"); onClicked: controller.saveMacro(trigger.currentIndex,editor.originalMode+1,editor.original,false) }
    RowLayout {
        Layout.fillWidth: true; spacing: 12
        ColumnLayout {
            Layout.fillWidth: true; Layout.preferredWidth: 180
            Label { text: qsTr("Botão que inicia a macro"); font.bold: true }
            StudioSelect { id: trigger; model: controller.buttons; Accessible.name: qsTr("Botão que inicia a macro"); Layout.fillWidth: true; onActivated: editor.reload() }
        }
        ColumnLayout {
            Layout.fillWidth: true; Layout.preferredWidth: 180
            Label { text: qsTr("Reprodução"); font.bold: true }
            StudioSelect { id: playback; model: [qsTr("Uma vez"),qsTr("Enquanto pressionado"),qsTr("Alternar")]; Layout.fillWidth: true; Accessible.name: qsTr("Reprodução"); onActivated: editor.remember() }
        }
    }
    Rectangle {
        Layout.fillWidth: true; implicitHeight: editor.steps.length ? 154 : 110; color: "transparent"; radius: Theme.panelRadius
        PrismSurface { anchors.fill: parent }
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 14; spacing: 10
            RowLayout {
                Label { text: qsTr("Sequência"); color: Theme.text; font.bold: true; font.pixelSize: 16; Layout.fillWidth: true }
                Label { text: qsTr("%1 / %2 eventos   ·   %3 ms").arg(editor.steps.length).arg(editor.capacity).arg(editor.duration); color: Theme.secondary }
            }
            Label {
                visible: !editor.steps.length; Layout.fillWidth: true; Layout.fillHeight: true
                verticalAlignment: Text.AlignVCenter; color: Theme.secondary; wrapMode: Text.Wrap
                text: editor.valid ? qsTr("Adicione um toque para pressionar e soltar um botão, ou comece com um único evento.") : qsTr("Formato de macro desconhecido neste perfil.")
            }
            ListView {
                id: strip; visible: editor.steps.length>0; Layout.fillWidth: true; Layout.fillHeight: true
                orientation: ListView.Horizontal; spacing: 8; clip: true
                currentIndex: editor.selected
                keyNavigationEnabled: false
                activeFocusOnTab: true
                Accessible.role: Accessible.List
                Accessible.name: qsTr("Sequência de eventos")
                Keys.onLeftPressed: editor.moveSelection(effectiveLayoutDirection===Qt.RightToLeft ? 1 : -1)
                Keys.onRightPressed: editor.moveSelection(effectiveLayoutDirection===Qt.RightToLeft ? -1 : 1)
                Keys.onPressed: event => {
                    if (event.key!==Qt.Key_Home && event.key!==Qt.Key_End) return
                    editor.select(event.key===Qt.Key_Home ? 0 : editor.steps.length-1)
                    event.accepted=true
                }
                model: editor.steps; ScrollBar.horizontal: ScrollBar {}
                delegate: AbstractButton {
                    id: card
                    required property int index
                    required property var modelData
                    width: Math.max(112,heading.implicitWidth+22); height: 76
                    activeFocusOnTab: false
                    Accessible.checked: editor.selected===index
                    Accessible.name: heading.text+" · "+action.text+" · "+modelData.ms+" ms"
                    onClicked: { editor.select(index); strip.forceActiveFocus(Qt.MouseFocusReason) }
                    background: Rectangle {
                        color: editor.selected===card.index ? Theme.selection : Theme.surface; radius: Theme.controlRadius
                        border.color: strip.activeFocus && editor.selected===card.index ? Theme.focus : editor.selected===card.index ? Theme.accent : Theme.stroke
                        border.width: editor.selected===card.index ? 2 : 1
                    }
                    contentItem: Column {
                        leftPadding: 10; topPadding: 6; spacing: 2
                        Text { text: (card.index+1)+"  ·  "+card.modelData.ms+" ms"; font.pixelSize: 11; color: Theme.accent }
                        Text { id: heading; text: controller.buttons[card.modelData.key] || ""; font.bold: true; color: Theme.text }
                        Text { id: action; text: card.modelData.down ? qsTr("↓ Pressionar") : qsTr("↑ Soltar"); font.pixelSize: 12; color: Theme.signalColor }
                    }
                }
            }
        }
    }
    RowLayout {
        StudioButton { text: qsTr("Adicionar toque"); enabled: editor.valid && editor.steps.length+2<=editor.capacity; onClicked: editor.append(true) }
        StudioButton { text: qsTr("Adicionar evento"); enabled: editor.valid && editor.steps.length<editor.capacity; onClicked: editor.append(false) }
        Item { Layout.fillWidth: true }
        StudioButton { text: qsTr("Gravar…"); enabled: editor.valid && editor.capacity >= 2; onClicked: capture.open() }
        StudioButton { text: qsTr("Editar texto…"); enabled: editor.valid; onClicked: {raw.text=editor.encoded; advanced.open()} }
    }
    Pane {
        visible: !!editor.event; Layout.fillWidth: true; padding: 12
        background: Rectangle { radius: Theme.cardRadius; color: Theme.surface; border.color: Theme.panelBorder }
        contentItem: ColumnLayout {
            spacing: 8
            RowLayout {
                Layout.fillWidth: true
                Label { text: qsTr("Evento %1 de %2").arg(editor.selected+1).arg(editor.steps.length); font.weight: Font.DemiBold; font.pixelSize: 16; Layout.fillWidth: true }
                StudioButton { text: qsTr("Anterior"); enabled: editor.selected>0; onClicked: editor.select(editor.selected-1) }
                StudioButton { text: qsTr("Próximo"); enabled: editor.selected+1<editor.steps.length; onClicked: editor.select(editor.selected+1) }
            }
            GridLayout {
                Layout.fillWidth: true; columns: 3; columnSpacing: 8
                Label { text: qsTr("Instante (ms)") }
                Label { text: qsTr("Botão") }
                Label { text: qsTr("Ação") }
                StudioSpinBox {
                    id: instant
                    from: editor.selected>0 ? editor.steps[editor.selected-1]?.ms || 0 : 0
                    to: editor.steps[editor.selected+1]?.ms ?? 655350
                    stepSize: 10; editable: true; value: editor.event?.ms || 0
                    Accessible.name: qsTr("Instante desde o início em milissegundos")
                    onValueModified: {const ms=Math.round(value/10)*10; editor.edit(ms,editor.event.key,editor.event.down)}
                }
                StudioSelect { Layout.fillWidth: true; model: controller.buttons; currentIndex: editor.event?.key ?? -1; Accessible.name: qsTr("Botão do evento"); onActivated: n=>editor.edit(editor.event.ms,n,editor.event.down) }
                StudioSelect { Layout.fillWidth: true; model: [qsTr("Pressionar"),qsTr("Soltar")]; currentIndex: editor.event?.down ? 0 : 1; Accessible.name: qsTr("Ação do evento"); onActivated: n=>editor.edit(editor.event.ms,editor.event.key,n===0) }
            }
            RowLayout {
                Layout.fillWidth: true
                Label {
                    Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.secondary
                    text: editor.selected>0 && editor.event ? qsTr("%1 ms após o evento anterior").arg(editor.event.ms-editor.steps[editor.selected-1].ms)
                        : qsTr("Tempo contado desde o início da macro")
                }
                StudioButton { text: qsTr("Excluir evento"); onClicked: {const list=editor.steps.slice(); list.splice(editor.selected,1); editor.replace(list,editor.selected)} }
            }
        }
    }
    Label {
        visible: text.length>0; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.secondary
        text: !editor.capacity ? qsTr("Sem espaço disponível. Remova uma macro ou reduza outra sequência.")
            : editor.exists && !editor.steps.length ? qsTr("Para excluir esta sequência do controle, escolha Remover macro.") : ""
    }
    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.faint }
    RowLayout {
        StudioButton { primary: true; text: qsTr("Salvar no slot %1").arg(controller.slot); enabled: editor.valid && editor.dirty && editor.steps.length>0 && editor.steps.length<=editor.capacity; onClicked: controller.saveMacro(trigger.currentIndex,playback.currentIndex+1,editor.encoded,false) }
        StudioButton { visible: editor.dirty; text: qsTr("Desfazer edição"); onClicked: editor.undo() }
        Item { Layout.fillWidth: true }
        StudioButton { visible: editor.exists; text: qsTr("Remover macro…"); onClicked: confirmRemoval.open() }
    }
    StudioDialog {
        id: confirmRemoval; modal: true; anchors.centerIn: Overlay.overlay
        title: qsTr("Remover a macro de %1 do slot %2?").arg(trigger.currentText).arg(controller.slot)
        standardButtons: Dialog.Cancel | Dialog.Ok
        onAccepted: controller.saveMacro(trigger.currentIndex,1,"",true)
    }
    StudioDialog {
        id: capture
        objectName: "macroCaptureDialog"
        title: qsTr("Gravar do controle")
        modal: true
        anchors.centerIn: Overlay.overlay
        width: Math.min(440, editor.width)
        property var recorded: []
        property var held: []
        property double startedAt: -1
        property string error: ""
        property bool accepting: true
        property int slot: 0
        property int key: -1

        onOpened: {
            recorded = []
            held = []
            startedAt = -1
            error = ""
            accepting = true
            slot = controller.slot
            key = trigger.currentIndex
        }

        function record(button, pressed, time) {
            if (!opened || !accepting || error || (!pressed && !held.includes(button)))
                return
            if (startedAt < 0)
                startedAt = time
            const ms = Math.round((time - startedAt) / 10000) * 10
            const nextHeld = pressed ? held.concat(button) : held.filter(k => k !== button)
            if (ms > 655350 || recorded.length + 1 + nextHeld.length > editor.capacity) {
                accepting = false
                return
            }
            const previous = recorded[recorded.length - 1]
            recorded = recorded.concat({ ms: Math.max(previous?.ms ?? 0, ms), key: button, down: pressed })
            held = nextHeld
            if (recorded.length === editor.capacity)
                accepting = false
        }

        Connections {
            target: axisMonitor
            function onTransition(key, pressed, microseconds) { capture.record(key, pressed, microseconds) }
            function onEventsLost() {
                if (capture.opened)
                    capture.error = qsTr("O Linux perdeu eventos do controle. Recomece a captura.")
            }
            function onChanged() {
                if (capture.opened && capture.recorded.length && axisMonitor.values.length !== 6)
                    capture.error = qsTr("O controle foi desconectado durante a captura.")
            }
        }

        contentItem: ColumnLayout {
            Label {
                text: qsTr("Pressione e solte os botões no controle. O primeiro evento inicia a contagem. Ao aplicar, a captura substitui a sequência do rascunho.")
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
            Label {
                text: capture.error || (axisMonitor.values.length !== 6
                    ? axisMonitor.status || qsTr("Aguardando o controle…")
                    : qsTr("%1 / %2 eventos capturados").arg(capture.recorded.length).arg(editor.capacity))
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
            Label {
                visible: !capture.accepting
                text: qsTr("A captura atingiu o limite. Revise a sequência antes de salvar.")
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
            RowLayout {
                StudioButton { text: qsTr("Cancelar"); onClicked: capture.close() }
                StudioButton {
                    primary: true
                    objectName: "applyMacroCapture"
                    text: qsTr("Aplicar ao rascunho")
                    enabled: !capture.error && capture.recorded.length > 0
                        && capture.slot === controller.slot && capture.key === trigger.currentIndex
                        && controller.editable && !controller.busy
                    onClicked: {
                        const last = capture.recorded[capture.recorded.length - 1].ms
                        const releases = capture.held.map(key => ({ms: Math.min(655350, last + 10), key: key, down: false}))
                        editor.replace(capture.recorded.concat(releases), 0)
                        capture.close()
                    }
                }
            }
        }
    }
    StudioDialog {
        id: advanced; modal: true; anchors.centerIn: Overlay.overlay
        readonly property var parsed: editor.decode(raw.text)
        width: Math.min(460,editor.width); title: qsTr("Editar sequência como texto")
        contentItem: ColumnLayout {
            Label { text: qsTr("Uma linha por evento: instante em ms, código do botão e + ou − (use o hífen para soltar)."); wrapMode: Text.Wrap; Layout.fillWidth: true }
            ScrollView {
                Layout.fillWidth: true; Layout.preferredHeight: 156
                TextArea { id: raw; selectByMouse: true; placeholderText: "0 4 +\n100 4 -" }
            }
            Label { visible: advanced.parsed===null || advanced.parsed.length>editor.capacity; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.errorText; text: advanced.parsed!==null ? qsTr("A sequência tem %1 eventos. Este botão comporta %2.").arg(advanced.parsed.length).arg(editor.capacity) : qsTr("Use até 64 eventos em ordem de tempo, botões de 0 a 21 e instantes de 0 a 655350 ms em múltiplos de 10.") }
            RowLayout {
                StudioButton { text: qsTr("Cancelar"); onClicked: advanced.close() }
                StudioButton { primary: true; text: qsTr("Aplicar ao rascunho"); enabled: advanced.parsed!==null && advanced.parsed.length<=editor.capacity; onClicked: {editor.replace(advanced.parsed,0); advanced.close()} }
            }
        }
    }
}
