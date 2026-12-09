import "style"
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Pane {
    id: panel
    property bool framed: true
    padding: 20
    Layout.fillWidth: true
    background: Rectangle { visible: panel.framed; radius: Theme.panelRadius; color: Theme.panel; border.color: Theme.panelBorder }
}
