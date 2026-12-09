import "style"
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "ButtonLocations.js" as Locations

Rectangle {
    id: map
    objectName: "assignmentMap"
    property var assignments: []
    property string profileName: ""
    property bool activeSlot: true
    property bool canEdit: false
    signal editRequested(int key)
    property bool rear: false
    property bool customOnly: false
    function visibleKeys(keys) {
        return customOnly ? keys.filter(k => assignments[k[0]] && assignments[k[0]].custom) : keys
    }
    property int selected: -1
    readonly property var keys: ["↑","→","↓","←","A","B","Select","X","Y","Start","LB","RB","LT","RT","LS","RS","C","Z","M1","M2","M3","M4"]
    readonly property var keyNames: [
        qsTr("Cima"), qsTr("Direita"), qsTr("Baixo"), qsTr("Esquerda"),
        "", "", qsTr("Seleção"), "", "", qsTr("Início"),
        qsTr("Ombro esq."), qsTr("Ombro dir."),
        qsTr("Gatilho esq."), qsTr("Gatilho dir."),
        qsTr("Clique esq."), qsTr("Clique dir."),
        "", "", qsTr("Traseiro"), qsTr("Traseiro"), qsTr("Traseiro"), qsTr("Traseiro")
    ]
    readonly property var leftKeys: visibleKeys(rear ? Locations.rearLeft : Locations.frontLeft)
    readonly property var rightKeys: visibleKeys(rear ? Locations.rearRight : Locations.frontRight)
    readonly property int lane: Math.min(176, width*.237)
    readonly property var info: assignments[selected]
    function shortTarget(entry, key) {
        let id = entry.destination===255 ? key : entry.destination
        return id>=0 && id<keys.length ? keys[id]+(entry.turbo ? qsTr(" · turbo") : "") : entry.target
    }
    function selectFirst() {
        const ordered = leftKeys.concat(rightKeys)
        if (ordered.some(row=>row[0]===selected)) return
        const first = ordered.find(row => assignments[row[0]] && assignments[row[0]].custom)
        const row=first || ordered[0]
        selected = row ? row[0] : -1
    }
    onRightKeysChanged: Qt.callLater(selectFirst)
    onLeftKeysChanged: Qt.callLater(selectFirst)
    onAssignmentsChanged: Qt.callLater(selectFirst)
    implicitHeight: (rear ? 292 : 394) + Math.min(84, Math.max(0,(width-840)*0.16))
    color: Theme.ink; radius: Theme.panelRadius
    PrismSurface { anchors.fill: parent }
    Canvas {
        id: atmosphere
        anchors.fill: parent
        visible: Theme.dark
        opacity: 0.92
        readonly property url artwork: Qt.resolvedUrl("art/padloom-stage.png")
        Component.onCompleted: loadImage(artwork)
        onImageLoaded: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const ctx=getContext("2d")
            ctx.clearRect(0,0,width,height)
            if (!isImageLoaded(artwork) || width<=0 || height<=0) return
            const r=Math.min(Theme.panelRadius,width/2,height/2)
            ctx.save()
            ctx.beginPath()
            ctx.moveTo(r,0)
            ctx.lineTo(width-r,0)
            ctx.quadraticCurveTo(width,0,width,r)
            ctx.lineTo(width,height-r)
            ctx.quadraticCurveTo(width,height,width-r,height)
            ctx.lineTo(r,height)
            ctx.quadraticCurveTo(0,height,0,height-r)
            ctx.lineTo(0,r)
            ctx.quadraticCurveTo(0,0,r,0)
            ctx.closePath()
            ctx.clip()
            ctx.drawImage(artwork,0,0,width,height)
            ctx.restore()
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: Theme.panelRadius
        color: "transparent"
        border.color: Theme.panelBorder
    }
    RowLayout {
        anchors.left: parent.left; anchors.right: parent.right
        anchors.top: parent.top; anchors.margins: 18
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Label {
                text: qsTr("Mapa de botões")
                font.weight: Font.DemiBold
                font.pixelSize: map.width < 600 ? 16 : 22
                color: Theme.text
            }
            Label {
                Layout.fillWidth: true
                text: map.profileName
                textFormat: Text.PlainText
                font.pixelSize: 11
                color: Theme.secondary
                elide: Text.ElideRight
            }
        }
        AbstractButton {
            id: filter
            text: qsTr("Só alterados"); checkable: true; checked: map.customOnly
            implicitWidth: 99; implicitHeight: 31
            onClicked: map.customOnly=checked
            background: Rectangle { radius: Theme.controlRadius; color: filter.checked ? Theme.accent : Theme.surface; border.color: filter.visualFocus ? Theme.focus : Theme.stroke }
            contentItem: Text { text: (filter.checked ? "✓ " : "")+filter.text; font.pixelSize: 12; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; color: filter.checked ? Theme.ink : Theme.secondary }
        }
        StudioSegments {
            options: [qsTr("Frente"),qsTr("Verso")]
            currentIndex: map.rear ? 1 : 0
            onActivated: index=>map.rear=index===1
        }
    }
    Item {
        id: stage
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top; anchors.topMargin: 69
        anchors.bottom: details.top; anchors.bottomMargin: 5
        width: Math.min(parent.width-24,1080)
        Image {
            id: pad
            anchors.centerIn: parent
            width: Math.min(stage.width-2*map.lane+8,stage.height*520/300)
            height: width*300/520
            source: map.rear ? "art/controller-rear.png" : "art/controller.png"
            mipmap: true
        }
        Repeater {
            model: [map.leftKeys,map.rightKeys]
            Item {
                id: side
                required property int index
                required property var modelData
                anchors.fill: parent
                Rectangle {
                    visible: side.modelData.length > 0
                    x: side.index === 0 ? 0 : side.width - map.lane
                    width: map.lane
                    height: side.height
                    radius: 12
                    color: Theme.ink
                    opacity: Theme.dark ? 0.58 : 0.68
                }
                Repeater {
                    model: side.modelData
                    Item {
                        id: tag
                        required property int index
                        required property var modelData
                        readonly property int key: modelData[0]
                        readonly property var entry: map.assignments[key]
                        readonly property bool active: map.selected===key
                        readonly property bool tracing: active || hotspot.hovered || hotspot.visualFocus || callout.hovered || callout.visualFocus
                        readonly property real tipX: pad.x+modelData[1]*pad.width/520
                        readonly property real tipY: pad.y+modelData[2]*pad.height/300
                        anchors.fill: parent
                        readonly property real endX: side.index===0 ? map.lane-4 : width-map.lane+4
                        readonly property real rowY: (index+.5)*height/side.modelData.length
                        z: tracing ? 2 : 0
                        Rectangle {
                            visible: tag.tracing
                            x: tag.endX; y: tag.rowY
                            width: Math.hypot(tag.tipX-tag.endX,tag.tipY-tag.rowY); height: tag.active ? 2 : 1
                            transformOrigin: Item.TopLeft
                            rotation: Math.atan2(tag.tipY-tag.rowY, tag.tipX-tag.endX)*180/Math.PI
                            color: tag.active ? Theme.accent : Theme.muted
                            opacity: tag.active ? .95 : .65
                        }
                        Rectangle {
                            x: tag.tipX-width/2; y: tag.tipY-height/2; width: tag.tracing ? 10 : 5; height: width; radius: width/2
                            color: tag.tracing ? Theme.signalColor : Theme.secondary
                        }
                        AbstractButton {
                            id: hotspot; hoverEnabled: true
                            x: tag.tipX-width/2; y: tag.tipY-height/2
                            width: Math.max(18,pad.width*.045); height: width
                            Accessible.checked: tag.active
                            Accessible.name: callout.Accessible.name
                            background: Rectangle { radius: width/2; color: "transparent"; border.color: parent.visualFocus ? Theme.focus : "transparent" }
                            onClicked: map.selected=tag.key
                        }
                        AbstractButton {
                            id: callout
                            x: side.index===0 ? 4 : tag.endX; y: tag.rowY-height/2
                            width: map.lane-8
                            height: Math.min(33, Math.max(24, side.height/side.modelData.length - 4))
                            hoverEnabled: true
                            Accessible.checkable: true
                            Accessible.checked: tag.active
                            Accessible.name: controller.buttons[tag.key]+" → "+(tag.entry ? tag.entry.detail : "")
                            ToolTip.delay: 550; ToolTip.visible: hovered || visualFocus; ToolTip.text: Accessible.name
                            onClicked: map.selected=tag.key
                            background: Rectangle {
                                radius: 9
                                border.color: callout.visualFocus ? Theme.focus : tag.active ? Theme.accent : "transparent"
                                border.width: callout.visualFocus ? 2 : 1
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop {
                                        position: 0
                                        color: tag.active ? Theme.selection : callout.hovered ? Theme.hover : "transparent"
                                    }
                                    GradientStop {
                                        position: 1
                                        color: tag.active ? Theme.hover : callout.hovered ? Theme.field : "transparent"
                                    }
                                }
                            }
                            contentItem: RowLayout {
                                spacing: 5
                                Rectangle {
                                    Layout.leftMargin: 5
                                    Layout.preferredWidth: Math.max(22, keyText.implicitWidth + 9)
                                    Layout.preferredHeight: Math.min(22, callout.height - 6)
                                    radius: 6
                                    color: tag.active ? Theme.accent : Theme.surface
                                    border.color: tag.active ? Theme.accent : Theme.stroke
                                    Label {
                                        id: keyText
                                        anchors.centerIn: parent
                                        text: map.keys[tag.key]
                                        color: tag.active ? Theme.ink : Theme.text
                                        font.pixelSize: 11
                                        font.weight: Font.DemiBold
                                    }
                                }
                                Label {
                                    Layout.fillWidth: true
                                    Layout.rightMargin: 6
                                    text: tag.entry?.custom ? "→ " + map.shortTarget(tag.entry,tag.key) : map.keyNames[tag.key]
                                    color: tag.entry?.custom ? Theme.accent : Theme.secondary
                                    elide: Text.ElideRight
                                    font.pixelSize: 11
                                    font.weight: tag.entry?.custom ? Font.DemiBold : Font.Normal
                                }
                                Rectangle {
                                    Layout.rightMargin: 8
                                    Layout.preferredWidth: 4
                                    Layout.preferredHeight: 4
                                    visible: tag.active
                                    radius: 2
                                    color: Theme.accent
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    Rectangle {
        id: details
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        anchors.margins: 8
        height: Math.max(51,detailsContent.implicitHeight+10)
        radius: Theme.cardRadius
        color: Theme.field
        border.color: Theme.panelBorder
        RowLayout {
            id: detailsContent
            anchors.fill: parent
            anchors.leftMargin: 11
            anchors.rightMargin: 6
            spacing: 10
            Rectangle {
                visible: !!map.info
                Layout.preferredWidth: Math.max(28, currentKey.implicitWidth+12)
                Layout.preferredHeight: 28
                radius: 8
                color: Theme.selection
                border.color: Theme.stroke
                Label {
                    id: currentKey
                    anchors.centerIn: parent
                    text: map.keys[map.selected] || ""
                    color: Theme.accent
                    font.weight: Font.DemiBold
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Label {
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    text: map.info ? controller.buttons[map.selected]
                        : map.customOnly ? qsTr("Nenhuma atribuição alterada nesta face.") : ""
                    color: Theme.text
                    font.weight: Font.DemiBold
                }
                Label {
                    visible: !!map.info
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    text: map.info ? (map.info.custom ? qsTr("Destino: %1").arg(map.info.detail) : qsTr("Função original")) : ""
                    color: Theme.secondary
                    font.pixelSize: 11
                }
            }
            StudioButton {
                visible: map.customOnly && map.selected<0
                text: qsTr("Mostrar todos")
                onClicked: map.customOnly=false
            }
            StudioButton {
                visible: map.selected>=0
                primary: true; enabled: map.canEdit
                text: map.activeSlot ? qsTr("Editar %1").arg(map.keys[map.selected] || "") : qsTr("Ativar e editar")
                onClicked: map.editRequested(Math.max(0,map.selected))
            }
        }
    }
}
