import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "style"

ColumnLayout {
    id: device
    property int tab: 0
    property var base: []
    property var values: []
    readonly property var offsets: [5,6,7,1,2,8]
    readonly property var labels: ["Taxa de envio","Resolução dos analógicos","Sensibilidade central","Filtro de oscilação","Centralização automática","Filtro de retorno"]
    readonly property var codes: [[1,2,4,8],[1,2,3,4,5,6,7],[14,15,16,17,18,19,20],[0,1],[0,1],[0,1]]
    readonly property var options: [["1000 Hz","500 Hz","250 Hz","125 Hz"],["8 bits","10 bits","12 bits","9 bits","11 bits","14 bits","16 bits"],["14","15","16","17","18","19","20"],["Ligado","Desligado"],["Ligada","Desligada"],["Ligado","Desligado"]]
    readonly property var hints: ["Frequência de envio das entradas ao computador.","Resolução com que a posição do analógico é informada.","Resposta próxima ao centro do analógico."]
    readonly property string key: "0/device/0"
    property bool recovering: false
    property var attemptBase: []
    property var attemptValues: []
    property string report: ""
    function apply() {
        attemptBase=base.slice(); attemptValues=values.slice()
        controller.applyHardware(values)
    }
    function describeValues(values) {
        return labels.map((label,i)=>label+" · "+display(i,values[offsets[i]])).join("\n")
    }
    function reconcile() {
        const actual=Array.from(controller.hardware)
        let next=actual.slice(), lines=[]
        for (let i=0;i<offsets.length;++i) {
            const pos=offsets[i], old=attemptBase[pos], wanted=attemptValues[pos]
            if(old===wanted) continue
            let state
            if(actual[pos]===wanted) state=qsTr("Aplicado")
            else if(actual[pos]===old) {state=qsTr("Pendente"); next[pos]=wanted}
            else state=qsTr("Divergente · escolha o valor para substituir")
            lines.push(labels[i]+" · "+state+" · "+display(i,actual[pos])+"  ("+qsTr("solicitado")+" "+display(i,wanted)+")")
        }
        base=actual; values=next; report=lines.join("\n")
        Drafts.put(key,base,next,qsTr("Ajustes globais"))
        recovering=false
    }
    signal monitorRequested()
    readonly property bool confirming: confirm.visible
    function openConfirmation() { confirm.open() }
    function cancelChanges() { confirm.reject() }
    function confirmChanges() { confirm.accept() }
    function display(i,v) {return options[i][codes[i].indexOf(v)] || qsTr("Código %1").arg(v)}
    function reload() {
        base=Array.from(controller.hardware)
        values=base.length ? Drafts.restore(key,base) : []
    }
    function change(i,n) {
        let next=values.slice(); next[offsets[i]]=codes[i][n]
        values=next; Drafts.put(key,base,next,qsTr("Ajustes globais"))
    }
    function differences() {
        return labels.map((label,i)=>base[offsets[i]]===values[offsets[i]] ? "" : label+" · "+display(i,base[offsets[i]])+" → "+display(i,values[offsets[i]])).filter(Boolean).join("\n")
    }
    Connections { target: controller
        function onProfileUpdated() { device.reload() }
        function onHardwareInterrupted() { device.recovering=true; device.report=qsTr("Consulte o perfil para conferir quais ajustes chegaram ao dispositivo.") }
        function onProfileRead() { if(device.recovering && controller.editable) controller.queryHardware() }
        function onHardwareRead() { if(device.recovering) device.reconcile() }
 }
    FeaturePicker {
        options: [
            { icon: "device", title: qsTr("Ajustes") },
            { icon: "sticks", title: qsTr("Calibração") },
            { icon: "profiles", title: qsTr("Informações") }
        ]
        currentIndex: device.tab
        onActivated: index=>device.tab=index
    }
    ColumnLayout {
        visible: device.tab===0; Layout.fillWidth: true
        StudioButton { objectName: "readHardwareButton"; text: qsTr("Ler ajustes do dispositivo"); enabled: controller.editable; onClicked: controller.queryHardware() }
        Label { visible: text.length>0; text: device.report; Layout.fillWidth: true; wrapMode: Text.Wrap }
        GridLayout {
            Layout.fillWidth: true
            columns: width >= 420 ? 2 : 1
            columnSpacing: 8
            rowSpacing: 8
            Repeater {
                model: device.values.length === 11 ? device.labels : []
                Pane {
                    id: settingCard
                    required property int index
                    required property string modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.fillHeight: true
                    padding: 10
                    background: Rectangle {
                        radius: Theme.cardRadius
                        color: Theme.surface
                        border.color: Theme.panelBorder
                    }
                    contentItem: ColumnLayout {
                        spacing: 4
                        Label {
                            Layout.fillWidth: true
                            text: settingCard.modelData
                            font.weight: Font.DemiBold
                            wrapMode: Text.Wrap
                        }
                        Label {
                            visible: settingCard.index < device.hints.length
                            text: device.hints[settingCard.index] || ""
                            font.pixelSize: 11
                            wrapMode: Text.Wrap
                            Layout.fillWidth: true
                            color: Theme.secondary
                        }
                        Item { Layout.fillHeight: true }
                        StudioSelect {
                            Layout.fillWidth: true
                            model: device.options[settingCard.index]
                            currentIndex: device.codes[settingCard.index].indexOf(device.values[device.offsets[settingCard.index]])
                            enabled: controller.editable && (settingCard.index < 3 || currentIndex >= 0)
                            displayText: device.display(settingCard.index,device.values[device.offsets[settingCard.index]])
                            Accessible.name: settingCard.modelData
                            onActivated: choice => device.change(settingCard.index,choice)
                        }
                    }
                }
            }
        }
        Label { visible: text.length>0; text: device.differences(); wrapMode: Text.Wrap; Layout.fillWidth: true }
        RowLayout {
            visible: device.differences().length>0
            StudioButton { primary: true; text: qsTr("Aplicar ao dispositivo…"); enabled: controller.editable; onClicked: confirm.open() }
            StudioButton { text: qsTr("Desfazer edição"); onClicked: { Drafts.drop(device.key); device.reload() } }
        }
    }
    ColumnLayout {
        visible: device.tab===1; Layout.fillWidth: true
        Repeater {
            model: [
                [qsTr("Entrar na calibração"),qsTr("Coloque os gatilhos em modo linear. Segure Select + Start + direcional para cima por três segundos, até a luz vermelha piscar lentamente.")],
                [qsTr("Percorrer os eixos"),qsTr("Pressione suavemente os dois gatilhos duas vezes e gire cada analógico duas vezes pelo curso completo.")],
                [qsTr("Concluir"),qsTr("Pressione brevemente a mesma combinação para concluir.")]
            ]
            RowLayout {
                required property int index
                required property var modelData
                Layout.fillWidth: true; Layout.topMargin: 5; spacing: 10
                Rectangle {
                    Layout.alignment: Qt.AlignTop; implicitWidth: 25; implicitHeight: 25
                    radius: Theme.controlRadius; color: Theme.selection
                    Label { anchors.centerIn: parent; text: index+1; color: Theme.accent; font.weight: Font.DemiBold }
                }
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 3
                    Label { text: modelData[0]; font.weight: Font.DemiBold }
                    Label { text: modelData[1]; color: Theme.secondary; wrapMode: Text.Wrap; Layout.fillWidth: true }
                }
            }
        }
        StudioButton { text: qsTr("Verificar em Entrada ao vivo"); onClicked: device.monitorRequested() }
        StudioButton { text: qsTr("Guia oficial de calibração"); onClicked: Qt.openUrlExternally("https://shops.flydigi.com/pages/faq-1") }
    }
    ColumnLayout {
        visible: device.tab===2; Layout.fillWidth: true
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.faint }
        Label { text: qsTr("Acesso USB"); font.weight: Font.DemiBold }
        StudioButton {
            objectName: "deviceGrantUsbAccess"
            text: controller.usbSetupRunning ? qsTr("Aplicando regra…") : qsTr("Conceder acesso USB")
            enabled: !controller.busy && !controller.usbSetupRunning
            onClicked: controller.grantUsbAccess()
        }
        Label {
            visible: text.length > 0
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            text: controller.usbSetupStatus
        }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.faint }
        Label { text: qsTr("Firmware"); font.weight: Font.DemiBold }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            StudioButton {
                text: qsTr("Ler versão instalada")
                enabled: !controller.busy
                onClicked: controller.identify()
            }
            StudioButton {
                text: controller.firmwareCheckBusy ? qsTr("Consultando…") : qsTr("Verificar atualizações")
                enabled: !controller.busy && !controller.firmwareCheckBusy
                onClicked: controller.checkFirmwareUpdate()
            }
            StudioButton {
                text: qsTr("Atualizador oficial da Flydigi")
                onClicked: Qt.openUrlExternally("https://shops.flydigi.com/pages/game-center")
            }
        }
        Label {
            visible: text.length > 0
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            text: controller.firmwareCheckStatus
        }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.faint }
        StudioButton {
            id: simulationToggle
            objectName: "toggleFirmwareSimulation"
            Layout.fillWidth: true
            checkable: true
            text: checked ? qsTr("Ocultar simulação de firmware") : qsTr("Mostrar simulação de firmware")
        }
        ColumnLayout {
            Layout.fillWidth: true
            visible: simulationToggle.checked || controller.firmwareSimulationRunning
            Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: qsTr("Reinstala a versão 6.9.3.0 em um dispositivo simulado, com dados de teste em memória.")
            }
            CheckBox {
                id: corruptReadback
                text: qsTr("Simular falha na verificação")
                enabled: !controller.firmwareSimulationRunning
            }
            RowLayout {
                Layout.fillWidth: true
                StudioButton {
                    objectName: "simulateFirmware"
                    text: qsTr("Simular reinstalação")
                    enabled: !controller.firmwareSimulationRunning
                    onClicked: controller.simulateFirmwareUpdate(corruptReadback.checked)
                }
                StudioButton {
                    visible: controller.firmwareSimulationRunning
                    text: qsTr("Cancelar simulação")
                    onClicked: controller.cancelFirmwareSimulation()
                }
            }
            ProgressBar {
                Layout.fillWidth: true
                visible: controller.firmwareSimulationRunning
                from: 0
                to: 100
                value: controller.firmwareSimulationProgress
                Accessible.name: qsTr("Progresso da simulação de firmware")
            }
            Label {
                visible: text.length > 0
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: controller.firmwareSimulationStatus
            }
        }
    }
    StudioDialog {
        id: confirm; width: Math.min(460,device.width); modal: true; anchors.centerIn: Overlay.overlay
        title: qsTr("Aplicar a todos os perfis?")
        Label { text: device.differences(); wrapMode: Text.Wrap }
        standardButtons: Dialog.Ok|Dialog.Cancel
        onAccepted: { device.report=""; device.apply() }
    }
}
