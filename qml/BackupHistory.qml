import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "style"

ColumnLayout {
    id: history
    required property var entries
    required property int slot
    required property bool canReview
    signal reviewRequested(string path, bool lighting)
    property int pageIndex: 0
    readonly property int pageSize: 3
    readonly property var matches: scope.currentIndex===0 ? entries.filter(entry=>entry.slot===slot) : entries
    readonly property int pages: Math.ceil(matches.length/pageSize)
    onMatchesChanged: pageIndex=Math.min(pageIndex,Math.max(0,Math.ceil(matches.length/pageSize)-1))
    onSlotChanged: pageIndex=0
    Layout.fillWidth: true
    spacing: 6

    RowLayout {
        Layout.fillWidth: true
        StudioSegments {
            id: scope
            options: [qsTr("Slot %1").arg(history.slot),qsTr("Todos os slots")]
            onActivated: index=>{ currentIndex=index; history.pageIndex=0 }
            Accessible.name: qsTr("Filtrar cópias por origem")
        }
        Item { Layout.fillWidth: true }
        Label { text: history.matches.length===1 ? qsTr("1 cópia") : qsTr("%1 cópias").arg(history.matches.length); color: Theme.secondary }
    }
    Label {
        visible: history.matches.length===0
        Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.secondary
        text: history.entries.length ? qsTr("Nenhuma cópia deste slot. Consulte os demais em Todos os slots.")
            : qsTr("Ao salvar um perfil ou a iluminação, o Padloom guarda aqui uma cópia do estado anterior.")
    }
    Repeater {
        model: history.matches.slice(history.pageIndex*history.pageSize,(history.pageIndex+1)*history.pageSize)
        Pane {
            id: record
            required property var modelData
            Layout.fillWidth: true; verticalPadding: 6; horizontalPadding: 10
            background: Rectangle { color: Theme.surface; radius: Theme.controlRadius; border.color: Theme.panelBorder }
            contentItem: RowLayout {
                spacing: 10
                Image {
                    Layout.preferredWidth: 22; Layout.maximumWidth: 22; Layout.preferredHeight: 22; mipmap: true
                    source: (Theme.dark ? "art/" : "art/light/")+(record.modelData.lighting ? "led.png" : "profiles.png")
                }
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 2
                    Label { text: (record.modelData.lighting ? qsTr("Iluminação") : qsTr("Perfil"))+" · "+qsTr("Slot %1").arg(record.modelData.slot); font.weight: Font.DemiBold }
                    Label { text: record.modelData.modified; color: Theme.secondary; font.pixelSize: 12 }
                }
                StudioButton {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    text: qsTr("Revisar…"); enabled: history.canReview
                    Accessible.name: qsTr("Revisar cópia · %1").arg(record.modelData.label)
                    onClicked: history.reviewRequested(record.modelData.path,record.modelData.lighting)
                }
            }
        }
    }
    RowLayout {
        visible: history.pages>1; Layout.alignment: Qt.AlignRight
        StudioButton { text: qsTr("Anterior"); enabled: history.pageIndex>0; onClicked: --history.pageIndex }
        Label { text: qsTr("%1 de %2").arg(history.pageIndex+1).arg(history.pages); color: Theme.secondary }
        StudioButton { text: qsTr("Próxima"); enabled: history.pageIndex+1<history.pages; onClicked: ++history.pageIndex }
    }
}
