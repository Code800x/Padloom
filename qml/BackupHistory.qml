import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "style"

ColumnLayout {
    id: history
    required property var entries
    required property int slot
    required property bool canReview
    signal reviewRequested(string path, bool lighting, int originSlot)
    property int pageIndex: 0
    // 0 todas, 1 perfis, 2 iluminação
    property int typeFilter: 0
    readonly property int pageSize: 3
    readonly property var scoped: entries.filter(entry => scope.currentIndex===0 ? entry.slot===slot : true)
    readonly property bool hasProfiles: scoped.some(entry => !entry.lighting)
    readonly property bool hasLighting: scoped.some(entry => entry.lighting)
    readonly property bool typeVisible: hasProfiles && hasLighting
    readonly property var matches: scoped.filter(entry => history.keeps(entry))
    readonly property int pages: Math.ceil(matches.length/pageSize)
    readonly property var emptyState: {
        if (!entries.length)
            return { text: qsTr("Ao salvar um perfil ou a iluminação, o Padloom guarda aqui uma cópia do estado anterior."), actionText: "", action: "" }
        const typeName = typeFilter===1 ? qsTr("perfil") : qsTr("iluminação")
        const otherInScope = typeFilter>0 && scoped.some(entry => !history.keeps(entry))
        const outsideSlot = entries.some(entry => entry.slot!==slot && history.keeps(entry))
        const text = typeFilter>0 ? qsTr("Nenhuma cópia de %1 com estes filtros.").arg(typeName)
            : qsTr("Nenhuma cópia deste slot.")
        if (otherInScope)
            return { text: text, actionText: qsTr("Ver todos os tipos"), action: "type" }
        if (scope.currentIndex===0 && outsideSlot)
            return { text: text, actionText: qsTr("Ver todos os slots"), action: "scope" }
        return { text: text, actionText: "", action: "" }
    }
    readonly property string countText: matches.length===scoped.length
        ? (matches.length===1 ? qsTr("1 cópia") : qsTr("%1 cópias").arg(matches.length))
        : qsTr("%1 de %2 cópias").arg(matches.length).arg(scoped.length)
    onMatchesChanged: pageIndex=Math.min(pageIndex,Math.max(0,Math.ceil(matches.length/pageSize)-1))
    onSlotChanged: setScope(scope.currentIndex)
    Layout.fillWidth: true
    spacing: 6

    function keeps(entry) {
        return typeFilter===0 || (typeFilter===1 ? !entry.lighting : !!entry.lighting)
    }
    function setType(index) {
        kind.currentIndex=index
        typeFilter=index
        pageIndex=0
    }
    function setScope(index) {
        scope.currentIndex=index
        pageIndex=0
    }
    function applyEmptyAction() {
        if (emptyState.action==="type") setType(0)
        else if (emptyState.action==="scope") setScope(1)
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        StudioSegments {
            id: scope
            options: [qsTr("Slot %1").arg(history.slot),qsTr("Todos os slots")]
            onActivated: index=>history.setScope(index)
            Accessible.name: qsTr("Filtrar cópias por origem")
            Accessible.description: qsTr("Slot atual ou todos os slots")
        }
        Item { Layout.fillWidth: true }
        Label { text: history.countText; color: Theme.secondary }
    }
    StudioSegments {
        id: kind
        // Com um só tipo no escopo, o filtro só aparece se o usuário já o escolheu.
        visible: history.typeVisible || history.typeFilter!==0
        options: [qsTr("Tudo"),qsTr("Perfis"),qsTr("Iluminação")]
        onActivated: index=>history.setType(index)
        Accessible.name: qsTr("Filtrar cópias por tipo")
        Accessible.description: qsTr("Todas as cópias, somente perfis ou somente iluminação")
    }
    ColumnLayout {
        visible: history.matches.length===0
        Layout.fillWidth: true
        spacing: 6
        Label {
            Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.secondary
            text: history.emptyState.text
        }
        StudioButton {
            visible: history.emptyState.actionText.length>0
            text: history.emptyState.actionText
            Accessible.name: text
            onClicked: history.applyEmptyAction()
        }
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
                    onClicked: history.reviewRequested(record.modelData.path,record.modelData.lighting,record.modelData.slot)
                }
            }
        }
    }
    RowLayout {
        visible: history.pages>1; Layout.alignment: Qt.AlignRight
        StudioButton {
            text: qsTr("Anterior")
            Accessible.name: qsTr("Página anterior, página %1").arg(history.pageIndex)
            enabled: history.pageIndex>0; onClicked: --history.pageIndex
        }
        Label {
            text: qsTr("%1 de %2").arg(history.pageIndex+1).arg(history.pages); color: Theme.secondary
            Accessible.name: qsTr("Página %1 de %2").arg(history.pageIndex+1).arg(history.pages)
        }
        StudioButton {
            text: qsTr("Próxima")
            Accessible.name: qsTr("Próxima página, página %1").arg(history.pageIndex+2)
            enabled: history.pageIndex+1<history.pages; onClicked: ++history.pageIndex
        }
    }
}
