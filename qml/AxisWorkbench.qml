import "style"
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: bench
    required property var values
    required property int section
    property var axes: []
    readonly property bool stick: section < 2
    readonly property int limit: stick ? 127 : 255
    property int point: 0
    signal movePoint(int point, int x, int y)
    signal setValue(int index, int value)
    spacing: 12

    // P1/P2 encode fractions of the active travel between the two limits.
    function inputPosition(raw) { return values[1]+raw*(values[6]-values[1])/limit }
    function inputFraction(x) { return (x-values[1])*limit/Math.max(1,values[6]-values[1]) }
    function move(x,y) {
        if (values.length!==7) return
        const bound=(n,low,high)=>Math.min(high,Math.max(low,Math.round(n)))
        movePoint(point,bound(x,point===0 ? 0 : values[2],point===0 ? values[4] : limit),
                        bound(y,point===0 ? 0 : values[3],point===0 ? values[5] : limit))
    }
    function axisValue(index) {
        const a=axes[index]
        return a ? Math.max(0,Math.min(1,(a.raw-a.minimum)/(a.maximum-a.minimum))) : .5
    }
    RowLayout {
        Layout.fillWidth: true
        Label { text: qsTr("Curva em edição"); font.pixelSize: 16; font.bold: true; Layout.fillWidth: true }
        StudioSelect {
            visible: bench.stick; model: [qsTr("Padrão"),qsTr("Rápida"),qsTr("Lenta"),qsTr("Personalizada")]
            currentIndex: bench.values[0] ?? -1; Accessible.name: qsTr("Tipo de curva")
            onActivated: n=>bench.setValue(0,n)
        }
    }
    GridLayout {
        columns: bench.width < 465 ? 1 : 2
        Layout.fillWidth: true; columnSpacing: 10; rowSpacing: 8
        Rectangle {
            Layout.fillWidth: true; Layout.preferredWidth: 420; implicitHeight: 207; radius: Theme.cardRadius
            color: Theme.surface; border.color: Theme.stroke
            Label { x: 14; y: 10; text: qsTr("Saída (%)"); color: Theme.secondary; font.pixelSize: 12 }
            Label { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 10; text: qsTr("Curso de entrada (%)"); color: Theme.secondary; font.pixelSize: 12 }
            Label { anchors.left: parent.left; anchors.leftMargin: 34; anchors.bottom: parent.bottom; anchors.bottomMargin: 10; text: "0"; color: Theme.muted; font.pixelSize: 10 }
            Label { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 10; text: "50"; color: Theme.muted; font.pixelSize: 10 }
            Label { x: 8; y: 30; text: "100"; font.pixelSize: 10; color: Theme.muted }
            Label { x: 18; anchors.bottom: parent.bottom; anchors.bottomMargin: 28; text: "0"; font.pixelSize: 10; color: Theme.muted }
            Item {
                id: plot
                objectName: "responsePlot"
                anchors.fill: parent; anchors.leftMargin: 35; anchors.rightMargin: 14; anchors.topMargin: 36; anchors.bottomMargin: 33
                focus: false; activeFocusOnTab: true
                ToolTip.visible: plot.activeFocus || (plotHover.hovered && !dragArea.pressed)
                ToolTip.delay: 700; ToolTip.timeout: 2200
                ToolTip.text: qsTr("Arraste o ponto ou ajuste com as setas.")
                HoverHandler { id: plotHover }
                Accessible.role: Accessible.Graphic
                Accessible.name: qsTr("Curva, ponto %1. Use as setas para ajustar.").arg(bench.point+1)
                Keys.onPressed: event => {
                    const i=2+bench.point*2
                    if (![Qt.Key_Left,Qt.Key_Right,Qt.Key_Up,Qt.Key_Down].includes(event.key)) return
                    bench.move(bench.values[i]+(event.key===Qt.Key_Right)-(event.key===Qt.Key_Left),
                               bench.values[i+1]+(event.key===Qt.Key_Up)-(event.key===Qt.Key_Down))
                    event.accepted=true
                }
                Canvas {
                    id: curve
                    Connections { target: Theme; function onDarkChanged() { curve.requestPaint() } }
                    anchors.fill: parent
                    property var v: bench.values
                    onVChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onPaint: {
                        const c=getContext("2d"); c.clearRect(0,0,width,height)
                        if (v.length!==7) return
                        c.fillStyle=Theme.selection; c.fillRect(0,0,width*v[1]/bench.limit,height)
                        c.strokeStyle=Theme.faint; c.lineWidth=1
                        for(let k=0;k<=4;k++) {
                            c.beginPath(); c.moveTo(0,k*height/4); c.lineTo(width,k*height/4); c.stroke()
                            c.beginPath(); c.moveTo(k*width/4,0); c.lineTo(k*width/4,height); c.stroke()
                        }
                        const pts=[[0,0],[v[1],0],[bench.inputPosition(v[2]),v[3]],[bench.inputPosition(v[4]),v[5]],[v[6],bench.limit],[bench.limit,bench.limit]]
                        c.beginPath(); c.moveTo(0,height); c.strokeStyle=Theme.signalColor; c.lineWidth=3
                        for(const p of pts)c.lineTo(width*p[0]/bench.limit,height*(1-p[1]/bench.limit))
                        c.stroke()
                        c.lineTo(width,height); c.lineTo(0,height); c.closePath()
                        c.fillStyle="rgba(167,112,214,0.16)"; c.fill()
                    }
                }
                Repeater {
                    model: bench.values.length===7 ? 2 : 0
                    Rectangle {
                        required property int index
                        width: 16; height: 16; radius: 8
                        x: plot.width*bench.inputPosition(bench.values[2+index*2])/bench.limit-width/2
                        y: plot.height*(1-bench.values[3+index*2]/bench.limit)-height/2
                        color: index===bench.point ? "#67549f" : "#fff"
                        border.color: Theme.accent; border.width: 2; z: index===bench.point ? 1 : 0
                        Text { anchors.centerIn: parent; text: index+1; font.pixelSize: 10; color: index===bench.point ? "#fff" : "#232539" }
                    }
                }
                Rectangle { visible: plot.activeFocus; anchors.fill: parent; color: "transparent"; border.color: Theme.accent }
                MouseArea {
                    id: dragArea
                    anchors.fill: parent; z: 2; preventStealing: true; cursorShape: Qt.CrossCursor
                    function adjust(x,y) { bench.move(bench.inputFraction(x/width*bench.limit),(1-y/height)*bench.limit) }
                    onPressed: mouse => {
                        plot.forceActiveFocus()
                        const v=bench.values
                        if (v.length!==7) return
                        const distance=i=>Math.hypot(mouse.x-width*bench.inputPosition(v[i])/bench.limit,mouse.y-height*(1-v[i+1]/bench.limit))
                        const a=distance(2), b=distance(4)
                        if(Math.min(a,b)<18 && Math.abs(a-b)>2)bench.point=a<b ? 0 : 1
                        adjust(mouse.x,mouse.y)
                    }
                    onPositionChanged: mouse => {if(pressed)adjust(mouse.x,mouse.y)}
                }
            }
        }
        Rectangle {
            Layout.fillWidth: true; Layout.preferredWidth: 150; implicitHeight: 207; radius: Theme.cardRadius; color: Theme.ink
            Column {
                anchors.centerIn: parent; spacing: 12
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: qsTr("Entrada física (Linux)"); font.bold: true; color: Theme.text }
                Rectangle {
                    visible: bench.stick
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 98; height: 98; radius: 49; color: Theme.surface; border.color: Theme.stroke
                    Rectangle { visible: bench.stick; anchors.centerIn: parent; width: parent.width-2; height: 1; color: Theme.stroke }
                    Rectangle { visible: bench.stick; anchors.centerIn: parent; width: 1; height: parent.height-2; color: Theme.stroke }
                    Rectangle {
                        visible: bench.stick && bench.axes.length===6
                        width: 12; height: 12; radius: 6; color: Theme.signalColor
                        x: (parent.width-width)*bench.axisValue(bench.section*2)
                        y: (parent.height-height)*bench.axisValue(bench.section*2+1)
                    }
                }
                TriggerSignal {
                    triggerLabel: bench.section===3 ? "RT" : "LT"
                    visible: !bench.stick
                    anchors.horizontalCenter: parent.horizontalCenter
                    level: visible && bench.axes.length===6 ? bench.axisValue(bench.section+2) : 0
                }
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter; color: Theme.secondary; font.pixelSize: 12
                    text: bench.axes.length!==6 ? qsTr("Sem sinal") : bench.stick
                          ? "X "+Math.round(bench.axisValue(bench.section*2)*200-100)+"   Y "+Math.round(bench.axisValue(bench.section*2+1)*200-100)
                          : Math.round(bench.axisValue(bench.section+2)*100)+" %"
                }
            }
        }
    }
    RowLayout {
        Label { text: qsTr("Ajustar ponto"); font.bold: true }
        StudioSegments {
            options: ["P1","P2"]
            currentIndex: bench.point
            onActivated: index=>bench.point=index
        }
        Label {
            visible: bench.values.length===7
            Layout.fillWidth: true; horizontalAlignment: Text.AlignRight; wrapMode: Text.Wrap
            text: visible ? qsTr("Entrada %1%  ·  Saída %2%")
                            .arg(Math.round(100*bench.inputPosition(bench.values[2+2*bench.point])/bench.limit))
                            .arg(Math.round(100*bench.values[3+2*bench.point]/bench.limit)) : ""
            color: Theme.secondary
        }
    }
}
