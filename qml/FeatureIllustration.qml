import QtQuick
import "style"

Canvas {
    id: illustration
    required property int feature
    onFeatureChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    Connections {
        target: Theme
        function onDarkChanged() { illustration.requestPaint() }
    }

    onPaint: {
        const c = getContext("2d")
        c.reset()
        c.clearRect(0, 0, width, height)
        if (width < 1 || height < 1) return
        const scale = Math.min(width / 112, height / 66)
        c.translate((width - 112 * scale) / 2, (height - 66 * scale) / 2)
        c.scale(scale, scale)
        c.lineCap = "round"
        c.lineJoin = "round"

        function line(points, color, strokeWidth) {
            c.beginPath()
            c.moveTo(points[0], points[1])
            for (let i = 2; i < points.length; i += 2)
                c.lineTo(points[i], points[i + 1])
            c.strokeStyle = color
            c.lineWidth = strokeWidth
            c.stroke()
        }
        function circle(x, y, radius, fill, stroke) {
            c.beginPath()
            c.arc(x, y, radius, 0, 2 * Math.PI)
            if (fill) { c.fillStyle = fill; c.fill() }
            if (stroke) { c.strokeStyle = stroke; c.lineWidth = 1; c.stroke() }
        }

        const ink = Theme.accent, fine = Theme.stroke
        switch (feature) {
        case 0:
            for (const slot of [[26,24],[64,24],[26,42],[64,42]]) {
                c.fillStyle = slot[0] === 26 && slot[1] === 24 ? Theme.selection : Theme.field
                c.strokeStyle = fine
                c.lineWidth = 1
                c.beginPath()
                c.roundedRect(slot[0],slot[1]-9,24,15,4,4)
                c.fill()
                c.stroke()
            }
            break
        case 1:
            for (const button of [[56, 12, "Y"], [79, 33, "B"], [56, 54, "A"], [33, 33, "X"]]) {
                circle(button[0], button[1], 10, button[2] === "A" ? Theme.selection : Theme.surface, fine)
                c.font = "bold 10px sans-serif"
                c.fillStyle = ink
                c.textAlign = "center"
                c.textBaseline = "middle"
                c.fillText(button[2], button[0], button[1])
            }
            break
        case 2:
            for (const stick of [[35, 31], [77, 37]]) {
                circle(stick[0], stick[1], 18, Theme.field, fine)
                circle(stick[0], stick[1], 11, "", Theme.faint)
                line([stick[0] - 15, stick[1], stick[0] + 15, stick[1]], fine, 1)
                line([stick[0], stick[1] - 15, stick[0], stick[1] + 15], fine, 1)
                circle(stick[0] + 6, stick[1] - 7, 3.5, ink, "")
            }
            break
        case 3:
            for (const trigger of [[29, 30], [66, 42]]) {
                const x = trigger[0]
                line([x, 25, x, 16, x + 7, 10, x + 18, 10, x + 23, 16, x + 23, 20], ink, 2.5)
                line([x + 2, 54, x + 2, 29], fine, 5)
                line([x + 21, 54, x + 21, 29], fine, 5)
                line([x + 2, 54, x + 2, trigger[1]], ink, 4)
                line([x + 21, 54, x + 21, trigger[1] + 5], ink, 4)
            }
            break
        case 4:
            c.save()
            c.translate(56, 33)
            for (const angle of [-0.7, 0.7]) {
                c.save()
                c.rotate(angle)
                c.beginPath()
                c.ellipse(-33, -12, 66, 24)
                c.strokeStyle = fine
                c.lineWidth = 1.5
                c.stroke()
                circle(27, 7, 3.5, ink, "")
                c.restore()
            }
            circle(0, 0, 7, Theme.selection, ink)
            c.restore()
            break
        case 5:
            line([13,33,25,33,32,19,40,48,49,11,58,55,67,22,75,42,84,33,99,33], ink, 2.5)
            break
        case 6:
            line([22, 32, 90, 32], fine, 2)
            for (const x of [24, 56, 88]) {
                circle(x, 32, 10, Theme.selection, ink)
                line([x - 3,32,x + 3,32], ink, 1.5)
            }
            break
        case 7: {
            const rainbow = c.createLinearGradient(21, 30, 89, 42)
            rainbow.addColorStop(0, "#76d5ff")
            rainbow.addColorStop(0.5, "#ba8bf7")
            rainbow.addColorStop(1, "#f299dd")
            line([20, 24, 53, 45, 57, 45, 91, 24], rainbow, 6)
            break
        }
        case 8:
            for (const y of [19, 33, 47]) line([12, y, 102, y], fine, 1)
            line([12, 38, 27, 38, 37, 24, 48, 47, 58, 15, 69, 40, 81, 30, 102, 30], ink, 2.4)
            circle(102, 30, 3, ink, "")
            break
        case 9:
            line([36, 13, 36, 23, 50, 23, 50, 13], ink, 2)
            line([31, 23, 55, 23, 55, 34, 49, 41, 37, 41, 31, 34, 31, 23], ink, 2.5)
            c.beginPath()
            c.moveTo(43, 42)
            c.bezierCurveTo(43, 61, 74, 62, 76, 37)
            c.strokeStyle = fine
            c.lineWidth = 2.5
            c.stroke()
            circle(76, 34, 3.5, ink, "")
            break
        }
    }
}
