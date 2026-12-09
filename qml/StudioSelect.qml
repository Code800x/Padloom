import "style"
import QtQuick
import QtQuick.Controls

ComboBox {
    id: control
    implicitHeight: 38
    implicitWidth: Math.max(76, metrics.advanceWidth + 48)
    TextMetrics { id: metrics; font: control.font; text: control.displayText }
    leftPadding: 12
    rightPadding: 30
    hoverEnabled: true
    background: Rectangle {
        radius: Theme.controlRadius
        color: control.hovered && control.enabled ? Theme.hover : Theme.field
        border.color: control.visualFocus ? Theme.focus : Theme.stroke
        border.width: control.visualFocus ? 2 : 1
        Behavior on color { ColorAnimation { duration: Theme.quickMotion } }
    }
    contentItem: Text {
        text: control.displayText
        font: control.font
        color: control.enabled ? Theme.text : Theme.muted
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    indicator: Canvas {
        id: arrow
        Connections { target: Theme; function onDarkChanged() { arrow.requestPaint() } }
        rotation: control.popup.visible ? 180 : 0
        Behavior on rotation { NumberAnimation { duration: Theme.standardMotion; easing.type: Easing.OutCubic } }
        width: 12; height: 8
        x: control.width-width-12; y: (control.height-height)/2
        onPaint: {
            const c=getContext("2d")
            c.strokeStyle=Theme.secondary; c.lineWidth=1.5
            c.beginPath(); c.moveTo(1,1); c.lineTo(6,6); c.lineTo(11,1); c.stroke()
        }
    }
}
