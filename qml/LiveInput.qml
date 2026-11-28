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
    spacing: 10

    Label {
        visible: !live.connected
        Layout.fillWidth: true; wrapMode: Text.Wrap
        text: live.status || qsTr("Aguardando entrada do Vader 4 Pro…")
        color: Theme.secondary
    }
    GridLayout {
        visible: live.connected; Layout.fillWidth: true
        columns: 2; columnSpacing: 10; rowSpacing: 8
        Label { text: qsTr("Botões pressionados"); color: Theme.secondary }
        Label {
            Layout.fillWidth: true; wrapMode: Text.Wrap
            text: live.pressedKeys.map(key=>controller.buttons[key]).join(" + ") || qsTr("Nenhum")
            color: live.pressedKeys.length ? Theme.accent : Theme.text; font.weight: Font.DemiBold
        }
        Label { visible: live.lastKey>=0; text: qsTr("Última saída"); color: Theme.secondary }
        Label {
            visible: live.lastKey>=0; Layout.fillWidth: true; wrapMode: Text.Wrap
            text: (controller.buttons[live.lastKey] || "")+"  ·  "+(live.duration<0 ? qsTr("pressionado") : live.duration+" ms")
        }
    }
    StickMonitor { visible: live.connected; Layout.fillWidth: true; axes: live.axes }
    RowLayout {
        visible: live.connected; Layout.fillWidth: true; spacing: 10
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
                        Label { text: Math.round(100*trigger.travel)+"%"; color: Theme.accent }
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
        id: rawToggle; visible: live.connected
        text: qsTr("Mostrar valores brutos do Linux")
    }
    GridLayout {
        visible: live.connected && rawToggle.checked; Layout.fillWidth: true
        columns: 3; columnSpacing: 14
        Repeater {
            model: live.axes
            RowLayout {
                required property int index
                required property var modelData
                Layout.fillWidth: true; Layout.preferredWidth: 1
                Label { text: ["LX","LY","RX","RY","LT","RT"][index]; color: Theme.secondary }
                Label { Layout.fillWidth: true; horizontalAlignment: Text.AlignRight; text: modelData.raw }
            }
        }
    }
}
