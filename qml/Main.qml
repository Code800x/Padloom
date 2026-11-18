import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    width: 540
    height: 320
    visible: true
    title: "Padloom"
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 32
        spacing: 14
        Label { text: qsTr("Vader 4 Pro"); font.pixelSize: 32; font.bold: true }
        Label { text: qsTr("Conecte o controle por cabo USB."); wrapMode: Text.Wrap; Layout.fillWidth: true }
        Button { text: qsTr("Consultar firmware"); enabled: !controller.busy; onClicked: controller.identify() }
        Label { text: controller.status; wrapMode: Text.Wrap; Layout.fillWidth: true; Accessible.role: Accessible.StaticText }
        Item { Layout.fillHeight: true }
    }
}
