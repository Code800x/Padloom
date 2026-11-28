import "style"
import QtQuick
import QtQuick.Controls

TextField {
    id: field
    implicitHeight: 38
    leftPadding: 12; rightPadding: 12
    placeholderTextColor: Theme.muted
    background: Rectangle {
        radius: Theme.controlRadius; color: Theme.field
        border.color: field.activeFocus ? Theme.focus : Theme.stroke
        border.width: field.activeFocus ? 2 : 1
    }
}
