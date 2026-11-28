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
    readonly property var leftKeys: visibleKeys(rear ? Locations.rearLeft : Locations.frontLeft)
    readonly property var rightKeys: visibleKeys(rear ? Locations.rearRight : Locations.frontRight)
    readonly property int lane: Math.min(171, width*.235)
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
    implicitHeight: (rear ? 286 : 356) + Math.min(84, Math.max(0,(width-840)*0.16))
    color: Theme.ink; radius: Theme.panelRadius
    PrismSurface { anchors.fill: parent }
    RowLayout {
        anchors.left: parent.left; anchors.right: parent.right
        anchors.top: parent.top; anchors.margins: 14
        Label { Layout.fillWidth: true; text: map.profileName; font.bold: true; font.pixelSize: 15; color: Theme.text; elide: Text.ElideRight }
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
        anchors.top: parent.top; anchors.topMargin: 53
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
                        readonly property real endX: side.index===0 ? map.lane : width-map.lane
                        readonly property real rowY: (index+.5)*height/side.modelData.length
                        z: tracing ? 2 : 0
                        Rectangle {
                            visible: tag.tracing
                            x: tag.endX; y: tag.rowY
                            width: Math.hypot(tag.tipX-tag.endX,tag.tipY-tag.rowY); height: tag.active ? 2 : 1
                            transformOrigin: Item.TopLeft
                            rotation: Math.atan2(tag.tipY-tag.rowY, tag.tipX-tag.endX)*180/Math.PI
                            color: tag.active ? Theme.signalColor : Theme.muted; opacity: tag.active ? 1 : .85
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
                            x: side.index===0 ? 0 : tag.endX; y: tag.rowY-height/2
                            width: map.lane; height: 27; hoverEnabled: true
                            Accessible.checked: tag.active
                            Accessible.name: controller.buttons[tag.key]+" → "+(tag.entry ? tag.entry.detail : "")
                            ToolTip.delay: 550; ToolTip.visible: hovered || visualFocus; ToolTip.text: Accessible.name
                            onClicked: map.selected=tag.key
                            background: Rectangle {
                                radius: Theme.insetRadius; color: tag.active ? Theme.selection : callout.hovered ? Theme.hover : Theme.field
                                border.color: callout.visualFocus ? Theme.focus : tag.active ? Theme.accent : Theme.panelBorder
                                border.width: callout.visualFocus ? 2 : 1
                            }
                            contentItem: RowLayout {
                                spacing: 3
                                Text { Layout.leftMargin: 7; text: (tag.active ? "✓ " : "")+map.keys[tag.key]; color: Theme.text; font.bold: true; font.pixelSize: 12 }
                                Text { text: "→"; color: Theme.muted }
                                Text {
                                    Layout.fillWidth: true; Layout.rightMargin: 3
                                    text: tag.entry ? map.shortTarget(tag.entry,tag.key) : "—"
                                    color: tag.entry && tag.entry.custom ? Theme.signalColor : Theme.secondary
                                    elide: Text.ElideRight; font.pixelSize: 12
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
        anchors.margins: 6
        height: Math.max(40,detailLabel.implicitHeight+12)
        radius: Theme.cardRadius; color: Theme.panel
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 4; spacing: 8
            Label {
                id: detailLabel
                Layout.fillWidth: true; textFormat: Text.PlainText; wrapMode: Text.Wrap
                text: map.info ? controller.buttons[map.selected]+"   →   "+map.info.detail : map.customOnly ? qsTr("Nenhuma atribuição alterada nesta face.") : ""
                color: Theme.text; font.weight: Font.DemiBold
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
