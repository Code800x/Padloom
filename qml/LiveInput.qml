import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "style"

ColumnLayout {
    id: live
    required property var axes
    required property var pressedKeys
    required property int lastKey
    required property int duration
    required property string status
    readonly property bool connected: axes.length===6
    // A faixa de conteúdo estreita empilha os blocos em vez de espremer o texto.
    readonly property bool narrow: width < 560
    readonly property var axisNames: ["LX","LY","RX","RY","LT","RT"]
    readonly property string lastOutput: live.lastKey < 0 ? qsTr("Ainda sem saída")
        : (controller.buttons[live.lastKey] || qsTr("Saída %1").arg(live.lastKey)) + "  ·  "
          + (live.duration < 0 ? qsTr("pressionado") : live.duration + " ms")
    spacing: 10

    // Estado desconectado: um bloco só, com título e a mensagem do monitor.
    Rectangle {
        id: waiting
        visible: !live.connected
        Layout.fillWidth: true
        implicitHeight: waitingBody.implicitHeight + 24
        radius: Theme.cardRadius; color: Theme.surface; border.color: Theme.panelBorder
        ColumnLayout {
            id: waitingBody
            anchors.fill: parent; anchors.margins: 12; spacing: 4
            Label { text: qsTr("Sem entrada ao vivo"); font.weight: Font.DemiBold }
            Label {
                Layout.fillWidth: true; wrapMode: Text.Wrap
                text: live.status || qsTr("Aguardando entrada do Vader 4 Pro…")
                color: Theme.secondary
            }
        }
    }

    // Estado conectado: leituras em um único bloco, na ordem botões, analógicos, gatilhos, brutos.
    ColumnLayout {
        id: readings
        visible: live.connected
        Layout.fillWidth: true
        spacing: 10

        RowLayout {
            Layout.fillWidth: true; spacing: 8
            Rectangle { Layout.preferredWidth: 8; Layout.preferredHeight: 8; radius: 4; color: Theme.signalColor }
            Label { text: qsTr("Leitura ativa"); color: Theme.secondary; font.pixelSize: 12; font.weight: Font.DemiBold }
            Label {
                visible: live.status.length > 0; Layout.fillWidth: true; wrapMode: Text.Wrap
                text: live.status; color: Theme.muted; font.pixelSize: 12
                horizontalAlignment: Text.AlignRight
            }
        }

        Rectangle {
            id: buttonsCard
            Layout.fillWidth: true
            implicitHeight: buttonsBody.implicitHeight + 24
            radius: Theme.cardRadius; color: Theme.surface; border.color: Theme.panelBorder
            ColumnLayout {
                id: buttonsBody
                anchors.fill: parent; anchors.margins: 12; spacing: 8
                RowLayout {
                    Layout.fillWidth: true
                    Label { Layout.fillWidth: true; text: qsTr("Botões pressionados"); color: Theme.secondary; font.weight: Font.DemiBold }
                    Label {
                        visible: text.length > 0; color: Theme.muted; font.pixelSize: 12
                        text: !live.pressedKeys.length ? ""
                            : live.pressedKeys.length === 1 ? qsTr("1 ativo")
                            : qsTr("%1 ativos").arg(live.pressedKeys.length)
                    }
                }
                Flow {
                    Layout.fillWidth: true; spacing: 6
                    Label {
                        visible: !live.pressedKeys.length
                        text: qsTr("Nenhum"); color: Theme.muted; font.weight: Font.DemiBold
                    }
                    Repeater {
                        model: live.pressedKeys
                        Rectangle {
                            id: chip
                            required property int index
                            required property var modelData
                            readonly property string label: controller.buttons[modelData] !== undefined
                                ? controller.buttons[modelData] : String(modelData)
                            implicitWidth: chipLabel.implicitWidth + 20
                            implicitHeight: chipLabel.implicitHeight + 10
                            radius: Theme.controlRadius; color: Theme.selection; border.color: Theme.primaryBorder
                            Label {
                                id: chipLabel; anchors.centerIn: parent
                                text: chip.label; color: Theme.accent; font.weight: Font.DemiBold
                            }
                        }
                    }
                }
                Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.faint }
                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    Label { text: qsTr("Última saída"); color: Theme.secondary }
                    Label {
                        Layout.fillWidth: true; wrapMode: Text.Wrap
                        text: live.lastOutput
                        color: live.lastKey >= 0 ? Theme.text : Theme.muted
                        font.weight: live.lastKey >= 0 ? Font.DemiBold : Font.Normal
                    }
                }
            }
        }

        Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: Theme.secondary
            text: axisMonitor.reportRate > 0
                ? qsTr("Eventos recebidos: %1 Hz durante o movimento").arg(axisMonitor.reportRate)
                : qsTr("Mova um analógico continuamente para medir a taxa de eventos do Linux.")
        }

        StickMonitor { Layout.fillWidth: true; axes: live.axes }

        GridLayout {
            objectName: "liveTriggerGrid"
            Layout.fillWidth: true
            columns: live.narrow ? 1 : 2; columnSpacing: 10; rowSpacing: 8
            Repeater {
                model: [qsTr("Gatilho esquerdo · LT"),qsTr("Gatilho direito · RT")]
                Rectangle {
                    id: trigger
                    required property int index
                    required property string modelData
                    readonly property var axis: live.axes[4+index]
                    readonly property real travel: axis && axis.maximum>axis.minimum
                        ? Math.max(0,Math.min(1,(axis.raw-axis.minimum)/(axis.maximum-axis.minimum))) : 0
                    Layout.fillWidth: true; Layout.preferredWidth: 1
                    implicitHeight: triggerBody.implicitHeight+24
                    radius: Theme.cardRadius; color: Theme.surface; border.color: Theme.panelBorder
                    ColumnLayout {
                        id: triggerBody
                        anchors.fill: parent; anchors.margins: 12; spacing: 8
                        RowLayout {
                            Layout.fillWidth: true
                            Label { text: trigger.modelData; Layout.fillWidth: true; wrapMode: Text.Wrap; font.weight: Font.DemiBold }
                            Label { text: Math.round(100*trigger.travel)+"%"; color: Theme.accent; font.weight: Font.DemiBold }
                        }
                        Rectangle {
                            Layout.fillWidth: true; implicitHeight: 6; radius: 3; color: Theme.faint
                            Rectangle { width: parent.width*trigger.travel; height: parent.height; radius: 3; color: Theme.accent }
                        }
                    }
                }
            }
        }

        CheckBox {
            id: rawToggle
            text: qsTr("Mostrar valores brutos do Linux")
            Layout.fillWidth: true
        }
        GridLayout {
            objectName: "liveRawGrid"
            visible: rawToggle.checked; Layout.fillWidth: true
            columns: live.narrow ? 2 : 3; columnSpacing: 14; rowSpacing: 6
            Repeater {
                model: live.axes
                RowLayout {
                    required property int index
                    required property var modelData
                    Layout.fillWidth: true; Layout.preferredWidth: 1
                    Label { text: live.axisNames[index]; color: Theme.secondary; font.weight: Font.DemiBold }
                    Label { Layout.fillWidth: true; horizontalAlignment: Text.AlignRight; text: modelData.raw }
                }
            }
        }
    }
}
