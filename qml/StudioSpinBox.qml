import QtQuick
import QtQuick.Controls
import "style"

SpinBox {
    id: control
    implicitWidth: Math.max(118, implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: 38
    hoverEnabled: true

    component StepButton: Rectangle {
        required property bool increase
        readonly property bool rightSide: increase !== control.mirrored
        readonly property bool pressed: increase ? control.up.pressed : control.down.pressed
        readonly property bool hovered: increase ? control.up.hovered : control.down.hovered
        implicitWidth: 32
        implicitHeight: 32
        x: rightSide ? control.width - width - 3 : 3
        y: (control.height-height)/2
        radius: Theme.insetRadius
        color: pressed ? Theme.selection : hovered && enabled ? Theme.hover : "transparent"
        Label {
            anchors.centerIn: parent
            text: parent.increase ? "+" : "−"
            font.pixelSize: 17
            color: parent.enabled ? Theme.accent : Theme.muted
            opacity: parent.enabled ? 1 : 0.5
        }
    }
    up.indicator: StepButton { increase: true }
    down.indicator: StepButton { increase: false }
    background: Rectangle {
        radius: Theme.controlRadius
        color: control.enabled ? Theme.field : Theme.surface
        border.color: control.activeFocus ? Theme.focus : Theme.stroke
        border.width: control.activeFocus ? 2 : 1
    }
}
