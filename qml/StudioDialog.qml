import QtQuick
import QtQuick.Controls
import "style"

Dialog {
    id: dialog
    padding: 18
    topPadding: 10
    spacing: 6
    transformOrigin: Popup.Center
    enter: Transition {
        enabled: Theme.motionEnabled
        ParallelAnimation {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.standardMotion; easing.type: Easing.OutCubic }
            NumberAnimation { property: "scale"; from: 0.96; to: 1; duration: Theme.dialogMotion; easing.type: Easing.OutCubic }
        }
    }
    exit: Transition {
        enabled: Theme.motionEnabled
        ParallelAnimation {
            NumberAnimation { property: "opacity"; to: 0; duration: Theme.quickMotion; easing.type: Easing.InQuad }
            NumberAnimation { property: "scale"; to: 0.98; duration: Theme.quickMotion; easing.type: Easing.InQuad }
        }
    }
    Overlay.modal: Rectangle {
        color: "#900a0710"
        Behavior on opacity { NumberAnimation { duration: Theme.standardMotion; easing.type: Easing.OutCubic } }
    }
    background: Rectangle {
        radius: Theme.panelRadius
        color: Theme.surface
        border.color: Theme.stroke
    }
    header: Label {
        leftPadding: dialog.padding; rightPadding: dialog.padding
        topPadding: 17; bottomPadding: 5
        text: dialog.title; textFormat: Text.PlainText; wrapMode: Text.Wrap
        font.pixelSize: 19; font.weight: Font.DemiBold; color: Theme.text
    }
}
