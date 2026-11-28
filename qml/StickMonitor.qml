import "style"
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

RowLayout {
    id: monitor
    property var axes: []
    function fraction(index) {
        const axis = axes[index]
        return axis && axis.maximum>axis.minimum ? Math.max(0,Math.min(1,(axis.raw-axis.minimum)/(axis.maximum-axis.minimum))) : .5
    }
    spacing: 10
    Repeater {
        model: [qsTr("Analógico esquerdo"),qsTr("Analógico direito")]
        Rectangle {
            id: tile
            required property int index
            required property string modelData
            Layout.fillWidth: true; Layout.preferredWidth: 1; implicitHeight: 154; border.color: Theme.panelBorder; color: Theme.surface; radius: Theme.cardRadius
            Label { anchors.top: parent.top; anchors.horizontalCenter: parent.horizontalCenter; anchors.topMargin: 8; text: tile.modelData; font.weight: Font.DemiBold }
            Rectangle {
                anchors.centerIn: parent
                width: 90; height: width; radius: width/2; color: Theme.field; border.color: Theme.stroke
                Rectangle { anchors.centerIn: parent; width: parent.width; height: 1; color: Theme.faint }
                Rectangle { anchors.centerIn: parent; width: 1; height: parent.height; color: Theme.faint }
                Rectangle {
                    visible: monitor.axes.length>=4
                    x: monitor.fraction(tile.index*2)*(parent.width-width)
                    y: monitor.fraction(tile.index*2+1)*(parent.height-height)
                    width: 10; height: width; radius: width/2; color: Theme.signalColor
                }
            }
            Label {
                anchors.bottom: parent.bottom; anchors.bottomMargin: 8; anchors.horizontalCenter: parent.horizontalCenter
                text: "X  "+Math.round(200*monitor.fraction(tile.index*2)-100)+"%     Y  "+Math.round(200*monitor.fraction(tile.index*2+1)-100)+"%"
                font.pixelSize: 12; color: Theme.secondary
            }
        }
    }
}
