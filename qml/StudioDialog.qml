import QtQuick
import QtQuick.Controls
import "style"

Dialog {
    id: dialog
    padding: 18
    topPadding: 10
    spacing: 6
    background: Rectangle {
        radius: Theme.panelRadius
        color: Theme.surface
        border.color: Theme.stroke
    }
    header: Label {
        leftPadding: dialog.padding; rightPadding: dialog.padding
        topPadding: 17; bottomPadding: 5
        text: dialog.title; textFormat: Text.PlainText; wrapMode: Text.Wrap
        font.pixelSize: 19; font.weight: Font.DemiBold; color: Theme.text
    }
}
