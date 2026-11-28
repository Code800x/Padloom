import QtQuick
import "style"

Canvas {
    id: meter
    required property real level
    property string triggerLabel: "LT"
    implicitWidth: 116
    implicitHeight: 98
    readonly property color activeColor: Theme.signalColor
    readonly property color trackColor: Theme.stroke
    readonly property color triggerFill: Theme.surface
    readonly property int tickCount: 29
    readonly property int litTicks: level >= 1 ? tickCount
        : level > 0 ? Math.max(1, Math.floor(level * tickCount)) : 0

    onActiveColorChanged: requestPaint()
    onTrackColorChanged: requestPaint()
    onTriggerFillChanged: requestPaint()
    onLitTicksChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)
        ctx.save()
        ctx.scale(width / 116, height / 98)
        ctx.lineCap = "round"
        ctx.lineJoin = "round"

        // Side view of the shoulder and its tapered trigger.
        ctx.beginPath()
        ctx.moveTo(21, 39)
        ctx.quadraticCurveTo(29, 32, 46, 33)
        ctx.lineTo(56, 36)
        ctx.quadraticCurveTo(60, 38, 58, 43)
        ctx.lineTo(56, 49)
        ctx.lineTo(48, 48)
        ctx.quadraticCurveTo(35, 45, 22, 49)
        ctx.quadraticCurveTo(18, 47, 21, 39)
        ctx.closePath()
        ctx.fillStyle = triggerFill
        ctx.fill()
        ctx.strokeStyle = trackColor
        ctx.lineWidth = 1.5
        ctx.stroke()
        ctx.beginPath()
        ctx.moveTo(48, 50)
        ctx.lineTo(56, 52)
        ctx.quadraticCurveTo(55, 60, 48, 67)
        ctx.quadraticCurveTo(45, 69, 44, 65)
        ctx.quadraticCurveTo(47, 57, 48, 50)
        ctx.closePath()
        ctx.fill()
        ctx.strokeStyle = activeColor
        ctx.stroke()

        // One semicircular scale. Tick length increases with its position.
        ctx.lineWidth = 2.2
        for (let i = 0; i < tickCount; ++i) {
            const position = i / (tickCount - 1)
            const angle = (98 - 196 * position) * Math.PI / 180
            const dx = Math.cos(angle), dy = Math.sin(angle)
            const inner = 34, outer = inner + 3 + 10 * position
            ctx.beginPath()
            ctx.moveTo(48 + inner * dx, 50 + inner * dy)
            ctx.lineTo(48 + outer * dx, 50 + outer * dy)
            ctx.strokeStyle = i < litTicks ? activeColor : trackColor
            ctx.stroke()
        }
        ctx.restore()
    }
    Text {
        x: parent.width * 22 / 116; y: parent.height * 51 / 98
        text: meter.triggerLabel
        color: Theme.secondary; font.pixelSize: 12; font.weight: Font.DemiBold
    }
}
