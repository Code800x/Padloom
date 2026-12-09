import QtQuick
import QtQuick.Controls
import "style"

Rectangle {
    id: group
    required property var options
    property int currentIndex: 0
    signal activated(int index)
    implicitWidth: choices.implicitWidth + 8
    implicitHeight: choices.implicitHeight + 8
    radius: Theme.controlRadius
    color: Theme.field
    border.color: Theme.stroke

    Row {
        id: choices
        anchors.centerIn: parent
        spacing: 2
        Repeater {
            id: segments
            model: group.options
            AbstractButton {
                id: segment
                required property int index
                required property string modelData
                text: modelData
                checked: index===group.currentIndex
                hoverEnabled: true
                activeFocusOnTab: checked
                Accessible.role: Accessible.RadioButton
                Accessible.name: modelData
                Accessible.checked: checked
                implicitWidth: Math.max(46,label.implicitWidth+22)
                implicitHeight: 29
                function step(direction) {
                    const next=(index+direction+segments.count)%segments.count
                    group.activated(next)
                    segments.itemAt(next).forceActiveFocus(Qt.TabFocusReason)
                }
                Keys.onLeftPressed: step(mirrored ? 1 : -1)
                Keys.onRightPressed: step(mirrored ? -1 : 1)
                onClicked: group.activated(index)
                background: Rectangle {
                    radius: Theme.insetRadius
                    color: segment.checked ? Theme.selection : segment.hovered ? Theme.hover : "transparent"
                    Behavior on color { ColorAnimation { duration: Theme.quickMotion } }
                    border.width: segment.visualFocus ? 2 : 1
                    border.color: segment.visualFocus ? Theme.focus : segment.checked ? Theme.stroke : "transparent"
                }
                contentItem: Text {
                    id: label
                    text: segment.text
                    color: segment.checked ? Theme.accent : Theme.secondary
                    font.pixelSize: 12
                    font.weight: segment.checked ? Font.DemiBold : Font.Normal
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
            }
        }
    }
}
