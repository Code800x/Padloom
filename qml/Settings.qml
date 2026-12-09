import "style"
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: editor
    property int section: 0
    property var original: []
    property var draft: []
    readonly property bool stick: section < 2
    readonly property bool triggerAxis: section === 2 || section === 3
    readonly property var labels: stick || triggerAxis
        ? [stick ? qsTr("Curva") : qsTr("Modo do gatilho"), qsTr("Zona morta inicial"), "Ponto 1 · Entrada", "Ponto 1 · Saída", "Ponto 2 · Entrada", "Ponto 2 · Saída", qsTr("Limite final")]
        : section === 4 ? [qsTr("Destino"), qsTr("Botão de ativação"), qsTr("Ativação"), qsTr("Zona morta"), qsTr("Sensibilidade X"), qsTr("Sensibilidade Y"), qsTr("Uso"), qsTr("Segundo botão de ativação (opcional)")]
        : [qsTr("Vibração geral"), qsTr("Motor esquerdo"), qsTr("Mínimo esquerdo"), qsTr("Máximo esquerdo"), qsTr("Intensidade esquerda (%)"), qsTr("Motor direito"), qsTr("Mínimo direito"), qsTr("Máximo direito"), qsTr("Intensidade direita (%)"), qsTr("Vibração nos gatilhos"), qsTr("Intensidade LT (%)"), qsTr("Intensidade RT (%)")]
    property bool precise: false
    readonly property string draftKey: Drafts.key("section",section)
    readonly property bool dirty: draft.toString() !== original.toString()
    readonly property string problem: !draft.length ? "" : section<4 ?
        draft[1]>=draft[6] ? qsTr("A zona morta inicial deve ficar abaixo do limite final.") :
        draft[2]>draft[4] ? qsTr("A entrada do ponto 1 deve ficar até a entrada do ponto 2.") :
        draft[3]>draft[5] ? qsTr("A saída do ponto 1 deve ficar até a saída do ponto 2.") : "" :
        section===5 && draft[2]>draft[3] ? qsTr("Motor esquerdo · o mínimo excede o máximo.") :
        section===5 && draft[6]>draft[7] ? qsTr("Motor direito · o mínimo excede o máximo.") : ""
    function remember(values) {
        Drafts.put(draftKey,original,values,["Analógico esquerdo","Analógico direito","Gatilho esquerdo","Gatilho direito","Giroscópio","Vibração"][section])
        draft=values
    }
    function reload() {
        original=Array.from(controller.sectionValues(section))
        const saved=Drafts.restore(Drafts.key("section",section),original)
        draft = (stick && original.length === 8 && saved.length === 7)
            || (section === 5 && original.length === 12 && saved.length === 9)
            ? saved.concat(original.slice(saved.length)) : saved
    }
    function put(i,v) {
        let copy = draft.slice()
        copy[i] = v
        if (stick && i > 0 && i < 7) copy[0] = 3
        remember(copy)
    }
    function options(i) {
        if (stick && i === 0) return [qsTr("Padrão"),qsTr("Rápida"),qsTr("Lenta"),qsTr("Personalizada")]
        if (section === 4) {
            if (i === 0) return [qsTr("Desligado"),"Analógico esquerdo","Analógico direito",qsTr("Mouse")]
            if (i === 1 || i === 7) return Array.from(controller.buttons).concat([i === 1 ? qsTr("Sempre ativo") : qsTr("Nenhum")])
            if (i === 2) return [qsTr("Acionar"),qsTr("Manter"),qsTr("Alternar")]
            if (i === 6) return ["FPS",qsTr("Corrida")]
        }
        if (section === 5 && [0, 1, 5, 9].includes(i)) return [qsTr("Ligado"),qsTr("Desligado")]
        return []
    }
    function code(i,n) {
        if (section === 5 && [0,1,5].includes(i)) return n===1 ? 255 : n
        if (section === 4 && [1,7].includes(i) && n===controller.buttons.length) return 255
        return n
    }
    onSectionChanged: reload()
    Component.onCompleted: reload()
    Connections { target: controller; function onProfileUpdated() { editor.reload() } }
    AxisWorkbench {
        visible: (editor.stick || editor.triggerAxis) && editor.draft.length>=7
        Layout.fillWidth: true
        section: editor.section; values: editor.draft.slice(0, 7); axes: visible ? axisMonitor.values : []
        onSetValue: (index,value)=>editor.put(index,value)
        onMovePoint: (point,x,y)=>{
            let copy=editor.draft.slice()
            if (editor.stick) copy[0]=3
            copy[2+point*2]=x; copy[3+point*2]=y; editor.remember(copy)
        }
    }
    Repeater {
        model: (editor.stick || editor.triggerAxis) && editor.draft.length>=7 ? [1,6] : []
        RowLayout {
            required property int modelData
            Layout.fillWidth: true
            readonly property int limit: editor.stick ? 127 : 255
            Label { text: editor.labels[modelData]; Layout.preferredWidth: 130 }
            Slider {
                id: adjust
                Layout.fillWidth: true; implicitHeight: 34
                background: Rectangle {
                    x: adjust.leftPadding; y: (adjust.height-height)/2
                    width: adjust.availableWidth; height: 5; radius: 3; color: Theme.faint
                    Rectangle { width: adjust.visualPosition*parent.width; height: parent.height; radius: 3; color: Theme.accent }
                }
                handle: Rectangle {
                    x: adjust.leftPadding+adjust.visualPosition*(adjust.availableWidth-width)
                    y: (adjust.height-height)/2
                    width: 19; height: 19; radius: 10
                    color: adjust.pressed ? Theme.accent : "#ffffff"
                    border.width: adjust.visualFocus ? 3 : 2; border.color: Theme.accent
                }
                from: modelData===1 ? 0 : editor.draft[1]+1
                to: modelData===1 ? editor.draft[6]-1 : limit
                stepSize: 1; value: editor.draft[modelData]
                Accessible.name: editor.labels[modelData]
                onMoved: editor.put(modelData,Math.round(value))
            }
            Label { text: Math.round(editor.draft[modelData]*100/limit)+" %"; Layout.preferredWidth: 45; horizontalAlignment: Text.AlignRight }
        }
    }
    RowLayout {
        visible: editor.stick && editor.draft.length === 8
        Layout.fillWidth: true
        Label { text: qsTr("Circularidade"); Layout.preferredWidth: 130 }
        StudioSelect {
            Layout.fillWidth: true
            Accessible.name: qsTr("Circularidade")
            model: [qsTr("Quadrada"), qsTr("Circular")]
            currentIndex: [0, 1].includes(editor.draft[7]) ? editor.draft[7] : -1
            onActivated: index => editor.put(7, index)
        }
    }
    StudioButton {
        visible: editor.stick || editor.triggerAxis
        text: editor.precise ? qsTr("Ocultar valores exatos") : qsTr("Ajustar valores exatos")
        onClicked: editor.precise=!editor.precise
    }
    component FieldRow: RowLayout {
        id: field
        required property int fieldIndex
        readonly property var choices: editor.options(fieldIndex)
        readonly property bool changed: editor.draft[fieldIndex] !== editor.original[fieldIndex]
        Layout.fillWidth: true
        spacing: 8
        Label {
            Layout.fillWidth: true; Layout.minimumWidth: 0
            wrapMode: Text.Wrap
            text: editor.section===5 && field.fieldIndex>0 && field.fieldIndex<9
                  ? [qsTr("Estado"),qsTr("Mínimo"),qsTr("Máximo"),qsTr("Intensidade (%)")][(field.fieldIndex-1)%4]
                  : editor.labels[field.fieldIndex] || ""
            color: field.changed ? Theme.accent : Theme.text
            font.weight: field.changed ? Font.DemiBold : Font.Normal
        }
        StudioSelect {
            visible: field.choices.length > 0
            Layout.preferredWidth: editor.section>=4 && editor.width>=550 ? 107 : 150
            model: field.choices
            currentIndex: field.choices.findIndex((_,n) => editor.code(field.fieldIndex,n) === editor.draft[field.fieldIndex])
            displayText: currentIndex < 0 ? qsTr("Código %1").arg(editor.draft[field.fieldIndex]) : currentText
            onActivated: n => editor.put(field.fieldIndex,editor.code(field.fieldIndex,n))
            Accessible.name: editor.labels[field.fieldIndex] || ""
        }
        StudioSpinBox {
            visible: field.choices.length === 0
            Layout.preferredWidth: editor.section>=4 && editor.width>=550 ? 107 : 150
            editable: true
            from: 0
            to: Math.max(editor.original[field.fieldIndex] || 0, editor.stick || (editor.section===4 && field.fieldIndex===3) ? 127 :
                 editor.section===4 && [4,5].includes(field.fieldIndex) || editor.section===5 && [4,8,10,11].includes(field.fieldIndex) ? 100 : 255)
            value: editor.draft[field.fieldIndex] || 0
            onValueModified: editor.put(field.fieldIndex,value)
            Accessible.name: editor.labels[field.fieldIndex] || ""
        }
    }
    Repeater {
        model: editor.section<4 && editor.precise && editor.original.length>=7 ? [1,2,3,4,5,6] :
               editor.section===5 && editor.original.length ? [0] : []
        FieldRow { required property int modelData; fieldIndex: modelData }
    }
    GridLayout {
        id: groupGrid
        Layout.fillWidth: true
        visible: editor.section>=4 && editor.original.length>0
        columns: width>=550 ? 2 : 1
        columnSpacing: 12; rowSpacing: 10
        Repeater {
            model: !editor.visible || editor.section<4 || !editor.original.length ? [] : editor.section===5 ?
                   [{title:qsTr("Motor esquerdo"),fields:[1,2,3,4]}, {title:qsTr("Motor direito"),fields:[5,6,7,8]},
                    {title:qsTr("Gatilhos em modo linear"),fields:[9,10,11]}] :
                   [{title:qsTr("Destino e ativação"),fields:[0,1,2,7]}, {title:qsTr("Resposta ao movimento"),fields:[6,3,4,5]}]
            Pane {
                id: groupCard
                required property var modelData
                readonly property bool invalidRange: editor.section===5 && modelData.fields[0]<9 &&
                    editor.draft[modelData.fields[1]]>editor.draft[modelData.fields[2]]
                Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.alignment: Qt.AlignTop
                Layout.columnSpan: editor.section===5 && modelData.fields[0]===9 ? groupGrid.columns : 1
                padding: 12
                background: Rectangle { radius: Theme.cardRadius; color: Theme.surface; border.color: groupCard.invalidRange ? Theme.errorText : Theme.panelBorder }
                contentItem: ColumnLayout {
                    spacing: 8
                    RowLayout {
                        Layout.fillWidth: true
                        Label {
                            Layout.fillWidth: true
                            text: groupCard.modelData.title
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                            color: Theme.text
                            wrapMode: Text.Wrap
                        }
                        FeatureIllustration {
                            Layout.preferredWidth: 40
                            Layout.preferredHeight: 26
                            feature: editor.section===4 ? 4 : groupCard.modelData.fields[0]===9 ? 3 : 5
                        }
                    }
                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.faint; Layout.bottomMargin: 3 }
                    Label {
                        visible: editor.section === 5 && groupCard.modelData.fields[0] === 9
                        text: qsTr("O efeito depende do controle e do firmware.")
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        color: Theme.secondary
                    }
                    Repeater {
                        model: groupCard.modelData.fields
                        FieldRow { required property int modelData; fieldIndex: modelData }
                    }
                    Label {
                        visible: groupCard.invalidRange; Layout.fillWidth: true; wrapMode: Text.Wrap
                        color: Theme.errorText; text: qsTr("O mínimo deve ser menor ou igual ao máximo.")
                    }
                }
            }
        }
    }
    Label { visible: editor.section!==5 && text.length>0; text: editor.problem; color: Theme.errorText; wrapMode: Text.Wrap; Layout.fillWidth: true }
    RowLayout {
        Layout.fillWidth: true; Layout.topMargin: 5
        StudioButton {
            primary: true; text: qsTr("Salvar no slot %1").arg(controller.slot)
            enabled: controller.editable && editor.dirty && !editor.problem
            onClicked: controller.saveSection(editor.section,editor.draft)
        }
        StudioButton {
            visible: editor.dirty; text: qsTr("Desfazer edição")
            onClicked: editor.remember(editor.original.slice())
        }
        Label { visible: editor.dirty; text: qsTr("Alterações pendentes"); color: Theme.warm }
    }
}
