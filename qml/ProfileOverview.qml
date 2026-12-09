import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "style"
import "ButtonLocations.js" as Locations

GridLayout {
    id: overview
    required property string profile
    required property bool mapAvailable
    required property bool inspectingOtherSlot
    signal openFeature(int page)
    signal openMap(int key)
    readonly property bool wide: width >= 650
    readonly property bool sideBySide: width >= 490
    columns: sideBySide ? 2 : 1
    columnSpacing: 12
    rowSpacing: 12

    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: overview.sideBySide
        Layout.preferredWidth: overview.wide ? 360 : overview.sideBySide ? 177 : 1
        Layout.preferredHeight: overview.sideBySide ? featureGrid.implicitHeight : 183
        radius: Theme.panelRadius
        color: Theme.panel

        PrismSurface { anchors.fill: parent }

        Image {
            id: heroImage
            anchors.centerIn: parent
            anchors.verticalCenterOffset: overview.sideBySide ? 4 : 10
            anchors.horizontalCenterOffset: overview.sideBySide ? 0 : parent.width * 0.21
            width: parent.width * (overview.sideBySide ? 0.96 : 0.54)
            height: parent.height * (overview.sideBySide ? 0.63 : 0.74)
            source: "art/controller.png"
            fillMode: Image.PreserveAspectFit
            mipmap: true
        }

        Item {
            anchors.centerIn: heroImage
            width: heroImage.paintedWidth
            height: heroImage.paintedHeight
            enabled: overview.mapAvailable

            Repeater {
                model: Locations.frontLeft.concat(Locations.frontRight)

                AbstractButton {
                    id: hotspot
                    required property var modelData
                    readonly property int buttonIndex: modelData[0]
                    objectName: "overviewHotspot" + buttonIndex
                    x: parent.width * modelData[1] / 520 - width / 2
                    y: parent.height * modelData[2] / 300 - height / 2
                    width: Math.max(14, Math.min(22, parent.width / 16))
                    height: width
                    hoverEnabled: true
                    Accessible.name: qsTr("Ver atribuição de %1").arg(controller.buttons[buttonIndex])
                    ToolTip.delay: 400
                    ToolTip.visible: hovered || visualFocus
                    ToolTip.text: Accessible.name
                    onClicked: overview.openMap(buttonIndex)

                    background: Rectangle {
                        anchors.centerIn: parent
                        width: hotspot.hovered || hotspot.visualFocus ? hotspot.width - 3 : 5
                        height: width
                        radius: width / 2
                        color: hotspot.hovered || hotspot.visualFocus ? Theme.selection : Theme.accent
                        border.color: Theme.accent
                        opacity: hotspot.enabled ? (hotspot.hovered || hotspot.visualFocus ? 1 : 0.55) : 0
                        Behavior on width { NumberAnimation { duration: Theme.quickMotion; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: Theme.quickMotion } }
                        Behavior on opacity { NumberAnimation { duration: Theme.quickMotion } }
                    }
                }
            }
        }

        ColumnLayout {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 15
            spacing: 1
            Label {
                Layout.maximumWidth: overview.sideBySide ? -1 : parent.width * 0.6
                text: "Vader 4 Pro"
                font.pixelSize: overview.wide ? 24 : 19
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Label {
                Layout.maximumWidth: overview.sideBySide ? -1 : parent.width * 0.47
                text: overview.profile
                textFormat: Text.PlainText
                font.pixelSize: 12
                color: Theme.secondary
                elide: Text.ElideRight
            }
        }

        StudioButton {
            objectName: "openProfileMap"
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.margins: 15
            enabled: overview.mapAvailable
            primary: overview.mapAvailable
            text: overview.wide || !overview.sideBySide ? qsTr("Ver mapa de botões") : qsTr("Ver mapa")
            Accessible.name: qsTr("Ver mapa de botões")
            onClicked: overview.openMap(-1)
        }
    }

    GridLayout {
        id: featureGrid
        Layout.fillWidth: true
        Layout.preferredWidth: overview.wide ? 480 : overview.sideBySide ? 300 : 1
        columns: overview.sideBySide ? 2 : width >= 450 ? 3 : 2
        columnSpacing: 8
        rowSpacing: 8

        Repeater {
            model: [
                { page: 1, title: qsTr("Botões"), description: qsTr("Atribuições e turbo") },
                { page: 2, title: qsTr("Analógicos"), description: qsTr("Curvas e zonas mortas") },
                { page: 3, title: qsTr("Gatilhos"), description: qsTr("Curso e resposta") },
                { page: 4, title: qsTr("Giroscópio"), description: qsTr("Controle por movimento") },
                { page: 5, title: qsTr("Vibração"), description: qsTr("Motores e intensidade") },
                { page: 6, title: qsTr("Macros"), description: qsTr("Gravar sequências") },
                { page: 7, title: qsTr("Iluminação"), description: qsTr("Cores e efeitos RGB") },
                { page: 8, title: qsTr("Entrada ao vivo"), description: qsTr("Testar o controle") }
            ]

            AbstractButton {
                id: tile
                required property var modelData
                objectName: "overviewFeature" + modelData.page
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: overview.wide ? 81 : overview.sideBySide ? 60 : 88
                readonly property bool compact: width < 195
                text: modelData.title
                hoverEnabled: true
                enabled: !overview.inspectingOtherSlot || modelData.page === 8
                Accessible.name: text
                Accessible.description: modelData.description
                onClicked: overview.openFeature(modelData.page)

                background: Rectangle {
                    radius: Theme.cardRadius
                    color: tile.hovered && tile.enabled ? Theme.hover : Theme.panel
                    border.color: tile.visualFocus ? Theme.focus : tile.hovered && tile.enabled ? Theme.stroke : Theme.panelBorder
                    border.width: tile.visualFocus ? 2 : 1
                    Behavior on color { ColorAnimation { duration: Theme.quickMotion } }
                }

                contentItem: Item {
                    opacity: tile.enabled ? 1 : 0.55

                    FeatureIllustration {
                        id: visual
                        feature: tile.modelData.page
                        width: tile.compact ? 73 : Math.min(94, tile.width * 0.38)
                        height: tile.compact ? (overview.sideBySide && !overview.wide ? 36 : 49) : 63
                        x: tile.compact ? (parent.width - width) / 2 : parent.width - width - 4
                        y: tile.compact ? 3 : (parent.height - height) / 2
                    }

                    ColumnLayout {
                        x: 11
                        width: Math.max(0, parent.width - x - (tile.compact ? 11 : visual.width + 12))
                        height: implicitHeight
                        y: tile.compact ? parent.height - height - 6 : (parent.height - height) / 2
                        spacing: 3

                        Label {
                            Layout.fillWidth: true
                            text: tile.text
                            font.pixelSize: tile.compact ? 12 : 15
                            font.weight: Font.DemiBold
                            horizontalAlignment: tile.compact ? Text.AlignHCenter : Text.AlignLeft
                            elide: Text.ElideRight
                        }
                        Label {
                            visible: !tile.compact
                            Layout.fillWidth: true
                            text: tile.modelData.description
                            color: Theme.secondary
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }
}
