import "style"
import QtQuick
import QtQuick.Controls

Button {
    id: button
    property bool primary: false
    implicitHeight: 37
    leftPadding: 15
    rightPadding: 15
    hoverEnabled: true
    opacity: enabled ? 1 : 0.54
    contentItem: Text {
        text: button.text
        color: button.primary ? Theme.primaryText : Theme.text
        font: button.font
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignHCenter
    }
    background: Rectangle {
        radius: Theme.controlRadius
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: button.primary ? (button.down ? Theme.primaryPressed : button.hovered ? Theme.primaryHover : Theme.primaryStart) : (button.hovered ? Theme.hover : Theme.buttonStart) }
            GradientStop { position: 1; color: button.primary ? (button.down ? Theme.primaryPressed : button.hovered ? Theme.primaryHover : Theme.primaryEnd) : (button.hovered ? Theme.hover : Theme.buttonEnd) }
        }
        border.color: button.visualFocus ? Theme.focus : button.primary ? Theme.primaryBorder : Theme.stroke
        border.width: button.visualFocus ? 2 : 1
    }
}
