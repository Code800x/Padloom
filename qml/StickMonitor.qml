import "style"
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

RowLayout {
    id: monitor
    property var axes: []
    onAxesChanged: {
        for (let index = 0; index < sticks.count; ++index) {
            const stick = sticks.itemAt(index)
            if (stick)
                stick.recordSample()
        }
    }
    function fraction(index) {
        const axis = axes[index]
        return axis && axis.maximum>axis.minimum ? Math.max(0,Math.min(1,(axis.raw-axis.minimum)/(axis.maximum-axis.minimum))) : .5
    }
    spacing: 10
    Repeater {
        id: sticks
        model: [qsTr("Analógico esquerdo"),qsTr("Analógico direito")]
        Rectangle {
            id: tile
            required property int index
            required property string modelData
            property bool recording: false
            property var sectors: []
            readonly property int sectorCount: 12
            readonly property int covered: sectors.filter(radius => radius > 0).length
            readonly property real errorPercent: covered === sectorCount
                ? sectors.reduce((total, radius) => total + Math.abs(radius - 1), 0) * 100 / sectorCount
                : 0

            function recordSample() {
                if (monitor.axes.length !== 6) {
                    recording = false
                    sectors = []
                    return
                }
                if (!recording)
                    return
                const x = monitor.fraction(index * 2) * 2 - 1
                const y = monitor.fraction(index * 2 + 1) * 2 - 1
                const radius = Math.hypot(x, y)
                if (radius < 0.65)
                    return
                const turn = Math.PI * 2
                const angle = (Math.atan2(y, x) + turn) % turn
                const sector = Math.floor(angle / turn * sectorCount) % sectorCount
                if (radius <= sectors[sector])
                    return
                const next = sectors.slice()
                next[sector] = radius
                sectors = next
                if (covered === sectorCount)
                    recording = false
            }

            Layout.fillWidth: true; Layout.preferredWidth: 1; implicitHeight: 218; border.color: Theme.panelBorder; color: Theme.surface; radius: Theme.cardRadius
            Label { anchors.top: parent.top; anchors.horizontalCenter: parent.horizontalCenter; anchors.topMargin: 8; text: tile.modelData; font.weight: Font.DemiBold }
            Rectangle {
                id: crosshair
                anchors.top: parent.top
                anchors.topMargin: 30
                anchors.horizontalCenter: parent.horizontalCenter
                width: 90; height: width; radius: width/2; color: Theme.field; border.color: Theme.stroke
                Rectangle { anchors.centerIn: parent; width: parent.width; height: 1; color: Theme.faint }
                Rectangle { anchors.centerIn: parent; width: 1; height: parent.height; color: Theme.faint }
                Repeater {
                    model: tile.sectors
                    Rectangle {
                        required property int index
                        required property real modelData
                        readonly property real angle: (index + 0.5) * Math.PI * 2 / tile.sectorCount
                        readonly property real scaleRadius: (crosshair.width - width) / 2
                        visible: modelData > 0
                        width: 5
                        height: width
                        radius: width / 2
                        color: Theme.accent
                        x: scaleRadius * (1 + Math.max(-1, Math.min(1, Math.cos(angle) * modelData)))
                        y: scaleRadius * (1 + Math.max(-1, Math.min(1, Math.sin(angle) * modelData)))
                    }
                }
                Rectangle {
                    visible: monitor.axes.length>=4
                    x: monitor.fraction(tile.index*2)*(parent.width-width)
                    y: monitor.fraction(tile.index*2+1)*(parent.height-height)
                    width: 10; height: width; radius: width/2; color: Theme.signalColor
                }
            }
            Label {
                anchors.top: crosshair.bottom; anchors.topMargin: 4; anchors.horizontalCenter: parent.horizontalCenter
                text: "X  "+Math.round(200*monitor.fraction(tile.index*2)-100)+"%     Y  "+Math.round(200*monitor.fraction(tile.index*2+1)-100)+"%"
                font.pixelSize: 12; color: Theme.secondary
            }
            StudioButton {
                id: test
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 8
                text: tile.recording ? qsTr("Cancelar teste") : qsTr("Testar circularidade")
                Accessible.name: text + " · " + tile.modelData
                onClicked: {
                    tile.sectors = tile.recording ? [] : Array(tile.sectorCount).fill(0)
                    tile.recording = !tile.recording
                }
            }
            Label {
                anchors.bottom: test.top
                anchors.bottomMargin: 3
                anchors.horizontalCenter: parent.horizontalCenter
                visible: tile.recording || tile.covered === tile.sectorCount
                text: tile.recording
                    ? qsTr("Gire até a borda · %1/%2").arg(tile.covered).arg(tile.sectorCount)
                    : qsTr("Desvio radial médio · %1%").arg(tile.errorPercent.toFixed(1))
                font.pixelSize: 12
                color: Theme.accent
            }
        }
    }
}
