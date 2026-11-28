import "style"
import QtQuick
import QtQuick.Controls
import "ButtonLocations.js" as Locations

Rectangle {
    id: plate
    property string heading: ""
    property string caption: ""
    property int page: 0
    property int selected: -1
    property bool interactive: false
    property bool ledPreview: false
    property var ledColors: []
    property real ledBrightness: 1
    property bool rear: false
    onSelectedChanged: rear=page!==8 && Locations.isRear(selected)
    onPageChanged: rear=page!==8 && Locations.isRear(selected)
    signal picked(int key)
    readonly property var detailNames: ["","",qsTr("Analógicos esquerdo e direito"),qsTr("Gatilhos LT e RT"),qsTr("Sensor de movimento"),qsTr("Motores das empunhaduras"),qsTr("Sequências de botões"),qsTr("Faixa de iluminação RGB"),qsTr("Analógicos e gatilhos"),qsTr("Conexão por cabo USB")]
    readonly property var markers: [[],[],[[159,92,39],[309,154,39]],[[150,26,18],[370,26,18]],[[260,154,16]],[[105,222,22],[415,222,22]],[],[[260,79,12]],[[159,92,39],[309,154,39]],[]]
    radius: Theme.panelRadius
    color: Theme.ink
    clip: true
    PrismSurface { anchors.fill: parent }
    readonly property bool narrow: width < 495
    Column {
        anchors.left: parent.left; anchors.leftMargin: plate.narrow ? 16 : 25
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width*(plate.narrow ? .35 : .40)
        spacing: 6
        Text { text: plate.interactive ? qsTr("BOTÃO DE ORIGEM") : "FLYDIGI"; color: Theme.accent; font.pixelSize: 11; font.letterSpacing: 2.5; font.bold: true }
        Text { text: plate.heading || (plate.interactive ? controller.buttons[plate.selected] || "Vader 4 Pro" : "Vader 4 Pro"); width: parent.width; fontSizeMode: Text.Fit; minimumPixelSize: 17; font.pixelSize: 31; font.bold: true; color: Theme.text }
        Text {
            width: parent.width; wrapMode: Text.WordWrap; color: Theme.secondary; font.pixelSize: 12
            text: plate.caption || (plate.interactive ? qsTr("Destino atual · %1").arg(controller.targetLabel) : plate.detailNames[plate.page] || qsTr("USB  /  XInput"))
        }
        StudioButton {
            visible: plate.interactive; text: plate.rear ? qsTr("Ver frente") : qsTr("Ver verso")
            onClicked: plate.rear=!plate.rear
        }
    }
    Item {
        id: diagram
        anchors.right: parent.right; anchors.rightMargin: parent.width*.02
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(parent.width*.61, parent.height*1.73); height: width*300/520
        Image { anchors.fill: parent; source: plate.page===1 && plate.rear ? "art/controller-rear.png" : "art/controller.png"; mipmap: true }
        Canvas {
            id: lightStrip
            anchors.fill: parent
            visible: plate.ledPreview
            property var colors: plate.ledColors
            property real brightness: plate.ledBrightness
            onColorsChanged: requestPaint()
            onBrightnessChanged: requestPaint()
            onVisibleChanged: requestPaint()
            onWidthChanged: requestPaint()
            onPaint: {
                const c=getContext("2d")
                c.clearRect(0,0,width,height)
                c.save(); c.scale(width/520,height/300)
                const gradient=c.createLinearGradient(190,0,330,0)
                for (let i=0;i<colors.length;i++)
                    gradient.addColorStop(colors.length===1 ? 0 : i/(colors.length-1),colors[i])
                c.beginPath(); c.moveTo(190,25); c.lineTo(256,78)
                c.quadraticCurveTo(260,81.5,264,78); c.lineTo(330,25)
                c.lineWidth=6; c.lineCap="round"; c.strokeStyle="#172422"; c.stroke()
                if (colors.length && brightness>0) {
                    c.globalAlpha=brightness; c.strokeStyle=gradient; c.lineWidth=4; c.stroke()
                }
                c.restore()
            }
        }
        Repeater {
            model: plate.ledPreview ? [] : plate.markers[plate.page]
            Rectangle {
                required property var modelData
                x: diagram.width*(modelData[0]-modelData[2])/520
                y: diagram.height*(modelData[1]-modelData[2])/300
                width: diagram.width*modelData[2]*2/520; height: width; radius: width/2
                color: "#32895ca8"; border.color: Theme.signalColor; border.width: 1.5
            }
        }
        Repeater {
            model: plate.rear ? Locations.rearLeft.concat(Locations.rearRight) : Locations.frontLeft.concat(Locations.frontRight)
            AbstractButton {
                id: hit
                required property var modelData
                readonly property bool pressedOutput: plate.page===8 && axisMonitor.pressed.includes(modelData[0])
                visible: plate.interactive || pressedOutput
                enabled: plate.interactive
                readonly property bool selectedButton: plate.interactive && plate.selected===modelData[0]
                Accessible.checked: selectedButton
                x: diagram.width*modelData[1]/520-width/2
                y: diagram.height*modelData[2]/300-height/2
                width: Math.max(18,diagram.width*30/520); height: width
                hoverEnabled: true
                Accessible.name: controller.buttons[modelData[0]]
                ToolTip.delay: visualFocus ? 0 : 300
                ToolTip.visible: hovered || visualFocus
                ToolTip.text: Accessible.name
                onClicked: plate.picked(modelData[0])
                background: Rectangle {
                    radius: width/2
                    // The illustration is dark in both application themes.
                    color: hit.pressedOutput ? Theme.signalColor : hit.selectedButton ? "#506e498f" : "transparent"
                    border.width: hit.hovered || hit.visualFocus || hit.selectedButton ? 2 : 0
                    border.color: "#ecdfff"
                    Rectangle {
                        visible: hit.selectedButton
                        anchors.fill: parent; anchors.margins: -2; radius: width/2
                        color: "transparent"; border.color: "#41304f"; border.width: 2
                    }
                }
            }
        }
    }
}
