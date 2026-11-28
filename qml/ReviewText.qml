import QtQuick
import QtQuick.Controls
import "style"

ScrollView {
    id: box
    required property string text
    property int heightLimit: 180
    padding: 10; rightPadding: 16
    implicitHeight: Math.min(heightLimit,body.implicitHeight+topPadding+bottomPadding)
    contentWidth: availableWidth; clip: true
    ScrollBar.vertical.policy: body.contentHeight > availableHeight ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
    background: Rectangle {
        radius: Theme.controlRadius; color: Theme.field
        border.color: body.activeFocus ? Theme.focus : Theme.panelBorder
    }
    TextEdit {
        id: body
        width: box.availableWidth; readOnly: true; selectByMouse: true; activeFocusOnTab: true
        text: box.text; textFormat: TextEdit.PlainText; wrapMode: TextEdit.Wrap
        color: Theme.text; selectedTextColor: box.palette.highlightedText; selectionColor: box.palette.highlight
        Accessible.name: box.Accessible.name
    }
}
