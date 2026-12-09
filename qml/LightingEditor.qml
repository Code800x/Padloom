import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs as Files
import "style"

ColumnLayout {
    id: editor
    objectName: "lightingEditor"
    Layout.fillWidth: true
    spacing: 12
    signal restoreRequested()
    signal refreshRequested()
    property bool reading: false
    property int mode: 0
    property int intensity: 0
    property int cycle: 0
    property var colors: ["#b999ff","#64cee8"]
    property int chosen: 0
    readonly property var names: [qsTr("Manter efeito e cores"),qsTr("Fluxo"),qsTr("Respiração"),qsTr("Gradiente"),qsTr("Por acionamento"),qsTr("Cor fixa"),qsTr("Desligado")]
    readonly property var current: controller.lightSettings
    readonly property bool loaded: controller.editable && current.length===3
    readonly property bool paletteMode: mode>=2 && mode<=5
    readonly property var paletteColors: mode===5 ? colors.slice(0,1) : colors
    readonly property int previewMode: mode===0 ? (current[0] ?? 0) : mode
    readonly property var previewColors: previewMode===1 ? ["#61e1ef","#d08bff","#ef6ab9"]
        : previewMode===6 ? [] : mode===0 ? controller.lightPalette : paletteColors
    readonly property bool dirty: loaded && controller.lightSignature.length>0 && controller.lightsDiffer(mode,intensity,cycle,paletteMode ? paletteColors.join(" ") : "")
    readonly property string savedEffect: names[current[0]] && current[0]!==0 ? names[current[0]] : qsTr("Padrão do perfil")
    function resetDraft() {
        mode=0; intensity=current[1] || 0; cycle=current[2] || 0
        colors=controller.lightPalette.length ? Array.from(controller.lightPalette) : ["#b999ff","#64cee8"]; chosen=0
    }
    function remember() {
        if (!loaded) return
        const key=Drafts.key("light",0)
        if (!dirty) { Drafts.drop(key); return }
        Drafts.put(key,controller.lightSignature,[mode,intensity,cycle,colors.slice()],qsTr("Iluminação"))
    }
    function reload() {
        resetDraft()
        const value=Drafts.restore(Drafts.key("light",0),controller.lightSignature)
        if (Array.isArray(value)) { mode=value[0]; intensity=value[1]; cycle=value[2]; colors=value[3] }

    }
    property bool saving: false
    function save() { saving=true; controller.applyLights(mode,intensity,cycle,paletteMode ? paletteColors.join(" ") : ""); if (!controller.busy) saving=false }
    function setMode(value) { mode=value; chosen=0; remember() }
    function setColor(value) {
        const copy=colors.slice(); copy[chosen]=value.toLowerCase(); colors=copy; remember()
    }
    function appendColor() {
        if (mode===5 || colors.length>=5) return
        colors=colors.concat(["#ffc181"]); chosen=colors.length-1; remember()
    }
    function removeColor() {
        if (mode===5 || colors.length<=1) return
        const copy=colors.slice(); copy.splice(chosen,1)
        chosen=Math.min(chosen,copy.length-1); colors=copy; remember()
    }
    Connections { target: controller; function onLightsRead() { if (editor.saving) Drafts.drop(Drafts.key("light",0)); editor.saving=false; editor.reload() }
        function onChanged() { if(controller.stale) editor.saving=false } }
    RowLayout {
        Layout.fillWidth: true
        Label {
            Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.secondary
            text: editor.reading ? qsTr("Consultando a iluminação do controle…")
                                : editor.loaded ? qsTr("No controle · %1 · brilho %2%").arg(editor.savedEffect).arg(editor.current[1])
                                : qsTr("Iluminação indisponível.")
        }
        StudioButton {
            text: editor.loaded ? qsTr("Reler do controle") : qsTr("Ler iluminação")
            enabled: !editor.reading && !controller.busy
            onClicked: editor.refreshRequested()
        }
    }
    ControllerView {
        visible: editor.loaded
        Layout.fillWidth: true; Layout.preferredHeight: editor.width<520 ? 130 : 140
        page: 7
        heading: editor.dirty ? qsTr("Prévia da edição") : qsTr("Vader 4 Pro")
        caption: editor.dirty ? (editor.mode===0 ? editor.savedEffect : editor.names[editor.mode])+"  ·  "+editor.intensity+"%" : qsTr("Faixa RGB frontal")
        ledPreview: editor.previewMode===6 || editor.previewColors.length>0
        ledColors: editor.previewColors
        ledBrightness: editor.previewMode===6 ? 0 : editor.intensity/100
    }
    ColumnLayout {
        visible: editor.loaded; Layout.fillWidth: true; spacing: 9
        RowLayout {
            Layout.fillWidth: true
            Label { text: qsTr("Efeito"); font.bold: true }
            StudioSelect {
                Layout.fillWidth: true; model: editor.names; currentIndex: editor.mode
                Accessible.name: qsTr("Efeito de iluminação"); onActivated: n=>editor.setMode(n)
            }
        }
        Pane {
            visible: editor.paletteMode; Layout.fillWidth: true; padding: 12
            background: Rectangle { radius: Theme.cardRadius; color: Theme.surface; border.color: Theme.panelBorder }
            contentItem: ColumnLayout {
                spacing: 8
                RowLayout {
                    Layout.fillWidth: true
                    Label { Layout.fillWidth: true; text: editor.mode===5 ? qsTr("Cor da faixa") : qsTr("Cores da sequência"); font.weight: Font.DemiBold }
                    Label { visible: editor.mode!==5; text: qsTr("%1 de 5 cores").arg(editor.paletteColors.length); color: Theme.secondary }
                }
                Flow {
                    Layout.fillWidth: true; spacing: 6
                    Repeater {
                        id: swatches
                        model: editor.paletteColors
                        AbstractButton {
                            id: chip
                            required property string modelData
                            required property int index
                            readonly property bool selected: editor.chosen===index
                            width: chipContent.implicitWidth+18; height: 36
                            hoverEnabled: true
                            Accessible.name: qsTr("Cor %1, %2").arg(index+1).arg(modelData)
                            Accessible.role: Accessible.RadioButton; Accessible.checked: selected
                            activeFocusOnTab: selected
                            function selectOffset(offset) {
                                editor.chosen=(index+offset+swatches.count)%swatches.count
                                swatches.itemAt(editor.chosen).forceActiveFocus(Qt.TabFocusReason)
                            }
                            Keys.onLeftPressed: selectOffset(mirrored ? 1 : -1)
                            Keys.onRightPressed: selectOffset(mirrored ? -1 : 1)
                            onClicked: editor.chosen=index
                            background: Rectangle {
                                radius: Theme.controlRadius; color: chip.selected ? Theme.selection : chip.hovered ? Theme.hover : Theme.field
                                border.color: chip.visualFocus ? Theme.focus : chip.selected ? Theme.accent : Theme.stroke
                                border.width: chip.visualFocus || chip.selected ? 2 : 1
                            }
                            Row {
                                id: chipContent; anchors.centerIn: parent; spacing: 6
                                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; radius: 4; color: chip.modelData; border.color: "#80808080" }
                                Label { text: chip.modelData.toUpperCase(); color: Theme.text; font.pixelSize: 12; font.weight: chip.selected ? Font.DemiBold : Font.Normal }
                            }
                        }
                    }
                }
                Label {
                    visible: !controller.lightPalette.length; Layout.fillWidth: true
                    wrapMode: Text.Wrap; color: Theme.secondary
                    text: qsTr("O controle não informou uma paleta editável para o efeito gravado.")
                }
                Flow {
                    Layout.fillWidth: true; spacing: 6
                    StudioButton {
                        text: qsTr("Editar cor %1…").arg(editor.chosen+1)
                        onClicked: { picker.selectedColor=editor.colors[editor.chosen]; picker.open() }
                    }
                    StudioButton { visible: editor.mode!==5; text: qsTr("Adicionar cor"); enabled: editor.colors.length<5; onClicked: editor.appendColor() }
                    StudioButton { visible: editor.mode!==5; text: qsTr("Remover cor %1").arg(editor.chosen+1); enabled: editor.colors.length>1; onClicked: editor.removeColor() }
                }
            }
        }
        Repeater {
            model: [qsTr("Brilho (%)"),qsTr("Ciclo (0–255)")]
            RowLayout {
                required property int index
                required property string modelData
                Layout.fillWidth: true
                Label { text: modelData; Layout.preferredWidth: 108 }
                Slider {
                    id: slide
                    Layout.fillWidth: true; from: 0; to: index===0 ? 100 : 255; stepSize: 1
                    value: index===0 ? editor.intensity : editor.cycle
                    Accessible.name: modelData
                    onMoved: { if(index===0) editor.intensity=Math.round(value); else editor.cycle=Math.round(value); editor.remember() }
                    background: Rectangle {
                        x: slide.leftPadding; y: (slide.height-height)/2; width: slide.availableWidth; height: 5; radius: 3; color: Theme.faint
                        Rectangle { width: slide.visualPosition*parent.width; height: parent.height; radius: 3; color: Theme.accent }
                    }
                    handle: Rectangle {
                        x: slide.leftPadding+slide.visualPosition*(slide.availableWidth-width); y:(slide.height-height)/2
                        width: 18; height: 18; radius: 9; color: Theme.field; border.color: slide.visualFocus ? Theme.focus : Theme.accent; border.width: 2
                    }
                }
                StudioSpinBox {
                    from: 0; to: index===0 ? 100 : 255; editable: true
                    value: index===0 ? editor.intensity : editor.cycle
                    Accessible.name: modelData
                    onValueModified: { if(index===0) editor.intensity=value; else editor.cycle=value; editor.remember() }
                }
            }
        }
        Flow {
            Layout.fillWidth: true; spacing: 6
            StudioButton { primary: true; text: qsTr("Salvar no slot %1").arg(controller.slot); enabled: editor.dirty; onClicked: editor.save() }
            StudioButton { visible: editor.dirty; text: qsTr("Desfazer edição"); onClicked: { Drafts.drop(Drafts.key("light",0)); editor.resetDraft() } }
            StudioButton { text: qsTr("Restaurar backup…"); onClicked: editor.restoreRequested() }
        }
    }
    Files.ColorDialog { id: picker; title: qsTr("Escolher cor da faixa"); onAccepted: editor.setColor(selectedColor.toString()) }
}
