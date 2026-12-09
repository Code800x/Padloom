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
    ToolTip.delay: 500
    ToolTip.visible: (hovered || visualFocus) && label.truncated
    ToolTip.text: text
    opacity: enabled ? 1 : 0.54
    scale: Theme.motionEnabled && down ? 0.975 : 1
    Behavior on scale { NumberAnimation { duration: Theme.quickMotion; easing.type: Easing.OutCubic } }
    Behavior on opacity { NumberAnimation { duration: Theme.quickMotion } }
    contentItem: Text {
        id: label
        text: button.text
        elide: Text.ElideRight
        color: button.primary ? Theme.primaryText : Theme.text
        font: button.font
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignHCenter
    }
    background: Rectangle {
        radius: Theme.controlRadius
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop {
                position: 0
                color: button.primary
                    ? (button.down ? Theme.primaryPressed : button.hovered ? Theme.primaryHover : Theme.primaryStart)
                    : (button.down ? Theme.selection : button.hovered ? Theme.hover : Theme.buttonStart)
                Behavior on color { ColorAnimation { duration: Theme.quickMotion } }
            }
            GradientStop {
                position: 1
                color: button.primary
                    ? (button.down ? Theme.primaryPressed : button.hovered ? Theme.primaryHover : Theme.primaryEnd)
                    : (button.down ? Theme.selection : button.hovered ? Theme.hover : Theme.buttonEnd)
                Behavior on color { ColorAnimation { duration: Theme.quickMotion } }
            }
        }
        border.color: button.visualFocus ? Theme.focus : button.primary ? Theme.primaryBorder : Theme.stroke
        border.width: button.visualFocus ? 2 : 1
    }
}
