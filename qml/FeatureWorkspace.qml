import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "style"

Pane {
    id: workspace
    required property int feature
    required property string heading
    required property string summary
    required property var related
    required property bool compact
    signal openPage(int page)

    padding: compact ? 12 : 15
    background: PrismSurface {}

    contentItem: ColumnLayout {
        spacing: workspace.compact ? 5 : 13

        GridLayout {
            Layout.fillWidth: true
            columns: workspace.compact ? 2 : 1
            columnSpacing: 10
            rowSpacing: 8

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 5

                Label {
                    objectName: "featureHeading"
                    Layout.fillWidth: true
                    text: workspace.heading
                    font.pixelSize: workspace.compact ? 21 : 23
                    font.weight: Font.DemiBold
                    wrapMode: Text.Wrap
                }
                Label {
                    Layout.fillWidth: true
                    text: workspace.summary
                    textFormat: Text.PlainText
                    visible: text.length > 0
                    font.pixelSize: workspace.compact ? 11 : 12
                    wrapMode: Text.Wrap
                    color: Theme.secondary
                }
            }

            FeatureIllustration {
                feature: workspace.feature
                Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
                Layout.preferredWidth: workspace.compact ? 80 : 154
                Layout.preferredHeight: workspace.compact ? 50 : 100
            }
        }

        Repeater {
            model: workspace.compact ? [] : workspace.related
            AbstractButton {
                id: link
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: 46
                text: modelData.title
                hoverEnabled: true
                Accessible.name: qsTr("Abrir %1").arg(text)
                onClicked: workspace.openPage(modelData.page)

                background: Rectangle {
                    radius: Theme.controlRadius
                    color: link.hovered ? Theme.hover : Theme.field
                    Behavior on color { ColorAnimation { duration: Theme.quickMotion } }
                    border.color: link.visualFocus ? Theme.focus : Theme.panelBorder
                    border.width: link.visualFocus ? 2 : 1
                }

                contentItem: RowLayout {
                    spacing: 6
                    FeatureIllustration {
                        Layout.leftMargin: 5
                        Layout.preferredWidth: 39
                        Layout.preferredHeight: 30
                        feature: link.modelData.page
                    }
                    Label {
                        Layout.fillWidth: true
                        text: link.text
                        wrapMode: Text.Wrap
                        font.pixelSize: 12
                    }
                    Label {
                        Layout.rightMargin: 8
                        text: "→"
                        color: Theme.accent
                        Accessible.ignored: true
                    }
                }
            }
        }
    }
}
