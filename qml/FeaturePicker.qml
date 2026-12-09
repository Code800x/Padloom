import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "style"

RowLayout {
    id: picker
    required property var options
    property int currentIndex: 0
    signal activated(int index)
    Layout.fillWidth: true
    spacing: 6

    Repeater {
        id: choices
        model: picker.options
        AbstractButton {
            id: choice
            required property int index
            required property var modelData
            readonly property bool selected: picker.currentIndex === index
            text: modelData.title
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            implicitHeight: 52
            hoverEnabled: true
            Accessible.role: Accessible.RadioButton
            Accessible.checkable: true
            Accessible.checked: selected
            onClicked: picker.activated(index)

            function move(direction) {
                const next = (index + direction + choices.count) % choices.count
                picker.activated(next)
                choices.itemAt(next).forceActiveFocus(Qt.TabFocusReason)
            }
            Keys.onLeftPressed: move(mirrored ? 1 : -1)
            Keys.onRightPressed: move(mirrored ? -1 : 1)

            background: Rectangle {
                radius: Theme.controlRadius
                color: choice.selected ? Theme.selection : choice.hovered ? Theme.hover : Theme.field
                Behavior on color { ColorAnimation { duration: Theme.quickMotion } }
                border.color: choice.visualFocus ? Theme.focus : choice.selected ? Theme.accent : Theme.panelBorder
                border.width: choice.visualFocus ? 2 : 1
            }

            contentItem: RowLayout {
                spacing: 7
                Rectangle {
                    visible: !!choice.modelData.key
                    Layout.leftMargin: 8
                    Layout.preferredWidth: 29
                    Layout.preferredHeight: 29
                    radius: 8
                    color: choice.selected ? Theme.accent : Theme.surface
                    Label {
                        anchors.centerIn: parent
                        text: choice.modelData.key || ""
                        color: choice.selected ? Theme.ink : Theme.text
                        font.weight: Font.DemiBold
                        font.pixelSize: 11
                    }
                }
                Image {
                    visible: !!choice.modelData.icon
                    Layout.leftMargin: 8
                    Layout.preferredWidth: 21
                    Layout.preferredHeight: 21
                    source: choice.modelData.icon
                        ? (Theme.dark ? "art/" : "art/light/") + choice.modelData.icon + ".png" : ""
                    mipmap: true
                }
                Label {
                    Layout.fillWidth: true
                    Layout.rightMargin: 6
                    text: choice.text
                    wrapMode: Text.Wrap
                    font.pixelSize: 12
                    font.weight: choice.selected ? Font.DemiBold : Font.Normal
                    color: choice.selected ? Theme.accent : Theme.text
                }
            }
        }
    }
}
